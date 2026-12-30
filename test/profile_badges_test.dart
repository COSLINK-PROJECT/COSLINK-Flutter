import 'package:coslink_flutter/core/auth/auth_controller.dart';
import 'package:coslink_flutter/core/auth/auth_repository.dart';
import 'package:coslink_flutter/core/auth/session_store.dart';
import 'package:coslink_flutter/core/state/app_scope.dart';
import 'package:coslink_flutter/core/state/theme_controller.dart';
import 'package:coslink_flutter/core/theme/coslink_theme.dart';
import 'package:coslink_flutter/features/profile/profile_badges.dart';
import 'package:coslink_flutter/features/profile/profile_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_transport.dart';

void main() {
  group('勋章系统规则', () {
    test('新人报到即可解锁新人勋章，发帖 99 条尚未解锁一级创作勋章', () {
      final badges = evaluateProfileBadges(
        const ProfileBadgeMetrics(signedIn: true, postsCount: 99),
      );
      final newcomer = badges.firstWhere((b) => b.id == 'newcomer');
      final lv1 = badges.firstWhere((b) => b.id == 'creator_lv1');
      final active = badges.firstWhere((b) => b.id == 'active_creator');

      expect(newcomer.title, '新人勋章');
      expect(newcomer.unlocked, isTrue);
      expect(active.unlocked, isTrue);
      expect(lv1.title, '一级创作勋章');
      expect(lv1.unlocked, isFalse);
      expect(lv1.progressLabel, '99 / 100');
    });

    test('发帖满 100 条解锁一级创作勋章，满 300 条解锁二级创作勋章并成为代表勋章', () {
      final lv1Badges = evaluateProfileBadges(
        const ProfileBadgeMetrics(
          signedIn: true,
          postsCount: 100,
          likesReceived: 50,
          isCreator: true,
          servicesCount: 1,
        ),
      );
      expect(
        lv1Badges.firstWhere((b) => b.id == 'creator_lv1').unlocked,
        isTrue,
      );
      expect(lv1Badges.firstWhere((b) => b.id == 'likes_50').unlocked, isTrue);
      expect(
        lv1Badges.firstWhere((b) => b.id == 'verified_creator').unlocked,
        isTrue,
      );
      expect(
        lv1Badges.firstWhere((b) => b.id == 'market_publisher').unlocked,
        isTrue,
      );
      expect(
        lv1Badges.firstWhere((b) => b.id == 'creator_lv2').unlocked,
        isFalse,
      );

      final lv2Badges = evaluateProfileBadges(
        const ProfileBadgeMetrics(signedIn: true, postsCount: 300),
      );
      expect(featuredProfileBadge(lv2Badges)?.id, 'creator_lv2');
    });
  });

  group('ProfileScreen 勋章、发过的帖子/板块与获赞展示', () {
    testWidgets('展示获赞统计、勋章墙弹窗以及发过的帖子/服务/商品板块', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(411, 1200);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final fake = FakeTransport((request) async {
        switch (request.path) {
          case 'users/profile':
            return envelope({
              'id': 7,
              'nickname': '青禾',
              'email': 'qinghe@example.org',
              'roles': ['user', 'creator'],
              'city': '合肥',
              'bio': '记录每一次外景',
              'avatar': null,
            });
          case 'community/users/7':
            return envelope({
              'id': 7,
              'nickname': '青禾',
              'city': '合肥',
              'bio': '记录每一次外景',
              'stats': {
                'posts': 102,
                'followers': 18,
                'following': 6,
                'likes_received': 88,
              },
              'is_mine': true,
              'followed_by_me': false,
              'blocked_by_me': false,
            });
          case 'community/mine':
            return envelope({
              'total': 102,
              'items': [
                {
                  'id': 21,
                  'post_type': 'IMAGE_POST',
                  'title': '秋日漫展返图',
                  'body': '今天光线很好，成片很满意',
                  'status': 'published',
                  'review_status': 'approved',
                  'like_count': 24,
                  'comment_count': 5,
                  'favorite_count': 3,
                  'is_mine': true,
                  'author': {'id': 7, 'nickname': '青禾'},
                },
              ],
            });
          case 'services/mine':
            return envelope({
              'items': [
                {
                  'id': 31,
                  'creator_profile_id': 3,
                  'creator_type': 'photographer',
                  'category_id': 3,
                  'category_code': 'photography',
                  'category_name': '摄影',
                  'title': '漫展场照与日系外景',
                  'description': '含精修',
                  'city': '合肥',
                  'service_mode': 'offline',
                  'status': 'published',
                  'review_reason': '',
                  'packages': [
                    {
                      'id': 1,
                      'name': '基础档',
                      'description': '',
                      'price_fen': 26800,
                      'duration_minutes': 60,
                    },
                  ],
                  'active_bookings': 0,
                  'created_at': '2026-12-01T00:00:00Z',
                  'updated_at': '2026-12-01T00:00:00Z',
                },
              ],
            });
          case 'products/mine':
            return envelope({
              'items': [
                {
                  'id': 41,
                  'title': '银色长假发',
                  'description': '全新未拆',
                  'category_id': 1,
                  'category_code': 'wig',
                  'category_name': '假发',
                  'trade_type': 'online',
                  'price_fen': 12000,
                  'city': '合肥',
                  'status': 'published',
                  'favorite_count': 4,
                  'images': [],
                  'is_mine': true,
                  'created_at': '2026-12-01T00:00:00Z',
                  'updated_at': '2026-12-01T00:00:00Z',
                },
              ],
            });
          default:
            throw StateError('unexpected ${request.method} ${request.path}');
        }
      });

      final store = MemorySessionStore();
      await store.write(const Tokens('access-1', 'refresh-1'));
      final auth = AuthController(
        repository: AuthRepository(transport: fake, store: store),
      );
      await auth.restore();

      await tester.pumpWidget(
        AppScope(
          auth: auth,
          theme: ThemeController(),
          child: MaterialApp(
            theme: CoslinkTheme.light(),
            home: const Scaffold(body: ProfileScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 名片与等级进度、获赞统计
      expect(find.text('青禾'), findsOneWidget);
      expect(find.textContaining('Lv.'), findsOneWidget);
      expect(find.text('我的卡片'), findsOneWidget);
      expect(find.text('夜间模式'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('profile-stat-likes')),
          matching: find.text('88'),
        ),
        findsOneWidget,
      );
      expect(find.text('获赞'), findsOneWidget);
      // 勋章展示（102 帖应解锁新人勋章与一级创作勋章）
      expect(find.text('我的勋章'), findsOneWidget);
      expect(find.text('新人勋章'), findsWidgets);
      expect(find.text('一级创作勋章'), findsWidgets);
      // 发过的帖子与收到的赞
      expect(find.text('我发布的'), findsOneWidget);
      expect(find.text('秋日漫展返图'), findsWidgets);
      expect(find.text('收到 24 赞'), findsOneWidget);
      expect(find.textContaining('已收到 88 个赞'), findsOneWidget);

      // 切换发过的板块：服务 / 商品
      await tester.tap(find.text('服务 1'));
      await tester.pumpAndSettle();
      expect(find.text('漫展场照与日系外景'), findsOneWidget);

      await tester.tap(find.text('商品 1'));
      await tester.pumpAndSettle();
      expect(find.text('银色长假发'), findsOneWidget);

      // 点击「更多」弹出管理抽屉
      await tester.tap(find.byKey(const Key('profile-more-button')));
      await tester.pumpAndSettle();
      expect(find.text('更多服务与管理'), findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      // 打开完整勋章墙
      await tester.tap(find.text('勋章墙'));
      await tester.pumpAndSettle();
      expect(find.text('COSLINK 勋章墙'), findsOneWidget);
      expect(find.text('二级创作勋章'), findsWidgets);
    });

    testWidgets('未登录时不展示我的界面，直接进入独立登录页', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(411, 900);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final fake = FakeTransport((request) async {
        throw StateError('unexpected ${request.method} ${request.path}');
      });
      final auth = AuthController(
        repository: AuthRepository(transport: fake, store: MemorySessionStore()),
      );
      await auth.restore();

      await tester.pumpWidget(
        AppScope(
          auth: auth,
          theme: ThemeController(),
          child: MaterialApp(
            theme: CoslinkTheme.light(),
            home: const Scaffold(body: ProfileScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('login-screen')), findsOneWidget);
      expect(find.text('登录你的二次元创作与同好空间'), findsOneWidget);
      expect(find.text('账号登录'), findsOneWidget);
      expect(find.text('账号与创作足迹'), findsNothing);
      expect(find.text('我的卡片'), findsNothing);
      expect(find.text('我的预约'), findsNothing);
      expect(find.text('我发布的'), findsNothing);
    });
  });
}
