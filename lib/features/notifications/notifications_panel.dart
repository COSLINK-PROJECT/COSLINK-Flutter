import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/state/app_scope.dart';
import '../../core/utils/format.dart';
import 'notification_models.dart';
import 'notification_repository.dart';

/// 消息页中的通知面板：数据与 PHP NotificationController 的 GET / POST read 一一对应。
/// 支持 全部 / 互动 / 预约 / 系统 分类过滤、分类未读角标、单条已读后按目标跳转。
class NotificationsPanel extends StatefulWidget {
  const NotificationsPanel({super.key, required this.onOpenTarget});

  /// 点击带跳转目标（booking/post/user）的通知时回调；面板在标为已读后调用。
  final Future<void> Function(NotificationItem item) onOpenTarget;

  @override
  State<NotificationsPanel> createState() => _NotificationsPanelState();
}

class _NotificationsPanelState extends State<NotificationsPanel> {
  late NotificationRepository _repo;

  List<NotificationItem>? _items;
  int _unread = 0;
  int _total = 0;
  int _page = 1;
  String _category = notificationCategoryAll;
  Map<String, int> _unreadCounts = const <String, int>{
    notificationCategoryAll: 0,
    notificationCategoryInteraction: 0,
    notificationCategoryBooking: 0,
    notificationCategorySystem: 0,
  };
  bool _loadingMore = false;
  bool _markingAll = false;
  int? _markingId;
  String? _error;
  String? _notice;
  int _reload = 0;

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
    if (_markingAll || _markingId != null || _loadingMore || _items == null) {
      return;
    }
    final generation = _reload;
    final sync = ++_sync;
    try {
      final result = await _repo.list(category: _category);
      if (!mounted ||
          generation != _reload ||
          sync != _sync ||
          _markingAll ||
          _markingId != null ||
          _loadingMore) {
        return;
      }
      setState(() {
        _unread = result.unread;
        _unreadCounts = result.unreadCounts;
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
    _repo = NotificationRepository(auth.repository);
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
          'notification.created',
          'booking.updated',
          'notification.read',
        }.contains(event)) {
          return;
        }
        _debounce?.cancel();
        _debounce = Timer(const Duration(milliseconds: 200), _syncFirst);
      });
    }
    _resetState();
    if (signedIn) {
      _loadFirst();
    }
  }

  void _resetState() {
    _reload++;
    _items = null;
    _unread = 0;
    _total = 0;
    _page = 1;
    _category = notificationCategoryAll;
    _unreadCounts = const <String, int>{
      notificationCategoryAll: 0,
      notificationCategoryInteraction: 0,
      notificationCategoryBooking: 0,
      notificationCategorySystem: 0,
    };
    _loadingMore = false;
    _markingAll = false;
    _markingId = null;
    _error = null;
    _notice = null;
  }

  Future<void> _loadFirst() async {
    final reload = ++_reload;
    final category = _category;
    setState(() {
      _error = null;
      _notice = null;
      _items = null;
      _loadingMore = false;
      _markingAll = false;
      _markingId = null;
    });
    try {
      final result = await _repo.list(page: 1, category: category);
      if (!mounted || reload != _reload) return;
      setState(() {
        _items = result.items;
        _unread = result.unread;
        _total = result.total;
        _unreadCounts = result.unreadCounts;
        _page = 1;
      });
    } catch (error) {
      if (!mounted || reload != _reload) return;
      setState(() => _error = failureMessage(error));
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || _items == null) return;
    final next = _page + 1;
    final reload = _reload;
    final category = _category;
    setState(() {
      _loadingMore = true;
      _error = null;
    });
    try {
      final result = await _repo.list(page: next, category: category);
      if (!mounted || reload != _reload) return;
      setState(() {
        _items = {
          for (final item in [...?_items, ...result.items]) item.id: item,
        }.values.toList();
        _unread = result.unread;
        _total = result.total;
        _unreadCounts = result.unreadCounts;
        _page = next;
        _loadingMore = false;
      });
    } catch (error) {
      if (!mounted || reload != _reload) return;
      setState(() {
        _error = failureMessage(error);
        _loadingMore = false;
      });
    }
  }

  void _selectCategory(String category) {
    if (category == _category) return;
    setState(() {
      _category = category;
      _notice = null;
    });
    unawaited(_loadFirst());
  }

  Future<void> _markAll() async {
    if (_markingAll || _unread == 0) return;
    final reload = _reload;
    setState(() {
      _sync++;
      _markingAll = true;
      _error = null;
      _notice = null;
    });
    try {
      final receipt = await _repo.readAll();
      if (!mounted || reload != _reload) return;
      setState(() {
        _unread = receipt.unread;
        _unreadCounts = receipt.unreadCounts;
        _items = _items
            ?.map(
              (item) => item.copyWith(
                read: true,
                readAt: item.readAt ?? item.createdAt,
              ),
            )
            .toList(growable: false);
        _notice = '已将全部通知标为已读';
        _markingAll = false;
      });
    } catch (error) {
      if (!mounted || reload != _reload) return;
      setState(() {
        _error = failureMessage(error);
        _markingAll = false;
      });
    }
  }

  Future<void> _open(NotificationItem item) async {
    if (_markingId != null || _markingAll) return;
    final navigable = item.hasNavigableTarget;
    if (item.read) {
      if (navigable) await widget.onOpenTarget(item);
      return;
    }
    final reload = _reload;
    setState(() {
      _sync++;
      _markingId = item.id;
      _error = null;
      _notice = null;
    });
    try {
      final receipt = await _repo.readIds(<int>[item.id]);
      if (mounted && reload == _reload) {
        setState(() {
          _unread = receipt.unread;
          _unreadCounts = receipt.unreadCounts;
          _items = _items
              ?.map(
                (it) => it.id == item.id
                    ? it.copyWith(read: true, readAt: it.createdAt)
                    : it,
              )
              .toList(growable: false);
        });
      }
    } catch (error) {
      if (mounted && reload == _reload) {
        setState(() => _error = failureMessage(error));
      }
    } finally {
      if (mounted && reload == _reload) {
        setState(() => _markingId = null);
      }
    }
    if (!mounted || reload != _reload) return;
    if (navigable) await widget.onOpenTarget(item);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final items = _items;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildHeader(scheme),
        const SizedBox(height: 10),
        _buildCategoryChips(scheme),
        if (_notice != null) ...[
          const SizedBox(height: 10),
          Text(
            _notice!,
            style: TextStyle(
              color: scheme.primary,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
        if (_error != null) ...[
          const SizedBox(height: 10),
          Text(_error!, style: TextStyle(color: scheme.error, fontSize: 13)),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton(
              onPressed: _loadFirst,
              child: const Text('重试'),
            ),
          ),
        ],
        const SizedBox(height: 12),
        if (items == null && _error == null)
          ..._buildLoading(scheme)
        else if (items != null && items.isEmpty)
          _buildEmpty(scheme)
        else if (items != null)
          ..._buildList(scheme, items),
      ],
    );
  }

  Widget _buildHeader(ColorScheme scheme) {
    final items = _items;
    final subtitle = items == null
        ? '正在同步通知…'
        : _category == notificationCategoryAll
        ? '$_unread 条未读 · 共 $_total 条'
        : '$_unread 条未读 · ${notificationCategoryLabel(_category)} $_total 条';
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: scheme.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '通知中心',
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
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              TextButton(onPressed: _loadFirst, child: const Text('刷新')),
            ],
          ),
          if (_unread > 0) ...[
            const SizedBox(height: 8),
            FilledButton.tonal(
              onPressed: _markingAll ? null : _markAll,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(44),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Text(_markingAll ? '处理中…' : '全部标为已读'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCategoryChips(ColorScheme scheme) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (
            var index = 0;
            index < notificationCategories.length;
            index++
          ) ...[
            if (index > 0) const SizedBox(width: 8),
            _CategoryChip(
              label: notificationCategoryLabel(notificationCategories[index]),
              count: _unreadCounts[notificationCategories[index]] ?? 0,
              selected: _category == notificationCategories[index],
              onTap: () => _selectCategory(notificationCategories[index]),
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _buildLoading(ColorScheme scheme) {
    return [
      const LinearProgressIndicator(),
      const SizedBox(height: 8),
      Text(
        '正在加载通知…',
        style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12.5),
      ),
    ];
  }

  Widget _buildEmpty(ColorScheme scheme) {
    final isAll = _category == notificationCategoryAll;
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
            isAll ? '暂无通知' : '「${notificationCategoryLabel(_category)}」暂无通知',
            style: TextStyle(
              color: scheme.onSurface,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            isAll ? '预约状态、评论点赞关注、系统与举报处理通知会出现在这里。' : '切换其他分类，或稍后再回来看看。',
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontSize: 12.5,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildList(ColorScheme scheme, List<NotificationItem> items) {
    final remaining = _total - items.length;
    return [
      for (var index = 0; index < items.length; index++) ...[
        if (index > 0) const SizedBox(height: 10),
        _NotificationCard(
          item: items[index],
          marking: _markingId == items[index].id,
          onTap: () => _open(items[index]),
        ),
      ],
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
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          child: Text(_loadingMore ? '加载中…' : '加载更多（剩余 $remaining 条）'),
        ),
      ],
    ];
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return FilterChip(
      selected: selected,
      onSelected: (_) => onTap(),
      showCheckmark: false,
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label),
          if (count > 0) ...[
            const SizedBox(width: 5),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                color: selected
                    ? scheme.onPrimary.withAlpha(46)
                    : scheme.error.withAlpha(30),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                count > 99 ? '99+' : '$count',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: selected ? scheme.onPrimary : scheme.error,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _NotificationCard extends StatelessWidget {
  const _NotificationCard({
    required this.item,
    required this.marking,
    required this.onTap,
  });

  final NotificationItem item;
  final bool marking;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final background = item.read ? scheme.surface : scheme.secondaryContainer;
    final titleColor = item.read
        ? scheme.onSurface
        : scheme.onSecondaryContainer;
    final hasTitle = item.title.trim().isNotEmpty;
    final hintStyle = TextStyle(
      color: scheme.primary,
      fontSize: 12,
      fontWeight: FontWeight.w600,
    );
    final hint = item.targetHint;
    final actor = item.actor;
    return Material(
      color: background,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: scheme.outline),
      ),
      child: InkWell(
        onTap: marking ? null : onTap,
        child: Padding(
          padding: const EdgeInsets.all(17),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (!item.read) ...[
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: scheme.primary,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.primary.withAlpha(28),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Text(
                      item.kindLabel,
                      style: TextStyle(
                        color: scheme.primary,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const Spacer(),
                  const SizedBox(width: 8),
                  Text(
                    formatDateTime(item.createdAt),
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 7),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (actor != null) ...[
                    Container(
                      width: 26,
                      height: 26,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: scheme.primary.withAlpha(36),
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        actor.initial,
                        style: TextStyle(
                          color: scheme.primary,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: Text(
                      hasTitle ? item.title : '通知',
                      style: TextStyle(
                        color: titleColor,
                        fontSize: 16,
                        fontWeight: item.read
                            ? FontWeight.w500
                            : FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              if (item.body.trim().isNotEmpty) ...[
                const SizedBox(height: 7),
                Text(
                  item.body,
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 13.5,
                    height: 1.45,
                  ),
                ),
              ],
              if (hint.isNotEmpty) ...[
                const SizedBox(height: 7),
                Text(marking ? '正在打开…' : hint, style: hintStyle),
              ] else if (!item.read && marking) ...[
                const SizedBox(height: 7),
                Text('正在标为已读…', style: hintStyle),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
