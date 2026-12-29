import '../../core/auth/auth_repository.dart';

import '../bookings/booking_models.dart';
import 'review_models.dart';

/// 服务评价仓库：公开评价列表、创作者收到的评价、客户提交评价（均与 PHP 评价接口对齐）。
class ReviewRepository {
  ReviewRepository(this._auth);

  final AuthRepository _auth;

  /// GET /creators/me/reviews?page=：当前创作者收到的全部评价（含已隐藏）。
  Future<ReceivedReviewPage> receivedReviews({int page = 1}) async {
    final data = await _auth.authorized(
      'creators/me/reviews',
      query: <String, String>{'page': '$page'},
    );
    return ReceivedReviewPage.fromJson(data);
  }

  /// POST /bookings/{id}/reviews：客户对已完成预约提交 1–5 星评价；
  /// 携带幂等键，成功返回更新后的预约详情（含 `review` 与 `can_review:false`）。
  Future<BookingDetail> submit(
    int bookingId, {
    required int rating,
    required String content,
    required String idempotencyKey,
  }) async {
    final data = await _auth.authorized(
      'bookings/$bookingId/reviews',
      method: 'POST',
      body: <String, dynamic>{'rating': rating, 'content': content.trim()},
      headers: <String, String>{'Idempotency-Key': idempotencyKey},
    );
    return BookingDetail.fromJson(data);
  }
}
