import '../../core/auth/auth_repository.dart';
import 'notification_models.dart';

/// 通知仓库：对齐 PHP `NotificationController`（分类、未读统计、单条/全部已读）。
class NotificationRepository {
  NotificationRepository(this._auth);

  final AuthRepository _auth;

  /// GET `notifications?page=&category=`；服务端每页 20 条，按时间倒序。
  /// [category] 取 all / interaction / booking / system。
  Future<NotificationPage> list({
    int page = 1,
    String category = notificationCategoryAll,
  }) async {
    if (page < 1) {
      throw ArgumentError.value(page, 'page', 'page must be positive');
    }
    if (!notificationCategories.contains(category)) {
      throw ArgumentError.value(
        category,
        'category',
        'category must be all, interaction, booking or system',
      );
    }
    final query = <String, String>{'page': '$page'};
    if (category != notificationCategoryAll) {
      query['category'] = category;
    }
    final data = await _auth.authorized('notifications', query: query);
    return NotificationPage.fromJson(data);
  }

  /// POST `notifications/read {all: true}`；返回更新条数、剩余未读与各分类未读。
  Future<NotificationReadReceipt> readAll() async {
    final data = await _auth.authorized(
      'notifications/read',
      method: 'POST',
      body: const <String, dynamic>{'all': true},
    );
    return NotificationReadReceipt.fromJson(data);
  }

  /// POST `notifications/read {ids: [...]}`；只接受 1–100 个正整数，返回回执。
  Future<NotificationReadReceipt> readIds(Iterable<int> ids) async {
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
    return NotificationReadReceipt.fromJson(data);
  }
}
