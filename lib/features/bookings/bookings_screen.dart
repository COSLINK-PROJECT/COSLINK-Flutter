import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/models/service_models.dart';
import '../../core/state/app_scope.dart';
import '../../core/theme/coslink_theme.dart';
import '../../core/utils/format.dart';
import '../../shared/widgets/detail_scaffold.dart';
import '../../shared/widgets/state_views.dart';
import '../auth/auth_form.dart';
import 'booking_detail_screen.dart';
import 'booking_models.dart';
import 'booking_repository.dart';
import 'booking_status_badge.dart';

/// 我的预约 / 接单管理：角色切换、状态筛选、分页加载与登录态自动重建。
class BookingsScreen extends StatefulWidget {
  const BookingsScreen({super.key, this.initialRole = 'customer'});

  final String initialRole;

  @override
  State<BookingsScreen> createState() => _BookingsScreenState();
}

class _BookingsScreenState extends State<BookingsScreen> {
  late String _role;
  String _status = '';
  List<BookingListItem>? _items;
  int _total = 0;
  int _page = 1;
  bool _loadingMore = false;
  String? _error;
  int _generation = 0;

  bool _authObserved = false;
  bool _lastSignedIn = false;
  bool _lastRestoring = true;

  @override
  void initState() {
    super.initState();
    _role = widget.initialRole == 'creator' ? 'creator' : 'customer';
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = context.auth.state;
    if (_authObserved &&
        state.signedIn == _lastSignedIn &&
        state.restoring == _lastRestoring) {
      return;
    }
    _authObserved = true;
    _lastSignedIn = state.signedIn;
    _lastRestoring = state.restoring;
    if (state.signedIn && !state.restoring) {
      unawaited(_loadFirst(fromDependency: true));
    } else {
      // 登录态失效或正在恢复：立即让旧响应失效并清空列表。
      _generation++;
      _items = null;
      _total = 0;
      _page = 1;
      _loadingMore = false;
      _error = null;
    }
  }

  Future<void> _loadFirst({bool fromDependency = false}) async {
    if (!mounted) return;
    final state = context.auth.state;
    if (!state.signedIn || state.restoring) return;
    final repo = BookingRepository(context.auth.repository);
    final generation = ++_generation;
    final role = _role;
    final status = _status;
    void reset() {
      _items = null;
      _total = 0;
      _page = 1;
      _loadingMore = false;
      _error = null;
    }

    if (fromDependency) {
      reset();
    } else {
      setState(reset);
    }
    try {
      final result = await repo.list(role: role, status: status, page: 1);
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
        _total = 0;
        _page = 1;
        _loadingMore = false;
        _error = failureMessage(error);
      });
    }
  }

  Future<void> _loadMore() async {
    final current = _items;
    if (_loadingMore || current == null) return;
    final repo = BookingRepository(context.auth.repository);
    final generation = _generation;
    final nextPage = _page + 1;
    final role = _role;
    final status = _status;
    setState(() {
      _loadingMore = true;
      _error = null;
    });
    try {
      final result = await repo.list(
        role: role,
        status: status,
        page: nextPage,
      );
      if (!mounted || generation != _generation) return;
      setState(() {
        _items = <BookingListItem>[...?_items, ...result.items];
        _total = result.total;
        _page = nextPage;
        _loadingMore = false;
      });
    } catch (error) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _error = failureMessage(error);
        _loadingMore = false;
      });
    }
  }

  void _selectRole(String role) {
    if (_role == role && _status.isEmpty) return;
    setState(() {
      _role = role;
      _status = '';
    });
    unawaited(_loadFirst());
  }

  void _selectStatus(String status) {
    if (_status == status) return;
    setState(() => _status = status);
    unawaited(_loadFirst());
  }

  Future<void> _openDetail(int id) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BookingDetailScreen(bookingId: id),
      ),
    );
    if (!mounted) return;
    final state = context.auth.state;
    if (state.signedIn && !state.restoring) {
      await _loadFirst();
    }
  }

  String get _emptyText {
    if (_status.isNotEmpty) return '当前状态下暂无预约。';
    return _role == 'customer' ? '还没有预约记录，去「服务」里找找看。' : '目前还没有客户预约你的服务。';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final state = context.auth.state;
    final children = <Widget>[];

    if (state.restoring) {
      children.addAll(<Widget>[
        const LinearProgressIndicator(),
        const SizedBox(height: 12),
        Text(
          '正在恢复登录状态…',
          style: TextStyle(color: scheme.onSurfaceVariant, height: 1.5),
        ),
      ]);
    } else if (!state.signedIn) {
      children.addAll(<Widget>[
        Text(
          '登录后即可查看预约、处理接单并跟踪服务进度。',
          style: TextStyle(color: scheme.onSurfaceVariant, height: 1.5),
        ),
        const SizedBox(height: 14),
        const AuthForm(),
      ]);
    } else {
      children.addAll(_buildSignedIn(context, scheme));
    }

    return DetailScaffold(
      title: '我的预约',
      onRefresh: state.signedIn && !state.restoring ? _loadFirst : null,
      children: children,
    );
  }

  List<Widget> _buildSignedIn(BuildContext context, ColorScheme scheme) {
    final textTheme = Theme.of(context).textTheme;
    final items = _items;
    final children = <Widget>[];

    children.add(
      Container(
        padding: const EdgeInsets.fromLTRB(
          CoslinkSpace.lg,
          CoslinkSpace.base,
          CoslinkSpace.lg,
          CoslinkSpace.lg,
        ),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLow,
          borderRadius: CoslinkRadius.cardAll,
          border: Border.all(color: scheme.outline),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Container(
              width: 26,
              height: 3,
              decoration: BoxDecoration(
                color: scheme.primary,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: CoslinkSpace.md),
            Text(
              _role == 'customer' ? '我下的预约' : '接单管理',
              style: textTheme.headlineSmall?.copyWith(
                color: scheme.onSurface,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.4,
              ),
            ),
            const SizedBox(height: CoslinkSpace.sm),
            Text(
              _role == 'customer'
                  ? '查看预约进度：创作者接受后开始服务，完成后可评价或发起争议。'
                  : '及时接受或拒绝新预约，开始并完成服务；争议由平台裁决。',
              style: textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
    children.add(const SizedBox(height: 14));
    children.add(
      Wrap(
        spacing: 10,
        runSpacing: 8,
        children: <Widget>[
          ChoiceChip(
            label: const Text('我下的单'),
            selected: _role == 'customer',
            onSelected: (_) => _selectRole('customer'),
          ),
          ChoiceChip(
            label: const Text('接单管理'),
            selected: _role == 'creator',
            onSelected: (_) => _selectRole('creator'),
          ),
        ],
      ),
    );
    children.add(const SizedBox(height: 14));
    children.add(
      Text(
        '按状态筛选',
        style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
      ),
    );
    children.add(const SizedBox(height: 8));
    children.add(
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: <Widget>[
          ChoiceChip(
            label: const Text('全部'),
            selected: _status.isEmpty,
            onSelected: (_) => _selectStatus(''),
          ),
          for (final entry in bookingStatuses.entries)
            ChoiceChip(
              label: Text(entry.value),
              selected: _status == entry.key,
              onSelected: (_) => _selectStatus(entry.key),
            ),
        ],
      ),
    );
    children.add(const SizedBox(height: 12));
    children.add(
      Row(
        children: <Widget>[
          Expanded(
            child: Text(
              items == null ? '正在加载…' : '共 $_total 条',
              style: textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
          TextButton(
            onPressed: () => unawaited(_loadFirst()),
            child: const Text('刷新'),
          ),
        ],
      ),
    );

    if (_error != null) {
      children.add(const SizedBox(height: 4));
      children.add(
        Text(_error!, style: TextStyle(color: scheme.error, height: 1.5)),
      );
      children.add(const SizedBox(height: 8));
      children.add(
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton(
            onPressed: () => unawaited(_loadFirst()),
            child: const Text('重试'),
          ),
        ),
      );
    }

    if (items == null && _error == null) {
      children.add(const SizedBox(height: 8));
      children.add(const LinearProgressIndicator());
    } else if (items != null && items.isEmpty) {
      children.add(const SizedBox(height: 8));
      children.add(
        EmptyStateCard(
          icon: Icons.event_note_rounded,
          title: '暂无预约',
          message: _emptyText,
        ),
      );
    } else if (items != null) {
      for (final item in items) {
        children.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _BookingCard(
              item: item,
              role: _role,
              onTap: () => unawaited(_openDetail(item.id)),
            ),
          ),
        );
      }
      if (_loadingMore) {
        children.add(
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: LinearProgressIndicator(),
          ),
        );
      }
      if (items.length < _total) {
        children.add(
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: _loadingMore ? null : () => unawaited(_loadMore()),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              child: Text(
                _loadingMore ? '加载中…' : '加载更多（剩余 ${_total - items.length} 条）',
              ),
            ),
          ),
        );
      }
    }
    return children;
  }
}

class _BookingCard extends StatelessWidget {
  const _BookingCard({
    required this.item,
    required this.role,
    required this.onTap,
  });

  final BookingListItem item;
  final String role;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final rawPeer = role == 'customer'
        ? item.creatorName
        : item.customerNickname;
    final peer = rawPeer == null || rawPeer.trim().isEmpty ? '—' : rawPeer;
    final city = item.city.trim().isEmpty ? '未填写城市' : item.city;
    return Material(
      color: scheme.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: CoslinkRadius.cardAll,
        side: BorderSide(color: scheme.outline),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(CoslinkSpace.base),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: Text(
                      item.serviceTitle,
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: CoslinkSpace.sm),
                  BookingStatusBadge(status: item.status),
                ],
              ),
              const SizedBox(height: CoslinkSpace.xs),
              Text(
                '${item.packageName}  ·  ${item.quote}  ·  ${item.durationMinutes} 分钟',
                style: textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: CoslinkSpace.sm),
              Row(
                children: <Widget>[
                  Icon(Icons.event_outlined, size: 15, color: scheme.primary),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      formatTimeRange(item.bookingStartAt, item.bookingEndAt),
                      style: textTheme.titleSmall?.copyWith(
                        color: scheme.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: CoslinkSpace.sm),
              Text(
                '$city  ·  ${serviceModeLabel(item.serviceMode)}  ·  '
                '${role == 'customer' ? '创作者' : '客户'}：$peer',
                style: textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: CoslinkSpace.md),
              Divider(height: 1, color: scheme.outline),
              const SizedBox(height: CoslinkSpace.sm),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      '编号 ${item.bookingNo}',
                      style: textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  Text(
                    '更新于 ${formatDateTime(item.updatedAt)}',
                    style: textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
