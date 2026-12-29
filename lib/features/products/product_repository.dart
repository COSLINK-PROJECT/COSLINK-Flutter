import 'dart:typed_data';

import '../../core/api/api_client.dart';
import '../../core/auth/auth_repository.dart';
import '../../core/models/product_models.dart';
import '../../core/utils/format.dart';
import '../../core/utils/json_utils.dart';

class ProductQuery {
  const ProductQuery({
    this.category = '',
    this.tradeType = '',
    this.city = '',
    this.keyword = '',
    this.sort = 'latest',
    this.minPriceFen,
    this.maxPriceFen,
  });
  final String category, tradeType, city, keyword, sort;
  final int? minPriceFen, maxPriceFen;
  Map<String, String> parameters(int page) {
    if (codePointLength(keyword.trim()) > 50) {
      throw const ApiException('请检查搜索关键词');
    }
    if (codePointLength(category.trim()) > 50 ||
        codePointLength(city.trim()) > 100 ||
        !productSorts.containsKey(sort)) {
      throw const ApiException('请检查筛选条件');
    }
    if (tradeType.isNotEmpty && !productTradeTypes.containsKey(tradeType)) {
      throw const ApiException('请检查交易方式');
    }
    final min = minPriceFen, max = maxPriceFen;
    if ((min ?? 0) < 0 || (max ?? 0) < 0) throw const ApiException('请检查价格区间');
    if (min != null && max != null && min > max) {
      throw const ApiException('最低价不能高于最高价');
    }
    return {
      'page': '${_positive(page)}',
      'sort': sort,
      if (category.trim().isNotEmpty) 'category': category.trim(),
      if (city.trim().isNotEmpty) 'city': city.trim(),
      if (keyword.trim().isNotEmpty) 'keyword': keyword.trim(),
      if (tradeType.isNotEmpty) 'trade_type': tradeType,
      if (min != null) 'min_price': '$min',
      if (max != null) 'max_price': '$max',
    };
  }
}

int _positive(int n) {
  if (n < 1) throw ArgumentError.value(n);
  return n;
}

class ProductInput {
  const ProductInput({
    required this.categoryId,
    required this.title,
    required this.description,
    required this.tradeType,
    required this.city,
    this.priceFen,
  });
  final int categoryId;
  final String title, description, tradeType, city;
  final int? priceFen;
  Map<String, dynamic> toJson() {
    String text(String input, String label, int max) {
      final value = input.trim();
      if (value.isEmpty || codePointLength(value) > max) {
        throw ApiException('$label需为 1–$max 个字符');
      }
      return value;
    }

    if (categoryId <= 0) throw const ApiException('请选择启用中的商品分类');
    if (!productTradeTypes.containsKey(tradeType)) {
      throw const ApiException('请选择交易方式');
    }
    if ((priceFen ?? 0) < 0 || (priceFen ?? 0) > 99999999) {
      throw const ApiException('价格应为 0–999999.99 元，留空表示面议');
    }
    return {
      'category_id': categoryId,
      'title': text(title, '商品标题', 180),
      'description': text(description, '商品描述', 2000),
      'city': text(city, '城市', 100),
      'trade_type': tradeType,
      'price_fen': priceFen,
    };
  }
}

class ProductRepository {
  ProductRepository(this._auth);
  final AuthRepository _auth;
  Future<List<ProductCategory>> categories() async =>
      asJsonList((await _auth.optional('products/categories'))['items'])
          .map(ProductCategory.fromJson)
          .toList();
  Future<ProductPage> list({
    ProductQuery query = const ProductQuery(),
    int page = 1,
  }) async => ProductPage.fromJson(
    await _auth.optional('products', query: query.parameters(page)),
    page,
  );
  Future<ProductDetail> detail(int id) async =>
      ProductDetail.fromJson(await _auth.optional('products/${_positive(id)}'));
  Future<ProductPage> favorites({int page = 1}) async => ProductPage.fromJson(
    await _auth.authorized(
      'products/favorites/mine',
      query: {'page': '${_positive(page)}'},
    ),
    page,
  );
  Future<FavoriteResult> setFavorite(int id, bool value) async =>
      FavoriteResult.fromJson(
        await _auth.authorized(
          'products/${_positive(id)}/favorite',
          method: value ? 'POST' : 'DELETE',
          body: value ? const {} : null,
        ),
      );
  Future<List<OwnedProduct>> mine() async =>
      asJsonList((await _auth.authorized('products/mine'))['items'])
          .map(OwnedProduct.fromJson)
          .toList();
  Future<int> save(ProductInput input, {int? id}) async {
    final data = await _auth.authorized(
      id == null ? 'products' : 'products/${_positive(id)}',
      method: id == null ? 'POST' : 'PUT',
      body: input.toJson(),
    );
    final saved = asPositiveIntOrNull(data['id']);
    if (saved == null ||
        (id != null && id != saved) ||
        data['status'] != 'draft') {
      throw const ApiException('服务返回的数据异常，请稍后重试');
    }
    return saved;
  }

  Future<void> submit(int id) async {
    await _auth.authorized('products/${_positive(id)}/submit', body: const {});
  }

  Future<void> offline(int id) async {
    await _auth.authorized('products/${_positive(id)}/offline', body: const {});
  }

  Future<void> delete(int id) async {
    final data = await _auth.authorized(
      'products/${_positive(id)}',
      method: 'DELETE',
    );
    if (!asBool(data['deleted'])) throw const ApiException('服务返回的数据异常，请稍后重试');
  }

  Future<List<ProductImage>> uploadImage(int id, Uint8List bytes) async {
    if (bytes.isEmpty || bytes.length > 2 * 1024 * 1024) {
      throw const ApiException('请选择不超过 2 MB 的商品图片');
    }
    final data = await _auth.upload(
      'products/${_positive(id)}/images',
      file: MultipartFile(field: 'image', bytes: bytes),
    );
    return ProductImage.parse(data['images']);
  }

  Future<List<ProductImage>> deleteImage(int id, int imageId) async {
    final data = await _auth.authorized(
      'products/${_positive(id)}/images/${_positive(imageId)}',
      method: 'DELETE',
    );
    return ProductImage.parse(data['images']);
  }
}
