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

Map<String, dynamic> _notificationJson({
  int id = 12,
  String kind = 'booking_accepted',
  String title = '预约已接单',
  String body = '妆娘已接受你的预约，请查看详情。',
  Object? bookingId = 34,
  Object? actor,
  Object? targetType,
  Object? targetId,
  bool read = false,
  Object? readAt,
  String createdAt = '2026-12-29T10:00:00Z',
}) {
  return {
    'id': id,
    'kind': kind,
    'title': title,
    'body': body,
    'booking_id': bookingId,
    'actor': actor,
    'target_type': targetType,
    'target_id': targetId,
    'read': read,
    'read_at': readAt,
    'created_at': createdAt,
  };
}

void main() {
  group('notificationKindLabel', () {
    test('覆盖预约、互动、系统与审核类型', () {
      const expected = <String, String>{
        'booking_created': '新预约',
        'booking_accepted': '已接单',
        'booking_rejected': '已拒绝',
        'booking_cancelled': '已取消',
        'booking_started': '服务开始',
        'booking_completed': '已完成',
        'booking_disputed': '争议提醒',
        'booking_resolved': '平台处理',
        'booking_reviewed': '收到评价',
        'service_approved': '服务审核',
        'service_rejected': '服务审核',
        'service_offline': '服务下架',
        'community_comment': '社区评论',
        'community_like': '社区点赞',
        'community_moderation': '内容审核',
        'follow': '新增关注',
        'system': '系统',
        'report_result': '举报处理',
        'review_moderation': '评价处理',
      };
      expected.forEach((kind, label) {
        expect(notificationKindLabel(kind), label, reason: kind);
      });
      expect(notificationKindLabel('unknown_kind'), '通知');
      expect(notificationKindLabel(''), '通知');
    });
  });

  group('通知分类', () {
    test('与 PHP NotificationSupport 规则一致', () {
      for (final kind in ['community_comment', 'community_like', 'follow']) {
        expect(
          notificationCategoryOfKind(kind),
          notificationCategoryInteraction,
          reason: kind,
        );
      }
      for (final kind in [
        'booking_created',
        'booking_completed',
        'booking_reviewed',
      ]) {
        expect(
          notificationCategoryOfKind(kind),
          notificationCategoryBooking,
          reason: kind,
        );
      }
      for (final kind in [
        'system',
        'service_approved',
        'community_moderation',
        'report_result',
        'review_moderation',
        'unknown_kind',
      ]) {
        expect(
          notificationCategoryOfKind(kind),
          notificationCategorySystem,
          reason: kind,
        );
      }
    });

    test('分类文案与常量', () {
      expect(notificationCategories, [
        'all',
        'interaction',
        'booking',
        'system',
      ]);
      expect(notificationCategoryLabel('all'), '全部');
      expect(notificationCategoryLabel('interaction'), '互动');
      expect(notificationCategoryLabel('booking'), '预约');
      expect(notificationCategoryLabel('system'), '系统');
      expect(notificationCategoryLabel('other'), '全部');
    });
  });

  group('NotificationActor', () {
    test('解析并生成展示名与首字', () {
      const actor = NotificationActor(id: 9, nickname: '阿青');
      expect(actor.displayName, '阿青');
      expect(actor.initial, '阿');

      const blank = NotificationActor(id: 9, nickname: '   ');
      expect(blank.displayName, '用户 9');
      expect(blank.initial, '用');

      const emoji = NotificationActor(id: 10, nickname: '🌸花花');
      expect(emoji.initial, '🌸');
    });
  });

  group('NotificationItem.fromJson', () {
    test('解析完整字段（含触发者与跳转目标）', () {
      final item = NotificationItem.fromJson(
        _notificationJson(
          actor: {'id': 9, 'nickname': '阿青'},
          targetType: 'booking',
          targetId: 34,
        ),
      );
      expect(item.id, 12);
      expect(item.kind, 'booking_accepted');
      expect(item.kindLabel, '已接单');
      expect(item.effectiveCategory, notificationCategoryBooking);
      expect(item.title, '预约已接单');
      expect(item.body, '妆娘已接受你的预约，请查看详情。');
      expect(item.bookingId, 34);
      expect(item.actor?.id, 9);
      expect(item.actor?.nickname, '阿青');
      expect(item.targetType, 'booking');
      expect(item.targetId, 34);
      expect(item.hasNavigableTarget, isTrue);
      expect(item.targetHint, '查看预约详情 ›');
      expect(item.read, isFalse);
      expect(item.readAt, isNull);
      expect(item.createdAt, '2026-12-29T10:00:00Z');
    });

    test('互动通知带 actor 与 post/user 跳转目标', () {
      final like = NotificationItem.fromJson(
        _notificationJson(
          kind: 'community_like',
          title: '收到新的点赞',
          bookingId: null,
          actor: {'id': '15', 'nickname': '小光'},
          targetType: 'post',
          targetId: '88',
        ),
      );
      expect(like.effectiveCategory, notificationCategoryInteraction);
      expect(like.kindLabel, '社区点赞');
      expect(like.actor?.id, 15);
      expect(like.hasNavigableTarget, isTrue);
      expect(like.targetHint, '查看动态详情 ›');
      expect(like.bookingId, isNull);

      final follow = NotificationItem.fromJson(
        _notificationJson(
          kind: 'follow',
          title: '新的关注',
          bookingId: null,
          actor: {'id': 15, 'nickname': '小光'},
          targetType: 'user',
          targetId: 15,
        ),
      );
      expect(follow.effectiveCategory, notificationCategoryInteraction);
      expect(follow.kindLabel, '新增关注');
      expect(follow.hasNavigableTarget, isTrue);
      expect(follow.targetHint, '给 TA 发私信 ›');
    });

    test('旧服务端只返回 booking_id 时按预约跳转兜底', () {
      final legacy = NotificationItem.fromJson(
        _notificationJson(bookingId: 56, targetType: null, targetId: null),
      );
      expect(legacy.targetType, 'booking');
      expect(legacy.targetId, 56);
      expect(legacy.hasNavigableTarget, isTrue);

      final system = NotificationItem.fromJson(
        _notificationJson(
          kind: 'system',
          bookingId: null,
          targetType: null,
          targetId: null,
        ),
      );
      expect(system.targetType, isNull);
      expect(system.targetId, isNull);
      expect(system.hasNavigableTarget, isFalse);
      expect(system.targetHint, '');
      expect(system.effectiveCategory, notificationCategorySystem);
    });

    test('service/report 目标不可跳转；未知 actor 与非法 id 安全丢弃', () {
      final service = NotificationItem.fromJson(
        _notificationJson(
          kind: 'service_approved',
          bookingId: null,
          targetType: 'service',
          targetId: 7,
          actor: {'id': 0, 'nickname': 'x'},
        ),
      );
      expect(service.hasNavigableTarget, isFalse);
      expect(service.actor, isNull);
      expect(service.targetHint, '');

      final badTarget = NotificationItem.fromJson(
        _notificationJson(
          bookingId: null,
          targetType: 'post',
          targetId: 'abc',
          actor: 'oops',
        ),
      );
      expect(badTarget.targetType, 'post');
      expect(badTarget.targetId, isNull);
      expect(badTarget.hasNavigableTarget, isFalse);
      expect(badTarget.actor, isNull);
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
        NotificationItem.fromJson({...base, 'booking_id': -3}).bookingId,
        isNull,
      );
      expect(
        NotificationItem.fromJson({...base, 'booking_id': '56'}).bookingId,
        56,
      );
    });

    test('read_at 为空时视为 null，缺失字段安全', () {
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
      expect(sparse.actor, isNull);
      expect(sparse.targetType, isNull);
      expect(sparse.read, isFalse);
    });

    test('copyWith 只更新已读状态与已读时间并保留 actor/target', () {
      final item = NotificationItem.fromJson(
        _notificationJson(
          kind: 'booking_disputed',
          title: '争议提醒',
          body: '平台已介入处理',
          bookingId: 8,
          actor: {'id': 9, 'nickname': '阿青'},
          targetType: 'booking',
          targetId: 8,
        ),
      );
      final read = item.copyWith(read: true, readAt: item.createdAt);
      expect(read.read, isTrue);
      expect(read.readAt, '2026-12-29T10:00:00Z');
      expect(read.id, 12);
      expect(read.kindLabel, '争议提醒');
      expect(read.title, '争议提醒');
      expect(read.body, '平台已介入处理');
      expect(read.bookingId, 8);
      expect(read.actor?.id, 9);
      expect(read.targetType, 'booking');
      expect(read.targetId, 8);
      expect(read.createdAt, item.createdAt);

      final untouched = item.copyWith();
      expect(untouched.read, isFalse);
      expect(untouched.readAt, isNull);
    });
  });

  group('NotificationPage.fromJson', () {
    test('解析未读数、分类、各分类未读与条目', () {
      final page = NotificationPage.fromJson({
        'unread': '3',
        'total': 5,
        'category': 'interaction',
        'unread_counts': {
          'all': 3,
          'interaction': 2,
          'booking': 0,
          'system': 1,
        },
        'items': [
          _notificationJson(
            id: 1,
            kind: 'community_like',
            title: '收到新的点赞',
            bookingId: null,
            actor: {'id': 9, 'nickname': '阿青'},
            targetType: 'post',
            targetId: 5,
          ),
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
      expect(page.category, 'interaction');
      expect(page.unreadFor('all'), 3);
      expect(page.unreadFor('interaction'), 2);
      expect(page.unreadFor('booking'), 0);
      expect(page.unreadFor('system'), 1);
      expect(page.unreadFor('missing'), 0);
      expect(page.items, hasLength(2));
      expect(page.items.first.id, 1);
      expect(page.items.first.actor?.nickname, '阿青');
      expect(page.items.first.targetId, 5);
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
      expect(empty.category, 'all');
      expect(empty.unreadCounts, {
        'all': 0,
        'interaction': 0,
        'booking': 0,
        'system': 0,
      });
      expect(empty.items, isEmpty);

      final malformed = NotificationPage.fromJson({
        'unread': 'abc',
        'total': null,
        'category': 'nope',
        'unread_counts': 'oops',
        'items': 'not-a-list',
      });
      expect(malformed.unread, 0);
      expect(malformed.total, 0);
      expect(malformed.category, 'all');
      expect(malformed.unreadFor('all'), 0);
      expect(malformed.items, isEmpty);

      // 缺少 unread_counts 时仅回退 all=unread，其余为 0。
      final legacy = NotificationPage.fromJson({'unread': 2, 'total': 2});
      expect(legacy.unreadFor('all'), 2);
      expect(legacy.unreadFor('interaction'), 0);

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

  group('NotificationReadReceipt.fromJson', () {
    test('解析更新条数、剩余未读与各分类未读', () {
      final receipt = NotificationReadReceipt.fromJson({
        'updated': 2,
        'unread': 4,
        'unread_counts': {
          'all': 4,
          'interaction': 1,
          'booking': 2,
          'system': 1,
        },
      });
      expect(receipt.updated, 2);
      expect(receipt.unread, 4);
      expect(receipt.unreadCounts['interaction'], 1);
      expect(receipt.unreadCounts['booking'], 2);
      expect(receipt.unreadCounts['system'], 1);

      final legacy = NotificationReadReceipt.fromJson({
        'updated': 1,
        'unread': 3,
      });
      expect(legacy.unreadFor('all'), 3);
      expect(legacy.unreadFor('interaction'), 0);
    });
  });

  group('NotificationRepository', () {
    test('list 默认 GET notifications?page= 并解析含分类未读的分页', () async {
      final (:auth, :transport) = await _signedInAuth((request) async {
        return envelope({
          'unread': 2,
          'total': 22,
          'category': 'all',
          'unread_counts': {
            'all': 2,
            'interaction': 1,
            'booking': 1,
            'system': 0,
          },
          'items': [
            _notificationJson(
              id: 9,
              kind: 'booking_created',
              title: '新预约',
              body: '有新的预约等待确认',
              bookingId: 5,
              targetType: 'booking',
              targetId: 5,
            ),
          ],
        });
      });
      final repo = NotificationRepository(auth);

      final page = await repo.list(page: 2);
      expect(page.unread, 2);
      expect(page.total, 22);
      expect(page.category, 'all');
      expect(page.unreadFor('interaction'), 1);
      expect(page.items.single.id, 9);
      expect(page.items.single.kindLabel, '新预约');
      expect(page.items.single.bookingId, 5);
      expect(page.items.single.targetId, 5);

      final call = transport.requests.last;
      expect(call.method, 'GET');
      expect(call.path, 'notifications');
      expect(call.query, {'page': '2'});
      expect(call.body, isNull);
      expect(call.bearer, 'access-1');

      // 默认分类 all 不发送 category 参数（兼容旧服务端）。
      await repo.list();
      expect(transport.requests.last.query, {'page': '1'});

      await expectLater(repo.list(page: 0), throwsArgumentError);
      expect(transport.requests.last.query, {'page': '1'});
    });

    test('list 指定 category 时携带 category 查询参数', () async {
      final (:auth, :transport) = await _signedInAuth((request) async {
        return envelope({
          'unread': 3,
          'total': 1,
          'category': 'interaction',
          'unread_counts': {
            'all': 3,
            'interaction': 1,
            'booking': 1,
            'system': 1,
          },
          'items': [
            _notificationJson(
              id: 3,
              kind: 'follow',
              title: '新的关注',
              bookingId: null,
              actor: {'id': 8, 'nickname': '阿青'},
              targetType: 'user',
              targetId: 8,
            ),
          ],
        });
      });
      final repo = NotificationRepository(auth);
      final page = await repo.list(category: 'interaction');
      expect(page.category, 'interaction');
      expect(page.total, 1);
      expect(page.items.single.kindLabel, '新增关注');
      expect(transport.requests.last.query, {
        'page': '1',
        'category': 'interaction',
      });

      await expectLater(repo.list(category: 'unknown'), throwsArgumentError);
      expect(transport.requests.last.query, {
        'page': '1',
        'category': 'interaction',
      });
    });

    test('readAll 发送 POST {all: true} 并返回回执', () async {
      final (:auth, :transport) = await _signedInAuth((request) async {
        return envelope({
          'updated': 3,
          'unread': 0,
          'unread_counts': {
            'all': 0,
            'interaction': 0,
            'booking': 0,
            'system': 0,
          },
        });
      });
      final receipt = await NotificationRepository(auth).readAll();
      expect(receipt.updated, 3);
      expect(receipt.unread, 0);
      expect(receipt.unreadFor('interaction'), 0);
      final call = transport.requests.last;
      expect(call.method, 'POST');
      expect(call.path, 'notifications/read');
      expect(call.body, {'all': true});
      expect(call.bearer, 'access-1');
      expect(call.query, isNull);
    });

    test('readIds 去重保序并返回回执', () async {
      final (:auth, :transport) = await _signedInAuth((request) async {
        return envelope({
          'updated': 2,
          'unread': 4,
          'unread_counts': {
            'all': 4,
            'interaction': 2,
            'booking': 1,
            'system': 1,
          },
        });
      });
      final repo = NotificationRepository(auth);

      final receipt = await repo.readIds([5, 2, 5, 9, 2]);
      expect(receipt.updated, 2);
      expect(receipt.unread, 4);
      expect(receipt.unreadFor('interaction'), 2);
      final call = transport.requests.last;
      expect(call.method, 'POST');
      expect(call.path, 'notifications/read');
      expect(call.body, {
        'ids': [5, 2, 9],
      });
      expect(call.bearer, 'access-1');

      // 去重后只剩 1 个，即使传入 150 项也合法。
      final deduped = await repo.readIds(List<int>.filled(150, 7));
      expect(deduped.unread, 4);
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
