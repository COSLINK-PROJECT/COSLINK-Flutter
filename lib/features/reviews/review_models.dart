import '../../core/models/service_models.dart';
import '../../core/utils/json_utils.dart';

export '../../core/models/service_models.dart'
    show ServiceReview, ServiceReviewPage;

/// 服务评价相关模型：与后端 `/services/{id}/reviews`、`/creators/me/reviews`、
/// `/bookings/{id}/reviews` 的字段逐项对应（金额/时间为服务端格式，展示层负责转换）。
const reviewStatusLabels = <String, String>{
  'published': '公开展示',
  'hidden': '已被隐藏',
};

String reviewStatusLabel(String status) => reviewStatusLabels[status] ?? status;

/// 评分展示：无评分显示「暂无评分」，有评分保留 1 位小数（与后端 `round(avg, 1)` 一致）。
String ratingLabel(double? average) =>
    average == null ? '暂无评分' : average.toStringAsFixed(1);

String reviewCountLabel(int count) => count <= 0 ? '暂无评价' : '$count 条评价';

class ReviewAuthor {
  const ReviewAuthor({required this.id, required this.nickname});

  final int id;
  final String nickname;

  String get displayName => nickname.trim().isEmpty ? '用户' : nickname.trim();

  factory ReviewAuthor.fromJson(Map<String, dynamic> json) {
    return ReviewAuthor(
      id: asInt(json['id']),
      nickname: asString(json['nickname']),
    );
  }
}

/// 公开评价分页的便捷判断与追加（复用 `core/models/service_models.dart` 的 ServiceReview 模型）。
extension ServiceReviewPageX on ServiceReviewPage {
  bool get hasMore => items.length < total;

  int get remaining => (total - items.length).clamp(0, total);

  int countFor(int stars) => distribution[stars] ?? 0;

  /// 追加下一页；汇总值以新页为准（服务端每次返回同一份汇总）。
  ServiceReviewPage appended(ServiceReviewPage next) {
    return ServiceReviewPage(
      total: next.total,
      count: next.count,
      average: next.average,
      distribution: next.distribution,
      items: <ServiceReview>[...items, ...next.items],
    );
  }
}

/// 预约详情中的评价（`review` 字段）：仅预约参与方可见，含隐藏状态与原因。
class BookingReview {
  const BookingReview({
    required this.id,
    required this.rating,
    required this.content,
    required this.status,
    this.hiddenReason,
    required this.createdAt,
    required this.updatedAt,
  });

  final int id;
  final int rating;
  final String content;
  final String status;
  final String? hiddenReason;
  final String createdAt;
  final String updatedAt;

  bool get hidden => status == 'hidden';

  factory BookingReview.fromJson(Map<String, dynamic> json) {
    return BookingReview(
      id: asInt(json['id']),
      rating: asInt(json['rating']),
      content: asString(json['content']),
      status: asString(json['status'], fallback: 'published'),
      hiddenReason: asNullableString(json['hidden_reason']),
      createdAt: asString(json['created_at']),
      updatedAt: asString(json['updated_at']),
    );
  }
}

/// 创作者收到的评价条目：包含已隐藏状态与原因（仅本人可见）。
class ReceivedReview {
  const ReceivedReview({
    required this.id,
    required this.rating,
    required this.content,
    required this.status,
    this.hiddenReason,
    required this.serviceId,
    required this.serviceTitle,
    required this.packageName,
    required this.author,
    required this.createdAt,
    required this.updatedAt,
  });

  final int id;
  final int rating;
  final String content;
  final String status;
  final String? hiddenReason;
  final int serviceId;
  final String serviceTitle;
  final String packageName;
  final ReviewAuthor author;
  final String createdAt;
  final String updatedAt;

  bool get hidden => status == 'hidden';

  factory ReceivedReview.fromJson(Map<String, dynamic> json) {
    return ReceivedReview(
      id: asInt(json['id']),
      rating: asInt(json['rating']),
      content: asString(json['content']),
      status: asString(json['status'], fallback: 'published'),
      hiddenReason: asNullableString(json['hidden_reason']),
      serviceId: asInt(json['service_id']),
      serviceTitle: asString(json['service_title']),
      packageName: asString(json['package_name']),
      author: ReviewAuthor.fromJson(asJsonMap(json['author'])),
      createdAt: asString(json['created_at']),
      updatedAt: asString(json['updated_at']),
    );
  }
}

/// `GET /creators/me/reviews?page=`：全部收到的评价（含隐藏）与公开评分汇总。
class ReceivedReviewPage {
  const ReceivedReviewPage({
    required this.total,
    required this.average,
    required this.count,
    required this.items,
  });

  /// 收到的全部评价数（含已隐藏）。
  final int total;

  /// 公开评价平均分（1 位小数）；无公开评价时为 null。
  final double? average;

  /// 公开评价数（与 `GET /services/{id}/reviews`、创作者主页口径一致）。
  final int count;

  final List<ReceivedReview> items;

  bool get hasMore => items.length < total;

  int get remaining => total - items.length < 0 ? 0 : total - items.length;

  ReceivedReviewPage appended(ReceivedReviewPage next) {
    return ReceivedReviewPage(
      total: next.total,
      average: next.average,
      count: next.count,
      items: <ReceivedReview>[...items, ...next.items],
    );
  }

  factory ReceivedReviewPage.fromJson(Map<String, dynamic> json) {
    return ReceivedReviewPage(
      total: asInt(json['total']),
      average: asNullableDouble(json['average']),
      count: asInt(json['count']),
      items: asJsonList(json['items'])
          .map(ReceivedReview.fromJson)
          .toList(growable: false),
    );
  }
}
