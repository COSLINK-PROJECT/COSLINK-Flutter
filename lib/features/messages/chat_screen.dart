import 'dart:async';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/auth/auth_controller.dart';
import '../../core/state/app_scope.dart';
import '../../core/theme/coslink_theme.dart';
import '../../core/utils/format.dart';
import '../../shared/widgets/photo_picker.dart';
import '../auth/auth_form.dart';
import 'message_models.dart';
import 'message_repository.dart';
import 'private_photo.dart';

/// 全屏聊天页：拉取最新一页（升序）与更早历史、发送消息、标记已读。
/// 推送触发 REST 同步；离线时恢复 6 秒轮询。
class ChatScreen extends StatefulWidget {
  const ChatScreen({
    super.key,
    required this.conversationId,
    this.initialDraft,
  });

  final int conversationId;

  /// 进入聊天时预填的草稿（如联系卖家）；只初始化一次、不自动发送，用户可修改或清空。
  final String? initialDraft;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> with WidgetsBindingObserver {
  static const int _pageSize = 30;
  static const Duration _pollInterval = Duration(seconds: 6);
  static const int _timeGapSeconds = 300;

  final TextEditingController _draftController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  MessageRepository? _repo;
  int? _myUserId;
  bool _signedIn = false;

  ConversationPeer? _peer;
  List<ChatMessage>? _messages;
  bool _hasMore = false;
  bool _loadingEarlier = false;
  bool _refreshing = false;
  bool _sending = false;
  bool _polling = false;
  String? _error;
  String? _loadError;
  int _markedPeerMessageId = 0;
  Uint8List? _photo;
  String _draft = '';
  int _loadGeneration = 0;

  Timer? _pollTimer;
  StreamSubscription<String>? _events;
  bool _pending = false;
  bool _isForeground = true;

  bool? _lastSignedIn;
  int? _lastUserId;
  bool _initialDraftApplied = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    _isForeground = lifecycle == null || lifecycle == AppLifecycleState.resumed;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final auth = context.auth;
    _repo = MessageRepository(auth.repository);
    final state = auth.state;
    final signedIn = state.signedIn;
    final userId = state.user?.id;
    final changed = _lastSignedIn != signedIn || _lastUserId != userId;
    _lastSignedIn = signedIn;
    _lastUserId = userId;
    if (!changed) return;

    _events?.cancel();
    _pending = false;
    if (signedIn) {
      _events = auth.repository.inbox?.stream.listen((event) {
        if (event == 'sync' ||
            event.startsWith('message.') ||
            event == 'conversation.updated') {
          if (_polling || _sending || _messages == null) {
            _pending = true;
          } else {
            _poll();
          }
        }
      });
    }
    _signedIn = signedIn;
    _myUserId = userId;
    _stopPolling();
    _loadGeneration++;
    _peer = null;
    _messages = null;
    _hasMore = false;
    _loadingEarlier = false;
    _refreshing = false;
    _sending = false;
    _error = null;
    _loadError = null;
    _markedPeerMessageId = 0;
    _draft = '';
    _photo = null;
    _draftController.clear();
    if (signedIn && !state.restoring && userId != null) {
      // 首次进入已登录态时预填一次草稿；退出重登或轮询不再覆盖用户输入。
      final initial = _initialDraftOf(widget.initialDraft);
      if (!_initialDraftApplied && initial.isNotEmpty) {
        _initialDraftApplied = true;
        _draft = initial;
        _draftController.value = TextEditingValue(
          text: initial,
          selection: TextSelection.collapsed(offset: initial.length),
        );
      }
      _startFirstLoad();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final resumed = state == AppLifecycleState.resumed;
    if (_isForeground == resumed) return;
    _isForeground = resumed;
    if (resumed) {
      _startPolling();
    } else {
      _stopPolling();
    }
  }

  @override
  void dispose() {
    _events?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _stopPolling();
    _scrollController.dispose();
    _draftController.dispose();
    super.dispose();
  }

  void _startFirstLoad() {
    final repo = _repo;
    if (repo == null) return;
    final generation = ++_loadGeneration;
    _stopPolling();
    _peer = null;
    _messages = null;
    _hasMore = false;
    _loadingEarlier = false;
    _refreshing = false;
    _sending = false;
    _error = null;
    _loadError = null;
    _markedPeerMessageId = 0;
    unawaited(_loadFirst(repo, generation));
  }

  void _retryFirstLoad() {
    if (_messages != null) return;
    setState(_startFirstLoad);
  }

  Future<void> _loadFirst(MessageRepository repo, int generation) async {
    try {
      final thread = await repo.messages(
        widget.conversationId,
        limit: _pageSize,
      );
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _peer = thread.peer;
        _messages = thread.items;
        _hasMore = thread.hasMore;
        _loadError = null;
        _error = null;
      });
      _scrollToBottom(animate: false);
      unawaited(markRead(thread.items));
      _startPolling();
    } catch (error) {
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _loadError = failureMessage(error);
      });
    }
  }

  Future<void> _refresh() async {
    if (_refreshing || !_signedIn || _messages == null) return;
    final repo = _repo;
    if (repo == null) return;
    final generation = _loadGeneration;
    setState(() {
      _refreshing = true;
      _error = null;
    });
    try {
      final thread = await repo.messages(
        widget.conversationId,
        limit: _pageSize,
      );
      if (!mounted || generation != _loadGeneration) return;
      final hadMessages = _messages?.isNotEmpty ?? false;
      setState(() {
        _peer = thread.peer;
        _messages = mergeMessages(
          _messages ?? const <ChatMessage>[],
          thread.items,
        );
        if (!hadMessages) _hasMore = thread.hasMore;
        _error = null;
        _refreshing = false;
      });
      _scrollToBottom();
      unawaited(markRead(thread.items));
    } catch (error) {
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _error = failureMessage(error);
        _refreshing = false;
      });
    }
  }

  Future<void> _loadEarlier() async {
    if (_loadingEarlier) return;
    final current = _messages;
    if (current == null || current.isEmpty) return;
    final repo = _repo;
    if (repo == null) return;
    final generation = _loadGeneration;
    final oldest = current.first;
    setState(() {
      _loadingEarlier = true;
      _error = null;
    });
    try {
      final thread = await repo.messages(
        widget.conversationId,
        beforeId: oldest.id,
        limit: _pageSize,
      );
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _peer = thread.peer;
        _messages = mergeMessages(
          _messages ?? const <ChatMessage>[],
          thread.items,
        );
        _hasMore = thread.hasMore;
        _loadingEarlier = false;
      });
    } catch (error) {
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _error = failureMessage(error);
        _loadingEarlier = false;
      });
    }
  }

  Future<void> _pickPhoto() async {
    final generation = _loadGeneration;
    final bytes = await showModalBottomSheet<Uint8List>(
      context: context,
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: PhotoPicker(
            label: '从相册选择',
            onPicked: (bytes) => Navigator.pop(sheet, bytes),
          ),
        ),
      ),
    );
    if (mounted && generation == _loadGeneration && bytes != null) {
      setState(() => _photo = bytes);
    }
  }

  Future<void> _send() async {
    if (_sending) return;
    final text = _draft.trim();
    final photo = _photo;
    if (text.isEmpty && photo == null) return;
    if (messageCodePointLength(text) > maxMessageLength) {
      setState(() {
        _error = '消息最多 $maxMessageLength 个字符';
      });
      return;
    }
    final repo = _repo;
    if (repo == null) return;
    final generation = _loadGeneration;
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final sent = photo == null
          ? await repo.send(widget.conversationId, text)
          : await repo.sendImage(widget.conversationId, photo, body: text);
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _messages = mergeMessages(_messages ?? const <ChatMessage>[], [sent]);
        _draft = '';
        _photo = null;
        _draftController.clear();
        _sending = false;
      });
      _scrollToBottom();
    } catch (error) {
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _error = failureMessage(error);
        _sending = false;
      });
    }
  }

  /// 把对方发给自己的未读消息标为已读；失败静默，不阻断聊天。
  Future<void> markRead(List<ChatMessage> fresh) async {
    final uid = _myUserId;
    final repo = _repo;
    if (uid == null || repo == null) return;
    var newestPeer = 0;
    for (final message in fresh) {
      if (message.senderId != uid && message.id > newestPeer) {
        newestPeer = message.id;
      }
    }
    if (newestPeer == 0 || newestPeer <= _markedPeerMessageId) return;
    try {
      if (!_isForeground || ModalRoute.of(context)?.isCurrent != true) return;
      await repo.read(widget.conversationId, throughId: newestPeer);
      if (!mounted || _myUserId != uid) return;
      if (newestPeer > _markedPeerMessageId) {
        _markedPeerMessageId = newestPeer;
      }
    } catch (_) {
      // 已读回执失败不阻断聊天，刷新或下次轮询会重试。
    }
  }

  void _startPolling() {
    _pollTimer?.cancel();
    _pollTimer = null;
    if (!_signedIn ||
        !_isForeground ||
        _myUserId == null ||
        _messages == null) {
      return;
    }
    if (_pending) _poll();
    var ticks = 0;
    _pollTimer = Timer.periodic(_pollInterval, (_) {
      if (context.auth.repository.inbox?.connected != true ||
          ++ticks % 10 == 0 ||
          _pending) {
        _poll();
      }
    });
  }

  void _stopPolling() {
    _pollTimer?.cancel();
    _pollTimer = null;
  }

  Future<void> _poll() async {
    if (_polling || _sending || !_signedIn || !_isForeground) return;
    if (_messages == null) return;
    final repo = _repo;
    if (repo == null) return;
    final generation = _loadGeneration;
    _pending = false;
    _polling = true;
    try {
      final thread = await repo.messages(
        widget.conversationId,
        limit: _pageSize,
      );
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _peer = thread.peer;
        _messages = mergeMessages(
          _messages ?? const <ChatMessage>[],
          thread.items,
        );
      });
      unawaited(markRead(thread.items));
    } catch (_) {
      // 静默轮询失败不打断输入，手动刷新会展示错误。
    } finally {
      _polling = false;
      if (mounted && _pending) _poll();
    }
  }

  void _scrollToBottom({bool animate = true}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      final target = _scrollController.position.maxScrollExtent;
      if (animate) {
        _scrollController.animateTo(
          target,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      } else {
        _scrollController.jumpTo(target);
      }
    });
  }

  void _onDraftChanged(String value) {
    if (messageCodePointLength(value) > maxMessageLength) {
      _draftController.value = TextEditingValue(
        text: _draft,
        selection: TextSelection.collapsed(offset: _draft.length),
      );
      return;
    }
    setState(() => _draft = value);
  }

  bool _shouldShowTime(ChatMessage? previous, ChatMessage message) {
    if (previous == null) return true;
    final earlier = parseInstant(previous.createdAt);
    final later = parseInstant(message.createdAt);
    if (earlier == null || later == null) {
      // 时间无法解析时退回到按发送者切换分段，至少保留基本分隔。
      return previous.senderId != message.senderId;
    }
    // 只在首条或与上一条间隔达到 5 分钟时显示时间，避免每条气泡都被时间切碎。
    return later.difference(earlier).inSeconds >= _timeGapSeconds;
  }

  @override
  Widget build(BuildContext context) {
    final state = context.auth.state;
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      resizeToAvoidBottomInset: true,
      body: Column(
        children: [
          SafeArea(bottom: false, child: _topBar(scheme, state)),
          Divider(height: 1, color: scheme.outline),
          Expanded(child: _body(scheme, state)),
        ],
      ),
    );
  }

  Widget _topBar(ColorScheme scheme, AccountState state) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        CoslinkSpace.md,
        CoslinkSpace.sm,
        CoslinkSpace.xs,
        CoslinkSpace.sm,
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: '返回',
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.arrow_back_rounded, size: 21),
            style: IconButton.styleFrom(
              backgroundColor: scheme.surface,
              foregroundColor: scheme.onSurface,
              side: BorderSide(color: scheme.outline),
            ),
          ),
          const SizedBox(width: CoslinkSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _peer?.displayName ?? '站内私信',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontSize: 17,
                    height: 1.25,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  context.auth.repository.inbox?.connected == true
                      ? '站内私信 · 实时同步'
                      : '站内私信 · 每 6 秒自动同步',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 11.5,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: _refreshing || !state.signedIn || _messages == null
                ? null
                : _refresh,
            child: Text(_refreshing ? '同步中…' : '刷新'),
          ),
        ],
      ),
    );
  }

  Widget _body(ColorScheme scheme, AccountState state) {
    if (state.restoring) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const LinearProgressIndicator(),
          Padding(
            padding: const EdgeInsets.all(CoslinkSpace.lg),
            child: Text(
              '正在恢复登录状态…',
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13.5),
            ),
          ),
        ],
      );
    }
    if (!state.signedIn) {
      return SingleChildScrollView(
        padding: const EdgeInsets.all(CoslinkSpace.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '登录后即可查看并发送站内私信。',
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13.5),
            ),
            const SizedBox(height: CoslinkSpace.md),
            const AuthForm(),
          ],
        ),
      );
    }
    if (_messages == null && _loadError != null) {
      return SingleChildScrollView(
        padding: const EdgeInsets.all(CoslinkSpace.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _loadError!,
              style: TextStyle(
                color: scheme.error,
                fontSize: 13.5,
                height: 1.45,
              ),
            ),
            const SizedBox(height: CoslinkSpace.md),
            OutlinedButton(onPressed: _retryFirstLoad, child: const Text('重试')),
          ],
        ),
      );
    }
    if (_messages == null) {
      return const Padding(
        padding: EdgeInsets.all(CoslinkSpace.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [LinearProgressIndicator()],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: _messageList(scheme, state.user?.id)),
        _composer(scheme),
      ],
    );
  }

  Widget _messageList(ColorScheme scheme, int? myUserId) {
    final list = _messages ?? const <ChatMessage>[];
    return ListView(
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(
        CoslinkSpace.base,
        CoslinkSpace.sm,
        CoslinkSpace.base,
        CoslinkSpace.base,
      ),
      children: [
        if (_hasMore)
          Padding(
            padding: const EdgeInsets.only(bottom: CoslinkSpace.sm),
            child: OutlinedButton(
              onPressed: _loadingEarlier ? null : _loadEarlier,
              child: Text(_loadingEarlier ? '正在加载更早的消息…' : '加载更早的消息'),
            ),
          )
        else if (list.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: CoslinkSpace.sm),
            child: Text(
              '已显示全部消息',
              textAlign: TextAlign.center,
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 11.5),
            ),
          ),
        if (list.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: CoslinkSpace.xxxl),
            child: Column(
              children: [
                Icon(
                  Icons.chat_bubble_outline_rounded,
                  size: 26,
                  color: scheme.onSurfaceVariant,
                ),
                const SizedBox(height: CoslinkSpace.md),
                Text(
                  '还没有消息',
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.1,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '发条消息和对方确认一下服务细节吧。',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 13.5,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        for (var index = 0; index < list.length; index++)
          _MessageBubble(
            showReceipt:
                list[index].senderId == myUserId &&
                (index == list.length - 1 ||
                    list[index + 1].senderId != myUserId),
            photo: list[index].isImage
                ? PrivatePhoto(
                    key: ValueKey('$_myUserId:${list[index].id}'),
                    load: () =>
                        _repo!.image(widget.conversationId, list[index].id),
                  )
                : null,
            message: list[index],
            mine: list[index].senderId == myUserId,
            showTime: _shouldShowTime(
              index > 0 ? list[index - 1] : null,
              list[index],
            ),
          ),
      ],
    );
  }

  Widget _composer(ColorScheme scheme) {
    final length = messageCodePointLength(_draft.trim());
    final canSend = !_sending && (_draft.trim().isNotEmpty || _photo != null);
    return Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(top: BorderSide(color: scheme.outline)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_error != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  CoslinkSpace.base,
                  CoslinkSpace.sm,
                  CoslinkSpace.base,
                  0,
                ),
                child: Text(
                  _error!,
                  style: TextStyle(
                    color: scheme.error,
                    fontSize: 12.5,
                    height: 1.4,
                  ),
                ),
              ),
            if (_photo != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  CoslinkSpace.base,
                  CoslinkSpace.md,
                  CoslinkSpace.base,
                  0,
                ),
                child: Row(
                  children: [
                    PhotoPreview(
                      _photo!,
                      width: 56,
                      height: 56,
                      borderRadius: BorderRadius.circular(CoslinkRadius.small),
                    ),
                    const SizedBox(width: CoslinkSpace.sm),
                    TextButton(
                      onPressed: _sending
                          ? null
                          : () => setState(() => _photo = null),
                      child: const Text('移除图片'),
                    ),
                  ],
                ),
              ),
            if (length > 1800)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  CoslinkSpace.base,
                  CoslinkSpace.sm,
                  CoslinkSpace.base,
                  0,
                ),
                child: Text(
                  '$length / $maxMessageLength',
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 11.5,
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                CoslinkSpace.sm,
                CoslinkSpace.sm,
                CoslinkSpace.md,
                CoslinkSpace.sm,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  IconButton(
                    tooltip: '添加图片',
                    icon: const Icon(Icons.image_outlined),
                    color: scheme.onSurfaceVariant,
                    onPressed: _sending ? null : _pickPhoto,
                  ),
                  Expanded(
                    child: TextField(
                      controller: _draftController,
                      enabled: !_sending,
                      minLines: 1,
                      maxLines: 4,
                      keyboardType: TextInputType.multiline,
                      onChanged: _onDraftChanged,
                      decoration: const InputDecoration(
                        hintText: '输入消息…',
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 11,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: CoslinkSpace.sm),
                  FilledButton(
                    onPressed: canSend ? _send : null,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 48),
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          CoslinkRadius.control,
                        ),
                      ),
                    ),
                    child: Text(_sending ? '发送中' : '发送'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 裁剪预填草稿到正文上限（按 Unicode 码点），空白草稿视为无草稿。
String _initialDraftOf(String? input) {
  final text = input?.trim() ?? '';
  if (text.isEmpty) return '';
  final runes = text.runes.toList(growable: false);
  if (runes.length <= maxMessageLength) return text;
  return String.fromCharCodes(runes.take(maxMessageLength));
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({
    required this.photo,
    required this.showReceipt,
    required this.message,
    required this.mine,
    required this.showTime,
  });

  final Widget? photo;
  final bool showReceipt;
  final ChatMessage message;
  final bool mine;
  final bool showTime;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final background = mine ? scheme.primary : scheme.surface;
    final foreground = mine ? scheme.onPrimary : scheme.onSurface;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: mine
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        if (showTime)
          Padding(
            padding: const EdgeInsets.only(top: 12, bottom: 8),
            child: SizedBox(
              width: double.infinity,
              child: Text(
                formatChatTime(message.createdAt),
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: scheme.onSurfaceVariant,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  letterSpacing: 0.1,
                ),
              ),
            ),
          ),
        if (showReceipt)
          Padding(
            padding: const EdgeInsets.only(bottom: 3),
            child: Text(
              message.readAt == null ? '未读' : '已读',
              style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
            ),
          ),
        Container(
          constraints: const BoxConstraints(maxWidth: 280),
          margin: const EdgeInsets.only(bottom: 6),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: background,
            border: mine ? null : Border.all(color: scheme.outline),
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(mine ? CoslinkRadius.media : 4),
              topRight: Radius.circular(mine ? 4 : CoslinkRadius.media),
              bottomLeft: const Radius.circular(CoslinkRadius.media),
              bottomRight: const Radius.circular(CoslinkRadius.media),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ?photo,
              if (message.body.isNotEmpty) ...[
                if (photo != null) const SizedBox(height: CoslinkSpace.sm),
                Text(
                  message.body,
                  style: TextStyle(
                    color: foreground,
                    fontSize: 14.5,
                    height: 1.45,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
