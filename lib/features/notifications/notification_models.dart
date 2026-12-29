import '../../core/utils/json_utils.dart';

/// 通知分类常量，与 PHP `NotificationSupport` 的分类规则逐字一致。
const String notificationCategoryAll = 'all';
const String notificationCategoryInteraction = 'interaction';
const String notificationCategoryBooking = 'booking';
const String notificationCategorySystem = 'system';

const List<String> notificationCategories = <String>[
  notificationCategoryAll,
  notificationCategoryInteraction,
  notificationCategoryBooking,
  notificationCategorySystem,
];

String notificationCategoryLabel(String category) {
  switch (category) {
    case notificationCategoryInteraction:
      return '互动';
    case notificationCategoryBooking:
      return '预约';
    case notificationCategorySystem:
      return '系统';
    default:
      return '全部';
  }
}

/// 通知类型标签；覆盖预约、互动（评论/点赞/关注）、系统与审核结果。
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
    case 'service_rejected':
      return '服务审核';
    case 'exhibition_review':
      return '漫展审核';
    case 'exhibition_offline':
      return '漫展下架';
    case 'exhibition_restored':
      return '漫展恢复';
    case 'service_offline':
      return '服务下架';
    case 'community_comment':
      return '社区评论';
    case 'community_like':
      return '社区点赞';
    case 'community_moderation':
      return '内容审核';
    case 'follow':
      return '新增关注';
    case 'system':
      return '系统';
    case 'report_result':
      return '举报处理';
    case 'product_approved':
    case 'product_rejected':
      return '商品审核';
    case 'product_offline':
      return '商品下架';
    default:
      return '通知';
  }
}

/// 与后端一致：`community_comment|community_like|follow` 为互动，`booking_*` 为预约，其余为系统。
String notificationCategoryOfKind(String kind) {
  if (kind == 'community_comment' ||
      kind == 'community_like' ||
      kind == 'follow') {
    return notificationCategoryInteraction;
  }
  if (kind.startsWith('booking_')) {
    return notificationCategoryBooking;
  }
  return notificationCategorySystem;
}

/// 通知触发者（点赞/评论/关注的人），用于头像首字与展示名。
class NotificationActor {
  const NotificationActor({required this.id, this.nickname = ''});

  final int id;
  final String nickname;

  String get displayName {
    final trimmed = nickname.trim();
    return trimmed.isEmpty ? '用户 $id' : trimmed;
  }

  String get initial {
    final name = displayName;
    if (name.isEmpty) return '用';
    return String.fromCharCode(name.runes.first);
  }

  factory NotificationActor.fromJson(Map<String, dynamic> json) {
    return NotificationActor(
      id: asInt(json['id']),
      nickname: asString(json['nickname']),
    );
  }
}

/// 一条站内通知（`GET /notifications` 的 items 元素）。
class NotificationItem {
  const NotificationItem({
    required this.id,
    required this.kind,
    required this.title,
    required this.body,
    this.bookingId,
    this.category,
    this.actorId,
    this.actor,
    this.targetType,
    this.targetId,
    required this.read,
    required this.readAt,
    required this.createdAt,
  });

  final int id;
  final String kind;
  final String title;
  final String body;

  /// 旧字段：预约类通知仍写入，兼容旧客户端。
  final int? bookingId;
  final NotificationActor? actor;

  /// 点击跳转目标类型：`booking` / `post` / `user` / `service` / `report`。
  final String? targetType;

  /// 与 [targetType] 对应的目标 id。
  final int? targetId;
  final bool read;
  final String? readAt;
  final String createdAt;

  String get kindLabel => notificationKindLabel(kind);

  final String? category;
  final int? actorId;
  String get effectiveCategory => notificationCategoryOfKind(kind);

  /// 是否有客户端可跳转的目标（booking / post / user）；
  /// service/report 目前只标记已读，不跳转。
  bool get hasNavigableTarget {
    final type = targetType;
    final id = targetId;
    if (type == null || id == null || id <= 0) return false;
    return type == 'booking' || type == 'post' || type == 'user';
  }

  /// 卡片底部的跳转提示文案。
  String get targetHint {
    switch (targetType) {
      case 'booking':
        return '查看预约详情 ›';
      case 'post':
        return '查看动态详情 ›';
      case 'user':
        return '给 TA 发私信 ›';
      default:
        return '';
    }
  }

  factory NotificationItem.fromJson(Map<String, dynamic> json) {
    final bookingId = asPositiveIntOrNull(json['booking_id']);
    var targetType = asNullableString(json['target_type']);
    var targetId = asPositiveIntOrNull(json['target_id']);
    // 兼容旧服务端：只返回 booking_id 时按预约跳转处理。
    if (targetType == null && bookingId != null) {
      targetType = 'booking';
      targetId = bookingId;
    }
    final rawActor = json['actor'];
    final actor = rawActor is Map && asInt(rawActor['id']) > 0
        ? NotificationActor.fromJson(asJsonMap(rawActor))
        : null;
    return NotificationItem(
      id: asInt(json['id']),
      kind: asString(json['kind']),
      title: asString(json['title']),
      body: asString(json['body']),
      bookingId: bookingId,
      actor: actor,
      category: asNullableString(json['category']),
      actorId: actor?.id ?? asPositiveIntOrNull(json['actor_id']),
      targetType: targetType,
      targetId: targetId,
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
      actor: actor,
      category: category,
      actorId: actorId,
      targetType: targetType,
      targetId: targetId,
      read: read ?? this.read,
      readAt: readAt ?? this.readAt,
      createdAt: createdAt,
    );
  }
}

/// 各分类未读数：{all, interaction, booking, system}，缺失时回退 0。
Map<String, int> parseUnreadCounts(Object? raw, {int fallbackAll = 0}) {
  final map = raw is Map ? asJsonMap(raw) : const <String, dynamic>{};
  int read(String key) => asInt(map[key]);
  final all = map.containsKey('all') ? read('all') : fallbackAll;
  return <String, int>{
    notificationCategoryAll: all < 0 ? 0 : all,
    notificationCategoryInteraction: read(notificationCategoryInteraction),
    notificationCategoryBooking: read(notificationCategoryBooking),
    notificationCategorySystem: read(notificationCategorySystem),
  };
}

/// 通知分页结果：未读数、总数、分类、各分类未读与当前页条目。
class NotificationPage {
  const NotificationPage({
    required this.unread,
    required this.total,
    required this.items,
    this.category = notificationCategoryAll,
    this.unreadCounts = const <String, int>{
      notificationCategoryAll: 0,
      notificationCategoryInteraction: 0,
      notificationCategoryBooking: 0,
      notificationCategorySystem: 0,
    },
  });

  final int unread;
  final int total;
  final List<NotificationItem> items;
  final String category;
  final Map<String, int> unreadCounts;

  int unreadFor(String category) => unreadCounts[category] ?? 0;

  factory NotificationPage.fromJson(Map<String, dynamic> data) {
    final unread = asInt(data['unread']);
    final rawCategory = asNullableString(data['category']);
    final category =
        rawCategory != null && notificationCategories.contains(rawCategory)
        ? rawCategory
        : notificationCategoryAll;
    return NotificationPage(
      unread: unread < 0 ? 0 : unread,
      total: asInt(data['total']),
      items: asJsonList(data['items'])
          .map(NotificationItem.fromJson)
          .toList(growable: false),
      category: category,
      unreadCounts: parseUnreadCounts(
        data['unread_counts'],
        fallbackAll: unread,
      ),
    );
  }
}

/// `POST /notifications/read` 的回执：更新条数、剩余总未读与各分类未读。
class NotificationReadReceipt {
  const NotificationReadReceipt({
    required this.updated,
    required this.unread,
    required this.unreadCounts,
  });

  final int updated;
  final int unread;
  final Map<String, int> unreadCounts;

  int unreadFor(String category) => unreadCounts[category] ?? 0;

  factory NotificationReadReceipt.fromJson(Map<String, dynamic> data) {
    final unread = asInt(data['unread']);
    return NotificationReadReceipt(
      updated: asInt(data['updated']),
      unread: unread < 0 ? 0 : unread,
      unreadCounts: parseUnreadCounts(
        data['unread_counts'],
        fallbackAll: unread < 0 ? 0 : unread,
      ),
    );
  }
}
