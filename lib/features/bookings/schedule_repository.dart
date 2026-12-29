import '../../core/api/api_client.dart';
import '../../core/auth/auth_repository.dart';
import '../../core/utils/json_utils.dart';
import 'booking_models.dart';

/// 档期仓库：公开可约档期、创作者自己的档期管理。
class ScheduleRepository {
  ScheduleRepository(this._auth);

  final AuthRepository _auth;

  /// 公开读：指定创作者主页下未来且未被占用的档期（匿名即可访问，不携带令牌）。
  Future<List<ScheduleSlot>> publicSlots(
    int profileId, {
    int? serviceId,
  }) async {
    final envelope = await _auth.transport.request(
      'GET',
      'creators/$profileId/schedules',
      query: serviceId == null
          ? null
          : <String, String>{'service_id': '$serviceId'},
    );
    final data = dataOf(envelope);
    return asJsonList(data['items'])
        .map(ScheduleSlot.fromJson)
        .toList(growable: false);
  }

  Future<List<OwnedSchedule>> mine() async {
    final data = await _auth.authorized('schedules/mine');
    return asJsonList(data['items'])
        .map(OwnedSchedule.fromJson)
        .toList(growable: false);
  }

  Future<OwnedSchedule> create({
    required String startAt,
    required String endAt,
    String remark = '',
    int? serviceId,
  }) async {
    final data = await _auth.authorized(
      'schedules',
      method: 'POST',
      body: <String, dynamic>{
        'start_at': startAt,
        'end_at': endAt,
        'remark': remark.trim(),
        'service_id': ?serviceId,
      },
    );
    return OwnedSchedule.fromJson(data);
  }

  Future<void> delete(int id) async {
    await _auth.authorized('schedules/$id', method: 'DELETE');
  }
}
