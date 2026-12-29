import '../../core/auth/auth_repository.dart';

import '../bookings/booking_models.dart';

/// 预约评价仓库：客户提交已完成预约的评价（幂等键 + 返回更新后的预约详情）。
/// 公开评价列表与创作者收到的评价分别由 MarketRepository、CreatorRepository 提供。
class ReviewRepository {
  ReviewRepository(this._auth);

  final AuthRepository _auth;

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
