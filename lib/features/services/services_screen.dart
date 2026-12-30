import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/models/creator_models.dart';
import '../../core/models/exhibition_models.dart';
import '../../core/models/service_models.dart';
import '../../core/state/app_scope.dart';
import '../../core/theme/coslink_theme.dart';
import '../../core/utils/format.dart';
import '../../shared/widgets/author_avatar.dart';
import '../../shared/widgets/detail_scaffold.dart';
import '../../shared/widgets/editorial.dart';
import '../../shared/widgets/state_views.dart';
import '../creators/creator_search_screen.dart';
import '../exhibitions/exhibition_detail_screen.dart';
import '../exhibitions/exhibition_edit_screen.dart';
import '../exhibitions/exhibition_repository.dart';
import '../exhibitions/exhibition_widgets.dart';
import '../exhibitions/my_exhibitions_screen.dart';
import '../profile/edit_profile_screen.dart';
import 'favorites.dart';
import 'market_repository.dart';
import 'rating.dart';
import 'service_detail_screen.dart';

const _sorts = <String, String>{
  'latest': '最新发布',
  'price_asc': '价格从低到高',
  'price_desc': '价格从高到低',
};

const _exhibitionCode = '__exhibitions__';

IconData _categoryIcon(String code) {
  switch (code) {
    case '':
      return Icons.apps_rounded;
    case _exhibitionCode:
      return Icons.celebration_outlined;
    case 'wig':
      return Icons.content_cut_rounded;
    case 'makeup':
      return Icons.brush_outlined;
    case 'photography':
      return Icons.camera_alt_outlined;
    case 'costume':
      return Icons.checkroom_outlined;
    case 'props':
      return Icons.auto_fix_high_outlined;
    case 'other':
      return Icons.more_horiz_rounded;
    default:
      return Icons.category_outlined;
  }
}

class ServicesScreen extends StatefulWidget {
  const ServicesScreen({super.key});

  @override
  State<ServicesScreen> createState() => _ServicesScreenState();
}

class _ServicesScreenState extends State<ServicesScreen> {
  // 服务状态
  List<Category>? _categories;
  List<ServiceCardItem> _items = const [];
  int _total = 0;
  String _category = '';
  String _sort = 'latest';
  bool _sameCityOnly = false;
  int? _minFen;
  int? _maxFen;
  int _page = 1;
  bool _loading = true;
  String? _error;
  int _generation = 0;
  String? _lastProfileCity;
  bool _initialized = false;

  // 漫展状态（切到「漫展」分类时按需加载）
  List<ExhibitionCity> _exhibitionCities = const [];
  List<Exhibition> _exhibitions = const [];
  String _exhibitionCity = '';
  String _exhibitionTime = 'upcoming';
  int _exhibitionTotal = 0;
  int _exhibitionPage = 0;
  bool _exhibitionLoading = false;
  bool _exhibitionLoadingMore = false;
  String? _exhibitionError;
  int _exhibitionGeneration = 0;

  bool get _isExhibitionMode => _category == _exhibitionCode;

  String get _userCity => context.auth.state.user?.city.trim() ?? '';

  String get _activeCity => _sameCityOnly ? _userCity : '';

  bool get _hasServiceSheetFilter =>
      _sort != 'latest' ||
      _minFen != null ||
      _maxFen != null ||
      _activeCity.isNotEmpty;

  bool get _hasExhibitionSheetFilter =>
      _exhibitionCity.isNotEmpty || _exhibitionTime != 'upcoming';

  bool get _hasSheetFilter =>
      _isExhibitionMode ? _hasExhibitionSheetFilter : _hasServiceSheetFilter;

  bool get _hasAnyFilter => _isExhibitionMode
      ? _hasExhibitionSheetFilter
      : (_hasServiceSheetFilter || _category.isNotEmpty);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadServices();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final city = _userCity;
    if (!_initialized) {
      _initialized = true;
      _lastProfileCity = city;
      return;
    }
    if (_lastProfileCity == city) return;
    _lastProfileCity = city;
    if (_sameCityOnly && !_isExhibitionMode) {
      if (city.isEmpty) _sameCityOnly = false;
      _page = 1;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _loadServices();
      });
    }
  }

  Future<void> _refreshCurrent() =>
      _isExhibitionMode ? _loadExhibitions(showLoading: false) : _loadServices();

  Future<void> _loadServices() async {
    final generation = ++_generation;
    final repo = MarketRepository(context.auth.repository);
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final options = await repo.categories();
      if (!mounted || generation != _generation) return;
      var selected = _category == _exhibitionCode ? '' : _category;
      if (selected.isNotEmpty &&
          options.every((option) => option.code != selected)) {
        selected = '';
      }
      final targetPage = selected == _category ? _page : 1;
      final page = await repo.listServices(
        category: selected,
        city: _activeCity,
        sort: _sort,
        minPriceFen: _minFen,
        maxPriceFen: _maxFen,
        page: targetPage,
      );
      if (!mounted || generation != _generation) return;
      setState(() {
        _categories = options;
        if (!_isExhibitionMode) _category = selected;
        _page = targetPage;
        _items = page.items;
        _total = page.total;
        _loading = false;
        _error = null;
      });
    } catch (error) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _error = failureMessage(error);
        _loading = false;
      });
    }
  }

  Future<void> _loadExhibitions({bool showLoading = true}) async {
    final generation = ++_exhibitionGeneration;
    final repo = ExhibitionRepository(context.auth.repository);
    if (showLoading) {
      setState(() {
        _exhibitionLoading = true;
        _exhibitionLoadingMore = false;
        _exhibitionError = null;
      });
    } else {
      setState(() => _exhibitionError = null);
    }
    try {
      final results = await Future.wait<Object>([
        repo.cities(),
        repo.list(city: _exhibitionCity, time: _exhibitionTime, page: 1),
      ]);
      if (!mounted || generation != _exhibitionGeneration) return;
      final cities = results[0] as List<ExhibitionCity>;
      final page = results[1] as ExhibitionPage;
      setState(() {
        _exhibitionCities = cities;
        _exhibitions = page.items;
        _exhibitionTotal = page.total;
        _exhibitionPage = 1;
        _exhibitionLoading = false;
        _exhibitionLoadingMore = false;
        _exhibitionError = null;
      });
    } catch (error) {
      if (!mounted || generation != _exhibitionGeneration) return;
      setState(() {
        _exhibitionError = failureMessage(error);
        _exhibitionLoading = false;
        _exhibitionLoadingMore = false;
      });
    }
  }

  Future<void> _loadMoreExhibitions() async {
    if (_exhibitionLoadingMore || _exhibitionLoading) return;
    final nextPage = _exhibitionPage + 1;
    final generation = _exhibitionGeneration;
    final repo = ExhibitionRepository(context.auth.repository);
    setState(() {
      _exhibitionLoadingMore = true;
      _exhibitionError = null;
    });
    try {
      final page = await repo.list(
        city: _exhibitionCity,
        time: _exhibitionTime,
        page: nextPage,
      );
      if (!mounted || generation != _exhibitionGeneration) return;
      setState(() {
        _exhibitions = mergeExhibitions(_exhibitions, page.items);
        _exhibitionTotal = page.total;
        _exhibitionPage = nextPage;
        _exhibitionLoadingMore = false;
      });
    } catch (error) {
      if (!mounted || generation != _exhibitionGeneration) return;
      setState(() {
        _exhibitionError = failureMessage(error);
        _exhibitionLoadingMore = false;
      });
    }
  }

  void _selectCategory(String code) {
    if (code == _exhibitionCode) {
      if (_isExhibitionMode) return;
      setState(() => _category = _exhibitionCode);
      _loadExhibitions();
      return;
    }
    if (_category == code && _page == 1) return;
    setState(() {
      _category = code;
      _page = 1;
    });
    _loadServices();
  }

  void _resetFilters() {
    FocusManager.instance.primaryFocus?.unfocus();
    if (_isExhibitionMode) {
      setState(() {
        _exhibitionCity = '';
        _exhibitionTime = 'upcoming';
        _exhibitions = const [];
        _exhibitionTotal = 0;
        _exhibitionPage = 0;
      });
      _loadExhibitions();
      return;
    }
    setState(() {
      _category = '';
      _sort = 'latest';
      _sameCityOnly = false;
      _minFen = null;
      _maxFen = null;
      _page = 1;
    });
    _loadServices();
  }

  void _goPage(int page) {
    if (page < 1 || page == _page) return;
    setState(() => _page = page);
    _loadServices();
  }

  Future<void> _openServiceDetail(int serviceId) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ServiceDetailScreen(serviceId: serviceId),
      ),
    );
  }

  Future<void> _openExhibitionDetail(Exhibition item) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            ExhibitionDetailScreen(exhibitionId: item.id, initial: item),
      ),
    );
    if (!mounted || !_isExhibitionMode) return;
    await _loadExhibitions(showLoading: false);
  }

  Future<void> _openCreateExhibition() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const ExhibitionEditScreen()),
    );
    if (!mounted || !_isExhibitionMode) return;
    await _loadExhibitions(showLoading: false);
  }

  Future<void> _openMyExhibitions() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MyExhibitionsScreen(
          onBrowse: () => Navigator.of(context).maybePop(),
        ),
      ),
    );
    if (!mounted || !_isExhibitionMode) return;
    await _loadExhibitions(showLoading: false);
  }

  Future<void> _openEditLocation() async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const EditProfileScreen()));
    if (!mounted) return;
    if (_sameCityOnly && _userCity.isEmpty) {
      setState(() => _sameCityOnly = false);
    }
    _refreshCurrent();
  }

  Future<void> _openFilterSheet() async {
    if (_isExhibitionMode) {
      final result = await showModalBottomSheet<_ExhibitionFilterDraft>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        builder: (_) => _ExhibitionFilterSheet(
          initialTime: _exhibitionTime,
          initialCity: _exhibitionCity,
          cities: _exhibitionCities,
        ),
      );
      if (!mounted || result == null) return;
      setState(() {
        _exhibitionTime = result.time;
        _exhibitionCity = result.city;
      });
      _loadExhibitions();
      return;
    }

    final result = await showModalBottomSheet<_ServiceFilterDraft>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheetContext) => _ServiceFilterSheet(
        initialSort: _sort,
        initialMinFen: _minFen,
        initialMaxFen: _maxFen,
        initialSameCityOnly: _sameCityOnly,
        signedIn: context.auth.state.signedIn,
        userCity: _userCity,
        onEditLocation: () {
          Navigator.of(sheetContext).pop();
          _openEditLocation();
        },
      ),
    );
    if (!mounted || result == null) return;
    setState(() {
      _sort = result.sort;
      _minFen = result.minFen;
      _maxFen = result.maxFen;
      _sameCityOnly = result.sameCityOnly && _userCity.isNotEmpty;
      _page = 1;
    });
    _loadServices();
  }

  String _serviceSummaryText() {
    final parts = <String>[
      if (_activeCity.isNotEmpty) '同城 · $_activeCity',
      if (_minFen != null || _maxFen != null) _priceSummary(_minFen, _maxFen),
      if (_sort != 'latest') _sorts[_sort] ?? _sort,
      '共 $_total 项服务',
    ];
    return parts.join('  ·  ');
  }

  String _exhibitionSummaryText() {
    String cityName = '全部城市';
    if (_exhibitionCity.isNotEmpty) {
      cityName = _exhibitionCity;
      for (final c in _exhibitionCities) {
        if (c.code == _exhibitionCity) {
          cityName = c.name;
          break;
        }
      }
    }
    final timeLabel = exhibitionTimeFilters[_exhibitionTime] ?? _exhibitionTime;
    return '$cityName  ·  $timeLabel  ·  共 $_exhibitionTotal 场漫展';
  }

  String _priceSummary(int? minFen, int? maxFen) {
    final minText = minFen == null ? null : '¥${minFen ~/ 100}';
    final maxText = maxFen == null ? null : '¥${maxFen ~/ 100}';
    if (minText != null && maxText != null) return '$minText–$maxText';
    if (minText != null) return '$minText 起';
    return '$maxText 以内';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final categories = _categories ?? const <Category>[];
    final signedIn = context.auth.state.signedIn;

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        color: scheme.primary,
        backgroundColor: scheme.surface,
        onRefresh: _refreshCurrent,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              padding: const EdgeInsets.only(bottom: 126),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    CoslinkSpace.base,
                    CoslinkSpace.sm,
                    CoslinkSpace.md,
                    CoslinkSpace.sm,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '服务',
                          style: TextStyle(
                            color: scheme.onSurface,
                            fontSize: 28,
                            fontWeight: FontWeight.w700,
                            height: 1.15,
                            letterSpacing: -0.7,
                          ),
                        ),
                      ),
                      if (_isExhibitionMode)
                        IconButton(
                          tooltip: '我的漫展',
                          onPressed: _openMyExhibitions,
                          style: IconButton.styleFrom(
                            foregroundColor: scheme.onSurfaceVariant,
                            minimumSize: const Size.square(44),
                          ),
                          icon: const Icon(
                            Icons.confirmation_number_outlined,
                            size: 21,
                          ),
                        )
                      else if (signedIn)
                        IconButton(
                          tooltip: '收藏的服务',
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const FavoritesScreen(),
                            ),
                          ),
                          style: IconButton.styleFrom(
                            foregroundColor: scheme.onSurfaceVariant,
                            minimumSize: const Size.square(44),
                          ),
                          icon: const Icon(
                            Icons.favorite_border_rounded,
                            size: 21,
                          ),
                        ),
                      if (!_isExhibitionMode)
                        IconButton(
                          tooltip: '找创作者',
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const CreatorSearchScreen(),
                            ),
                          ),
                          style: IconButton.styleFrom(
                            foregroundColor: scheme.onSurfaceVariant,
                            minimumSize: const Size.square(44),
                          ),
                          icon: const Icon(
                            Icons.people_alt_outlined,
                            size: 21,
                          ),
                        ),
                      const SizedBox(width: CoslinkSpace.xs),
                      _FilterTrigger(
                        key: const Key('services-filter-button'),
                        active: _hasSheetFilter,
                        onTap: _openFilterSheet,
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: CoslinkSpace.base,
                  ),
                  child: _CategoryIconBar(
                    categories: categories,
                    selected: _category,
                    onSelect: _selectCategory,
                  ),
                ),
                const SizedBox(height: CoslinkSpace.md),
                if (_isExhibitionMode)
                  ..._buildExhibitionBody(scheme)
                else
                  ..._buildServiceBody(scheme),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildServiceBody(ColorScheme scheme) {
    final showPager = _page > 1 || _total > 20;
    if (_error != null) {
      return [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: CoslinkSpace.base),
          child: ErrorStateCard(message: _error!, onRetry: _loadServices),
        ),
      ];
    }
    if (_loading) {
      return const [
        Padding(
          padding: EdgeInsets.symmetric(
            horizontal: CoslinkSpace.base,
            vertical: 24,
          ),
          child: LinearProgressIndicator(),
        ),
      ];
    }
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(
          CoslinkSpace.base,
          0,
          CoslinkSpace.sm,
          CoslinkSpace.xs,
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                _serviceSummaryText(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: scheme.onSurfaceVariant,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.1,
                ),
              ),
            ),
            if (_hasAnyFilter)
              TextButton(
                onPressed: _resetFilters,
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 36),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  visualDensity: VisualDensity.compact,
                  foregroundColor: scheme.primary,
                ),
                child: const Text('重置'),
              ),
          ],
        ),
      ),
      if (_items.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: CoslinkSpace.base),
          child: Column(
            children: [
              const EmptyStateCard(
                icon: Icons.search_off_rounded,
                title: '暂时没有匹配的服务',
                message: '换一个分类或调整筛选条件再试试。',
              ),
              if (_hasAnyFilter)
                TextButton(
                  onPressed: _resetFilters,
                  child: const Text('查看全部服务'),
                ),
            ],
          ),
        )
      else ...[
        for (final item in _items)
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: CoslinkSpace.base,
              vertical: 6,
            ),
            child: _ServiceCard(
              item: item,
              onTap: () => _openServiceDetail(item.id),
            ),
          ),
        if (showPager)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              CoslinkSpace.base,
              CoslinkSpace.sm,
              CoslinkSpace.base,
              0,
            ),
            child: _buildPager(scheme),
          ),
      ],
    ];
  }

  List<Widget> _buildExhibitionBody(ColorScheme scheme) {
    if (_exhibitionError != null) {
      return [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: CoslinkSpace.base),
          child: ErrorStateCard(
            title: '漫展加载失败',
            message: _exhibitionError!,
            onRetry: () => _loadExhibitions(),
          ),
        ),
      ];
    }
    if (_exhibitionLoading) {
      return const [
        Padding(
          padding: EdgeInsets.symmetric(
            horizontal: CoslinkSpace.base,
            vertical: 24,
          ),
          child: LinearProgressIndicator(),
        ),
      ];
    }
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(
          CoslinkSpace.base,
          0,
          CoslinkSpace.sm,
          CoslinkSpace.xs,
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                _exhibitionSummaryText(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: scheme.onSurfaceVariant,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.1,
                ),
              ),
            ),
            if (_hasExhibitionSheetFilter)
              TextButton(
                onPressed: _resetFilters,
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 36),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  visualDensity: VisualDensity.compact,
                  foregroundColor: scheme.onSurfaceVariant,
                ),
                child: const Text('重置'),
              ),
            TextButton.icon(
              key: const Key('services-submit-exhibition'),
              onPressed: _openCreateExhibition,
              style: TextButton.styleFrom(
                minimumSize: const Size(0, 36),
                padding: const EdgeInsets.symmetric(horizontal: 10),
                visualDensity: VisualDensity.compact,
                foregroundColor: scheme.primary,
              ),
              icon: const Icon(Icons.add_rounded, size: 17),
              label: const Text('提交漫展'),
            ),
          ],
        ),
      ),
      if (_exhibitions.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: CoslinkSpace.base),
          child: Column(
            children: [
              const EmptyStateCard(
                icon: Icons.celebration_outlined,
                title: '暂时没有符合条件的漫展',
                message: '换个城市或时间筛选看看，也可以提交你发现的漫展活动。',
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (_hasExhibitionSheetFilter)
                    TextButton(
                      onPressed: _resetFilters,
                      child: const Text('查看全部近期漫展'),
                    ),
                  TextButton.icon(
                    onPressed: _openCreateExhibition,
                    icon: const Icon(Icons.add_rounded, size: 17),
                    label: const Text('提交漫展'),
                  ),
                ],
              ),
            ],
          ),
        )
      else ...[
        for (final item in _exhibitions)
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: CoslinkSpace.base,
              vertical: 6,
            ),
            child: _ExhibitionFrameCard(
              item: item,
              onTap: () => _openExhibitionDetail(item),
            ),
          ),
        if (_exhibitions.length < _exhibitionTotal)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              CoslinkSpace.base,
              CoslinkSpace.sm,
              CoslinkSpace.base,
              0,
            ),
            child: OutlinedButton.icon(
              onPressed: _exhibitionLoadingMore ? null : _loadMoreExhibitions,
              icon: _exhibitionLoadingMore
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
                _exhibitionLoadingMore
                    ? '加载中…'
                    : '加载更多（已展示 ${_exhibitions.length} / $_exhibitionTotal）',
              ),
            ),
          ),
      ],
    ];
  }

  Widget _buildPager(ColorScheme scheme) {
    return Row(
      children: [
        TextButton(
          onPressed: _page > 1 ? () => _goPage(_page - 1) : null,
          child: const Text('上一页'),
        ),
        Expanded(
          child: Center(
            child: Text(
              '第 $_page 页',
              style: TextStyle(
                color: scheme.onSurfaceVariant,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.1,
              ),
            ),
          ),
        ),
        TextButton(
          onPressed: _page * 20 < _total ? () => _goPage(_page + 1) : null,
          child: const Text('下一页'),
        ),
      ],
    );
  }
}

/// 右上角筛选触发按钮：未筛选时白底细描边，有筛选条件时切为浅青胶囊并带状态点。
class _FilterTrigger extends StatelessWidget {
  const _FilterTrigger({super.key, required this.active, required this.onTap});

  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final foreground = active ? scheme.onSecondaryContainer : scheme.onSurface;
    return Material(
      color: active ? scheme.secondaryContainer : scheme.surface,
      shape: StadiumBorder(
        side: BorderSide(color: active ? Colors.transparent : scheme.outline),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.tune_rounded, size: 16, color: foreground),
              const SizedBox(width: 5),
              Text(
                '筛选',
                style: TextStyle(
                  color: foreground,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  height: 1.1,
                ),
              ),
              if (active) ...[
                const SizedBox(width: 5),
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: scheme.primary,
                    shape: BoxShape.circle,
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

/// 顶部分类图标栏：样式对齐首页中部快捷入口，包含「全部 / 漫展 / 各服务分类」。
class _CategoryIconBar extends StatelessWidget {
  const _CategoryIconBar({
    required this.categories,
    required this.selected,
    required this.onSelect,
  });

  final List<Category> categories;
  final String selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final items = <({String code, String label, IconData icon})>[
      (code: '', label: '全部', icon: _categoryIcon('')),
      (
        code: _exhibitionCode,
        label: '漫展',
        icon: _categoryIcon(_exhibitionCode),
      ),
      for (final option in categories)
        (
          code: option.code,
          label: option.name,
          icon: _categoryIcon(option.code),
        ),
    ];

    Widget buildItem(({String code, String label, IconData icon}) item) {
      return _CategoryIconTile(
        label: item.label,
        icon: item.icon,
        selected: selected == item.code,
        onTap: () => onSelect(item.code),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Divider(height: 1, thickness: 1),
        SizedBox(
          height: 58,
          child: items.length <= 5
              ? Row(
                  children: [
                    for (final item in items) Expanded(child: buildItem(item)),
                  ],
                )
              : SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final item in items)
                        SizedBox(width: 64, child: buildItem(item)),
                    ],
                  ),
                ),
        ),
        const Divider(height: 1, thickness: 1),
      ],
    );
  }
}

class _CategoryIconTile extends StatelessWidget {
  const _CategoryIconTile({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = selected ? scheme.primary : scheme.onSurfaceVariant;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(CoslinkRadius.control),
          onTap: onTap,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 21, color: color),
              const SizedBox(height: 3),
              SizedBox(
                height: 17,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    softWrap: false,
                    style: TextStyle(
                      color: selected ? scheme.primary : scheme.onSurface,
                      fontSize: 12,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                      height: 1.2,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 3),
              AnimatedContainer(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : CoslinkMotion.state,
                curve: CoslinkMotion.settle,
                width: selected ? 18 : 0,
                height: 2,
                decoration: BoxDecoration(
                  color: scheme.primary,
                  borderRadius: BorderRadius.circular(CoslinkRadius.pill),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ExhibitionFilterDraft {
  const _ExhibitionFilterDraft({required this.time, required this.city});

  final String time;
  final String city;
}

class _ExhibitionFilterSheet extends StatefulWidget {
  const _ExhibitionFilterSheet({
    required this.initialTime,
    required this.initialCity,
    required this.cities,
  });

  final String initialTime;
  final String initialCity;
  final List<ExhibitionCity> cities;

  @override
  State<_ExhibitionFilterSheet> createState() => _ExhibitionFilterSheetState();
}

class _ExhibitionFilterSheetState extends State<_ExhibitionFilterSheet> {
  late String _time = widget.initialTime;
  late String _city = widget.initialCity;

  void _reset() {
    setState(() {
      _time = 'upcoming';
      _city = '';
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          CoslinkSpace.lg,
          0,
          CoslinkSpace.lg,
          CoslinkSpace.xl,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '筛选漫展',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: '关闭',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded, size: 21),
                ),
              ],
            ),
            const SizedBox(height: CoslinkSpace.md),
            _FilterLabel(label: '时间范围', scheme: scheme),
            const SizedBox(height: CoslinkSpace.sm),
            Wrap(
              spacing: CoslinkSpace.sm,
              runSpacing: CoslinkSpace.sm,
              children: [
                for (final entry in exhibitionTimeFilters.entries)
                  ChoiceChip(
                    label: Text(entry.value),
                    selected: _time == entry.key,
                    onSelected: (_) => setState(() => _time = entry.key),
                  ),
              ],
            ),
            const SizedBox(height: CoslinkSpace.lg),
            _FilterLabel(label: '城市', scheme: scheme),
            const SizedBox(height: CoslinkSpace.sm),
            Wrap(
              spacing: CoslinkSpace.sm,
              runSpacing: CoslinkSpace.sm,
              children: [
                ChoiceChip(
                  label: const Text('全部城市'),
                  selected: _city.isEmpty,
                  onSelected: (_) => setState(() => _city = ''),
                ),
                for (final city in widget.cities)
                  ChoiceChip(
                    label: Text(
                      city.count > 0 ? '${city.name} (${city.count})' : city.name,
                    ),
                    selected: _city == city.code,
                    onSelected: (_) => setState(() => _city = city.code),
                  ),
              ],
            ),
            const SizedBox(height: CoslinkSpace.xl),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _reset,
                    child: const Text('重置'),
                  ),
                ),
                const SizedBox(width: CoslinkSpace.md),
                Expanded(
                  flex: 2,
                  child: FilledButton(
                    onPressed: () => Navigator.of(
                      context,
                    ).pop(_ExhibitionFilterDraft(time: _time, city: _city)),
                    child: const Text('应用筛选'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ServiceFilterDraft {
  const _ServiceFilterDraft({
    required this.sort,
    required this.minFen,
    required this.maxFen,
    required this.sameCityOnly,
  });

  final String sort;
  final int? minFen;
  final int? maxFen;
  final bool sameCityOnly;
}

class _ServiceFilterSheet extends StatefulWidget {
  const _ServiceFilterSheet({
    required this.initialSort,
    required this.initialMinFen,
    required this.initialMaxFen,
    required this.initialSameCityOnly,
    required this.signedIn,
    required this.userCity,
    required this.onEditLocation,
  });

  final String initialSort;
  final int? initialMinFen;
  final int? initialMaxFen;
  final bool initialSameCityOnly;
  final bool signedIn;
  final String userCity;
  final VoidCallback onEditLocation;

  @override
  State<_ServiceFilterSheet> createState() => _ServiceFilterSheetState();
}

class _ServiceFilterSheetState extends State<_ServiceFilterSheet> {
  late String _sort = widget.initialSort;
  late bool _sameCityOnly =
      widget.initialSameCityOnly && widget.userCity.isNotEmpty;
  late final TextEditingController _minController = TextEditingController(
    text: widget.initialMinFen == null ? '' : '${widget.initialMinFen! ~/ 100}',
  );
  late final TextEditingController _maxController = TextEditingController(
    text: widget.initialMaxFen == null ? '' : '${widget.initialMaxFen! ~/ 100}',
  );

  @override
  void dispose() {
    _minController.dispose();
    _maxController.dispose();
    super.dispose();
  }

  void _onPriceInputChanged(TextEditingController controller, String value) {
    final digits = value.replaceAll(RegExp(r'[^0-9]'), '');
    final limited = digits.length > 7 ? digits.substring(0, 7) : digits;
    if (limited != value) {
      controller.value = TextEditingValue(
        text: limited,
        selection: TextSelection.collapsed(offset: limited.length),
      );
    }
  }

  int? _fenFromYuanDigits(String text) {
    final value = int.tryParse(text.trim());
    return value == null ? null : value * 100;
  }

  void _reset() {
    _minController.clear();
    _maxController.clear();
    setState(() {
      _sort = 'latest';
      _sameCityOnly = false;
    });
  }

  void _apply() {
    FocusManager.instance.primaryFocus?.unfocus();
    Navigator.of(context).pop(
      _ServiceFilterDraft(
        sort: _sort,
        minFen: _fenFromYuanDigits(_minController.text),
        maxFen: _fenFromYuanDigits(_maxController.text),
        sameCityOnly: _sameCityOnly,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hasCity = widget.userCity.isNotEmpty;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          CoslinkSpace.lg,
          0,
          CoslinkSpace.lg,
          CoslinkSpace.xl + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '筛选与排序',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: '关闭',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded, size: 21),
                ),
              ],
            ),
            const SizedBox(height: CoslinkSpace.md),
            _FilterLabel(label: '排序方式', scheme: scheme),
            const SizedBox(height: CoslinkSpace.sm),
            Wrap(
              spacing: CoslinkSpace.sm,
              runSpacing: CoslinkSpace.sm,
              children: [
                for (final entry in _sorts.entries)
                  ChoiceChip(
                    label: Text(entry.value),
                    selected: _sort == entry.key,
                    onSelected: (_) => setState(() => _sort = entry.key),
                  ),
              ],
            ),
            const SizedBox(height: CoslinkSpace.lg),
            _FilterLabel(label: '价格区间（元）', scheme: scheme),
            const SizedBox(height: CoslinkSpace.sm),
            Row(
              children: [
                Expanded(
                  child: AppTextField(
                    label: '最低价（元）',
                    controller: _minController,
                    maxLength: 7,
                    keyboardType: TextInputType.number,
                    onChanged: (value) =>
                        _onPriceInputChanged(_minController, value),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: CoslinkSpace.sm),
                  child: Text('—'),
                ),
                Expanded(
                  child: AppTextField(
                    label: '最高价（元）',
                    controller: _maxController,
                    maxLength: 7,
                    keyboardType: TextInputType.number,
                    onChanged: (value) =>
                        _onPriceInputChanged(_maxController, value),
                  ),
                ),
              ],
            ),
            const SizedBox(height: CoslinkSpace.lg),
            _FilterLabel(label: '所在位置', scheme: scheme),
            const SizedBox(height: CoslinkSpace.sm),
            if (widget.signedIn && hasCity)
              Row(
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: CoslinkSpace.sm,
                      runSpacing: CoslinkSpace.sm,
                      children: [
                        ChoiceChip(
                          label: const Text('全部城市'),
                          selected: !_sameCityOnly,
                          onSelected: (_) =>
                              setState(() => _sameCityOnly = false),
                        ),
                        ChoiceChip(
                          label: Text('同城（${widget.userCity}）'),
                          selected: _sameCityOnly,
                          onSelected: (_) =>
                              setState(() => _sameCityOnly = true),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: widget.onEditLocation,
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, 36),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    child: const Text('修改位置'),
                  ),
                ],
              )
            else if (widget.signedIn)
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '未设置所在城市，设置后可筛选同城服务',
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: widget.onEditLocation,
                    child: const Text('去设置'),
                  ),
                ],
              )
            else
              Text(
                '登录并在「我的 - 编辑资料」中设置所在城市后，可筛选同城服务。',
                style: TextStyle(
                  color: scheme.onSurfaceVariant,
                  fontSize: 13,
                  height: 1.45,
                ),
              ),
            const SizedBox(height: CoslinkSpace.xl),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _reset,
                    child: const Text('重置'),
                  ),
                ),
                const SizedBox(width: CoslinkSpace.md),
                Expanded(
                  flex: 2,
                  child: FilledButton(
                    onPressed: _apply,
                    child: const Text('应用筛选'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterLabel extends StatelessWidget {
  const _FilterLabel({required this.label, required this.scheme});

  final String label;
  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: TextStyle(
        color: scheme.onSurfaceVariant,
        fontSize: 12,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.6,
      ),
    );
  }
}

/// 装裱像框式漫展板块：复用漫展封面与标签，并统一采用 GalleryFrame 边界。
class _ExhibitionFrameCard extends StatelessWidget {
  const _ExhibitionFrameCard({required this.item, required this.onTap});

  final Exhibition item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final start = item.startAt?.toLocal();
    final favorited = item.favorited;
    return GalleryFrame(
      key: Key('service-exhibition-card-${item.id}'),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
            child: Stack(
              children: [
                ExhibitionCoverVisual(
                  item: item,
                  height: 128,
                  borderRadius: BorderRadius.circular(10),
                ),
                Positioned(
                  left: 8,
                  top: 8,
                  child: Container(
                    width: 46,
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    decoration: BoxDecoration(
                      color: scheme.primary,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          start == null ? '待定' : '${start.month}月',
                          style: TextStyle(
                            color: scheme.onPrimary.withAlpha(205),
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            height: 1.1,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          start == null ? '--' : twoDigits(start.day),
                          style: TextStyle(
                            color: scheme.onPrimary,
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            height: 1.05,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  right: 8,
                  top: 8,
                  child: ExhibitionSourceTag(
                    sourceType: item.sourceType,
                    label: item.sourceLabel,
                    compact: true,
                  ),
                ),
                Positioned(
                  left: 8,
                  bottom: 8,
                  child: ExhibitionPhaseTag(phase: item.phase, compact: true),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title.isEmpty ? '未命名漫展' : item.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontSize: 16.5,
                    fontWeight: FontWeight.w700,
                    height: 1.3,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(
                      Icons.place_outlined,
                      size: 14,
                      color: scheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        item.locationLabel.isEmpty ? '地点待定' : item.locationLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Icon(
                      Icons.event_outlined,
                      size: 14,
                      color: scheme.primary,
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        item.dateRangeLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: scheme.onSurface,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Divider(
            height: 1,
            thickness: 1,
            color: scheme.outline.withValues(alpha: 0.7),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 9, 10, 9),
            child: Row(
              children: [
                ExhibitionStateTag(
                  state: item.state,
                  label: item.stateLabel,
                  compact: true,
                ),
                const SizedBox(width: 8),
                Icon(
                  favorited
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  size: 14,
                  color: favorited ? scheme.primary : scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 4),
                Text(
                  item.favoriteCount > 0 ? '${item.favoriteCount} 人收藏' : '暂无收藏',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Spacer(),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: scheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 装裱像框式服务板块：与社区帖子统一采用外框 + 5px 衬边 + 同心内框。
class _ServiceCard extends StatelessWidget {
  const _ServiceCard({required this.item, required this.onTap});

  final ServiceCardItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bodyColor = scheme.brightness == Brightness.dark
        ? CoslinkColors.darkBody
        : CoslinkColors.body;
    final meta = [
      item.categoryName,
      serviceModeLabel(item.serviceMode),
      item.city,
    ].where((part) => part.trim().isNotEmpty).join('  ·  ');

    return GalleryFrame(
      key: Key('service-card-${item.id}'),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Expanded(
                      child: Text(
                        item.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: scheme.onSurface,
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          height: 1.32,
                          letterSpacing: -0.25,
                        ),
                      ),
                    ),
                    const SizedBox(width: CoslinkSpace.md),
                    Text(
                      item.quote,
                      style: TextStyle(
                        color: scheme.primary,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ],
                ),
                if (meta.isNotEmpty) ...[
                  const SizedBox(height: CoslinkSpace.xs + 2),
                  Text(
                    meta,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      height: 1.35,
                    ),
                  ),
                ],
                const SizedBox(height: CoslinkSpace.sm),
                Text(
                  item.description.trim().isEmpty
                      ? '创作者暂未填写服务说明'
                      : item.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: bodyColor,
                    fontSize: 13.5,
                    height: 1.55,
                  ),
                ),
              ],
            ),
          ),
          Divider(
            height: 1,
            thickness: 1,
            color: scheme.outline.withValues(alpha: 0.7),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
            child: Row(
              children: [
                AuthorAvatar(name: item.displayName, size: 26),
                const SizedBox(width: CoslinkSpace.sm),
                Expanded(
                  child: Text(
                    '${item.displayName}  ·  ${creatorRoleLabel(item.creatorType)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: scheme.onSurface,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: CoslinkSpace.sm),
                if (item.reviewCount > 0) ...[
                  RatingStars(rating: item.ratingAverage, size: 13),
                  const SizedBox(width: 4),
                  Text(
                    '${item.ratingAverage?.toStringAsFixed(1) ?? '—'} 分 · ${item.reviewCount} 条',
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ] else
                  Text(
                    '暂无评价',
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 11.5,
                    ),
                  ),
                const SizedBox(width: 2),
                Icon(
                  Icons.chevron_right_rounded,
                  color: scheme.onSurfaceVariant,
                  size: 18,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
