import '../../core/auth/auth_repository.dart';
import '../../core/utils/json_utils.dart';
import 'booking_models.dart';

/// 预约仓库：列表 / 详情 / 创建 / 状态流转（均需登录态）。
class BookingRepository {
  BookingRepository(this._auth);

  final AuthRepository _auth;

  Future<BookingPage> list({
    required String role,
    String status = '',
    int page = 1,
  }) async {
    final query = <String, String>{
      'role': role,
      'page': '$page',
      if (status.isNotEmpty) 'status': status,
    };
    final data = await _auth.authorized('bookings', query: query);
    return BookingPage(
      total: asInt(data['total']),
      items: asJsonList(data['items'])
          .map(BookingListItem.fromJson)
          .toList(growable: false),
    );
  }

  Future<BookingDetail> detail(int id) async {
    final data = await _auth.authorized('bookings/$id');
    return BookingDetail.fromJson(data);
  }

  Future<BookingDetail> create({
    required int serviceId,
    required int packageId,
    required int scheduleId,
    required String contactName,
    required String contactPhone,
    String note = '',
    required String idempotencyKey,
  }) async {
    final data = await _auth.authorized(
      'bookings',
      method: 'POST',
      body: <String, dynamic>{
        'service_id': serviceId,
        'package_id': packageId,
        'schedule_id': scheduleId,
        'contact_name': contactName.trim(),
        'contact_phone': contactPhone.trim(),
        'customer_note': note.trim(),
      },
      headers: <String, String>{'Idempotency-Key': idempotencyKey},
    );
    return BookingDetail.fromJson(data);
  }

  Future<BookingDetail> transition(
    int id,
    String action,
    String reason,
    String idempotencyKey,
  ) async {
    final trimmed = reason.trim();
    final data = await _auth.authorized(
      'bookings/$id/$action',
      method: 'POST',
      body: trimmed.isNotEmpty
          ? <String, dynamic>{'reason': trimmed}
          : <String, dynamic>{},
      headers: <String, String>{'Idempotency-Key': idempotencyKey},
    );
    return BookingDetail.fromJson(data);
  }
}
