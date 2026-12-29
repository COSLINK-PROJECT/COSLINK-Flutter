import '../utils/format.dart';
import '../utils/json_utils.dart';

export '../utils/format.dart' show priceFenFromInput;

/// 创作者六种身份，键与 PHP `creator_type` 枚举逐字一致。
const creatorIdentities = <String, String>{
  'makeup_artist': '妆娘',
  'wig_stylist': '毛娘',
  'photographer': '摄影师',
  'costume_provider': '服装提供者',
  'prop_provider': '道具提供者',
  'other': '其他创作者',
};

String creatorRoleLabel(String type) => creatorIdentities[type] ?? '创作者';

class Creator {
  const Creator({
    required this.id,
    required this.type,
    required this.name,
    required this.city,
    required this.bio,
    required this.title,
    required this.priceFen,
    this.ratingAverage,
    this.reviewCount = 0,
    this.personalCity = '',
  });

  final int id;
  final String type;
  final String name;
  final String city;
  final String bio;
  final String title;
  final int? priceFen;
  final double? ratingAverage;
  final int reviewCount;

  /// 用户在隐私设置中选择公开的个人所在城市；未公开时为空串。
  final String personalCity;

  String get role => creatorIdentities[type] ?? '创作者';

  String get amount => priceFen == null ? '' : yuan(priceFen!);

  String get quote => priceFen == null ? '价格面议' : '¥$amount 起';

  factory Creator.fromJson(Map<String, dynamic> json) {
    return Creator(
      id: asInt(json['id']),
      type: asString(json['creator_type']),
      name: asString(json['display_name']),
      city: asString(json['service_city']),
      bio: asString(json['introduction']),
      title: asString(json['service_title']),
      priceFen: asNullableInt(json['price_fen']),
      ratingAverage: asNullableDouble(json['rating_average']),
      reviewCount: asInt(json['review_count']),
      personalCity: asString(json['city']),
    );
  }
}

class ApplicationRecord {
  const ApplicationRecord({
    required this.creator,
    required this.status,
    required this.reason,
    required this.date,
  });

  final Creator creator;
  final String status;
  final String reason;

  /// `created_at` 的前 10 位（yyyy-MM-dd）。
  final String date;

  bool get rejected => status == 'rejected';
  bool get approved => status == 'approved';

  String get statusLabel {
    switch (status) {
      case 'approved':
        return '已通过';
      case 'rejected':
        return '已驳回';
      default:
        return '待审核';
    }
  }

  factory ApplicationRecord.fromJson(Map<String, dynamic> json) {
    final createdAt = asString(json['created_at']);
    return ApplicationRecord(
      creator: Creator.fromJson(json),
      status: asString(json['status']),
      reason: asString(json['review_reason']),
      date: createdAt.length >= 10 ? createdAt.substring(0, 10) : createdAt,
    );
  }
}

class CreatorPage {
  const CreatorPage({required this.total, required this.items});
  final int total;
  final List<Creator> items;
}

class CreatorReview {
  const CreatorReview({
    required this.id,
    required this.rating,
    required this.content,
    required this.status,
    required this.hiddenReason,
    required this.serviceId,
    required this.serviceTitle,
    required this.packageName,
    required this.authorNickname,
    required this.createdAt,
  });

  final int id;
  final int rating;
  final String content;
  final String status;
  final String hiddenReason;
  final int serviceId;
  final String serviceTitle;
  final String packageName;
  final String authorNickname;
  final String createdAt;

  bool get hidden => status == 'hidden';

  factory CreatorReview.fromJson(Map<String, dynamic> json) {
    final author = asJsonMap(json['author']);
    return CreatorReview(
      id: asInt(json['id']),
      rating: asInt(json['rating']),
      content: asString(json['content']),
      status: asString(json['status']),
      hiddenReason: asString(json['hidden_reason']),
      serviceId: asInt(json['service_id']),
      serviceTitle: asString(json['service_title']),
      packageName: asString(json['package_name']),
      authorNickname: asString(author['nickname']),
      createdAt: asString(json['created_at']),
    );
  }
}

class CreatorReviewPage {
  const CreatorReviewPage({
    required this.total,
    required this.count,
    required this.average,
    required this.items,
  });

  final int total;
  final int count;
  final double? average;
  final List<CreatorReview> items;

  factory CreatorReviewPage.fromJson(Map<String, dynamic> json) {
    return CreatorReviewPage(
      total: asInt(json['total']),
      count: asInt(json['count']),
      average: asNullableDouble(json['average']),
      items: asJsonList(json['items'])
          .map(CreatorReview.fromJson)
          .toList(growable: false),
    );
  }
}

class CreatorHistory {
  const CreatorHistory({this.records = const [], this.profiles = const []});

  final List<ApplicationRecord> records;
  final List<Creator> profiles;

  /// 待审核 / 已通过的身份不可重复申请。
  Set<String> get occupied => records
      .where((record) => !record.rejected)
      .map((record) => record.creator.type)
      .toSet();

  Creator? profileFor(String type) {
    for (final profile in profiles) {
      if (profile.type == type) return profile;
    }
    return null;
  }
}
