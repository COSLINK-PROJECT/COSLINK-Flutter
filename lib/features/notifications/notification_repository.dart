import '../../core/auth/auth_repository.dart';
import '../../core/utils/json_utils.dart';
import 'notification_models.dart';

/// 通知仓库：对齐 Android `NotificationRepository` 与 PHP `NotificationController`。
class NotificationRepository {
  NotificationRepository(this._auth);

  final AuthRepository _auth;

  /// GET `notifications?page=`；服务端每页 20 条，按时间倒序。
  Future<NotificationPage> list({int page = 1}) async {
    if (page < 1) {
      throw ArgumentError.value(page, 'page', 'page must be positive');
    }
    final data = await _auth.authorized(
      'notifications',
      query: {'page': '$page'},
    );
    return NotificationPage.fromJson(data);
  }

  /// POST `notifications/read {all: true}`；返回剩余未读数。
  Future<int> readAll() async {
    final data = await _auth.authorized(
      'notifications/read',
      method: 'POST',
      body: const <String, dynamic>{'all': true},
    );
    return asInt(data['unread']);
  }

  /// POST `notifications/read {ids: [...]}`；只接受 1–100 个正整数，返回剩余未读数。
  Future<int> readIds(Iterable<int> ids) async {
    final clean = <int>[];
    final seen = <int>{};
    for (final id in ids) {
      if (seen.add(id)) clean.add(id);
    }
    if (clean.isEmpty || clean.length > 100) {
      throw ArgumentError.value(ids, 'ids', 'ids must contain 1-100 entries');
    }
    if (clean.any((id) => id <= 0)) {
      throw ArgumentError.value(ids, 'ids', 'ids must be positive');
    }
    final data = await _auth.authorized(
      'notifications/read',
      method: 'POST',
      body: <String, dynamic>{'ids': clean},
    );
    return asInt(data['unread']);
  }
}
