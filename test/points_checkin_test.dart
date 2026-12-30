import 'package:coslink_flutter/core/auth/auth_controller.dart';
import 'package:coslink_flutter/core/auth/auth_repository.dart';
import 'package:coslink_flutter/core/auth/session_store.dart';
import 'package:coslink_flutter/core/state/app_scope.dart';
import 'package:coslink_flutter/core/state/points_controller.dart';
import 'package:coslink_flutter/core/state/theme_controller.dart';
import 'package:coslink_flutter/core/theme/coslink_theme.dart';
import 'package:coslink_flutter/features/profile/profile_badges.dart';
import 'package:coslink_flutter/features/profile/profile_screen.dart';
import 'package:coslink_flutter/features/shell/main_shell.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_transport.dart';

void main() {
  group('积分等级与每日签到规则', () {
    test('每日签到首日 +10，同日重复不加分，连签第 3 天 +15、第 7 天 +30，断签重计', () async {
      var now = DateTime(2026, 12, 1, 9, 0);
      final controller = PointsController(
        store: MemoryPointsStore(),
        clock: () => now,
      );
      await controller.bindAccount(7);

      final day1 = await controller.checkInToday();
      expect(day1.alreadyCheckedIn, isFalse);
      expect(day1.earnedPoints, 10);
      expect(day1.streakDays, 1);

      final dup = await controller.checkInToday();
      expect(dup.alreadyCheckedIn, isTrue);
      expect(dup.earnedPoints, 0);

      // 连续签到第 2、3、4、5、6、7 天
      final earnedByDay = <int>[10];
      for (var d = 2; d <= 7; d++) {
        now = DateTime(2026, 12, d, 9, 0);
        final res = await controller.checkInToday();
        expect(res.streakDays, d);
        earnedByDay.add(res.earnedPoints);
      }
      expect(earnedByDay, [10, 10, 15, 10, 10, 10, 30]);
      expect(controller.state.totalCheckInDays, 7);
      expect(controller.state.totalCheckInPoints, 95);

      // 跳过 1 天（12 月 9 日）后连签归零重计
      now = DateTime(2026, 12, 9, 9, 0);
      expect(controller.effectiveStreakDays, 0);
      final reset = await controller.checkInToday();
      expect(reset.streakDays, 1);
      expect(reset.earnedPoints, 10);
    });

    test('解锁勋章（含新人勋章、坚持签到、一级创作勋章）可叠加积分并驱动等级提升', () {
      const metrics = ProfileBadgeMetrics(
        signedIn: true,
        postsCount: 100,
        likesReceived: 50,
        isCreator: true,
        servicesCount: 1,
        checkInDays: 7,
        checkInPoints: 95,
      );
      final badges = evaluateProfileBadges(metrics);
      final level = computeProfileLevel(metrics, badges);

      // 已解锁：新人(20)+新芽(30)+坚持签到(50)+活跃(80)+一级创作(300)+获赞(100)+认证(150)+板块(60) = 790
      expect(level.badgePoints, 790);
      expect(level.checkInPoints, 95);
      // 互动：100*5 + 50*2 + 1*15 = 615
      expect(level.activityPoints, 615);
      expect(level.exp, 790 + 95 + 615);
      expect(level.level, 5); // 1500+ => Lv.5
      expect(level.title, '社区达人');
    });
  });

  group('启动每日签到弹窗与积分等级中心', () {
    testWidgets('启动主壳自动弹出每日签到弹窗，点击立即签到 +10 积分', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final fake = FakeTransport((r) {
        if (r.path == 'meta') return envelope({'announcement': ''});
        return envelope({'total': 0, 'items': []});
      });
      final auth = AuthController(
        repository: AuthRepository(transport: fake, store: MemorySessionStore()),
      );
      await auth.restore();
      final points = PointsController(
        store: MemoryPointsStore(),
        clock: () => DateTime(2026, 12, 30, 10, 0),
        autoPromptCheckIn: true,
      );
      await points.bindAccount(null);

      await tester.pumpWidget(
        AppScope(
          auth: auth,
          theme: ThemeController(),
          points: points,
          child: MaterialApp(
            theme: CoslinkTheme.light(),
            home: const MainShell(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('daily-checkin-dialog')), findsOneWidget);
      expect(find.text('每日签到领积分'), findsOneWidget);
      expect(find.text('立即签到 +10 积分'), findsOneWidget);

      await tester.tap(find.byKey(const Key('daily-checkin-confirm')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('daily-checkin-dialog')), findsNothing);
      expect(points.checkedInToday, isTrue);
      expect(points.state.totalCheckInPoints, 10);
      expect(find.textContaining('签到成功！+10 积分'), findsOneWidget);
    });

    testWidgets('我的页面点击等级进度条打开积分与等级中心，支持现场签到并更新总积分', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(411, 900);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final fake = FakeTransport((r) {
        if (r.path == 'users/profile') {
          return envelope({
            'id': 7,
            'nickname': '小树',
            'email': 'tree@example.org',
            'roles': ['user'],
            'city': '合肥',
            'bio': '',
          });
        }
        return envelope({'total': 0, 'items': []});
      });
      final store = MemorySessionStore();
      await store.write(const Tokens('access', 'refresh'));
      final auth = AuthController(
        repository: AuthRepository(transport: fake, store: store),
      );
      await auth.restore();
      final points = PointsController(
        store: MemoryPointsStore(),
        clock: () => DateTime(2026, 12, 30, 10, 0),
      );
      await points.bindAccount(7);

      await tester.pumpWidget(
        AppScope(
          auth: auth,
          theme: ThemeController(),
          points: points,
          child: MaterialApp(
            theme: CoslinkTheme.dark(),
            home: const Scaffold(body: ProfileScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 未签到前：新人勋章 20 积分
      expect(find.text('20/100'), findsOneWidget);
      await tester.tap(find.byKey(const Key('profile-level-entry')));
      await tester.pumpAndSettle();

      expect(find.text('积分与等级中心'), findsOneWidget);
      expect(find.text('20 积分'), findsOneWidget);

      await tester.tap(find.byKey(const Key('points-sheet-checkin')));
      await tester.pumpAndSettle();

      expect(points.state.totalCheckInPoints, 10);
      expect(find.text('30 积分'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('points-sheet-checkin')),
          matching: find.text('已签到 ✓'),
        ),
        findsOneWidget,
      );
    });
  });
}
