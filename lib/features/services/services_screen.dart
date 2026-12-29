import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/models/creator_models.dart';
import '../../core/models/service_models.dart';
import '../../core/state/app_scope.dart';
import '../../shared/widgets/detail_scaffold.dart';
import '../../shared/widgets/state_views.dart';
import 'favorites.dart';
import 'market_repository.dart';
import 'rating.dart';
import '../creators/creator_search_screen.dart';
import 'service_detail_screen.dart';

const _sorts = <String, String>{
  'latest': '最新发布',
  'price_asc': '价格从低到高',
  'price_desc': '价格从高到低',
};

class ServicesScreen extends StatefulWidget {
  const ServicesScreen({super.key});

  @override
  State<ServicesScreen> createState() => _ServicesScreenState();
}

class _ServicesScreenState extends State<ServicesScreen> {
  final TextEditingController _cityQueryController = TextEditingController();
  final TextEditingController _minInputController = TextEditingController();
  final TextEditingController _maxInputController = TextEditingController();

  List<Category>? _categories;
  List<ServiceCardItem> _items = const [];
  int _total = 0;
  String _category = '';
  String _sort = 'latest';
  String _city = '';
  int? _minFen;
  int? _maxFen;
  int _page = 1;
  bool _loading = true;
  String? _error;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  @override
  void dispose() {
    _cityQueryController.dispose();
    _minInputController.dispose();
    _maxInputController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final generation = ++_generation;
    final repo = MarketRepository(context.auth.repository);
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final options = await repo.categories();
      if (!mounted || generation != _generation) return;
      var selected = _category;
      if (selected.isNotEmpty &&
          options.every((option) => option.code != selected)) {
        selected = '';
      }
      final targetPage = selected == _category ? _page : 1;
      final page = await repo.listServices(
        category: selected,
        city: _city,
        sort: _sort,
        minPriceFen: _minFen,
        maxPriceFen: _maxFen,
        page: targetPage,
      );
      if (!mounted || generation != _generation) return;
      setState(() {
        _categories = options;
        _category = selected;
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

  void _selectCategory(String code) {
    if (_category == code && _page == 1) return;
    setState(() {
      _category = code;
      _page = 1;
    });
    _load();
  }

  void _selectSort(String key) {
    if (_sort == key && _page == 1) return;
    setState(() {
      _sort = key;
      _page = 1;
    });
    _load();
  }

  int? _fenFromYuanDigits(String text) {
    final value = int.tryParse(text.trim());
    return value == null ? null : value * 100;
  }

  void _applyQuery() {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _city = _cityQueryController.text.trim();
      _minFen = _fenFromYuanDigits(_minInputController.text);
      _maxFen = _fenFromYuanDigits(_maxInputController.text);
      _page = 1;
    });
    _load();
  }

  void _resetFilters() {
    _cityQueryController.clear();
    _minInputController.clear();
    _maxInputController.clear();
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _category = '';
      _sort = 'latest';
      _city = '';
      _minFen = null;
      _maxFen = null;
      _page = 1;
    });
    _load();
  }

  void _goPage(int page) {
    if (page < 1 || page == _page) return;
    setState(() => _page = page);
    _load();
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

  Future<void> _openDetail(int serviceId) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ServiceDetailScreen(serviceId: serviceId),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final categories = _categories ?? const <Category>[];
    final showPager = _page > 1 || _total > 20;
    return CoslinkPage(
      title: '服务',
      subtitle: '找到合适的创作伙伴',
      trailing: PillTag(
        label: '服务市场',
        icon: Icons.storefront_rounded,
        background: scheme.secondaryContainer,
        foreground: scheme.onSecondaryContainer,
      ),
      onRefresh: _load,
      children: [
        const SizedBox(height: 16),
        const _MarketHero(),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const CreatorSearchScreen(),
                ),
              ),
              icon: const Icon(Icons.people_alt_outlined),
              label: const Text('找创作者'),
            ),
            if (context.auth.state.signedIn)
              OutlinedButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const FavoritesScreen(),
                  ),
                ),
                icon: const Icon(Icons.favorite_border),
                label: const Text('收藏的服务'),
              ),
          ],
        ),
        const SizedBox(height: 16),
        _buildFilters(scheme, categories),
        const SizedBox(height: 16),
        if (_error != null)
          ErrorStateCard(message: _error!, onRetry: _load)
        else if (_loading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: LinearProgressIndicator(),
          )
        else ...[
          Text(
            '${_city.isEmpty ? '全部城市' : _city}  ·  共 $_total 项服务',
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          if (_items.isEmpty) ...[
            EmptyStateCard(
              icon: Icons.search_off_rounded,
              title: '暂时没有匹配的服务',
              message: '换一个城市、分类或价格范围再试试。',
            ),
            Center(
              child: TextButton(
                onPressed: _resetFilters,
                child: const Text('查看全部服务'),
              ),
            ),
          ] else
            for (final item in _items)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _ServiceCard(
                  item: item,
                  onTap: () => _openDetail(item.id),
                ),
              ),
          if (showPager) ...[const SizedBox(height: 4), _buildPager(scheme)],
        ],
      ],
    );
  }

  Widget _buildFilters(ColorScheme scheme, List<Category> categories) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: scheme.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _FilterLabel(label: '服务分类', scheme: scheme),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilterChip(
                label: const Text('全部'),
                selected: _category.isEmpty,
                onSelected: (_) => _selectCategory(''),
              ),
              for (final option in categories)
                FilterChip(
                  label: Text(option.name),
                  selected: _category == option.code,
                  onSelected: (_) => _selectCategory(option.code),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: AppTextField(
                  label: '城市（留空不限）',
                  controller: _cityQueryController,
                  maxLength: 100,
                  textInputAction: TextInputAction.search,
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _applyQuery,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(64, 48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Text('查询'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: AppTextField(
                  label: '最低价（元）',
                  controller: _minInputController,
                  maxLength: 7,
                  keyboardType: TextInputType.number,
                  onChanged: (value) =>
                      _onPriceInputChanged(_minInputController, value),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: AppTextField(
                  label: '最高价（元）',
                  controller: _maxInputController,
                  maxLength: 7,
                  keyboardType: TextInputType.number,
                  onChanged: (value) =>
                      _onPriceInputChanged(_maxInputController, value),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _FilterLabel(label: '排序', scheme: scheme),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final entry in _sorts.entries)
                ChoiceChip(
                  label: Text(entry.value),
                  selected: _sort == entry.key,
                  onSelected: (_) => _selectSort(entry.key),
                ),
            ],
          ),
        ],
      ),
    );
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
                fontSize: 13,
                fontWeight: FontWeight.w600,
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

class _FilterLabel extends StatelessWidget {
  const _FilterLabel({required this.label, required this.scheme});

  final String label;
  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: TextStyle(
        color: scheme.onSurface,
        fontSize: 13.5,
        fontWeight: FontWeight.w800,
      ),
    );
  }
}

class _MarketHero extends StatelessWidget {
  const _MarketHero();

  @override
  Widget build(BuildContext context) {
    return const BrandHeroCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PillTag(
            label: 'CREATIVE MARKET',
            icon: Icons.auto_awesome_rounded,
            background: Color(0x33FFFFFF),
            foreground: Color(0xFFE2F2EA),
          ),
          SizedBox(height: 12),
          Text(
            '创作服务市场',
            style: TextStyle(
              color: Color(0xFFF1F8ED),
              fontSize: 21,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.4,
            ),
          ),
          SizedBox(height: 7),
          Text(
            '妆造、造型与摄影等服务都在这里，按分类、城市与价格筛选，找到合适的创作伙伴。',
            style: TextStyle(
              color: Color(0xCCF1F8ED),
              fontSize: 12.5,
              height: 1.55,
            ),
          ),
        ],
      ),
    );
  }
}

class _ServiceCard extends StatelessWidget {
  const _ServiceCard({required this.item, required this.onTap});

  final ServiceCardItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: scheme.outline),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      item.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: scheme.onSurface,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        height: 1.25,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    item.quote,
                    style: TextStyle(
                      color: scheme.primary,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                '${item.categoryName}  ·  ${serviceModeLabel(item.serviceMode)}  ·  ${item.city}',
                style: TextStyle(
                  color: scheme.primary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (item.reviewCount > 0) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    RatingStars(rating: item.ratingAverage, size: 14),
                    const SizedBox(width: 6),
                    Text(
                      '${item.ratingAverage?.toStringAsFixed(1) ?? '—'} 分 · ${item.reviewCount} 条评价',
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 10),
              Text(
                item.description.trim().isEmpty
                    ? '创作者暂未填写服务说明'
                    : item.description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: scheme.onSurfaceVariant,
                  fontSize: 13.5,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 12),
              Divider(color: scheme.outline, height: 1),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${item.displayName}  ·  ${creatorRoleLabel(item.creatorType)}',
                      style: TextStyle(
                        color: scheme.onSurface,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: scheme.onSurfaceVariant,
                    size: 22,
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
