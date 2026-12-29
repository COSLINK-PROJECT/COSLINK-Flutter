import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/models/product_models.dart';
import '../../shared/widgets/detail_scaffold.dart';
import 'product_detail_screen.dart';
import 'product_widgets.dart';

class FavoriteProductsScreen extends StatefulWidget {
  const FavoriteProductsScreen({super.key});
  @override
  State<FavoriteProductsScreen> createState() => _FavoritesState();
}

class _FavoritesState extends ProductState<FavoriteProductsScreen> {
  ProductPage? _result;
  String? _error;
  int _page = 1;
  @override
  void identityChanged() {
    _result = null;
    if (signedIn && !restoring) _load(1);
  }

  Future<void> _load(int page) async {
    if (!signedIn || restoring) return;
    final token = ++generation;
    setState(() {
      _page = page;
      _result = null;
      _error = null;
    });
    try {
      var result = await repo.favorites(page: page);
      if (!current(token)) return;
      if (result.items.isEmpty && page > 1) result = await repo.favorites();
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

  Future<void> _open(int id) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ProductDetailScreen(productId: id),
      ),
    );
    if (mounted) await _load(_page);
  }

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: '我的收藏',
    onRefresh: () => _load(_page),
    children: protectedBody(
      '登录后即可查看收藏的商品。',
      () => productResults(
        context,
        _result,
        _error,
        (page) => _load(_error == null ? page : _page),
        _open,
        favorites: true,
      ),
    ),
  );
}
