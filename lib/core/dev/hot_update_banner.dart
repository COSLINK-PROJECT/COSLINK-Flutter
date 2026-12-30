import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../theme/coslink_theme.dart';

/// 本地开发热更新服务器地址（通过 `--dart-define=COSLINK_HOT_UPDATE_URL=http://127.0.0.1:8090` 启用）。
/// 未配置时完全关闭，不发起任何轮询，不影响正式包与自动化测试。
const String kHotUpdateBaseUrl = String.fromEnvironment(
  'COSLINK_HOT_UPDATE_URL',
);

/// 热更新状态快照（来自本地代码服务器 `GET /status`）。
class HotUpdateStatus {
  const HotUpdateStatus({
    required this.version,
    required this.appliedVersion,
    required this.hasUpdate,
    required this.attached,
    required this.reloading,
    this.changedFiles = const [],
    this.summary,
    this.recommendedMode = 'reload',
    this.error,
  });

  final String version;
  final String appliedVersion;
  final bool hasUpdate;
  final bool attached;
  final bool reloading;
  final List<String> changedFiles;
  final String? summary;
  final String recommendedMode;
  final String? error;

  factory HotUpdateStatus.fromJson(Map<String, dynamic> json) {
    final rawFiles = json['changed_files'];
    final files = <String>[
      if (rawFiles is List)
        for (final item in rawFiles)
          if (item != null && item.toString().trim().isNotEmpty)
            item.toString().trim(),
    ];
    final err = json['error']?.toString().trim();
    final summary = json['summary']?.toString().trim();
    final mode = json['recommended_mode']?.toString().trim();
    return HotUpdateStatus(
      version: json['version']?.toString() ?? '',
      appliedVersion: json['applied_version']?.toString() ?? '',
      hasUpdate: json['has_update'] == true,
      attached: json['attached'] == true,
      reloading: json['reloading'] == true,
      changedFiles: files,
      summary: (summary == null || summary.isEmpty) ? null : summary,
      recommendedMode: (mode == 'restart') ? 'restart' : 'reload',
      error: (err == null || err.isEmpty) ? null : err,
    );
  }
}

/// 热更新客户端抽象，便于测试注入假实现。
abstract interface class HotUpdateClient {
  Future<HotUpdateStatus> fetchStatus();
  Future<HotUpdateStatus> triggerReload({bool fullRestart = false});
  void close();
}

class HttpHotUpdateClient implements HotUpdateClient {
  HttpHotUpdateClient(this.baseUrl);

  final String baseUrl;
  final HttpClient _http = HttpClient()
    ..connectionTimeout = const Duration(seconds: 2);

  Uri _endpoint(String path) {
    final trimmed = baseUrl.endsWith('/')
        ? baseUrl.substring(0, baseUrl.length - 1)
        : baseUrl;
    return Uri.parse('$trimmed$path');
  }

  @override
  Future<HotUpdateStatus> fetchStatus() async {
    final request = await _http
        .getUrl(_endpoint('/status'))
        .timeout(const Duration(seconds: 2));
    final response = await request.close().timeout(const Duration(seconds: 2));
    final text = await response.transform(utf8.decoder).join();
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw HttpException('status ${response.statusCode}');
    }
    final decoded = jsonDecode(text);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('invalid status payload');
    }
    return HotUpdateStatus.fromJson(decoded);
  }

  @override
  Future<HotUpdateStatus> triggerReload({bool fullRestart = false}) async {
    final request = await _http
        .postUrl(_endpoint('/reload'))
        .timeout(const Duration(seconds: 3));
    request.headers.contentType = ContentType.json;
    request.write(jsonEncode({'mode': fullRestart ? 'restart' : 'reload'}));
    final response = await request.close().timeout(const Duration(seconds: 20));
    final text = await response.transform(utf8.decoder).join();
    final decoded = jsonDecode(text);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('invalid reload payload');
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final msg = decoded['error']?.toString().trim();
      throw StateError(
        (msg == null || msg.isEmpty) ? '热更新失败（${response.statusCode}）' : msg,
      );
    }
    return HotUpdateStatus.fromJson(decoded);
  }

  @override
  void close() => _http.close(force: true);
}

/// 全局悬浮热更新提示条：挂载在 `MaterialApp.builder` 顶层，
/// 本地代码服务器检测到 `lib/` 变更后在全部页面顶部显示「App 有新版本 · 加载新版本」。
class HotUpdateOverlay extends StatefulWidget {
  const HotUpdateOverlay({
    super.key,
    required this.child,
    this.baseUrl = kHotUpdateBaseUrl,
    this.client,
    this.pollInterval = const Duration(seconds: 2),
  });

  final Widget child;
  final String baseUrl;
  final HotUpdateClient? client;
  final Duration pollInterval;

  @override
  State<HotUpdateOverlay> createState() => _HotUpdateOverlayState();
}

class _HotUpdateOverlayState extends State<HotUpdateOverlay>
    with WidgetsBindingObserver {
  HotUpdateClient? _client;
  bool _ownsClient = false;
  Timer? _timer;
  HotUpdateStatus? _status;
  String? _dismissedVersion;
  bool _applying = false;
  String? _applyError;

  bool get _enabled =>
      widget.client != null || widget.baseUrl.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    if (!_enabled) return;
    WidgetsBinding.instance.addObserver(this);
    if (widget.client != null) {
      _client = widget.client;
    } else {
      _client = HttpHotUpdateClient(widget.baseUrl.trim());
      _ownsClient = true;
    }
    _poll();
    _timer = Timer.periodic(widget.pollInterval, (_) => _poll());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _poll();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    if (_enabled) {
      WidgetsBinding.instance.removeObserver(this);
    }
    if (_ownsClient) {
      _client?.close();
    }
    super.dispose();
  }

  Future<void> _poll() async {
    final client = _client;
    if (client == null || _applying) return;
    try {
      final next = await client.fetchStatus();
      if (!mounted) return;
      setState(() {
        final versionChanged = next.version != _status?.version;
        _status = next;
        if (!next.hasUpdate || versionChanged) {
          _applyError = null;
        }
        if (!next.hasUpdate) {
          _dismissedVersion = null;
        }
      });
    } catch (_) {
      // 本地代码服务器未启动或短暂不可达时静默忽略，不打扰正常使用。
    }
  }

  Future<void> _apply({bool fullRestart = false}) async {
    final client = _client;
    if (client == null || _applying) return;
    setState(() {
      _applying = true;
      _applyError = null;
    });
    try {
      final updated = await client.triggerReload(fullRestart: fullRestart);
      if (!mounted) return;
      setState(() {
        _status = updated;
        _applying = false;
        _applyError = updated.error;
        if (!updated.hasUpdate) _dismissedVersion = null;
      });
    } catch (error) {
      if (!mounted) return;
      final message = error is StateError ? error.message : '加载新版本失败，请重试';
      setState(() {
        _applying = false;
        _applyError = message;
      });
    }
  }

  String _subtitle(HotUpdateStatus status) {
    if (_applyError != null) return _applyError!;
    if (!status.attached) return '正在连接本地热更新通道…';
    if (status.summary != null) return status.summary!;
    if (status.changedFiles.isEmpty) return '检测到本地代码更新，点击立即加载';
    final first = status.changedFiles.first.split('/').last;
    if (status.changedFiles.length == 1) return '$first 已更新';
    return '$first 等 ${status.changedFiles.length} 个文件已更新';
  }

  @override
  Widget build(BuildContext context) {
    if (!_enabled) return widget.child;
    final status = _status;
    final showBanner =
        status != null &&
        status.hasUpdate &&
        status.version != _dismissedVersion;

    return Stack(
      children: [
        widget.child,
        if (showBanner)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                child: _UpdateBannerCard(
                  subtitle: _subtitle(status),
                  attached: status.attached,
                  applying: _applying || status.reloading,
                  hasError: _applyError != null,
                  onApply: () => _apply(
                    fullRestart: status.recommendedMode == 'restart',
                  ),
                  onRestart: () => _apply(fullRestart: true),
                  onDismiss: () =>
                      setState(() => _dismissedVersion = status.version),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _UpdateBannerCard extends StatelessWidget {
  const _UpdateBannerCard({
    required this.subtitle,
    required this.attached,
    required this.applying,
    required this.hasError,
    required this.onApply,
    required this.onRestart,
    required this.onDismiss,
  });

  final String subtitle;
  final bool attached;
  final bool applying;
  final bool hasError;
  final VoidCallback onApply;
  final VoidCallback onRestart;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = scheme.brightness == Brightness.dark;
    final bg = hasError ? scheme.error : scheme.primary;
    final fg = hasError ? scheme.onError : scheme.onPrimary;

    return Material(
      key: const Key('hot-update-banner'),
      color: bg,
      borderRadius: BorderRadius.circular(CoslinkRadius.card),
      elevation: 0,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(CoslinkRadius.card),
          boxShadow: CoslinkShadow.floating(scheme.shadow, dark: isDark),
        ),
        padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: fg.withAlpha(32),
                shape: BoxShape.circle,
              ),
              child: Icon(
                hasError
                    ? Icons.error_outline_rounded
                    : Icons.system_update_alt_rounded,
                size: 18,
                color: fg,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'App 有新版本',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: fg,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: fg.withAlpha(215),
                      fontSize: 11.5,
                      height: 1.25,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            GestureDetector(
              onLongPress: (attached && !applying) ? onRestart : null,
              child: FilledButton(
                key: const Key('hot-update-apply'),
                onPressed: (attached && !applying) ? onApply : null,
                style: FilledButton.styleFrom(
                  backgroundColor: fg,
                  foregroundColor: bg,
                  disabledBackgroundColor: fg.withAlpha(140),
                  disabledForegroundColor: bg.withAlpha(180),
                  minimumSize: const Size(0, 36),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  shape: const StadiumBorder(),
                  textStyle: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                child: applying
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 12,
                            height: 12,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: bg,
                            ),
                          ),
                          const SizedBox(width: 6),
                          const Text('加载中…'),
                        ],
                      )
                    : const Text('加载新版本'),
              ),
            ),
            Semantics(
              button: true,
              label: '稍后',
              child: IconButton(
                key: const Key('hot-update-dismiss'),
                onPressed: applying ? null : onDismiss,
                style: IconButton.styleFrom(
                  foregroundColor: fg.withAlpha(210),
                  minimumSize: const Size.square(32),
                  padding: EdgeInsets.zero,
                ),
                icon: const Icon(Icons.close_rounded, size: 17),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
