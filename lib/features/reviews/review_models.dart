import '../../core/utils/json_utils.dart';

/// 预约评价展示模型与文案：对应后端 `/bookings/{id}/reviews` 返回的 `review` 字段。
const reviewStatusLabels = <String, String>{
  'published': '公开展示',
  'hidden': '已被隐藏',
};

String reviewStatusLabel(String status) => reviewStatusLabels[status] ?? status;

/// 评分展示：无评分显示「暂无评分」，有评分保留 1 位小数（与后端 `round(avg, 1)` 一致）。
String ratingLabel(double? average) =>
    average == null ? '暂无评分' : average.toStringAsFixed(1);

String reviewCountLabel(int count) => count <= 0 ? '暂无评价' : '$count 条评价';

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
