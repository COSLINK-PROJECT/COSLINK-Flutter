import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/state/app_scope.dart';
import '../../core/utils/format.dart';
import 'message_models.dart';
import 'message_repository.dart';

/// 消息页中的私信会话列表：GET /conversations?page=，支持刷新与分页；点击进入全屏聊天页。
class ConversationsPanel extends StatefulWidget {
  const ConversationsPanel({
    super.key,
    required this.myUserId,
    required this.onOpenConversation,
  });

  final int? myUserId;
  final Future<void> Function(int conversationId) onOpenConversation;

  @override
  State<ConversationsPanel> createState() => _ConversationsPanelState();
}

class _ConversationsPanelState extends State<ConversationsPanel> {
  MessageRepository? _repo;
  List<ConversationItem>? _items;
  int _total = 0;
  int _page = 1;
  bool _loadingMore = false;
  String? _error;
  int _generation = 0;

  StreamSubscription<String>? _events;
  Timer? _debounce;
  int _sync = 0;

  @override
  void dispose() {
    _events?.cancel();
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _syncFirst() async {
    if (_loadingMore || _items == null) return;
    final generation = _generation;
    final sync = ++_sync;
    try {
      final result = await _repo!.list();
      if (!mounted ||
          generation != _generation ||
          sync != _sync ||
          _loadingMore) {
        return;
      }
      setState(() {
        _total = result.total;
        final seen = result.items.map((item) => item.id).toSet();
        _items = [
          ...result.items,
          if (_page > 1) ..._items!.where((item) => !seen.contains(item.id)),
        ];
      });
    } catch (_) {
      // Keep the last good page while offline.
    }
  }

  bool? _lastSignedIn;
  int? _lastUserId;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final auth = context.auth;
    _repo = MessageRepository(auth.repository);
    final signedIn = auth.state.signedIn;
    final userId = auth.state.user?.id;
    final changed = _lastSignedIn != signedIn || _lastUserId != userId;
    _lastSignedIn = signedIn;
    _lastUserId = userId;
    if (!changed) return;
    _events?.cancel();
    _debounce?.cancel();
    if (signedIn) {
      _events = auth.repository.inbox?.stream.listen((event) {
        if (!const {
          'sync',
          'message.received',
          'message.read',
          'conversation.updated',
        }.contains(event)) {
          return;
        }
        _debounce?.cancel();
        _debounce = Timer(const Duration(milliseconds: 200), _syncFirst);
      });
    }

    _generation++;
    _items = null;
    _total = 0;
    _page = 1;
    _loadingMore = false;
    _error = null;
    if (signedIn) {
      _reloadFirst();
    }
  }

  void _reloadFirst() {
    final repo = _repo;
    final generation = ++_generation;
    _items = null;
    _total = 0;
    _page = 1;
    _loadingMore = false;
    _error = null;
    if (repo == null) return;
    unawaited(_fetchFirst(repo, generation));
  }

  Future<void> _fetchFirst(MessageRepository repo, int generation) async {
    try {
      final result = await repo.list(page: 1);
      if (!mounted || generation != _generation) return;
      setState(() {
        _items = result.items;
        _total = result.total;
        _page = 1;
      });
    } catch (error) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _items = null;
        _error = failureMessage(error);
      });
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || _items == null) return;
    final repo = _repo;
    if (repo == null) return;
    final generation = _generation;
    final next = _page + 1;
    setState(() {
      _loadingMore = true;
      _error = null;
    });
    try {
      final result = await repo.list(page: next);
      if (!mounted || generation != _generation) return;
      setState(() {
        _items = {
          for (final item in [...?_items, ...result.items]) item.id: item,
        }.values.toList();
        _total = result.total;
        _page = next;
        _loadingMore = false;
      });
    } catch (error) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _loadingMore = false;
        _error = failureMessage(error);
      });
    }
  }

  Future<void> _openConversation(ConversationItem item) async {
    await widget.onOpenConversation(item.id);
    if (!mounted) return;
    setState(_reloadFirst);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final items = _items;
    final unread =
        items?.fold<int>(0, (sum, item) => sum + item.unreadCount) ?? 0;
    final subtitle = items == null
        ? '正在同步会话…'
        : unread > 0
        ? '共 $_total 个会话 · $unread 条未读'
        : '共 $_total 个会话';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _headerCard(scheme, subtitle),
        if (_error != null) ...[
          const SizedBox(height: 10),
          Text(_error!, style: TextStyle(color: scheme.error, fontSize: 13)),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton(
              onPressed: () => setState(_reloadFirst),
              child: const Text('重试'),
            ),
          ),
        ],
        if (items == null && _error == null) ...[
          const SizedBox(height: 14),
          const LinearProgressIndicator(),
        ],
        if (items != null && items.isEmpty) ...[
          const SizedBox(height: 12),
          _emptyCard(scheme),
        ],
        if (items != null && items.isNotEmpty) ...[
          for (final item in items)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: _ConversationCard(
                item: item,
                myUserId: widget.myUserId,
                onTap: () => _openConversation(item),
              ),
            ),
          if (_loadingMore) ...[
            const SizedBox(height: 12),
            const LinearProgressIndicator(),
          ],
          if (items.length < _total) ...[
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: _loadingMore ? null : _loadMore,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              child: Text(
                _loadingMore ? '加载中…' : '加载更多（剩余 ${_total - items.length} 个）',
              ),
            ),
          ],
        ],
      ],
    );
  }

  Widget _headerCard(ColorScheme scheme, String subtitle) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 10, 16),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: scheme.outline),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '我的私信',
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: () => setState(_reloadFirst),
            child: const Text('刷新'),
          ),
        ],
      ),
    );
  }

  Widget _emptyCard(ColorScheme scheme) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: scheme.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '暂无私信',
            style: TextStyle(
              color: scheme.onSurface,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '预约建立后会自动创建会话；也可以在预约详情点「联系对方」发起私信。',
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontSize: 12.5,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _ConversationCard extends StatelessWidget {
  const _ConversationCard({
    required this.item,
    required this.myUserId,
    required this.onTap,
  });

  final ConversationItem item;
  final int? myUserId;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final unread = item.hasUnread;
    final badge = item.unreadCount > 99 ? '99+' : '${item.unreadCount}';
    return Material(
      color: unread ? scheme.secondaryContainer : scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: unread ? Colors.transparent : scheme.outline),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: scheme.primary.withAlpha(36),
                  shape: BoxShape.circle,
                ),
                child: Text(
                  item.peer.initial,
                  style: TextStyle(
                    color: scheme.primary,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.peer.displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: scheme.onSurface,
                              fontSize: 14.5,
                              fontWeight: unread
                                  ? FontWeight.w800
                                  : FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          formatConversationTime(
                            item.lastMessage?.createdAt ?? item.updatedAt,
                          ),
                          style: TextStyle(
                            color: unread
                                ? scheme.primary
                                : scheme.onSurfaceVariant,
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.preview(myUserId),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: unread
                                  ? scheme.onSurface
                                  : scheme.onSurfaceVariant,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                        if (unread) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: scheme.primary,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              badge,
                              style: TextStyle(
                                color: scheme.onPrimary,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
