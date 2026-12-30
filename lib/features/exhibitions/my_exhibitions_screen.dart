import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/models/exhibition_models.dart';
import '../../core/state/app_scope.dart';
import '../../core/theme/coslink_theme.dart';
import '../../shared/widgets/detail_scaffold.dart';
import '../../shared/widgets/state_views.dart';
import '../auth/auth_form.dart';
import 'exhibition_detail_screen.dart';
import 'exhibition_edit_screen.dart';
import 'exhibition_repository.dart';
import 'exhibition_widgets.dart';

/// 我的漫展：我提交的（含待审核/已驳回/已下架与原因，可编辑重提）与我的收藏。
class MyExhibitionsScreen extends StatefulWidget {
  const MyExhibitionsScreen({super.key, this.onBrowse});

  /// 收藏为空时「去发现漫展」的回调；未提供时返回上一页。
  final VoidCallback? onBrowse;

  @override
  State<MyExhibitionsScreen> createState() => _MyExhibitionsScreenState();
}

class _MyExhibitionsScreenState extends State<MyExhibitionsScreen> {
  late ExhibitionRepository _repo;
  bool _started = false;
  String? _authKey;
  bool _lastRestoring = true;

  String _tab = 'mine';
  List<Exhibition>? _items;
  int _total = 0;
  int _loadedPages = 0;
  bool _loadingMore = false;
  String? _error;
  int _generation = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final auth = context.auth;
    if (!_started) {
      _started = true;
      _repo = ExhibitionRepository(auth.repository);
    }
    final state = auth.state;
    final nextKey = '${state.signedIn}:${state.user?.id}';
    final changed = _authKey != nextKey || _lastRestoring != state.restoring;
    if (!changed) return;
    _authKey = nextKey;
    _lastRestoring = state.restoring;
    if (!state.restoring) {
      _reload();
    }
  }

  Future<void> _reload() async {
    if (!mounted) return;
    final state = context.auth.state;
    if (state.restoring) return;
    final generation = ++_generation;
    if (!state.signedIn || state.user == null) {
      setState(() {
        _items = const [];
        _total = 0;
        _loadedPages = 0;
        _loadingMore = false;
        _error = null;
      });
      return;
    }
    setState(() {
      _items = null;
      _total = 0;
      _loadedPages = 0;
      _loadingMore = false;
      _error = null;
    });
    try {
      final page = _tab == 'mine'
          ? await _repo.mine()
          : await _repo.favorites();
      if (!mounted || generation != _generation) return;
      setState(() {
        _items = page.items;
        _total = page.total;
        _loadedPages = 1;
        _error = null;
      });
    } catch (error) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _error = failureMessage(error);
        _items = const [];
      });
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore) return;
    final generation = _generation;
    final nextPage = _loadedPages + 1;
    setState(() {
      _loadingMore = true;
      _error = null;
    });
    try {
      final page = _tab == 'mine'
          ? await _repo.mine(page: nextPage)
          : await _repo.favorites(page: nextPage);
      if (!mounted || generation != _generation) return;
      setState(() {
        _items = mergeExhibitions(_items ?? const [], page.items);
        _total = page.total;
        _loadedPages = nextPage;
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

  void _selectTab(String tab) {
    if (_tab == tab) return;
    setState(() => _tab = tab);
    _reload();
  }

  Future<void> _openDetail(Exhibition item) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            ExhibitionDetailScreen(exhibitionId: item.id, initial: item),
      ),
    );
    if (!mounted) return;
    await _reload();
  }

  Future<void> _openEdit(Exhibition item) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ExhibitionEditScreen(initial: item),
      ),
    );
    if (!mounted) return;
    await _reload();
  }

  Future<void> _openCreate() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const ExhibitionEditScreen()),
    );
    if (!mounted) return;
    setState(() => _tab = 'mine');
    await _reload();
  }

  Future<void> _browse() async {
    final callback = widget.onBrowse;
    if (callback != null) {
      callback();
      return;
    }
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.auth.state;
    final scheme = Theme.of(context).colorScheme;
    final signedIn = state.signedIn && state.user != null;
    return DetailScaffold(
      title: '我的漫展',
      onRefresh: signedIn ? _reload : null,
      children: [
        if (state.restoring)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 28),
            child: LinearProgressIndicator(),
          )
        else if (!signedIn) ...[
          const SizedBox(height: 8),
          const EmptyStateCard(
            icon: Icons.confirmation_number_outlined,
            title: '登录后管理我的漫展',
            message: '查看你提交活动的审核进度、驳回原因与收藏的漫展。',
          ),
          const SizedBox(height: 14),
          const AuthForm(),
        ] else
          ..._buildSignedIn(scheme),
      ],
    );
  }

  List<Widget> _buildSignedIn(ColorScheme scheme) {
    final items = _items;
    return [
      Container(
        padding: const EdgeInsets.all(CoslinkSpace.lg),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLow,
          borderRadius: CoslinkRadius.cardAll,
          border: Border.all(color: scheme.outline),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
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
                    '我的漫展足迹',
                    style: TextStyle(
                      color: scheme.onSurface,
                      fontSize: 22,
                      height: 1.2,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.4,
                    ),
                  ),
                  const SizedBox(height: CoslinkSpace.sm),
                  Text(
                    '提交的活动会标注「用户提交」；审核通过后公开展示，驳回或下架后可以修改并重新提交。',
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 12.5,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: CoslinkSpace.md),
            FilledButton.icon(
              key: const ValueKey('my-exhibition-create'),
              onPressed: _openCreate,
              icon: const Icon(Icons.add_rounded, size: 17),
              label: const Text('提交'),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                minimumSize: const Size(0, 44),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      Wrap(
        spacing: 8,
        children: [
          _MyTabPill(
            key: const ValueKey('my-exhibitions-tab-mine'),
            label: '我提交的',
            selected: _tab == 'mine',
            onTap: () => _selectTab('mine'),
          ),
          _MyTabPill(
            key: const ValueKey('my-exhibitions-tab-favorites'),
            label: '我的收藏',
            selected: _tab == 'favorites',
            onTap: () => _selectTab('favorites'),
          ),
        ],
      ),
      const SizedBox(height: 14),
      if (_error != null)
        ErrorStateCard(title: '加载失败', message: _error!, onRetry: _reload)
      else if (items == null)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 24),
          child: LinearProgressIndicator(),
        )
      else if (items.isEmpty) ...[
        EmptyStateCard(
          icon: _tab == 'mine'
              ? Icons.celebration_outlined
              : Icons.favorite_border_rounded,
          title: _tab == 'mine' ? '还没有提交过漫展' : '还没有收藏的漫展',
          message: _tab == 'mine'
              ? '发现了同城活动？提交后由平台审核，通过后会出现在漫展列表。'
              : '在漫展详情页点「收藏活动」，就能在这里快速找到。',
        ),
        const SizedBox(height: 10),
        Center(
          child: TextButton.icon(
            key: const ValueKey('my-exhibitions-browse'),
            onPressed: _tab == 'mine' ? _openCreate : _browse,
            icon: Icon(
              _tab == 'mine' ? Icons.add_rounded : Icons.explore_outlined,
              size: 17,
            ),
            label: Text(_tab == 'mine' ? '提交漫展' : '去发现漫展'),
          ),
        ),
      ] else ...[
        Text(
          _tab == 'mine' ? '共 $_total 条提交记录' : '共 $_total 场收藏活动',
          style: TextStyle(
            color: scheme.onSurfaceVariant,
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 10),
        for (final item in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: ExhibitionCard(
              key: ValueKey('my-exhibition-${item.id}'),
              item: item,
              onTap: () => _openDetail(item),
              footer: _tab == 'mine'
                  ? _MineFooter(item: item, onEdit: () => _openEdit(item))
                  : null,
            ),
          ),
        if (items.length < _total) ...[
          OutlinedButton.icon(
            key: const ValueKey('my-exhibitions-load-more'),
            onPressed: _loadingMore ? null : _loadMore,
            icon: _loadingMore
                ? SizedBox(
                    width: 15,
                    height: 15,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: scheme.primary,
                    ),
                  )
                : const Icon(Icons.expand_more_rounded, size: 18),
            label: Text(_loadingMore ? '加载中…' : '加载更多'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(46),
              shape: RoundedRectangleBorder(
                borderRadius: CoslinkRadius.controlAll,
              ),
            ),
          ),
        ],
      ],
    ];
  }
}

class _MineFooter extends StatelessWidget {
  const _MineFooter({required this.item, required this.onEdit});

  final Exhibition item;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final notice = item.ownerNotice;
    final rejected = item.state == 'rejected';
    final tone = rejected ? scheme.error : CoslinkColors.amber;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (notice.isNotEmpty) ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                rejected
                    ? Icons.error_outline_rounded
                    : item.isPending
                    ? Icons.hourglass_top_rounded
                    : Icons.link_off_rounded,
                size: 15,
                color: tone,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  notice,
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 12,
                    height: 1.45,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
        ],
        Row(
          children: [
            if (item.canEdit)
              OutlinedButton.icon(
                key: ValueKey('my-exhibition-edit-${item.id}'),
                onPressed: onEdit,
                icon: const Icon(Icons.edit_outlined, size: 15),
                label: Text(
                  item.isRejected || item.isOffline ? '修改并重新提交' : '继续编辑',
                ),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 36),
                  padding: const EdgeInsets.symmetric(horizontal: 11),
                  visualDensity: VisualDensity.compact,
                  textStyle: theme.textTheme.labelLarge?.copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              )
            else
              Expanded(
                child: Text(
                  '已通过审核并公开展示；如需调整，请联系平台下架后再编辑。',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 11,
                    height: 1.4,
                  ),
                ),
              ),
            const Spacer(),
            Text(
              item.sourceLabel,
              style: TextStyle(
                color: scheme.onSurfaceVariant,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _MyTabPill extends StatelessWidget {
  const _MyTabPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: selected ? scheme.primary : scheme.surface,
      borderRadius: CoslinkRadius.controlAll,
      child: InkWell(
        onTap: onTap,
        borderRadius: CoslinkRadius.controlAll,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: CoslinkRadius.controlAll,
            border: Border.all(
              color: selected ? scheme.primary : scheme.outline,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? scheme.onPrimary : scheme.onSurface,
              fontSize: 13,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }
}
