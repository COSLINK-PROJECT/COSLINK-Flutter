import '../utils/format.dart';
import '../utils/json_utils.dart';

const productTradeTypes = {
  'online': '线上沟通',
  'offline': '线下交易',
  'rental': '租赁协商',
  'custom': '定制协商',
};
const productSorts = {
  'latest': '最新发布',
  'price_asc': '价格从低到高',
  'price_desc': '价格从高到低',
};
const maxProductImages = 5;
String productTradeTypeLabel(String type) => productTradeTypes[type] ?? type;
String productStatusLabel(String status) =>
    const {
      'draft': '草稿',
      'pending': '待审核',
      'published': '已发布',
      'rejected': '已驳回',
      'offline': '已下架',
    }[status] ??
    status;
String formatPrice(int? fen) => fen == null ? '面议' : '¥${yuan(fen)}';

class ProductCategory {
  ProductCategory.fromJson(Map<String, dynamic> json)
    : id = asInt(json['id']),
      code = asString(json['code']),
      name = asString(json['name']),
      sortOrder = asInt(json['sort_order']);
  final int id, sortOrder;
  final String code, name;
}

class ProductSeller {
  ProductSeller.fromJson(Map<String, dynamic> json)
    : id = asInt(json['id']),
      nickname = asString(json['nickname']).trim(),
      avatar = asNullableString(json['avatar']),
      city = asString(json['city']),
      bio = asString(json['bio']);
  final int id;
  final String nickname, city, bio;
  final String? avatar;
  String get displayName => nickname.isEmpty ? '用户 $id' : nickname;
}

class ProductImage {
  ProductImage.fromJson(Map<String, dynamic> json)
    : id = asInt(json['id']),
      image = asString(json['image']),
      sortOrder = asInt(json['sort_order']);
  final int id, sortOrder;
  final String image;
  static List<ProductImage> parse(Object? raw) =>
      asJsonList(raw)
          .map(ProductImage.fromJson)
          .where((i) => i.image.isNotEmpty)
          .toList()
        ..sort(
          (a, b) => a.sortOrder == b.sortOrder
              ? a.id.compareTo(b.id)
              : a.sortOrder.compareTo(b.sortOrder),
        );
}

int _count(Object? raw) {
  final n = asInt(raw);
  return n < 0 ? 0 : n;
}

class FavoriteResult {
  FavoriteResult.fromJson(Map<String, dynamic> json)
    : favorited = asBool(json['favorited']),
      favoriteCount = _count(json['favorite_count']);
  final bool favorited;
  final int favoriteCount;
}

/// 列表、公开详情与卖家商品共享展示字段；卖家接口没有 seller。
class ProductCard {
  ProductCard.fromJson(Map<String, dynamic> json)
    : id = asInt(json['id']),
      title = asString(json['title']),
      description = asString(json['description']),
      categoryId = asInt(json['category_id']),
      categoryCode = asString(json['category_code']),
      categoryName = asString(json['category_name']),
      tradeType = asString(json['trade_type']),
      priceFen = asNullableInt(json['price_fen']),
      city = asString(json['city']),
      cover = asNullableString(json['cover']),
      imageCount = _count(json['image_count']),
      seller = ProductSeller.fromJson(asJsonMap(json['seller'])),
      favoriteCount = _count(json['favorite_count']),
      favoritedByMe = asBool(json['favorited_by_me']),
      isMine = asBool(json['is_mine']),
      createdAt = asString(json['created_at']),
      updatedAt = asString(json['updated_at']);
  final int id, categoryId, imageCount, favoriteCount;
  final String title,
      description,
      categoryCode,
      categoryName,
      tradeType,
      city,
      createdAt,
      updatedAt;
  final int? priceFen;
  final String? cover;
  final ProductSeller seller;
  final bool favoritedByMe, isMine;
  String get summary =>
      '$categoryName  ·  ${productTradeTypeLabel(tradeType)}  ·  $city';
}

class ProductDetail extends ProductCard {
  ProductDetail.fromJson(super.json)
    : images = ProductImage.parse(json['images']),
      status = asString(json['status']),
      super.fromJson();
  final List<ProductImage> images;
  final String status;
}

class OwnedProduct extends ProductDetail {
  OwnedProduct.fromJson(super.json)
    : reviewReason = asNullableString(json['review_reason']) ?? '',
      super.fromJson();
  final String reviewReason;
  bool get submittable =>
      const {'draft', 'rejected', 'offline'}.contains(status);
  bool get editable => submittable || status == 'published';
}

class ProductPage {
  ProductPage.fromJson(Map<String, dynamic> json, this.page)
    : total = _count(json['total']),
      items = asJsonList(json['items'])
          .map(ProductCard.fromJson)
          .toList(growable: false);
  final int total, page;
  final List<ProductCard> items;
}
