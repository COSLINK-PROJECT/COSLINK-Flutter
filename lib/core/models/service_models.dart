import '../utils/format.dart';
import '../utils/json_utils.dart';

const serviceModes = <String, String>{
  'online': '线上',
  'offline': '线下',
  'flexible': '线上线下均可',
};

String serviceModeLabel(String mode) => serviceModes[mode] ?? mode;

String serviceStatusLabel(String status) {
  switch (status) {
    case 'draft':
      return '草稿';
    case 'pending':
      return '审核中';
    case 'published':
      return '已发布';
    case 'rejected':
      return '已驳回';
    case 'offline':
      return '已下架';
    default:
      return status;
  }
}

class Category {
  const Category({
    required this.code,
    required this.name,
    this.id = 0,
    this.creatorType,
  });

  final String code;
  final String name;
  final int id;
  final String? creatorType;

  factory Category.fromJson(Map<String, dynamic> json) {
    return Category(
      code: asString(json['code']),
      name: asString(json['name']),
      id: asInt(json['id']),
      creatorType: asNullableString(json['creator_type']),
    );
  }
}

class ServicePackage {
  const ServicePackage({
    required this.id,
    required this.name,
    required this.description,
    required this.priceFen,
    required this.durationMinutes,
  });

  final int id;
  final String name;
  final String description;
  final int priceFen;
  final int durationMinutes;

  String get quote => '¥${yuan(priceFen)}';
  String get duration => '$durationMinutes 分钟';

  factory ServicePackage.fromJson(Map<String, dynamic> json) {
    return ServicePackage(
      id: asInt(json['id']),
      name: asString(json['name']),
      description: asString(json['description']),
      priceFen: asInt(json['price_fen']),
      durationMinutes: asInt(json['duration_minutes']),
    );
  }
}

class ServiceCardItem {
  const ServiceCardItem({
    required this.id,
    required this.creatorProfileId,
    required this.creatorType,
    required this.displayName,
    required this.categoryCode,
    required this.categoryName,
    required this.title,
    required this.description,
    required this.city,
    this.area = '',
    required this.serviceMode,
    required this.priceFen,
    this.ratingAverage,
    this.reviewCount = 0,
    required this.hasCover,
    required this.createdAt,
  });

  final int id;
  final int creatorProfileId;
  final String creatorType;
  final String displayName;
  final String categoryCode;
  final String categoryName;
  final String title;
  final String description;
  final String city;
  final String area;
  final String serviceMode;
  final int priceFen;
  final bool hasCover;
  final double? ratingAverage;
  final int reviewCount;
  final String createdAt;

  String get quote => '¥${yuan(priceFen)} 起';

  factory ServiceCardItem.fromJson(Map<String, dynamic> json) {
    return ServiceCardItem(
      id: asInt(json['id']),
      creatorProfileId: asInt(json['creator_profile_id']),
      creatorType: asString(json['creator_type']),
      displayName: asString(json['display_name']),
      categoryCode: asString(json['category_code']),
      categoryName: asString(json['category_name']),
      title: asString(json['title']),
      description: asString(json['description']),
      city: asString(json['city']),
      area: asString(json['service_area']),
      serviceMode: asString(json['service_mode']),
      priceFen: asInt(json['price_fen']),
      hasCover: asBool(json['has_cover']),
      ratingAverage: asNullableDouble(json['rating_average']),
      reviewCount: asInt(json['review_count']),
      createdAt: asString(json['created_at']),
    );
  }
}

class CasePhoto {
  CasePhoto.fromJson(Map<String, dynamic> json)
    : id = asInt(json['id']),
      image = asString(json['image']);
  final int id;
  final String image;
}

class ServiceDetail {
  final List<CasePhoto> images;
  const ServiceDetail({
    this.images = const [],
    required this.id,
    required this.creatorProfileId,
    required this.creatorUserId,
    required this.creatorType,
    required this.displayName,
    required this.creatorCity,
    required this.categoryCode,
    required this.categoryName,
    required this.title,
    required this.description,
    required this.city,
    this.area = '',
    required this.serviceMode,
    required this.cover,
    required this.packages,
    this.ratingAverage,
    this.reviewCount = 0,
    required this.createdAt,
  });

  final int id;
  final int creatorProfileId;
  final int creatorUserId;
  final String creatorType;
  final String displayName;
  final String creatorCity;
  final String categoryCode;
  final String categoryName;
  final String title;
  final String description;
  final String city;
  final String area;
  final String serviceMode;

  /// data:image/jpeg;base64,... 或 null。
  final String? cover;
  final List<ServicePackage> packages;
  final double? ratingAverage;
  final int reviewCount;
  final String createdAt;

  String get quote {
    if (packages.isEmpty) return '价格面议';
    final min = packages.map((p) => p.priceFen).reduce((a, b) => a < b ? a : b);
    return '¥${yuan(min)} 起';
  }

  factory ServiceDetail.fromJson(Map<String, dynamic> json) {
    return ServiceDetail(
      images: asJsonList(json['images']).map(CasePhoto.fromJson).toList(),
      id: asInt(json['id']),
      creatorProfileId: asInt(json['creator_profile_id']),
      creatorUserId: asInt(json['creator_user_id']),
      creatorType: asString(json['creator_type']),
      displayName: asString(json['display_name']),
      creatorCity: asString(json['creator_city']),
      categoryCode: asString(json['category_code']),
      categoryName: asString(json['category_name']),
      title: asString(json['title']),
      description: asString(json['description']),
      city: asString(json['city']),
      area: asString(json['service_area']),
      serviceMode: asString(json['service_mode']),
      cover: asNullableString(json['cover']),
      packages: asJsonList(json['packages'])
          .map(ServicePackage.fromJson)
          .toList(growable: false),
      ratingAverage: asNullableDouble(json['rating_average']),
      reviewCount: asInt(json['review_count']),
      createdAt: asString(json['created_at']),
    );
  }
}

class ServiceReview {
  const ServiceReview({
    required this.id,
    required this.rating,
    required this.content,
    required this.packageName,
    required this.authorId,
    required this.authorNickname,
    required this.isMine,
    required this.createdAt,
  });

  final int id;
  final int rating;
  final String content;
  final String packageName;
  final int authorId;
  final String authorNickname;
  final bool isMine;
  final String createdAt;

  factory ServiceReview.fromJson(Map<String, dynamic> json) {
    final author = asJsonMap(json['author']);
    return ServiceReview(
      id: asInt(json['id']),
      rating: asInt(json['rating']),
      content: asString(json['content']),
      packageName: asString(json['package_name']),
      authorId: asInt(author['id']),
      authorNickname: asString(author['nickname']),
      isMine: asBool(json['is_mine']),
      createdAt: asString(json['created_at']),
    );
  }
}

class ServiceReviewPage {
  const ServiceReviewPage({
    required this.total,
    required this.count,
    required this.average,
    required this.distribution,
    required this.items,
  });

  final int total;
  final int count;
  final double? average;
  final Map<int, int> distribution;
  final List<ServiceReview> items;

  factory ServiceReviewPage.fromJson(Map<String, dynamic> json) {
    final raw = asJsonMap(json['distribution']);
    final distribution = <int, int>{};
    for (final entry in raw.entries) {
      final key = int.tryParse(entry.key);
      if (key != null) distribution[key] = asInt(entry.value);
    }
    return ServiceReviewPage(
      total: asInt(json['total']),
      count: asInt(json['count']),
      average: asNullableDouble(json['average']),
      distribution: distribution,
      items: asJsonList(json['items'])
          .map(ServiceReview.fromJson)
          .toList(growable: false),
    );
  }
}

class OwnedService {
  const OwnedService({
    required this.id,
    required this.creatorProfileId,
    required this.creatorType,
    required this.categoryId,
    required this.categoryCode,
    required this.categoryName,
    required this.title,
    required this.description,
    required this.city,
    this.area = '',
    required this.serviceMode,
    required this.status,
    required this.reviewReason,
    required this.cover,
    required this.packages,
    required this.activeBookings,
    required this.createdAt,
    required this.updatedAt,
  });

  final int id;
  final int creatorProfileId;
  final String creatorType;
  final int categoryId;
  final String categoryCode;
  final String categoryName;
  final String title;
  final String description;
  final String city;
  final String area;
  final String serviceMode;
  final String status;
  final String reviewReason;
  final String? cover;
  final List<ServicePackage> packages;
  final int activeBookings;
  final String createdAt;
  final String updatedAt;

  String get statusLabel => serviceStatusLabel(status);
  bool get editable => status != 'pending';
  bool get submittable =>
      const {'draft', 'rejected', 'offline'}.contains(status);
  bool get coverEditable =>
      const {'draft', 'rejected', 'offline'}.contains(status);

  String get quote {
    if (packages.isEmpty) return '未配置套餐';
    final min = packages.map((p) => p.priceFen).reduce((a, b) => a < b ? a : b);
    return '¥${yuan(min)} 起';
  }

  factory OwnedService.fromJson(Map<String, dynamic> json) {
    return OwnedService(
      id: asInt(json['id']),
      creatorProfileId: asInt(json['creator_profile_id']),
      creatorType: asString(json['creator_type']),
      categoryId: asInt(json['category_id']),
      categoryCode: asString(json['category_code']),
      categoryName: asString(json['category_name']),
      title: asString(json['title']),
      description: asString(json['description']),
      city: asString(json['city']),
      area: asString(json['service_area']),
      serviceMode: asString(json['service_mode']),
      status: asString(json['status']),
      reviewReason: asString(json['review_reason']),
      cover: asNullableString(json['cover']),
      packages: asJsonList(json['packages'])
          .map(ServicePackage.fromJson)
          .toList(growable: false),
      activeBookings: asInt(json['active_bookings']),
      createdAt: asString(json['created_at']),
      updatedAt: asString(json['updated_at']),
    );
  }
}
