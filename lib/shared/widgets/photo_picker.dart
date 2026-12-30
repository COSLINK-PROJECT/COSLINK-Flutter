import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/platform/native_bridge.dart';
import '../../core/theme/coslink_theme.dart';

/// 调试构建或显式 --dart-define=COSLINK_DEBUG_SAMPLES=true 时显示「调试示例图」，
/// 用于 APKSim 等没有系统相册的环境联调。
bool get debugSamplesEnabled =>
    kDebugMode || const bool.fromEnvironment('COSLINK_DEBUG_SAMPLES');

const int _maxImageBytes = 2 * 1024 * 1024;

/// 选择图片入口：调用 Android 原生选择器并在本地压缩为 JPEG（≤2MB、最长边 1800）。
class PhotoPicker extends StatefulWidget {
  const PhotoPicker({
    super.key,
    required this.label,
    required this.onPicked,
    this.enabled = true,
  });

  final String label;
  final bool enabled;
  final ValueChanged<Uint8List> onPicked;

  @override
  State<PhotoPicker> createState() => _PhotoPickerState();
}

class _PhotoPickerState extends State<PhotoPicker> {
  static const NativeBridge _bridge = NativeBridge();

  bool _loading = false;
  String? _error;

  Future<void> _pick() async {
    if (!widget.enabled || _loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final bytes = await _bridge.pickImage();
      if (!mounted) return;
      setState(() => _loading = false);
      if (bytes == null || bytes.isEmpty) return;
      if (bytes.length > _maxImageBytes) {
        setState(() => _error = '图片超过 2 MB，请换一张较小的图片');
        return;
      }
      widget.onPicked(bytes);
    } on NativeBridgeException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '无法读取照片，请换一张较小的图片';
      });
    }
  }

  Future<void> _pickSample() async {
    if (!widget.enabled || _loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await rootBundle.load('assets/sample.jpg');
      final bytes = data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );
      if (!mounted) return;
      setState(() => _loading = false);
      widget.onPicked(Uint8List.fromList(bytes));
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '示例图片读取失败';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            FilledButton.tonal(
              onPressed: widget.enabled && !_loading ? _pick : null,
              child: Text(_loading ? '读取中…' : widget.label),
            ),
            if (debugSamplesEnabled)
              TextButton(
                onPressed: widget.enabled && !_loading ? _pickSample : null,
                child: const Text('调试示例图'),
              ),
          ],
        ),
        if (_error != null) ...[
          const SizedBox(height: 6),
          Text(_error!, style: TextStyle(color: scheme.error, fontSize: 12)),
        ],
      ],
    );
  }
}

/// 本地字节图片预览（头像 / 作品图 / 封面 / 社区图片 / 聊天图片）。
class PhotoPreview extends StatelessWidget {
  const PhotoPreview(
    this.bytes, {
    super.key,
    this.height = 200,
    this.width = double.infinity,
    this.borderRadius = CoslinkRadius.mediaAll,
    this.fit = BoxFit.cover,
  });

  final Uint8List bytes;
  final double height;
  final double width;
  final BorderRadius borderRadius;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: borderRadius,
      child: Image.memory(
        bytes,
        height: height,
        width: width,
        fit: fit,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => Container(
          height: height,
          color: scheme.surfaceContainerHighest,
          alignment: Alignment.center,
          child: Icon(
            Icons.broken_image_outlined,
            color: scheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}
