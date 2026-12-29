import 'package:coslink_flutter/core/auth/auth_controller.dart';
import 'package:coslink_flutter/core/auth/auth_repository.dart';
import 'package:coslink_flutter/core/auth/session_store.dart';
import 'package:coslink_flutter/core/state/app_scope.dart';
import 'package:coslink_flutter/core/state/theme_controller.dart';
import 'package:coslink_flutter/core/theme/coslink_theme.dart';
import 'package:coslink_flutter/features/creators/public_creator_screen.dart';
import 'package:coslink_flutter/features/messages/messages_screen.dart';
import 'package:coslink_flutter/features/notifications/notification_models.dart';
import 'package:coslink_flutter/features/notifications/notifications_panel.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_transport.dart';

Map<String, dynamic> _userJson() => {
  'id': 7,
  'nickname': '小树',
  'email': 'tree@example.org',
  'roles': ['user'],
  'phone': '',
  'city': '合肥',
  'bio': '',
  'avatar': null,
};

Future<AuthController> _authController(
  FakeTransport transport, {
  bool signedIn = true,
}) async {
  final store = MemorySessionStore();
  if (signedIn) {
    await store.write(const Tokens('access-1', 'refresh-1'));
  }
  final auth = AuthController(
    repository: AuthRepository(transport: transport, store: store),
  );
  await auth.restore();
  return auth;
}

Widget _app(AuthController auth, Widget home) {
  return AppScope(
    auth: auth,
    theme: ThemeController(),
    child: MaterialApp(theme: CoslinkTheme.light(), home: home),
  );
}

Map<String, dynamic> _likeNotificationJson({int id = 31, bool read = false}) {
  return {
    'id': id,
    'kind': 'community_like',
    'title': '收到新的点赞',
    'body': '阿青 赞了你的动态：周末去拍了一组城市夜景',
    'booking_id': null,
    'actor': {'id': 8, 'nickname': '阿青'},
    'target_type': 'post',
    'target_id': 88,
    'read': read,
    'read_at': read ? '2026-12-29T10:05:00Z' : null,
    'created_at': '2026-12-29T10:00:00Z',
  };
}

Map<String, dynamic> _systemNotificationJson({int id = 30, bool read = false}) {
  return {
    'id': id,
    'kind': 'system',
    'title': '系统维护通知',
    'body': '平台将于今晚维护',
    'booking_id': null,
    'actor': null,
    'target_type': null,
    'target_id': null,
    'read': read,
    'read_at': null,
    'created_at': '2026-12-29T09:00:00Z',
  };
}

Map<String, dynamic> _followNotificationJson({int id = 41, bool read = false}) {
  return {
    'id': id,
    'kind': 'follow',
    'title': '新的关注',
    'body': '阿青 关注了你',
    'booking_id': null,
    'actor': {'id': 8, 'nickname': '阿青'},
    'target_type': 'user',
    'target_id': 8,
    'read': read,
    'read_at': null,
    'created_at': '2026-12-29T10:00:00Z',
  };
}

Map<String, dynamic> _creatorJson() => {
  'id': 3,
  'creator_user_id': 5,
  'creator_type': 'makeup_artist',
  'display_name': '阿妆',
  'service_city': '合肥',
  'introduction': '专注角色妆造',
  'service_title': '角色妆造',
  'price_fen': 19900,
  'services': [],
  'followers_count': 2,
  'followed_by_me': false,
};

void main() {
  group('通知面板', () {
    testWidgets('分类筛选、单条已读并回调跳转目标', (tester) async {
      final opened = <NotificationItem>[];
      final fake = FakeTransport((request) async {
        if (request.method == 'GET' && request.path == 'users/profile') {
          return envelope(_userJson());
        }
        if (request.method == 'GET' && request.path == 'notifications') {
          final category = request.query?['category'] ?? 'all';
          if (category == 'interaction') {
            return envelope({
              'unread': 2,
              'total': 1,
              'category': 'interaction',
              'unread_counts': {
                'all': 2,
                'interaction': 1,
                'booking': 0,
                'system': 1,
              },
              'items': [_likeNotificationJson()],
            });
          }
          return envelope({
            'unread': 2,
            'total': 2,
            'category': 'all',
            'unread_counts': {
              'all': 2,
              'interaction': 1,
              'booking': 0,
              'system': 1,
            },
            'items': [_likeNotificationJson(), _systemNotificationJson()],
          });
        }
        if (request.method == 'POST' && request.path == 'notifications/read') {
          expect(request.body, {
            'ids': [31],
          });
          return envelope({
            'updated': 1,
            'unread': 1,
            'unread_counts': {
              'all': 1,
              'interaction': 0,
              'booking': 0,
              'system': 1,
            },
          });
        }
        throw StateError('unexpected ${request.method} ${request.path}');
      });
      final auth = await _authController(fake);
      await tester.pumpWidget(
        _app(
          auth,
          Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: NotificationsPanel(
                onOpenTarget: (item) async => opened.add(item),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('通知中心'), findsOneWidget);
      expect(find.text('2 条未读 · 共 2 条'), findsOneWidget);
      expect(find.text('收到新的点赞'), findsOneWidget);
      expect(find.text('系统维护通知'), findsOneWidget);
      expect(find.text('查看动态详情 ›'), findsOneWidget);

      // 切到互动分类：只保留点赞通知，未读角标来自 unread_counts。
      await tester.tap(find.text('互动'));
      await tester.pumpAndSettle();
      expect(find.text('系统维护通知'), findsNothing);
      expect(find.text('收到新的点赞'), findsOneWidget);
      expect(find.text('2 条未读 · 互动 1 条'), findsOneWidget);
      expect(fake.requests.last.query, {
        'page': '1',
        'category': 'interaction',
      });

      // 点击未读通知：先标已读，再回调跳转目标。
      await tester.tap(find.text('收到新的点赞'));
      await tester.pumpAndSettle();
      final readCall = fake.requests.lastWhere(
        (request) => request.path == 'notifications/read',
      );
      expect(readCall.method, 'POST');
      expect(readCall.body, {
        'ids': [31],
      });
      expect(opened, hasLength(1));
      expect(opened.single.id, 31);
      expect(opened.single.targetType, 'post');
      expect(opened.single.targetId, 88);
      // 已读回执更新未读总数与分类未读，条目变已读。
      expect(find.text('1 条未读 · 互动 1 条'), findsOneWidget);
    });

    testWidgets('全部标为已读后未读角标清零', (tester) async {
      final fake = FakeTransport((request) async {
        if (request.method == 'GET' && request.path == 'users/profile') {
          return envelope(_userJson());
        }
        if (request.method == 'GET' && request.path == 'notifications') {
          return envelope({
            'unread': 1,
            'total': 1,
            'category': 'all',
            'unread_counts': {
              'all': 1,
              'interaction': 1,
              'booking': 0,
              'system': 0,
            },
            'items': [_likeNotificationJson()],
          });
        }
        if (request.method == 'POST' && request.path == 'notifications/read') {
          expect(request.body, {'all': true});
          return envelope({
            'updated': 1,
            'unread': 0,
            'unread_counts': {
              'all': 0,
              'interaction': 0,
              'booking': 0,
              'system': 0,
            },
          });
        }
        throw StateError('unexpected ${request.method} ${request.path}');
      });
      final auth = await _authController(fake);
      await tester.pumpWidget(
        _app(
          auth,
          Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: NotificationsPanel(onOpenTarget: (_) async {}),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('1 条未读 · 共 1 条'), findsOneWidget);
      expect(find.text('全部标为已读'), findsOneWidget);

      await tester.tap(find.text('全部标为已读'));
      await tester.pumpAndSettle();
      expect(find.text('已将全部通知标为已读'), findsOneWidget);
      expect(find.text('0 条未读 · 共 1 条'), findsOneWidget);
      expect(find.text('全部标为已读'), findsNothing);
    });

    testWidgets('互动分类为空时展示分类空态', (tester) async {
      final fake = FakeTransport((request) async {
        if (request.method == 'GET' && request.path == 'users/profile') {
          return envelope(_userJson());
        }
        if (request.method == 'GET' && request.path == 'notifications') {
          return envelope({
            'unread': 0,
            'total': 0,
            'category': request.query?['category'] ?? 'all',
            'unread_counts': {
              'all': 0,
              'interaction': 0,
              'booking': 0,
              'system': 0,
            },
            'items': [],
          });
        }
        throw StateError('unexpected ${request.method} ${request.path}');
      });
      final auth = await _authController(fake);
      await tester.pumpWidget(
        _app(
          auth,
          Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: NotificationsPanel(onOpenTarget: (_) async {}),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('暂无通知'), findsOneWidget);
      await tester.tap(find.text('互动'));
      await tester.pumpAndSettle();
      expect(find.text('「互动」暂无通知'), findsOneWidget);
    });
  });

  group('消息页通知跳转', () {
    testWidgets('关注通知点击后打开与关注者的会话', (tester) async {
      final fake = FakeTransport((request) async {
        switch ((request.method, request.path)) {
          case ('GET', 'users/profile'):
            return envelope(_userJson());
          case ('GET', 'notifications'):
            return envelope({
              'unread': 1,
              'total': 1,
              'category': 'all',
              'unread_counts': {
                'all': 1,
                'interaction': 1,
                'booking': 0,
                'system': 0,
              },
              'items': [_followNotificationJson()],
            });
          case ('POST', 'notifications/read'):
            return envelope({
              'updated': 1,
              'unread': 0,
              'unread_counts': {
                'all': 0,
                'interaction': 0,
                'booking': 0,
                'system': 0,
              },
            });
          case ('POST', 'conversations'):
            expect(request.body, {'peer_id': 8});
            return envelope({
              'id': 21,
              'peer': {'id': 8, 'nickname': '阿青'},
              'last_message': null,
              'unread_count': 0,
              'updated_at': '2026-12-29T10:00:00Z',
            });
          case ('GET', 'conversations/21/messages'):
            return envelope({
              'conversation': {
                'id': 21,
                'peer': {'id': 8, 'nickname': '阿青'},
              },
              'items': [],
              'has_more': false,
            });
          case ('POST', 'conversations/21/read'):
            return envelope({'unread': 0});
        }
        throw StateError('unexpected ${request.method} ${request.path}');
      });
      final auth = await _authController(fake);
      await tester.pumpWidget(
        _app(auth, const Scaffold(body: MessagesScreen())),
      );
      await tester.pumpAndSettle();

      expect(find.text('消息中心'), findsOneWidget);
      expect(find.text('新的关注'), findsOneWidget);
      await tester.tap(find.text('新的关注'));
      await tester.pumpAndSettle();

      // 已创建/复用会话并进入聊天页。
      expect(find.text('站内私信 · 每 6 秒自动同步'), findsOneWidget);
      final createCall = fake.requests.lastWhere(
        (request) => request.path == 'conversations',
      );
      expect(createCall.method, 'POST');
      expect(createCall.body, {'peer_id': 8});
    });

    testWidgets('互动通知点击后进入动态详情', (tester) async {
      final fake = FakeTransport((request) async {
        switch ((request.method, request.path)) {
          case ('GET', 'users/profile'):
            return envelope(_userJson());
          case ('GET', 'notifications'):
            return envelope({
              'unread': 1,
              'total': 1,
              'category': 'all',
              'unread_counts': {
                'all': 1,
                'interaction': 1,
                'booking': 0,
                'system': 0,
              },
              'items': [_likeNotificationJson()],
            });
          case ('POST', 'notifications/read'):
            return envelope({
              'updated': 1,
              'unread': 0,
              'unread_counts': {
                'all': 0,
                'interaction': 0,
                'booking': 0,
                'system': 0,
              },
            });
          case ('GET', 'community/posts/88'):
            return envelope({
              'id': 88,
              'body': '周末去拍了一组城市夜景',
              'image': null,
              'author': {'id': 7, 'nickname': '小树'},
              'status': 'published',
              'liked_by_me': false,
              'like_count': 1,
              'comment_count': 0,
              'is_mine': true,
              'created_at': '2026-12-29T10:00:00Z',
              'updated_at': '2026-12-29T10:00:00Z',
            });
          case ('GET', 'community/posts/88/comments'):
            return envelope({'total': 0, 'items': []});
        }
        throw StateError('unexpected ${request.method} ${request.path}');
      });
      final auth = await _authController(fake);
      await tester.pumpWidget(
        _app(auth, const Scaffold(body: MessagesScreen())),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('收到新的点赞'));
      await tester.pumpAndSettle();
      // 动态详情页标题与正文可见。
      expect(find.text('动态详情'), findsOneWidget);
      expect(find.text('周末去拍了一组城市夜景'), findsOneWidget);
      expect(
        fake.requests.where((request) => request.path == 'community/posts/88'),
        isNotEmpty,
      );
    });
  });

  group('创作者主页关注与私信', () {
    testWidgets('关注 / 取消关注并展示粉丝数，私信进入聊天页', (tester) async {
      var following = false;
      var followers = 2;
      final fake = FakeTransport((request) async {
        switch ((request.method, request.path)) {
          case ('GET', 'users/profile'):
            return envelope(_userJson());
          case ('GET', 'creators/3'):
            expect(request.bearer, 'access-1');
            return envelope({
              ..._creatorJson(),
              'followers_count': followers,
              'followed_by_me': following,
            });
          case ('POST', 'users/5/follow'):
            expect(request.bearer, 'access-1');
            expect(request.body, const <String, dynamic>{});
            following = true;
            followers += 1;
            return envelope({'following': true, 'followers_count': followers});
          case ('DELETE', 'users/5/follow'):
            expect(request.bearer, 'access-1');
            following = false;
            followers -= 1;
            return envelope({'following': false, 'followers_count': followers});
          case ('POST', 'conversations'):
            expect(request.body, {'peer_id': 5});
            return envelope({
              'id': 11,
              'peer': {'id': 5, 'nickname': '阿妆'},
              'last_message': null,
              'unread_count': 0,
              'updated_at': '2026-12-29T10:00:00Z',
            });
          case ('GET', 'conversations/11/messages'):
            return envelope({
              'conversation': {
                'id': 11,
                'peer': {'id': 5, 'nickname': '阿妆'},
              },
              'items': [],
              'has_more': false,
            });
          case ('POST', 'conversations/11/read'):
            return envelope({'unread': 0});
        }
        throw StateError('unexpected ${request.method} ${request.path}');
      });
      final auth = await _authController(fake);
      await tester.pumpWidget(
        _app(auth, const PublicCreatorScreen(creatorId: 3)),
      );
      await tester.pumpAndSettle();

      expect(find.text('阿妆'), findsOneWidget);
      expect(find.text('2 人关注'), findsOneWidget);
      expect(find.text('+ 关注'), findsOneWidget);
      expect(find.text('私信 TA'), findsOneWidget);

      // 关注
      await tester.tap(find.text('+ 关注'));
      await tester.pumpAndSettle();
      expect(find.text('已关注'), findsOneWidget);
      expect(find.text('3 人关注 · 你已关注'), findsOneWidget);
      expect(find.text('已关注，对方会收到关注通知'), findsOneWidget);
      expect(
        fake.requests
            .where((request) => request.path == 'users/5/follow')
            .single
            .method,
        'POST',
      );

      // 取消关注
      await tester.tap(find.text('已关注'));
      await tester.pumpAndSettle();
      expect(find.text('+ 关注'), findsOneWidget);
      expect(find.text('2 人关注'), findsOneWidget);
      expect(find.text('已取消关注'), findsOneWidget);
      expect(
        fake.requests
            .where((request) => request.path == 'users/5/follow')
            .last
            .method,
        'DELETE',
      );

      // 私信：创建会话并进入聊天页
      await tester.tap(find.text('私信 TA'));
      await tester.pumpAndSettle();
      expect(find.text('站内私信 · 每 6 秒自动同步'), findsOneWidget);
      final conversationCall = fake.requests.lastWhere(
        (request) => request.path == 'conversations',
      );
      expect(conversationCall.method, 'POST');
      expect(conversationCall.body, {'peer_id': 5});
    });

    testWidgets('游客点击关注弹出内嵌登录，不发写请求', (tester) async {
      final fake = FakeTransport((request) async {
        if (request.method == 'GET' && request.path == 'creators/3') {
          expect(request.bearer, isNull);
          return envelope({
            ..._creatorJson(),
            'followers_count': 2,
            'followed_by_me': false,
          });
        }
        throw StateError('unexpected ${request.method} ${request.path}');
      });
      final auth = await _authController(fake, signedIn: false);
      await tester.pumpWidget(
        _app(auth, const PublicCreatorScreen(creatorId: 3)),
      );
      await tester.pumpAndSettle();

      expect(find.text('+ 关注'), findsOneWidget);
      await tester.tap(find.text('+ 关注'));
      await tester.pumpAndSettle();
      expect(find.text('登录后才能关注创作者'), findsOneWidget);
      expect(find.byType(TextField), findsAtLeastNWidgets(2));
      expect(
        fake.requests.where((request) => request.path == 'users/5/follow'),
        isEmpty,
      );
    });
  });
}
