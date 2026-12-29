import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/models/exhibition_models.dart';
import '../../core/state/app_scope.dart';
import '../../core/theme/coslink_theme.dart';
import '../../shared/widgets/detail_scaffold.dart';
import '../../shared/widgets/state_views.dart';
import 'exhibition_detail_screen.dart';
import 'exhibition_edit_screen.dart';
import 'exhibition_repository.dart';
import 'exhibition_widgets.dart';
import 'my_exhibitions_screen.dart';

/// 漫展列表：城市筛选 + 时间筛选（近期/进行中/已结束/全部），每页 20 条，
/// 只展示审核通过且展示中的活动；用户提交的活动会明确标注「用户提交」与审核状态。
class ExhibitionsScreen extends StatefulWidget {
  const ExhibitionsScreen({super.key});

  @override
  State<ExhibitionsScreen> createState() => _ExhibitionsScreenState();
}

class _ExhibitionsScreenState extends State<ExhibitionsScreen> {
  late ExhibitionRepository _repo;
  bool _started = false;

  List<ExhibitionCity> _cities = const [];
  List<Exhibition> _items = const [];
  String _city = '';
  String _time = 'upcoming';
  int _total = 0;
  int _loadedPages = 0;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;
  int _generation = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      _repo = ExhibitionRepository(context.auth.repository);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _load();
      });
    }
  }

  Future<void> _load({bool showLoading = true}) async {
    if (!mounted) return;
    final generation = ++_generation;
    if (showLoading) {
      setState(() {
        _loading = true;
        _loadingMore = false;
        _error = null;
      });
    } else {
      setState(() {
        _error = null;
      });
    }
    try {
      final citiesFuture = _repo.cities();
      final pageFuture = _repo.list(city: _city, time: _time, page: 1);
      final results = await Future.wait<Object>([citiesFuture, pageFuture]);
      if (!mounted || generation != _generation) return;
      final cities = results[0] as List<ExhibitionCity>;
      final page = results[1] as ExhibitionPage;
      setState(() {
        _cities = cities;
        _items = page.items;
        _total = page.total;
        _loadedPages = 1;
        _loading = false;
        _loadingMore = false;
        _error = null;
      });
    } catch (error) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _error = failureMessage(error);
        _loading = false;
        _loadingMore = false;
      });
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || _loading) return;
    final nextPage = _loadedPages + 1;
    final generation = _generation;
    setState(() {
      _loadingMore = true;
      _error = null;
    });
    try {
      final page = await _repo.list(city: _city, time: _time, page: nextPage);
      if (!mounted || generation != _generation) return;
      setState(() {
        _items = mergeExhibitions(_items, page.items);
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

  void _selectCity(String code) {
    if (_city == code) return;
    setState(() {
      _city = code;
      _items = const [];
      _total = 0;
      _loadedPages = 0;
    });
    _load();
  }

  void _selectTime(String time) {
    if (_time == time) return;
    setState(() {
      _time = time;
      _items = const [];
      _total = 0;
      _loadedPages = 0;
    });
    _load();
  }

  void _resetFilters() {
    setState(() {
      _city = '';
      _time = 'upcoming';
      _items = const [];
      _total = 0;
      _loadedPages = 0;
    });
    _load();
  }

  Future<void> _openDetail(Exhibition item) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            ExhibitionDetailScreen(exhibitionId: item.id, initial: item),
      ),
    );
    if (!mounted) return;
    await _load(showLoading: false);
  }

  Future<void> _openCreate() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const ExhibitionEditScreen()),
    );
    if (!mounted) return;
    await _load(showLoading: false);
  }

  Future<void> _openMine() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MyExhibitionsScreen(
          onBrowse: () => Navigator.of(context).maybePop(),
        ),
      ),
    );
    if (!mounted) return;
    await _load(showLoading: false);
  }

  String get _cityName {
    for (final city in _cities) {
      if (city.code == _city) return city.name;
    }
    return _city.isEmpty ? '全部城市' : _city;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DetailScaffold(
      title: '漫展',
      onRefresh: () => _load(showLoading: false),
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 10),
          child: TextButton.icon(
            key: const ValueKey('exhibitions-mine'),
            onPressed: _openMine,
            icon: const Icon(Icons.confirmation_number_outlined, size: 17),
            label: const Text('我的漫展'),
            style: TextButton.styleFrom(
              foregroundColor: scheme.onSurface,
              padding: const EdgeInsets.symmetric(horizontal: 9),
              visualDensity: VisualDensity.compact,
            ),
          ),
        ),
      ],
      children: [
        _ExhibitionHero(onSubmit: _openCreate),
        const SizedBox(height: 16),
        _buildCityFilters(scheme),
        const SizedBox(height: 10),
        _buildTimeFilters(scheme),
        const SizedBox(height: 16),
        if (_error != null)
          ErrorStateCard(
            title: '漫展加载失败',
            message: _error!,
            onRetry: () => _load(),
          )
        else if (_loading)
          const _ExhibitionSkeleton()
        else ...[
          _SummaryRow(
            cityName: _cityName,
            timeLabel: exhibitionTimeFilters[_time] ?? _time,
            total: _total,
            onRefresh: () => _load(showLoading: false),
          ),
          const SizedBox(height: 10),
          if (_items.isEmpty) ...[
            EmptyStateCard(
              icon: Icons.celebration_outlined,
              title: '暂时没有符合条件的漫展',
              message: _city.isEmpty && _time == 'upcoming'
                  ? '还没有公开展示的漫展。如果你发现了同城活动，欢迎提交审核。'
                  : '换个城市或时间看看，也可以提交你发现的漫展活动。',
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (_city.isNotEmpty || _time != 'upcoming')
                  TextButton(
                    key: const ValueKey('exhibition-reset-filters'),
                    onPressed: _resetFilters,
                    child: const Text('查看全部近期漫展'),
                  ),
                TextButton.icon(
                  key: const ValueKey('exhibition-empty-submit'),
                  onPressed: _openCreate,
                  icon: const Icon(Icons.add_rounded, size: 17),
                  label: const Text('提交漫展'),
                ),
              ],
            ),
          ] else ...[
            for (final item in _items)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: ExhibitionCard(
                  key: ValueKey('exhibition-card-${item.id}'),
                  item: item,
                  onTap: () => _openDetail(item),
                ),
              ),
            if (_items.length < _total) ...[
              const SizedBox(height: 2),
              OutlinedButton.icon(
                key: const ValueKey('exhibition-load-more'),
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
                label: Text(
                  _loadingMore
                      ? '加载中…'
                      : '加载更多（已展示 ${_items.length} / $_total）',
                ),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(46),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),
                ),
              ),
            ] else if (_items.isNotEmpty) ...[
              const SizedBox(height: 2),
              Center(
                child: Text(
                  '已展示全部 $_total 场活动',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 11.5,
                  ),
                ),
              ),
            ],
          ],
        ],
      ],
    );
  }

  Widget _buildCityFilters(ColorScheme scheme) {
    return SizedBox(
      height: 38,
      child: ListView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        children: [
          _CityPill(
            key: const ValueKey('exhibition-city-all'),
            label: '全部城市',
            selected: _city.isEmpty,
            onTap: () => _selectCity(''),
          ),
          for (final city in _cities) ...[
            const SizedBox(width: 7),
            _CityPill(
              key: ValueKey('exhibition-city-${city.code}'),
              label: city.name,
              count: city.count,
              selected: _city == city.code,
              onTap: () => _selectCity(city.code),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTimeFilters(ColorScheme scheme) {
    return Wrap(
      spacing: 7,
      runSpacing: 7,
      children: [
        for (final entry in exhibitionTimeFilters.entries)
          _TimePill(
            key: ValueKey('exhibition-time-${entry.key}'),
            label: entry.value,
            selected: _time == entry.key,
            onTap: () => _selectTime(entry.key),
          ),
      ],
    );
  }
}

class _ExhibitionHero extends StatelessWidget {
  const _ExhibitionHero({required this.onSubmit});

  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    return BrandHeroCard(
      padding: const EdgeInsets.fromLTRB(20, 19, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
            decoration: BoxDecoration(
              color: Colors.white.withAlpha(24),
              borderRadius: BorderRadius.circular(99),
              border: Border.all(color: Colors.white.withAlpha(36)),
            ),
            child: const Text(
              'COSLINK · EXPO',
              style: TextStyle(
                color: Color(0xFFD9EDE6),
                fontSize: 9.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.1,
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            '下一场漫展\n和同好见面',
            style: TextStyle(
              color: Colors.white,
              fontSize: 24,
              height: 1.2,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '同城漫展日历，按城市与时间筛选。平台官方与用户提交的活动都会标注来源，用户提交经审核通过后才公开展示。',
            style: TextStyle(
              color: Colors.white.withAlpha(190),
              fontSize: 12,
              height: 1.55,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Material(
                color: const Color(0xFFE4F2E1),
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  key: const ValueKey('exhibitions-submit'),
                  onTap: onSubmit,
                  borderRadius: BorderRadius.circular(14),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.add_rounded,
                          size: 17,
                          color: CoslinkColors.primaryDeep,
                        ),
                        SizedBox(width: 4),
                        Text(
                          '提交漫展',
                          style: TextStyle(
                            color: CoslinkColors.primaryDeep,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                '发现活动？提交后由平台审核',
                style: TextStyle(
                  color: Colors.white.withAlpha(160),
                  fontSize: 10.5,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CityPill extends StatelessWidget {
  const _CityPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.count = 0,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int count;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: selected ? scheme.primary : scheme.surface,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected ? scheme.primary : scheme.outline,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: selected ? scheme.onPrimary : scheme.onSurface,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  height: 1.1,
                ),
              ),
              if (count > 0) ...[
                const SizedBox(width: 4),
                Text(
                  '$count',
                  style: TextStyle(
                    color: selected
                        ? scheme.onPrimary.withAlpha(190)
                        : scheme.onSurfaceVariant,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    height: 1.1,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _TimePill extends StatelessWidget {
  const _TimePill({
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
      color: selected ? scheme.secondaryContainer : scheme.surface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? scheme.primary.withAlpha(80) : scheme.outline,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected
                  ? scheme.onSecondaryContainer
                  : scheme.onSurfaceVariant,
              fontSize: 12,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
              height: 1.1,
            ),
          ),
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.cityName,
    required this.timeLabel,
    required this.total,
    required this.onRefresh,
  });

  final String cityName;
  final String timeLabel;
  final int total;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Expanded(
          child: Text(
            '$cityName · $timeLabel 共 $total 场活动',
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        TextButton.icon(
          onPressed: onRefresh,
          icon: const Icon(Icons.refresh_rounded, size: 15),
          label: const Text('刷新'),
          style: TextButton.styleFrom(
            foregroundColor: scheme.onSurfaceVariant,
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            textStyle: const TextStyle(fontSize: 11.5),
          ),
        ),
      ],
    );
  }
}

class _ExhibitionSkeleton extends StatelessWidget {
  const _ExhibitionSkeleton();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fill = scheme.surfaceContainerHighest.withAlpha(150);
    Widget box(double height, {double? width, double radius = 10}) => Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
    return Column(
      children: [
        for (var i = 0; i < 2; i++)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: scheme.surface,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: scheme.outline),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  height: 140,
                  decoration: BoxDecoration(
                    color: fill,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(23),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(15),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      box(15, width: 230),
                      const SizedBox(height: 10),
                      box(11, width: 160),
                      const SizedBox(height: 8),
                      box(11, width: 190),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          box(18, width: 54, radius: 99),
                          const SizedBox(width: 8),
                          box(18, width: 72, radius: 99),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
