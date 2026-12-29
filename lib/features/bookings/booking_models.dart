import 'dart:math';

import '../../core/models/creator_models.dart';
import '../../core/utils/format.dart';
import '../../core/utils/json_utils.dart';
import '../reviews/review_models.dart';

/// 预约状态键与中文文案，顺序与 Android 端保持逐字一致。
const bookingStatuses = <String, String>{
  'PENDING': '待接单',
  'ACCEPTED': '已接受',
  'IN_PROGRESS': '服务中',
  'COMPLETED': '已完成',
  'REJECTED': '已拒绝',
  'CANCELLED': '已取消',
  'DISPUTED': '争议中',
};

String bookingStatusLabel(String status) => bookingStatuses[status] ?? status;

String bookingActionLabel(String action) {
  switch (action) {
    case 'create':
      return '创建预约';
    case 'accept':
      return '接受预约';
    case 'reject':
      return '拒绝预约';
    case 'cancel':
      return '取消预约';
    case 'start':
      return '开始服务';
    case 'complete':
      return '完成服务';
    case 'dispute':
      return '发起争议';
    case 'resolve':
      return '平台裁决';
    case 'review':
      return '评价服务';
    default:
      return action;
  }
}

String bookingOperatorLabel(String operator) {
  switch (operator) {
    case 'customer':
      return '客户';
    case 'creator':
      return '创作者';
    case 'admin':
      return '平台';
    default:
      return operator;
  }
}

/// 预约可执行动作：`reason` 取值 `none` / `optional` / `required`。
class BookingAction {
  const BookingAction({required this.key, required this.reason});

  final String key;
  final String reason;

  String get label => bookingActionLabel(key);
  bool get requiresReason => reason == 'required';
  bool get allowsReason => reason != 'none';
}

/// 与 PHP BookingStateMachine 的身份/状态矩阵完全对齐（创作者动作在前，客户动作在后）。
List<BookingAction> availableBookingActions(
  String status, {
  required bool isCustomer,
  required bool isCreator,
}) {
  final actions = <BookingAction>[];
  if (isCreator) {
    if (status == 'PENDING') {
      actions.add(const BookingAction(key: 'accept', reason: 'none'));
      actions.add(const BookingAction(key: 'reject', reason: 'required'));
    } else if (status == 'ACCEPTED') {
      actions.add(const BookingAction(key: 'start', reason: 'none'));
      actions.add(const BookingAction(key: 'cancel', reason: 'optional'));
    } else if (status == 'IN_PROGRESS') {
      actions.add(const BookingAction(key: 'complete', reason: 'none'));
    }
  }
  if (isCustomer) {
    if (status == 'PENDING') {
      actions.add(const BookingAction(key: 'cancel', reason: 'optional'));
    } else if (status == 'ACCEPTED') {
      actions.add(const BookingAction(key: 'cancel', reason: 'optional'));
      actions.add(const BookingAction(key: 'dispute', reason: 'required'));
    } else if (status == 'IN_PROGRESS' || status == 'COMPLETED') {
      actions.add(const BookingAction(key: 'dispute', reason: 'required'));
    }
  }
  return actions;
}

final Random _secureRandom = Random.secure();

/// 生成幂等键：UUID v4 形式，满足服务端 `[A-Za-z0-9._:-]{1,80}` 约束。
String newIdempotencyKey() {
  final bytes = List<int>.generate(16, (_) => _secureRandom.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  String hex(int from, int to) => bytes
      .sublist(from, to)
      .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
      .join();
  return '${hex(0, 4)}-${hex(4, 6)}-${hex(6, 8)}-${hex(8, 10)}-${hex(10, 16)}';
}

/// 服务端返回的公开可预约档期。
class ScheduleSlot {
  const ScheduleSlot({
    required this.id,
    required this.startAt,
    required this.endAt,
    this.remark = '',
  });

  final int id;
  final String startAt;
  final String endAt;
  final String remark;

  int get minutes => slotMinutes(startAt, endAt);

  factory ScheduleSlot.fromJson(Map<String, dynamic> json) {
    return ScheduleSlot(
      id: asInt(json['id']),
      startAt: asString(json['start_at']),
      endAt: asString(json['end_at']),
      remark: asNullableString(json['remark']) ?? '',
    );
  }
}

/// 创作者自己发布的档期（含预约占用信息）。
class OwnedSchedule {
  const OwnedSchedule({
    required this.id,
    this.serviceId,
    this.serviceTitle,
    required this.startAt,
    required this.endAt,
    this.remark = '',
    this.status = 1,
    this.booked = false,
    this.bookingId,
    this.bookingNo,
    this.createdAt = '',
  });

  final int id;
  final int? serviceId;
  final String? serviceTitle;
  final String startAt;
  final String endAt;
  final String remark;
  final int status;
  final bool booked;
  final int? bookingId;
  final String? bookingNo;
  final String createdAt;

  int get minutes => slotMinutes(startAt, endAt);

  factory OwnedSchedule.fromJson(Map<String, dynamic> json) {
    return OwnedSchedule(
      id: asInt(json['id']),
      serviceId: asNullableInt(json['service_id']),
      serviceTitle: asNullableString(json['service_title']),
      startAt: asString(json['start_at']),
      endAt: asString(json['end_at']),
      remark: asNullableString(json['remark']) ?? '',
      status: asInt(json['status'], fallback: 1),
      booked: asBool(json['booked']),
      bookingId: asNullableInt(json['booking_id']),
      bookingNo: asNullableString(json['booking_no']),
      createdAt: asString(json['created_at']),
    );
  }
}

/// 预约列表分页结果。
class BookingPage {
  const BookingPage({required this.total, required this.items});

  final int total;
  final List<BookingListItem> items;

  factory BookingPage.fromJson(Map<String, dynamic> json) {
    return BookingPage(
      total: asInt(json['total']),
      items: asJsonList(json['items'])
          .map(BookingListItem.fromJson)
          .toList(growable: false),
    );
  }
}

/// 「我的预约」/「接单管理」列表卡片数据。
class BookingListItem {
  const BookingListItem({
    required this.id,
    required this.bookingNo,
    required this.status,
    required this.serviceId,
    required this.creatorProfileId,
    required this.serviceTitle,
    required this.packageName,
    required this.priceFen,
    required this.durationMinutes,
    required this.city,
    required this.serviceMode,
    required this.bookingStartAt,
    required this.bookingEndAt,
    this.customerNickname,
    this.creatorName,
    this.createdAt = '',
    this.updatedAt = '',
  });

  final int id;
  final String bookingNo;
  final String status;
  final int serviceId;
  final int creatorProfileId;
  final String serviceTitle;
  final String packageName;
  final int priceFen;
  final int durationMinutes;
  final String city;
  final String serviceMode;
  final String bookingStartAt;
  final String bookingEndAt;
  final String? customerNickname;
  final String? creatorName;
  final String createdAt;
  final String updatedAt;

  String get statusLabel => bookingStatusLabel(status);
  String get quote => '¥${yuan(priceFen)}';

  factory BookingListItem.fromJson(Map<String, dynamic> json) {
    return BookingListItem(
      id: asInt(json['id']),
      bookingNo: asString(json['booking_no']),
      status: asString(json['status']),
      serviceId: asInt(json['service_id']),
      creatorProfileId: asInt(json['creator_profile_id']),
      serviceTitle: asString(json['service_title']),
      packageName: asString(json['package_name']),
      priceFen: asInt(json['price_fen']),
      durationMinutes: asInt(json['duration_minutes']),
      city: asNullableString(json['city']) ?? '',
      serviceMode: asNullableString(json['service_mode']) ?? '',
      bookingStartAt: asString(json['booking_start_at']),
      bookingEndAt: asString(json['booking_end_at']),
      customerNickname: asNullableString(json['customer_nickname']),
      creatorName: asNullableString(json['creator_name']),
      createdAt: asString(json['created_at']),
      updatedAt: asString(json['updated_at']),
    );
  }
}

/// 预约联系人信息（仅在参与方可见的详情中返回）。
class BookingContact {
  const BookingContact({this.name = '', this.phone = ''});

  final String name;
  final String phone;

  factory BookingContact.fromJson(Map<String, dynamic> json) {
    return BookingContact(
      name: asNullableString(json['name']) ?? '',
      phone: asNullableString(json['phone']) ?? '',
    );
  }
}

/// 预约参与方：客户取 `nickname`，创作者取 `display_name` + `creator_type`。
class BookingParty {
  const BookingParty({required this.id, this.name = '', this.creatorType = ''});

  final int id;
  final String name;
  final String creatorType;

  String get role => creatorIdentities[creatorType] ?? '';

  factory BookingParty.fromJson(Map<String, dynamic> json) {
    final displayName = asNullableString(json['display_name']);
    final nickname = asNullableString(json['nickname']);
    return BookingParty(
      id: asInt(json['id']),
      name: displayName ?? nickname ?? '',
      creatorType: asNullableString(json['creator_type']) ?? '',
    );
  }
}

/// 预约日志 / 状态流转记录。
class BookingLog {
  const BookingLog({
    required this.id,
    this.oldStatus,
    required this.newStatus,
    this.action = '',
    this.remark = '',
    this.operator = '',
    this.createdAt = '',
  });

  final int id;
  final String? oldStatus;
  final String newStatus;
  final String action;
  final String remark;
  final String operator;
  final String createdAt;

  factory BookingLog.fromJson(Map<String, dynamic> json) {
    return BookingLog(
      id: asInt(json['id']),
      oldStatus: asNullableString(json['old_status']),
      newStatus: asString(json['new_status']),
      action: asString(json['action']),
      remark: asNullableString(json['remark']) ?? '',
      operator: asNullableString(json['operator']) ?? '',
      createdAt: asString(json['created_at']),
    );
  }
}

/// 预约详情：字段与 Android `BookingDetail` 逐项对齐。
class BookingDetail {
  const BookingDetail({
    required this.id,
    required this.bookingNo,
    required this.status,
    required this.serviceId,
    required this.creatorProfileId,
    required this.packageId,
    required this.scheduleId,
    required this.serviceTitle,
    required this.packageName,
    required this.priceFen,
    required this.durationMinutes,
    required this.city,
    required this.serviceMode,
    required this.bookingStartAt,
    required this.bookingEndAt,
    required this.customerNote,
    required this.contact,
    required this.customer,
    required this.creator,
    required this.reason,
    this.acceptedAt,
    this.startedAt,
    this.completedAt,
    this.cancelledAt,
    this.disputedAt,
    this.createdAt = '',
    this.updatedAt = '',
    this.review,
    this.canReview = false,
    this.logs = const <BookingLog>[],
  });

  final int id;
  final String bookingNo;
  final String status;
  final int serviceId;
  final int creatorProfileId;
  final int packageId;
  final int scheduleId;
  final String serviceTitle;
  final String packageName;
  final int priceFen;
  final int durationMinutes;
  final String city;
  final String serviceMode;
  final String bookingStartAt;
  final String bookingEndAt;
  final String customerNote;
  final BookingContact contact;
  final BookingParty customer;
  final BookingParty creator;
  final String reason;
  final String? acceptedAt;
  final String? startedAt;
  final String? completedAt;
  final String? cancelledAt;
  final String? disputedAt;
  final String createdAt;
  final String updatedAt;

  /// 客户对本次预约的评价（参与双方可见，含隐藏状态与原因）；未评价为 null。
  final BookingReview? review;

  /// 服务端给出的「可评价」状态：仅 `COMPLETED` 且尚未评价时为 true（是否为客户需结合身份判断）。
  final bool canReview;
  final List<BookingLog> logs;

  String get statusLabel => bookingStatusLabel(status);
  String get quote => '¥${yuan(priceFen)}';

  /// 当前预约是否开放评价入口（客户身份 + 已完成 + 未评价）。
  bool reviewableByCustomer(int? userId) =>
      userId != null &&
      userId == customer.id &&
      status == 'COMPLETED' &&
      review == null &&
      canReview;

  factory BookingDetail.fromJson(Map<String, dynamic> json) {
    return BookingDetail(
      id: asInt(json['id']),
      bookingNo: asString(json['booking_no']),
      status: asString(json['status']),
      serviceId: asInt(json['service_id']),
      creatorProfileId: asInt(json['creator_profile_id']),
      packageId: asInt(json['package_id']),
      scheduleId: asInt(json['schedule_id']),
      serviceTitle: asString(json['service_title']),
      packageName: asString(json['package_name']),
      priceFen: asInt(json['price_fen']),
      durationMinutes: asInt(json['duration_minutes']),
      city: asNullableString(json['city']) ?? '',
      serviceMode: asNullableString(json['service_mode']) ?? '',
      bookingStartAt: asString(json['booking_start_at']),
      bookingEndAt: asString(json['booking_end_at']),
      customerNote: asNullableString(json['customer_note']) ?? '',
      contact: BookingContact.fromJson(asJsonMap(json['contact'])),
      customer: BookingParty.fromJson(asJsonMap(json['customer'])),
      creator: BookingParty.fromJson(asJsonMap(json['creator'])),
      reason: asNullableString(json['reason']) ?? '',
      acceptedAt: asNullableString(json['accepted_at']),
      startedAt: asNullableString(json['started_at']),
      completedAt: asNullableString(json['completed_at']),
      cancelledAt: asNullableString(json['cancelled_at']),
      disputedAt: asNullableString(json['disputed_at']),
      createdAt: asString(json['created_at']),
      updatedAt: asString(json['updated_at']),
      review: json['review'] == null
          ? null
          : BookingReview.fromJson(asJsonMap(json['review'])),
      canReview: asBool(json['can_review']),
      logs: asJsonList(json['logs'])
          .map(BookingLog.fromJson)
          .toList(growable: false),
    );
  }
}
