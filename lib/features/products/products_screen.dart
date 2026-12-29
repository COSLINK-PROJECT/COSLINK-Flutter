import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/models/product_models.dart';
import '../../core/utils/format.dart';
import '../../shared/widgets/detail_scaffold.dart';
import 'product_repository.dart';
import 'product_widgets.dart';
import 'product_detail_screen.dart';
import 'product_edit_screen.dart';
import 'my_products_screen.dart';
import 'favorite_products_screen.dart';

class ProductsScreen extends StatefulWidget {
  const ProductsScreen({super.key});
  @override
  State<ProductsScreen> createState() => _ProductsState();
}

class _ProductsState extends ProductState<ProductsScreen> {
  final _city = TextEditingController(),
      _keyword = TextEditingController(),
      _min = TextEditingController(),
      _max = TextEditingController();
  String _category = '', _trade = '', _sort = 'latest';
  List<ProductCategory> _categories = [];
  ProductQuery _query = const ProductQuery();
  ProductPage? _result;
  String? _error, _validation;
  int _page = 1;
  @override
  void dispose() {
    for (final c in [_city, _keyword, _min, _max]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  void identityChanged() {
    if (!restoring) _load(_page);
  }

  Future<void> _load(int page) async {
    if (restoring) return;
    final token = ++generation;
    setState(() {
      _result = null;
      _error = null;
      _page = page;
    });
    try {
      final categories = await repo.categories();
      if (!current(token)) return;
      _categories = categories;
      var result = await repo.list(query: _query, page: page);
      if (!current(token)) return;
      if (page > 1 && result.items.isEmpty) {
        result = await repo.list(query: _query);
      }
      if (current(token)) {
        setState(() {
          _result = result;
          _page = result.page;
        });
      }
    } catch (e) {
      if (current(token)) setState(() => _error = failureMessage(e));
    }
  }

  Future<void> _open(Widget screen) async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => screen));
    if (mounted) await _load(_page);
  }

  void _apply() {
    FocusManager.instance.primaryFocus?.unfocus();
    final min = priceFenFromInput(_min.text),
        max = priceFenFromInput(_max.text);
    if ((_min.text.trim().isNotEmpty && min == null) ||
        (_max.text.trim().isNotEmpty && max == null)) {
      setState(() => _validation = '价格应为 0–999999.99 元，最多两位小数');
      return;
    }
    if (min != null && max != null && min > max) {
      setState(() => _validation = '最低价不能高于最高价');
      return;
    }
    _validation = null;
    _query = ProductQuery(
      category: _category,
      tradeType: _trade,
      sort: _sort,
      city: _city.text,
      keyword: _keyword.text,
      minPriceFen: min,
      maxPriceFen: max,
    );
    _load(1);
  }

  void _reset() {
    for (final c in [_city, _keyword, _min, _max]) {
      c.clear();
    }
    _category = _trade = '';
    _sort = 'latest';
    _apply();
  }

  Widget _chips(
    Map<String, String> options,
    String selected,
    ValueChanged<String> select,
  ) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        for (final entry in options.entries)
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: ChoiceChip(
              label: Text(entry.value),
              selected: entry.key == selected,
              onSelected: (_) {
                select(entry.key);
                _apply();
              },
            ),
          ),
      ],
    ),
  );
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DetailScaffold(
      title: '商品市场',
      onRefresh: () => _load(_page),
      children: [
        BrandHeroCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '为下一次出角添置装备',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 6),
              const Text(
                '假发、服装、道具与配件，交易细节请通过站内私信商议。',
                style: TextStyle(fontSize: 13, height: 1.5),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 4,
                children: [
                  FilledButton(
                    onPressed: () => _open(const ProductEditScreen()),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFE4F2E1),
                      foregroundColor: const Color(0xFF173C34),
                    ),
                    child: const Text('发布商品'),
                  ),
                  for (final entry in const {
                    '我的商品': MyProductsScreen(),
                    '我的收藏': FavoriteProductsScreen(),
                  }.entries)
                    TextButton(
                      onPressed: () => _open(entry.value),
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.white,
                      ),
                      child: Text(entry.key),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        ProductPanel(
          children: [
            const Text('商品分类'),
            _chips(
              {'': '全部', for (final c in _categories) c.code: c.name},
              _category,
              (v) => _category = v,
            ),
            const Text('交易方式'),
            _chips({'': '全部', ...productTradeTypes}, _trade, (v) => _trade = v),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: AppTextField(
                    label: '关键词',
                    controller: _keyword,
                    maxLength: 50,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: AppTextField(
                    label: '城市（精确）',
                    controller: _city,
                    maxLength: 100,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: AppTextField(
                    label: '最低价（元）',
                    controller: _min,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: AppTextField(
                    label: '最高价（元）',
                    controller: _max,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                  ),
                ),
              ],
            ),
            _chips(productSorts, _sort, (v) => _sort = v),
            if (_validation != null)
              Text(_validation!, style: TextStyle(color: scheme.error)),
            Row(
              children: [
                TextButton(onPressed: _reset, child: const Text('重置')),
                const Spacer(),
                FilledButton.icon(
                  onPressed: _apply,
                  icon: const Icon(Icons.search_rounded),
                  label: const Text('查询'),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 14),
        ...productResults(
          context,
          _result,
          _error,
          (page) => _load(_error == null ? page : _page),
          (id) => _open(ProductDetailScreen(productId: id)),
          favorites: false,
        ),
      ],
    );
  }
}
