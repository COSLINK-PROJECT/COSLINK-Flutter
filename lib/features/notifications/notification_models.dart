import '../../core/utils/json_utils.dart';

/// 通知类型标签，与 Android `notificationKindLabel` 逐字一致。
String notificationKindLabel(String kind) {
  switch (kind) {
    case 'booking_created':
      return '新预约';
    case 'booking_accepted':
      return '已接单';
    case 'booking_rejected':
      return '已拒绝';
    case 'booking_cancelled':
      return '已取消';
    case 'booking_started':
      return '服务开始';
    case 'booking_completed':
      return '已完成';
    case 'booking_disputed':
      return '争议提醒';
    case 'booking_resolved':
      return '平台处理';
    case 'booking_reviewed':
      return '收到评价';
    case 'review_moderation':
      return '评价处理';
    case 'service_approved':
      return '服务审核';
    case 'exhibition_review':
      return '漫展审核';
    case 'exhibition_offline':
      return '漫展下架';
    case 'exhibition_restored':
      return '漫展恢复';
    default:
      return '通知';
  }
}

/// 一条站内通知（`GET /notifications` 的 items 元素）。
class NotificationItem {
  const NotificationItem({
    required this.id,
    required this.kind,
    required this.title,
    required this.body,
    required this.bookingId,
    required this.read,
    required this.readAt,
    required this.createdAt,
  });

  final int id;
  final String kind;
  final String title;
  final String body;
  final int? bookingId;
  final bool read;
  final String? readAt;
  final String createdAt;

  String get kindLabel => notificationKindLabel(kind);

  factory NotificationItem.fromJson(Map<String, dynamic> json) {
    return NotificationItem(
      id: asInt(json['id']),
      kind: asString(json['kind']),
      title: asString(json['title']),
      body: asString(json['body']),
      bookingId: asPositiveIntOrNull(json['booking_id']),
      read: asBool(json['read']),
      readAt: asNullableString(json['read_at']),
      createdAt: asString(json['created_at']),
    );
  }

  NotificationItem copyWith({bool? read, String? readAt}) {
    return NotificationItem(
      id: id,
      kind: kind,
      title: title,
      body: body,
      bookingId: bookingId,
      read: read ?? this.read,
      readAt: readAt ?? this.readAt,
      createdAt: createdAt,
    );
  }
}

/// 通知分页结果：未读数、总数与当前页条目。
class NotificationPage {
  const NotificationPage({
    required this.unread,
    required this.total,
    required this.items,
  });

  final int unread;
  final int total;
  final List<NotificationItem> items;

  factory NotificationPage.fromJson(Map<String, dynamic> data) {
    return NotificationPage(
      unread: asInt(data['unread']),
      total: asInt(data['total']),
      items: asJsonList(data['items'])
          .map(NotificationItem.fromJson)
          .toList(growable: false),
    );
  }
}
