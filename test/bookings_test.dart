import 'dart:async';

import 'package:coslink_flutter/core/api/api_client.dart';
import 'package:coslink_flutter/core/auth/auth_repository.dart';
import 'package:coslink_flutter/core/auth/session_store.dart';
import 'package:coslink_flutter/features/bookings/booking_models.dart';
import 'package:coslink_flutter/features/bookings/booking_repository.dart';
import 'package:coslink_flutter/features/bookings/schedule_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_transport.dart';

Map<String, dynamic> _userJson() => <String, dynamic>{
  'id': 7,
  'nickname': '小树',
  'email': 'tree@example.org',
  'roles': <String>['user', 'creator'],
  'city': '合肥',
  'bio': '',
  'avatar': null,
};

Map<String, dynamic> _authEnvelope() => envelope(<String, dynamic>{
  'user': _userJson(),
  'access_token': 'access-token',
  'refresh_token': 'refresh-token',
});

/// 包装 handler：登录请求固定返回成功信封，其余交给用例自定义。
FakeTransport _transport(
  FutureOr<Map<String, dynamic>> Function(FakeRequest request) handler,
) {
  return FakeTransport((request) {
    if (request.method == 'POST' && request.path == 'auth/login') {
      return _authEnvelope();
    }
    return handler(request);
  });
}

Future<AuthRepository> _signedIn(FakeTransport fake) async {
  final auth = AuthRepository(transport: fake, store: MemorySessionStore());
  await auth.login('tree@example.org', 'password123');
  return auth;
}

Map<String, dynamic> _itemJson({int id = 1, String status = 'PENDING'}) =>
    <String, dynamic>{
      'id': id,
      'booking_no': 'BK20261230000$id',
      'status': status,
      'service_id': 11,
      'creator_profile_id': 22,
      'service_title': '角色妆造',
      'package_name': '基础妆造',
      'price_fen': 19900,
      'duration_minutes': 90,
      'city': '合肥',
      'service_mode': 'offline',
      'booking_start_at': '2026-12-31T02:00:00Z',
      'booking_end_at': '2026-12-31T03:30:00Z',
      'customer_nickname': '小树',
      'creator_name': '阿妆',
      'created_at': '2026-12-29T10:00:00Z',
      'updated_at': '2026-12-29T11:00:00Z',
    };

Map<String, dynamic> _detailJson({int id = 9, String status = 'PENDING'}) =>
    <String, dynamic>{
      'id': id,
      'booking_no': 'BK202612300009',
      'status': status,
      'service_id': 11,
      'creator_profile_id': 22,
      'package_id': 33,
      'schedule_id': 44,
      'service_title': '角色妆造',
      'package_name': '基础妆造',
      'price_fen': 19900,
      'duration_minutes': 90,
      'city': '合肥',
      'service_mode': 'offline',
      'booking_start_at': '2026-12-31T02:00:00Z',
      'booking_end_at': '2026-12-31T03:30:00Z',
      'customer_note': '请提前十分钟到',
      'contact': <String, dynamic>{'name': '小树', 'phone': '13800000000'},
      'customer': <String, dynamic>{'id': 7, 'nickname': '小树'},
      'creator': <String, dynamic>{
        'id': 8,
        'display_name': '阿妆',
        'creator_type': 'makeup_artist',
      },
      'reason': '',
      'accepted_at': null,
      'started_at': null,
      'completed_at': null,
      'cancelled_at': null,
      'disputed_at': null,
      'created_at': '2026-12-29T10:00:00Z',
      'updated_at': '2026-12-29T11:00:00Z',
      'logs': <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 1,
          'old_status': null,
          'new_status': 'PENDING',
          'action': 'create',
          'remark': null,
          'operator': 'customer',
          'created_at': '2026-12-29T10:00:00Z',
        },
      ],
    };

Map<String, dynamic> _slotJson({int id = 3}) => <String, dynamic>{
  'id': id,
  'start_at': '2026-12-31T02:00:00Z',
  'end_at': '2026-12-31T03:30:00Z',
  'remark': '上午',
};

Map<String, dynamic> _ownedJson({
  int id = 5,
  bool booked = false,
  String? bookingNo,
  int? serviceId = 11,
  String? serviceTitle = '角色妆造',
}) => <String, dynamic>{
  'id': id,
  'service_id': serviceId,
  'service_title': serviceTitle,
  'start_at': '2026-12-31T02:00:00Z',
  'end_at': '2026-12-31T03:30:00Z',
  'remark': '上午',
  'status': 1,
  'booked': booked,
  'booking_id': booked ? 9 : null,
  'booking_no': bookingNo,
  'created_at': '2026-12-29T10:00:00Z',
};

List<String> _keys(
  String status, {
  bool customer = false,
  bool creator = false,
}) {
  return availableBookingActions(
    status,
    isCustomer: customer,
    isCreator: creator,
  ).map((action) => '${action.key}:${action.reason}').toList();
}

void main() {
  group('状态 / 动作 / 操作者文案', () {
    test('bookingStatuses 保持约定顺序与逐字文案', () {
      expect(bookingStatuses.keys.toList(), <String>[
        'PENDING',
        'ACCEPTED',
        'IN_PROGRESS',
        'COMPLETED',
        'REJECTED',
        'CANCELLED',
        'DISPUTED',
      ]);
      expect(bookingStatusLabel('PENDING'), '待接单');
      expect(bookingStatusLabel('ACCEPTED'), '已接受');
      expect(bookingStatusLabel('IN_PROGRESS'), '服务中');
      expect(bookingStatusLabel('COMPLETED'), '已完成');
      expect(bookingStatusLabel('REJECTED'), '已拒绝');
      expect(bookingStatusLabel('CANCELLED'), '已取消');
      expect(bookingStatusLabel('DISPUTED'), '争议中');
      expect(bookingStatusLabel('LEGACY'), 'LEGACY');
    });

    test('bookingActionLabel 映射与未知原样返回', () {
      expect(bookingActionLabel('create'), '创建预约');
      expect(bookingActionLabel('accept'), '接受预约');
      expect(bookingActionLabel('reject'), '拒绝预约');
      expect(bookingActionLabel('cancel'), '取消预约');
      expect(bookingActionLabel('start'), '开始服务');
      expect(bookingActionLabel('complete'), '完成服务');
      expect(bookingActionLabel('dispute'), '发起争议');
      expect(bookingActionLabel('resolve'), '平台裁决');
      expect(bookingActionLabel('custom_action'), 'custom_action');
    });

    test('bookingOperatorLabel 映射与未知原样返回', () {
      expect(bookingOperatorLabel('customer'), '客户');
      expect(bookingOperatorLabel('creator'), '创作者');
      expect(bookingOperatorLabel('admin'), '平台');
      expect(bookingOperatorLabel('system'), 'system');
    });
  });

  group('availableBookingActions 身份/状态矩阵', () {
    const statuses = <String>[
      'PENDING',
      'ACCEPTED',
      'IN_PROGRESS',
      'COMPLETED',
      'REJECTED',
      'CANCELLED',
      'DISPUTED',
    ];

    test('创作者动作矩阵', () {
      const expected = <String, List<String>>{
        'PENDING': <String>['accept:none', 'reject:required'],
        'ACCEPTED': <String>['start:none', 'cancel:optional'],
        'IN_PROGRESS': <String>['complete:none'],
      };
      for (final status in statuses) {
        expect(
          _keys(status, creator: true),
          expected[status] ?? const <String>[],
          reason: 'creator $status',
        );
      }
    });

    test('客户动作矩阵', () {
      const expected = <String, List<String>>{
        'PENDING': <String>['cancel:optional'],
        'ACCEPTED': <String>['cancel:optional', 'dispute:required'],
        'IN_PROGRESS': <String>['dispute:required'],
        'COMPLETED': <String>['dispute:required'],
      };
      for (final status in statuses) {
        expect(
          _keys(status, customer: true),
          expected[status] ?? const <String>[],
          reason: 'customer $status',
        );
      }
    });

    test('双重身份时创作者动作在前，客户动作追加在后', () {
      expect(_keys('PENDING', customer: true, creator: true), <String>[
        'accept:none',
        'reject:required',
        'cancel:optional',
      ]);
      expect(_keys('ACCEPTED', customer: true, creator: true), <String>[
        'start:none',
        'cancel:optional',
        'cancel:optional',
        'dispute:required',
      ]);
      expect(_keys('IN_PROGRESS', customer: true, creator: true), <String>[
        'complete:none',
        'dispute:required',
      ]);
      expect(_keys('COMPLETED', customer: true, creator: true), <String>[
        'dispute:required',
      ]);
      expect(_keys('REJECTED', customer: true, creator: true), isEmpty);
      expect(_keys('CANCELLED', customer: true, creator: true), isEmpty);
      expect(_keys('DISPUTED', customer: true, creator: true), isEmpty);
    });

    test('无参与身份或未知状态返回空矩阵', () {
      for (final status in statuses) {
        expect(_keys(status), isEmpty, reason: 'nobody $status');
      }
      expect(_keys('UNKNOWN', customer: true, creator: true), isEmpty);
    });

    test('BookingAction 的标签与原因约束', () {
      const accept = BookingAction(key: 'accept', reason: 'none');
      expect(accept.label, '接受预约');
      expect(accept.requiresReason, isFalse);
      expect(accept.allowsReason, isFalse);

      const cancel = BookingAction(key: 'cancel', reason: 'optional');
      expect(cancel.label, '取消预约');
      expect(cancel.requiresReason, isFalse);
      expect(cancel.allowsReason, isTrue);

      const reject = BookingAction(key: 'reject', reason: 'required');
      expect(reject.label, '拒绝预约');
      expect(reject.requiresReason, isTrue);
      expect(reject.allowsReason, isTrue);

      final creatorPending = availableBookingActions(
        'PENDING',
        isCustomer: false,
        isCreator: true,
      );
      expect(creatorPending.first.label, '接受预约');
      expect(creatorPending.first.allowsReason, isFalse);
      expect(creatorPending.last.label, '拒绝预约');
      expect(creatorPending.last.requiresReason, isTrue);
    });
  });

  group('newIdempotencyKey', () {
    test('满足服务端字符集长度约束且为唯一 UUID v4', () {
      final allowed = RegExp(r'^[A-Za-z0-9._:-]{1,80}$');
      final uuidV4 = RegExp(
        r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
      );
      final seen = <String>{};
      for (var i = 0; i < 200; i++) {
        final key = newIdempotencyKey();
        expect(allowed.hasMatch(key), isTrue, reason: key);
        expect(uuidV4.hasMatch(key), isTrue, reason: key);
        seen.add(key);
      }
      expect(seen.length, 200);
    });
  });

  group('模型解析容错', () {
    test('BookingListItem 可空字段与金额/状态文案', () {
      final item = BookingListItem.fromJson(<String, dynamic>{
        ..._itemJson(id: 12, status: 'IN_PROGRESS'),
        'city': null,
        'service_mode': null,
        'customer_nickname': null,
        'creator_name': '  ',
      });
      expect(item.id, 12);
      expect(item.bookingNo, 'BK2026123000012');
      expect(item.city, '');
      expect(item.serviceMode, '');
      expect(item.customerNickname, isNull);
      expect(item.creatorName, isNull);
      expect(item.statusLabel, '服务中');
      expect(item.quote, '¥199');
      expect(item.durationMinutes, 90);
    });

    test('BookingDetail 解析可空字段、时间戳、参与方与日志', () {
      final detail = BookingDetail.fromJson(<String, dynamic>{
        ..._detailJson(status: 'DISPUTED'),
        'city': null,
        'service_mode': null,
        'customer_note': null,
        'reason': '  ',
        'accepted_at': null,
        'started_at': '2026-12-30T02:05:00Z',
        'completed_at': '',
        'cancelled_at': null,
        'disputed_at': '2026-12-30T04:00:00Z',
        'logs': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 1,
            'old_status': null,
            'new_status': 'PENDING',
            'action': 'create',
            'remark': null,
            'operator': 'customer',
            'created_at': '2026-12-29T10:00:00Z',
          },
          <String, dynamic>{
            'id': 2,
            'old_status': '',
            'new_status': 'DISPUTED',
            'action': 'dispute',
            'remark': '与描述不符',
            'operator': 'customer',
            'created_at': '2026-12-30T04:00:00Z',
          },
          <String, dynamic>{
            'id': 3,
            'new_status': 'DISPUTED',
            'action': 'dispute',
          },
        ],
      });
      expect(detail.id, 9);
      expect(detail.statusLabel, '争议中');
      expect(detail.quote, '¥199');
      expect(detail.city, '');
      expect(detail.serviceMode, '');
      expect(detail.customerNote, '');
      expect(detail.reason, '');
      expect(detail.acceptedAt, isNull);
      expect(detail.startedAt, '2026-12-30T02:05:00Z');
      expect(detail.completedAt, isNull);
      expect(detail.cancelledAt, isNull);
      expect(detail.disputedAt, '2026-12-30T04:00:00Z');
      expect(detail.contact.name, '小树');
      expect(detail.contact.phone, '13800000000');
      expect(detail.customer.id, 7);
      expect(detail.customer.name, '小树');
      expect(detail.customer.role, '');
      expect(detail.creator.id, 8);
      expect(detail.creator.name, '阿妆');
      expect(detail.creator.creatorType, 'makeup_artist');
      expect(detail.creator.role, '妆娘');
      expect(detail.logs, hasLength(3));
      expect(detail.logs[0].oldStatus, isNull);
      expect(detail.logs[0].newStatus, 'PENDING');
      expect(detail.logs[0].remark, '');
      expect(detail.logs[0].operator, 'customer');
      expect(detail.logs[1].oldStatus, isNull);
      expect(detail.logs[1].remark, '与描述不符');
      expect(detail.logs[2].oldStatus, isNull);
      expect(detail.logs[2].operator, '');
      expect(detail.logs[2].remark, '');
      expect(detail.logs[2].createdAt, '');
    });

    test('BookingDetail 对缺失的嵌套对象与日志列表容错', () {
      final detail = BookingDetail.fromJson(<String, dynamic>{
        ..._detailJson(),
        'contact': null,
        'customer': null,
        'creator': null,
        'logs': 'not-a-list',
      });
      expect(detail.contact.name, '');
      expect(detail.contact.phone, '');
      expect(detail.customer.id, 0);
      expect(detail.customer.name, '');
      expect(detail.creator.id, 0);
      expect(detail.creator.name, '');
      expect(detail.creator.role, '');
      expect(detail.logs, isEmpty);
    });

    test('BookingParty 与 BookingContact 解析', () {
      final customer = BookingParty.fromJson(<String, dynamic>{
        'id': 7,
        'nickname': '小树',
      });
      expect(customer.id, 7);
      expect(customer.name, '小树');
      expect(customer.role, '');

      final creator = BookingParty.fromJson(<String, dynamic>{
        'id': 8,
        'display_name': '阿妆',
        'creator_type': 'makeup_artist',
      });
      expect(creator.name, '阿妆');
      expect(creator.creatorType, 'makeup_artist');
      expect(creator.role, '妆娘');

      final unknown = BookingParty.fromJson(<String, dynamic>{
        'id': 9,
        'display_name': '',
        'creator_type': 'mystery',
      });
      expect(unknown.name, '');
      expect(unknown.role, '');

      final contact = BookingContact.fromJson(<String, dynamic>{
        'name': null,
        'phone': ' 13800000000 ',
      });
      expect(contact.name, '');
      expect(contact.phone, '13800000000');
    });

    test('ScheduleSlot 解析与分钟数', () {
      final slot = ScheduleSlot.fromJson(<String, dynamic>{
        'id': 31,
        'start_at': '2026-12-31T02:00:00Z',
        'end_at': '2026-12-31T03:30:00Z',
        'remark': null,
      });
      expect(slot.id, 31);
      expect(slot.remark, '');
      expect(slot.minutes, 90);
    });

    test('OwnedSchedule 可空字段、默认状态与占用信息', () {
      final booked = OwnedSchedule.fromJson(<String, dynamic>{
        ..._ownedJson(booked: true, bookingNo: 'BK9'),
        'status': 2,
      });
      expect(booked.serviceId, 11);
      expect(booked.serviceTitle, '角色妆造');
      expect(booked.status, 2);
      expect(booked.booked, isTrue);
      expect(booked.bookingId, 9);
      expect(booked.bookingNo, 'BK9');
      expect(booked.minutes, 90);

      final free = OwnedSchedule.fromJson(<String, dynamic>{
        'id': 6,
        'service_id': null,
        'service_title': null,
        'start_at': '2026-12-31T02:00:00Z',
        'end_at': '2026-12-31T03:00:00Z',
        'remark': null,
        'booked': false,
        'booking_id': null,
        'booking_no': null,
      });
      expect(free.serviceId, isNull);
      expect(free.serviceTitle, isNull);
      expect(free.bookingId, isNull);
      expect(free.bookingNo, isNull);
      expect(free.status, 1);
      expect(free.booked, isFalse);
      expect(free.remark, '');
      expect(free.minutes, 60);
    });

    test('BookingPage 解析 total 与 items', () {
      final page = BookingPage.fromJson(<String, dynamic>{
        'total': 2,
        'items': <Map<String, dynamic>>[_itemJson(id: 1), _itemJson(id: 2)],
      });
      expect(page.total, 2);
      expect(page.items.map((item) => item.id), <int>[1, 2]);
    });
  });

  group('BookingRepository', () {
    test('list 发送 role/status/page 查询参数并解析分页', () async {
      final fake = _transport((request) {
        expect(request.method, 'GET');
        expect(request.path, 'bookings');
        expect(request.query, <String, String>{
          'role': 'customer',
          'page': '2',
          'status': 'PENDING',
        });
        expect(request.bearer, 'access-token');
        expect(request.body, isNull);
        return envelope(<String, dynamic>{
          'total': 3,
          'items': <Map<String, dynamic>>[
            _itemJson(id: 1),
            _itemJson(id: 2, status: 'ACCEPTED'),
          ],
        });
      });
      final auth = await _signedIn(fake);
      final page = await BookingRepository(auth)
          .list(role: 'customer', status: 'PENDING', page: 2);
      expect(page.total, 3);
      expect(page.items.map((item) => item.id), <int>[1, 2]);
      expect(page.items.first.statusLabel, '待接单');
      expect(page.items.last.statusLabel, '已接受');
      expect(page.items.first.quote, '¥199');
    });

    test('list 未筛选状态时不发送 status 参数', () async {
      final fake = _transport((request) {
        expect(request.method, 'GET');
        expect(request.path, 'bookings');
        expect(request.query, <String, String>{'role': 'creator', 'page': '1'});
        expect(request.query!.containsKey('status'), isFalse);
        return envelope(<String, dynamic>{
          'total': 0,
          'items': <Map<String, dynamic>>[],
        });
      });
      final auth = await _signedIn(fake);
      final page = await BookingRepository(auth).list(role: 'creator');
      expect(page.total, 0);
      expect(page.items, isEmpty);
    });

    test('detail GET bookings/{id}', () async {
      final fake = _transport((request) {
        expect(request.method, 'GET');
        expect(request.path, 'bookings/9');
        expect(request.bearer, 'access-token');
        return envelope(_detailJson());
      });
      final auth = await _signedIn(fake);
      final detail = await BookingRepository(auth).detail(9);
      expect(detail.id, 9);
      expect(detail.statusLabel, '待接单');
      expect(detail.contact.name, '小树');
    });

    test('create POST body 无多余字段、去除首尾空白并携带幂等头', () async {
      final fake = _transport((request) {
        expect(request.method, 'POST');
        expect(request.path, 'bookings');
        expect(request.headers['Idempotency-Key'], 'idem-create');
        expect(request.bearer, 'access-token');
        expect(request.body, <String, dynamic>{
          'service_id': 11,
          'package_id': 33,
          'schedule_id': 44,
          'contact_name': '小树',
          'contact_phone': '13800000000',
          'customer_note': '请提前十分钟到',
        });
        expect(request.body!.keys.toSet(), <String>{
          'service_id',
          'package_id',
          'schedule_id',
          'contact_name',
          'contact_phone',
          'customer_note',
        });
        return envelope(_detailJson());
      });
      final auth = await _signedIn(fake);
      final created = await BookingRepository(auth).create(
        serviceId: 11,
        packageId: 33,
        scheduleId: 44,
        contactName: '  小树  ',
        contactPhone: ' 13800000000 ',
        note: '  请提前十分钟到  ',
        idempotencyKey: 'idem-create',
      );
      expect(created.id, 9);
      expect(created.bookingNo, 'BK202612300009');
    });

    test('create 缺省备注提交空字符串且字段集合固定', () async {
      final fake = _transport((request) {
        expect(request.body, <String, dynamic>{
          'service_id': 1,
          'package_id': 2,
          'schedule_id': 3,
          'contact_name': '小树',
          'contact_phone': '13800000000',
          'customer_note': '',
        });
        expect(request.body!.length, 6);
        return envelope(_detailJson());
      });
      final auth = await _signedIn(fake);
      await BookingRepository(auth).create(
        serviceId: 1,
        packageId: 2,
        scheduleId: 3,
        contactName: '小树',
        contactPhone: '13800000000',
        idempotencyKey: 'idem-default-note',
      );
    });

    test('transition 非空 reason 去除首尾空白后提交并带幂等头', () async {
      final fake = _transport((request) {
        expect(request.method, 'POST');
        expect(request.path, 'bookings/9/reject');
        expect(request.headers['Idempotency-Key'], 'idem-reject');
        expect(request.body, <String, dynamic>{'reason': '时间不合适'});
        return envelope(_detailJson(status: 'REJECTED'));
      });
      final auth = await _signedIn(fake);
      final updated = await BookingRepository(auth)
          .transition(9, 'reject', '  时间不合适  ', 'idem-reject');
      expect(updated.status, 'REJECTED');
      expect(updated.statusLabel, '已拒绝');
    });

    test('transition 空白 reason 提交空 body 并带幂等头', () async {
      final fake = _transport((request) {
        expect(request.method, 'POST');
        expect(request.path, 'bookings/9/accept');
        expect(request.headers['Idempotency-Key'], 'idem-accept');
        expect(request.body, isNotNull);
        expect(request.body, isEmpty);
        return envelope(_detailJson(status: 'ACCEPTED'));
      });
      final auth = await _signedIn(fake);
      final updated = await BookingRepository(auth)
          .transition(9, 'accept', '   ', 'idem-accept');
      expect(updated.status, 'ACCEPTED');
    });

    test('错误透传：404 / 409 保持服务端状态码与文案', () async {
      final fake = _transport((request) {
        if (request.path == 'bookings/404') {
          throw apiFailure(404, '预约不存在');
        }
        throw apiFailure(409, '档期已被预约，请选择其他时间');
      });
      final auth = await _signedIn(fake);
      final repo = BookingRepository(auth);
      await expectLater(
        repo.detail(404),
        throwsA(
          isA<ApiException>()
              .having((error) => error.status, 'status', 404)
              .having((error) => error.message, 'message', '预约不存在'),
        ),
      );
      await expectLater(
        repo.create(
          serviceId: 1,
          packageId: 2,
          scheduleId: 3,
          contactName: '小树',
          contactPhone: '13800000000',
          idempotencyKey: 'idem-conflict',
        ),
        throwsA(
          isA<ApiException>()
              .having((error) => error.status, 'status', 409)
              .having((error) => error.message, 'message', '档期已被预约，请选择其他时间'),
        ),
      );
    });
  });

  group('ScheduleRepository', () {
    test('publicSlots 匿名 GET 创作者公开档期，service_id 可选', () async {
      final fake = FakeTransport((request) {
        expect(request.method, 'GET');
        expect(request.path, 'creators/22/schedules');
        expect(request.bearer, isNull);
        expect(request.body, isNull);
        if (request.query == null) {
          return envelope(<String, dynamic>{
            'items': <Map<String, dynamic>>[_slotJson(id: 1)],
          });
        }
        expect(request.query, <String, String>{'service_id': '11'});
        return envelope(<String, dynamic>{
          'items': <Map<String, dynamic>>[_slotJson(id: 2)],
        });
      });
      final auth = AuthRepository(transport: fake, store: MemorySessionStore());
      final repo = ScheduleRepository(auth);
      final all = await repo.publicSlots(22);
      expect(all.single.id, 1);
      expect(all.single.minutes, 90);
      expect(all.single.remark, '上午');
      final scoped = await repo.publicSlots(22, serviceId: 11);
      expect(scoped.single.id, 2);
      expect(fake.requests, hasLength(2));
    });

    test('mine 携带令牌 GET schedules/mine 并解析占用信息', () async {
      final fake = _transport((request) {
        expect(request.method, 'GET');
        expect(request.path, 'schedules/mine');
        expect(request.bearer, 'access-token');
        expect(request.body, isNull);
        return envelope(<String, dynamic>{
          'items': <Map<String, dynamic>>[
            _ownedJson(id: 5, booked: true, bookingNo: 'BK9'),
            _ownedJson(id: 6, serviceId: null, serviceTitle: null),
          ],
        });
      });
      final auth = await _signedIn(fake);
      final items = await ScheduleRepository(auth).mine();
      expect(items, hasLength(2));
      expect(items[0].id, 5);
      expect(items[0].booked, isTrue);
      expect(items[0].bookingNo, 'BK9');
      expect(items[0].minutes, 90);
      expect(items[1].id, 6);
      expect(items[1].booked, isFalse);
      expect(items[1].serviceId, isNull);
      expect(items[1].serviceTitle, isNull);
    });

    test('create 通用档期 POST schedules 且不带 service_id', () async {
      final fake = _transport((request) {
        expect(request.method, 'POST');
        expect(request.path, 'schedules');
        expect(request.headers['Idempotency-Key'], isNull);
        expect(request.body, <String, dynamic>{
          'start_at': '2026-12-31T10:00:00+08:00',
          'end_at': '2026-12-31T11:00:00+08:00',
          'remark': '上午',
        });
        expect(request.body!.containsKey('service_id'), isFalse);
        return envelope(_ownedJson(id: 5));
      });
      final auth = await _signedIn(fake);
      final created = await ScheduleRepository(auth).create(
        startAt: '2026-12-31T10:00:00+08:00',
        endAt: '2026-12-31T11:00:00+08:00',
        remark: '  上午  ',
      );
      expect(created.id, 5);
      expect(created.minutes, 90);
    });

    test('create 关联服务时 body 附带 service_id', () async {
      final fake = _transport((request) {
        expect(request.method, 'POST');
        expect(request.path, 'schedules');
        expect(request.body, <String, dynamic>{
          'start_at': '2026-12-31T10:00:00+08:00',
          'end_at': '2026-12-31T11:00:00+08:00',
          'remark': '',
          'service_id': 11,
        });
        return envelope(_ownedJson(id: 5));
      });
      final auth = await _signedIn(fake);
      await ScheduleRepository(auth).create(
        startAt: '2026-12-31T10:00:00+08:00',
        endAt: '2026-12-31T11:00:00+08:00',
        serviceId: 11,
      );
    });

    test('delete 发送 DELETE schedules/{id}', () async {
      final fake = _transport((request) {
        expect(request.method, 'DELETE');
        expect(request.path, 'schedules/5');
        expect(request.bearer, 'access-token');
        expect(request.body, isNull);
        return envelope(<String, dynamic>{});
      });
      final auth = await _signedIn(fake);
      await ScheduleRepository(auth).delete(5);
      expect(fake.requests, hasLength(2)); // 登录 + 删除
    });

    test('错误透传：公开档期与需登录接口保留 ApiException', () async {
      final publicFake = FakeTransport((request) {
        throw apiFailure(500, '服务暂不可用');
      });
      await expectLater(
        ScheduleRepository(
          AuthRepository(transport: publicFake, store: MemorySessionStore()),
        ).publicSlots(22),
        throwsA(
          isA<ApiException>()
              .having((error) => error.status, 'status', 500)
              .having((error) => error.message, 'message', '服务暂不可用'),
        ),
      );

      final fake = _transport((request) {
        if (request.path == 'schedules/mine') {
          throw apiFailure(403, '仅创作者可管理档期');
        }
        throw apiFailure(409, '该档期已被预约，无法删除');
      });
      final auth = await _signedIn(fake);
      final repo = ScheduleRepository(auth);
      await expectLater(
        repo.mine(),
        throwsA(
          isA<ApiException>()
              .having((error) => error.status, 'status', 403)
              .having((error) => error.message, 'message', '仅创作者可管理档期'),
        ),
      );
      await expectLater(
        repo.delete(5),
        throwsA(
          isA<ApiException>()
              .having((error) => error.status, 'status', 409)
              .having((error) => error.message, 'message', '该档期已被预约，无法删除'),
        ),
      );
    });
  });
}
