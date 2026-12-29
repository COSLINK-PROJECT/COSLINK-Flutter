import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/models/exhibition_models.dart';
import '../../core/state/app_scope.dart';
import '../../core/theme/coslink_theme.dart';
import '../../shared/widgets/detail_scaffold.dart';
import '../../shared/widgets/state_views.dart';
import '../auth/auth_form.dart';
import 'exhibition_edit_screen.dart';
import 'exhibition_repository.dart';
import 'exhibition_widgets.dart';

/// 漫展详情：来源与审核状态、时间地点与地图、主办方、官方链接、收藏。
/// 公开活动匿名可读；本人可查看自己待审核/已驳回/已下架的活动并编辑重提。
/// 登录后自动重拉收藏状态；未登录点收藏时展开内嵌登录卡片，登录成功后自动完成收藏。
class ExhibitionDetailScreen extends StatefulWidget {
  const ExhibitionDetailScreen({
    super.key,
    required this.exhibitionId,
    this.initial,
  });

  final int exhibitionId;
  final Exhibition? initial;

  @override
  State<ExhibitionDetailScreen> createState() => _ExhibitionDetailScreenState();
}

class _ExhibitionDetailScreenState extends State<ExhibitionDetailScreen> {
  late ExhibitionRepository _repo;
  bool _started = false;
  String? _authKey;

  Exhibition? _item;
  String? _loadError;
  bool _favoriteBusy = false;
  bool _showAuth = false;
  bool _pendingFavorite = false;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _item = widget.initial;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final auth = context.auth;
    if (!_started) {
      _started = true;
      _repo = ExhibitionRepository(auth.repository);
    }
    final state = auth.state;
    final nextKey = '${state.restoring}:${state.signedIn}:${state.user?.id}';
    if (_authKey == nextKey) return;
    _authKey = nextKey;
    if (state.restoring) return;
    if (state.signedIn && state.user != null) {
      _showAuth = false;
    } else {
      _pendingFavorite = false;
    }
    _load();
  }

  Future<void> _load({bool silent = false}) async {
    if (!mounted) return;
    final state = context.auth.state;
    if (state.restoring) return;
    final ticket = ++_generation;
    if (!silent) {
      setState(() => _loadError = null);
    }
    try {
      final data = await _repo.detail(widget.exhibitionId);
      if (!mounted || ticket != _generation) return;
      setState(() {
        _item = data;
        _loadError = null;
      });
      final signedIn =
          context.auth.state.signedIn && context.auth.state.user != null;
      if (_pendingFavorite && signedIn && data.isPublic && !data.favorited) {
        _pendingFavorite = false;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _toggleFavorite(data);
        });
      }
    } catch (error) {
      if (!mounted || ticket != _generation) return;
      final message = failureMessage(error);
      final notFound = error is ApiException && error.status == 404;
      setState(() {
        _loadError = message;
        if (notFound) _item = null;
      });
    }
  }

  Future<void> _toggleFavorite(Exhibition current) async {
    if (!context.auth.state.signedIn || context.auth.state.user == null) {
      setState(() {
        _showAuth = true;
        _pendingFavorite = true;
      });
      return;
    }
    if (_favoriteBusy) return;
    final ticket = ++_generation;
    setState(() {
      _favoriteBusy = true;
      _loadError = null;
    });
    try {
      final result = current.favorited
          ? await _repo.unfavorite(current.id)
          : await _repo.favorite(current.id);
      if (!mounted || ticket != _generation) return;
      setState(() {
        final latest = _item;
        if (latest != null && latest.id == current.id) {
          _item = latest.copyWith(
            favorited: result.favorited,
            favoriteCount: result.favoriteCount,
          );
        }
        _favoriteBusy = false;
      });
    } catch (error) {
      if (!mounted || ticket != _generation) return;
      setState(() => _favoriteBusy = false);
      final messenger = ScaffoldMessenger.maybeOf(context);
      messenger
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(failureMessage(error))));
      if (error is ApiException && error.status == 404) {
        await _load(silent: true);
      }
    }
  }

  Future<void> _openEdit(Exhibition current) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ExhibitionEditScreen(initial: current),
      ),
    );
    if (!mounted) return;
    await _load(silent: true);
  }

  @override
  Widget build(BuildContext context) {
    final item = _item;
    return DetailScaffold(
      title: '漫展详情',
      onRefresh: _load,
      children: [
        if (item == null && _loadError != null)
          ErrorStateCard(
            title: '暂时无法查看活动',
            message: _loadError!,
            onRetry: _load,
          )
        else if (item == null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 32),
            child: Column(
              children: [
                LinearProgressIndicator(
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(height: 12),
                Text(
                  '正在读取活动信息…',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          )
        else
          ..._buildContent(context, item),
      ],
    );
  }

  List<Widget> _buildContent(BuildContext context, Exhibition item) {
    final scheme = Theme.of(context).colorScheme;
    final state = context.auth.state;
    final signedIn = state.signedIn && state.user != null;
    return [
      ExhibitionCoverVisual(item: item, height: 204),
      const SizedBox(height: 13),
      Wrap(
        spacing: 7,
        runSpacing: 7,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          ExhibitionSourceTag(
            sourceType: item.sourceType,
            label: item.sourceLabel,
          ),
          ExhibitionStateTag(state: item.state, label: item.stateLabel),
          PillTag(
            label: item.phaseLabel,
            icon: item.phase == 'ongoing'
                ? Icons.radio_button_checked_rounded
                : item.phase == 'past'
                ? Icons.history_rounded
                : Icons.schedule_rounded,
            background: scheme.secondaryContainer,
            foreground: scheme.onSecondaryContainer,
          ),
        ],
      ),
      const SizedBox(height: 13),
      Text(
        item.title.isEmpty ? '未命名活动' : item.title,
        style: TextStyle(
          color: scheme.onSurface,
          fontSize: 25,
          height: 1.24,
          fontWeight: FontWeight.w900,
          letterSpacing: -0.6,
        ),
      ),
      if (_loadError != null) ...[
        const SizedBox(height: 8),
        Text(
          '刷新失败：$_loadError',
          style: TextStyle(color: scheme.error, fontSize: 12.5, height: 1.4),
        ),
      ],
      const SizedBox(height: 12),
      if (!item.isPublic) ...[
        ExhibitionOwnerNotice(item: item),
        const SizedBox(height: 10),
      ],
      _SourceNotice(item: item),
      if (item.canEdit) ...[
        const SizedBox(height: 10),
        OutlinedButton.icon(
          key: const ValueKey('exhibition-edit'),
          onPressed: () => _openEdit(item),
          icon: const Icon(Icons.edit_outlined, size: 17),
          label: Text(
            item.isRejected || item.isOffline ? '修改并重新提交审核' : '编辑活动信息',
          ),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(46),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
      ],
      const SizedBox(height: 16),
      _DetailInfoCard(item: item),
      const SizedBox(height: 18),
      Text(
        '活动介绍',
        style: TextStyle(
          color: scheme.onSurface,
          fontSize: 17,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.2,
        ),
      ),
      const SizedBox(height: 8),
      SelectableText(
        item.description.trim().isEmpty ? '主办方暂未填写活动介绍。' : item.description,
        style: TextStyle(color: scheme.onSurface, fontSize: 14, height: 1.65),
      ),
      const SizedBox(height: 20),
      if (!signedIn && !state.restoring && _showAuth) ...[
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: scheme.surface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: scheme.outline),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '登录后即可收藏活动，登录成功会自动完成本次收藏。',
                style: TextStyle(
                  color: scheme.onSurfaceVariant,
                  fontSize: 12.5,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 10),
              const AuthForm(),
            ],
          ),
        ),
        const SizedBox(height: 14),
      ],
      if (item.isPublic)
        FilledButton.icon(
          key: const ValueKey('exhibition-favorite'),
          onPressed: _favoriteBusy ? null : () => _toggleFavorite(item),
          icon: _favoriteBusy
              ? SizedBox(
                  width: 17,
                  height: 17,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: scheme.onPrimary,
                  ),
                )
              : Icon(
                  item.favorited
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  size: 19,
                ),
          label: Text(
            item.favorited
                ? '已收藏 · ${item.favoriteCount} 人收藏'
                : '收藏活动 · ${item.favoriteCount} 人收藏',
          ),
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
            ),
          ),
        )
      else
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: scheme.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: scheme.outline),
          ),
          child: Text(
            '活动通过审核并公开展示后即可被收藏。当前仅你可见。',
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontSize: 12.5,
              height: 1.5,
            ),
          ),
        ),
    ];
  }
}

/// 来源说明：用户提交与官方活动明确区分，避免把未经核实的用户信息当成官方。
class _SourceNotice extends StatelessWidget {
  const _SourceNotice({required this.item});

  final Exhibition item;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final official = item.isOfficial;
    final tone = official ? scheme.primary : CoslinkColors.sky;
    final text = official
        ? '平台官方活动：由 COSLINK 运营团队发布，活动信息以主办方最终公告为准。'
        : item.isPublic
        ? '用户提交活动：由用户提供活动信息，已通过平台审核后展示；平台不将其标注为官方信息，请以主办方公告为准。'
        : '用户提交活动：尚未公开展示；通过平台审核后会标注「用户提交 · 已通过」展示。';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: tone.withAlpha(18),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: tone.withAlpha(55)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            official ? Icons.verified_outlined : Icons.info_outline_rounded,
            size: 17,
            color: tone,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: scheme.onSurface,
                fontSize: 12,
                height: 1.55,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailInfoCard extends StatelessWidget {
  const _DetailInfoCard({required this.item});

  final Exhibition item;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(15, 14, 15, 12),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: scheme.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _InfoRow(
            icon: Icons.event_outlined,
            label: '活动时间',
            child: Text(
              item.dateRangeLabel,
              style: TextStyle(
                color: scheme.onSurface,
                fontSize: 13.5,
                height: 1.45,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 12),
          _InfoRow(
            icon: Icons.place_outlined,
            label: '活动地点',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  [
                    item.cityName,
                    item.venueName,
                  ].where((part) => part.trim().isNotEmpty).join(' · '),
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontSize: 13.5,
                    height: 1.45,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (item.address.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    item.address,
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 12.5,
                      height: 1.5,
                    ),
                  ),
                ],
                if (item.hasCoordinates) ...[
                  const SizedBox(height: 4),
                  Text(
                    '坐标 ${item.latitude!.toStringAsFixed(4)}, '
                    '${item.longitude!.toStringAsFixed(4)}（GCJ-02 以地图显示为准）',
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 11.5,
                      height: 1.4,
                    ),
                  ),
                ],
                if (item.mapUrl != null) ...[
                  const SizedBox(height: 8),
                  FilledButton.tonalIcon(
                    key: const ValueKey('exhibition-open-map'),
                    onPressed: () =>
                        openExhibitionLink(context, item.mapUrl!, label: '地图'),
                    icon: const Icon(Icons.map_outlined, size: 17),
                    label: const Text('打开地图'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 38),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          _InfoRow(
            icon: Icons.groups_outlined,
            label: '主办方',
            child: Text(
              item.organizerName.isEmpty ? '未知主办方' : item.organizerName,
              style: TextStyle(
                color: scheme.onSurface,
                fontSize: 13.5,
                height: 1.45,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (item.officialUrl != null) ...[
            const SizedBox(height: 12),
            _InfoRow(
              icon: Icons.link_rounded,
              label: item.isOfficial ? '官方链接' : '官方链接（用户提供）',
              child: InkWell(
                key: const ValueKey('exhibition-official-link'),
                onTap: () => openExhibitionLink(
                  context,
                  item.officialUrl!,
                  label: '官方链接',
                ),
                borderRadius: BorderRadius.circular(8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        item.officialUrl!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: scheme.primary,
                          fontSize: 12.5,
                          height: 1.45,
                          fontWeight: FontWeight.w600,
                          decoration: TextDecoration.underline,
                          decorationColor: scheme.primary.withAlpha(90),
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.open_in_new_rounded,
                      size: 15,
                      color: scheme.primary,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.child,
  });

  final IconData icon;
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: scheme.secondaryContainer,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 17, color: scheme.onSecondaryContainer),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: scheme.onSurfaceVariant,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 2),
              child,
            ],
          ),
        ),
      ],
    );
  }
}
