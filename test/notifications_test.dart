import 'dart:async';

import 'package:coslink_flutter/core/api/api_client.dart';
import 'package:coslink_flutter/core/auth/auth_repository.dart';
import 'package:coslink_flutter/core/auth/session_store.dart';
import 'package:coslink_flutter/features/notifications/notification_models.dart';
import 'package:coslink_flutter/features/notifications/notification_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_transport.dart';

/// 用 FakeTransport 完成一次假登录，返回带会话令牌的 AuthRepository 与传输替身。
Future<({AuthRepository auth, FakeTransport transport})> _signedInAuth(
  FutureOr<Map<String, dynamic>> Function(FakeRequest request) handler,
) async {
  final transport = FakeTransport((request) {
    if (request.method == 'POST' && request.path == 'auth/login') {
      return envelope({
        'user': {
          'id': 7,
          'nickname': '小树',
          'email': 'tree@example.com',
          'roles': ['user'],
        },
        'access_token': 'access-1',
        'refresh_token': 'refresh-1',
      });
    }
    return handler(request);
  });
  final auth = AuthRepository(
    transport: transport,
    store: MemorySessionStore(),
  );
  await auth.login('tree@example.com', 'password1234');
  return (auth: auth, transport: transport);
}

void main() {
  group('notificationKindLabel', () {
    test('映射与 Android 逐字一致', () {
      const expected = <String, String>{
        'booking_created': '新预约',
        'booking_accepted': '已接单',
        'booking_rejected': '已拒绝',
        'booking_cancelled': '已取消',
        'booking_started': '服务开始',
        'booking_completed': '已完成',
        'booking_disputed': '争议提醒',
        'booking_resolved': '平台处理',
        'service_approved': '服务审核',
      };
      expected.forEach((kind, label) {
        expect(notificationKindLabel(kind), label, reason: kind);
      });
      expect(notificationKindLabel('community_comment'), '社区评论');
      expect(notificationKindLabel('unknown_kind'), '通知');
      expect(notificationKindLabel(''), '通知');
    });
  });

  group('NotificationItem.fromJson', () {
    test('完整字段解析', () {
      final item = NotificationItem.fromJson({
        'id': 12,
        'kind': 'booking_accepted',
        'title': '预约已接单',
        'body': '妆娘已接受你的预约，请查看详情。',
        'booking_id': 34,
        'read': false,
        'read_at': null,
        'created_at': '2026-12-29T10:00:00Z',
      });
      expect(item.id, 12);
      expect(item.kind, 'booking_accepted');
      expect(item.kindLabel, '已接单');
      expect(item.title, '预约已接单');
      expect(item.body, '妆娘已接受你的预约，请查看详情。');
      expect(item.bookingId, 34);
      expect(item.read, isFalse);
      expect(item.readAt, isNull);
      expect(item.createdAt, '2026-12-29T10:00:00Z');
    });

    test('booking_id 为 null、0 或负数时视为 null', () {
      final base = <String, dynamic>{
        'id': 1,
        'kind': 'booking_created',
        'title': '新预约',
        'body': '',
        'read': false,
        'created_at': '2026-12-29T10:00:00Z',
      };
      expect(
        NotificationItem.fromJson({...base, 'booking_id': null}).bookingId,
        isNull,
      );
      expect(
        NotificationItem.fromJson({...base, 'booking_id': 0}).bookingId,
        isNull,
      );
      expect(
        NotificationItem.fromJson({...base, 'booking_id': '0'}).bookingId,
        isNull,
      );
      expect(
        NotificationItem.fromJson({...base, 'booking_id': -3}).bookingId,
        isNull,
      );
      expect(
        NotificationItem.fromJson({...base, 'booking_id': '56'}).bookingId,
        56,
      );
    });

    test('read_at 为空时视为 null，未知 kind 归为通知，缺失字段安全', () {
      final item = NotificationItem.fromJson({
        'id': '8',
        'kind': 'community_comment',
        'title': '',
        'body': null,
        'booking_id': null,
        'read': true,
        'read_at': '',
        'created_at': '2026-12-29T11:00:00Z',
      });
      expect(item.id, 8);
      expect(item.kindLabel, '社区评论');
      expect(item.title, '');
      expect(item.body, '');
      expect(item.read, isTrue);
      expect(item.readAt, isNull);

      final sparse = NotificationItem.fromJson({
        'id': 9,
        'kind': 'service_approved',
        'read': false,
        'read_at': null,
        'created_at': '2026-12-29T11:00:00Z',
      });
      expect(sparse.kindLabel, '服务审核');
      expect(sparse.readAt, isNull);
      expect(sparse.title, '');
      expect(sparse.body, '');
      expect(sparse.bookingId, isNull);
      expect(sparse.read, isFalse);
    });

    test('copyWith 只更新已读状态与已读时间', () {
      final item = NotificationItem.fromJson({
        'id': 3,
        'kind': 'booking_disputed',
        'title': '争议提醒',
        'body': '平台已介入处理',
        'booking_id': 8,
        'read': false,
        'read_at': null,
        'created_at': '2026-12-29T12:00:00Z',
      });
      final read = item.copyWith(read: true, readAt: item.createdAt);
      expect(read.read, isTrue);
      expect(read.readAt, '2026-12-29T12:00:00Z');
      expect(read.id, 3);
      expect(read.kindLabel, '争议提醒');
      expect(read.title, '争议提醒');
      expect(read.body, '平台已介入处理');
      expect(read.bookingId, 8);
      expect(read.createdAt, item.createdAt);

      final untouched = item.copyWith();
      expect(untouched.read, isFalse);
      expect(untouched.readAt, isNull);
    });
  });

  group('NotificationPage.fromJson', () {
    test('解析未读数、总数与条目', () {
      final page = NotificationPage.fromJson({
        'unread': '3',
        'total': 5,
        'items': [
          {
            'id': 1,
            'kind': 'booking_created',
            'title': '新预约',
            'body': '正文',
            'booking_id': 2,
            'read': false,
            'read_at': null,
            'created_at': '2026-12-29T10:00:00Z',
          },
          {
            'id': '2',
            'kind': 'unknown',
            'title': '系统消息',
            'body': '',
            'booking_id': 0,
            'read': true,
            'read_at': '2026-12-29T10:05:00Z',
            'created_at': '2026-12-29T10:01:00Z',
          },
        ],
      });
      expect(page.unread, 3);
      expect(page.total, 5);
      expect(page.items, hasLength(2));
      expect(page.items.first.id, 1);
      expect(page.items.first.bookingId, 2);
      expect(page.items.last.id, 2);
      expect(page.items.last.bookingId, isNull);
      expect(page.items.last.kindLabel, '通知');
      expect(page.items.last.read, isTrue);
      expect(page.items.last.readAt, '2026-12-29T10:05:00Z');
    });

    test('字段缺失或类型异常时容错', () {
      final empty = NotificationPage.fromJson(const <String, dynamic>{});
      expect(empty.unread, 0);
      expect(empty.total, 0);
      expect(empty.items, isEmpty);

      final malformed = NotificationPage.fromJson({
        'unread': 'abc',
        'total': null,
        'items': 'not-a-list',
      });
      expect(malformed.unread, 0);
      expect(malformed.total, 0);
      expect(malformed.items, isEmpty);

      final mixed = NotificationPage.fromJson({
        'unread': 1,
        'total': 1,
        'items': [
          'bad',
          {'id': 4, 'kind': 'booking_completed', 'title': '已完成'},
        ],
      });
      expect(mixed.items, hasLength(1));
      expect(mixed.items.single.id, 4);
      expect(mixed.items.single.kindLabel, '已完成');
    });
  });

  group('NotificationRepository', () {
    test('list 发送 GET notifications?page= 并解析分页', () async {
      final (:auth, :transport) = await _signedInAuth((request) async {
        return envelope({
          'unread': 2,
          'total': 22,
          'items': [
            {
              'id': 9,
              'kind': 'booking_created',
              'title': '新预约',
              'body': '有新的预约等待确认',
              'booking_id': 5,
              'read': false,
              'read_at': null,
              'created_at': '2026-12-29T10:00:00Z',
            },
          ],
        });
      });
      final repo = NotificationRepository(auth);

      final page = await repo.list(page: 2);
      expect(page.unread, 2);
      expect(page.total, 22);
      expect(page.items.single.id, 9);
      expect(page.items.single.kindLabel, '新预约');
      expect(page.items.single.bookingId, 5);

      final call = transport.requests.last;
      expect(call.method, 'GET');
      expect(call.path, 'notifications');
      expect(call.query, {'page': '2'});
      expect(call.body, isNull);
      expect(call.bearer, 'access-1');

      await repo.list();
      expect(transport.requests.last.query, {'page': '1'});

      await expectLater(repo.list(page: 0), throwsArgumentError);
      expect(transport.requests.last.query, {'page': '1'});
    });

    test('readAll 发送 POST {all: true} 并返回未读数', () async {
      final (:auth, :transport) = await _signedInAuth((request) async {
        return envelope({'updated': 3, 'unread': 0});
      });
      final left = await NotificationRepository(auth).readAll();
      expect(left, 0);
      final call = transport.requests.last;
      expect(call.method, 'POST');
      expect(call.path, 'notifications/read');
      expect(call.body, {'all': true});
      expect(call.bearer, 'access-1');
      expect(call.query, isNull);
    });

    test('readIds 去重保序并返回未读数', () async {
      final (:auth, :transport) = await _signedInAuth((request) async {
        return envelope({'updated': 3, 'unread': 4});
      });
      final repo = NotificationRepository(auth);

      final left = await repo.readIds([5, 2, 5, 9, 2]);
      expect(left, 4);
      final call = transport.requests.last;
      expect(call.method, 'POST');
      expect(call.path, 'notifications/read');
      expect(call.body, {
        'ids': [5, 2, 9],
      });
      expect(call.bearer, 'access-1');

      // 去重后只剩 1 个，即使传入 150 项也合法。
      final deduped = await repo.readIds(List<int>.filled(150, 7));
      expect(deduped, 4);
      expect(transport.requests.last.body, {
        'ids': [7],
      });
    });

    test('readIds 校验 1–100 个正整数', () async {
      final (:auth, :transport) = await _signedInAuth((request) async {
        fail('非法 ids 不应发起网络请求');
      });
      final repo = NotificationRepository(auth);
      await expectLater(repo.readIds(const <int>[]), throwsArgumentError);
      await expectLater(
        repo.readIds(List<int>.generate(101, (index) => index + 1)),
        throwsArgumentError,
      );
      await expectLater(repo.readIds(const [0]), throwsArgumentError);
      await expectLater(repo.readIds(const [3, -1]), throwsArgumentError);
      expect(
        transport.requests.where(
          (request) => request.path == 'notifications/read',
        ),
        isEmpty,
      );
    });

    test('ApiException 错误透传', () async {
      final auth = (await _signedInAuth((request) async {
        throw apiFailure(503, '服务暂不可用，请稍后再试');
      })).auth;
      final repo = NotificationRepository(auth);
      final matcher = throwsA(
        isA<ApiException>()
            .having((error) => error.message, 'message', '服务暂不可用，请稍后再试')
            .having((error) => error.status, 'status', 503),
      );
      await expectLater(repo.list(), matcher);
      await expectLater(repo.readAll(), matcher);
      await expectLater(repo.readIds([1]), matcher);
    });

    test('传输异常原样抛出', () async {
      final auth = (await _signedInAuth((request) async {
        throw const TransportException('连接被拒绝');
      })).auth;
      final repo = NotificationRepository(auth);
      await expectLater(repo.list(), throwsA(isA<TransportException>()));
      await expectLater(repo.readAll(), throwsA(isA<TransportException>()));
      await expectLater(repo.readIds([1]), throwsA(isA<TransportException>()));
    });
  });
}
