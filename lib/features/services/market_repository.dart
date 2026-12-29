import '../../core/api/api_client.dart';
import '../../core/auth/auth_repository.dart';
import '../../core/models/service_models.dart';
import '../../core/utils/json_utils.dart';

/// 服务市场分页结果。
class ServicePage {
  const ServicePage({required this.total, required this.items});

  final int total;
  final List<ServiceCardItem> items;
}

/// 服务市场公开读接口：分类、列表筛选/排序/分页与服务详情。
class MarketRepository {
  MarketRepository(this._auth);

  final AuthRepository _auth;

  Future<List<Category>> categories() async {
    final envelope = await _auth.transport.request(
      'GET',
      'services/categories',
    );
    final data = dataOf(envelope);
    return asJsonList(data['items'])
        .map(Category.fromJson)
        .toList(growable: false);
  }

  Future<ServicePage> listServices({
    String category = '',
    String city = '',
    String sort = 'latest',
    int? minPriceFen,
    int? maxPriceFen,
    int page = 1,
  }) async {
    final query = <String, String>{
      'page': '$page',
      'category': category,
      'city': city.trim(),
      'sort': sort,
      if (minPriceFen != null) 'min_price': '$minPriceFen',
      if (maxPriceFen != null) 'max_price': '$maxPriceFen',
    };
    final envelope = await _auth.transport.request(
      'GET',
      'services',
      query: query,
    );
    final data = dataOf(envelope);
    return ServicePage(
      total: asInt(data['total']),
      items: asJsonList(data['items'])
          .map(ServiceCardItem.fromJson)
          .toList(growable: false),
    );
  }

  Future<bool> favorite(int id, {bool? setTo}) async {
    final data = await _auth.authorized(
      'services/$id/favorite',
      method: setTo == null
          ? 'GET'
          : setTo
          ? 'POST'
          : 'DELETE',
    );
    return asBool(data['favorited']);
  }

  Future<ServicePage> favorites(int page) async {
    final data = await _auth.authorized(
      'services/favorites',
      query: {'page': '$page'},
    );
    return ServicePage(
      total: asInt(data['total']),
      items: asJsonList(data['items']).map(ServiceCardItem.fromJson).toList(),
    );
  }

  Future<ServiceReviewPage> serviceReviews(int id, {int page = 1}) async {
    final data = await _auth.optional(
      'services/$id/reviews',
      query: {'page': '$page'},
    );
    return ServiceReviewPage.fromJson(data);
  }

  Future<ServiceDetail> serviceDetail(int id) async {
    final envelope = await _auth.transport.request('GET', 'services/$id');
    return ServiceDetail.fromJson(dataOf(envelope));
  }
}
