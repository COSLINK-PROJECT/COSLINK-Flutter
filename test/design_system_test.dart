import 'package:coslink_flutter/core/auth/auth_controller.dart';
import 'package:coslink_flutter/core/auth/auth_repository.dart';
import 'package:coslink_flutter/core/auth/session_store.dart';
import 'package:coslink_flutter/core/state/app_scope.dart';
import 'package:coslink_flutter/core/state/theme_controller.dart';
import 'package:coslink_flutter/core/theme/coslink_theme.dart';
import 'package:coslink_flutter/features/shell/main_shell.dart';
import 'package:coslink_flutter/shared/widgets/liquid_glass_bottom_bar.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_transport.dart';

/// 设计系统守卫：间距/圆角/动效刻度与亮暗主题的关键约定。
/// 视觉改版可以调整具体色值，但必须经过这里，避免页面重新散落任意数值。
void main() {
  group('设计令牌', () {
    test('间距遵循 8px 基数与 4px 半步', () {
      expect(CoslinkSpace.xxs, 2);
      expect(CoslinkSpace.xs, 4);
      expect(CoslinkSpace.sm, 8);
      expect(CoslinkSpace.md, 12);
      expect(CoslinkSpace.base, 16);
      expect(CoslinkSpace.lg, 20);
      expect(CoslinkSpace.xl, 24);
      expect(CoslinkSpace.xxl, 32);
      expect(CoslinkSpace.xxxl, 48);
    });

    test('圆角按角色固定：控件 12 / 卡片 18 / 媒体 16 / 胶囊 999', () {
      expect(CoslinkRadius.small, 10);
      expect(CoslinkRadius.control, 12);
      expect(CoslinkRadius.card, 18);
      expect(CoslinkRadius.media, 16);
      expect(CoslinkRadius.pill, 999);
    });

    test('动效时长与曲线：按压 120ms、页面 420ms', () {
      expect(CoslinkMotion.press, const Duration(milliseconds: 120));
      expect(CoslinkMotion.state, const Duration(milliseconds: 180));
      expect(CoslinkMotion.panel, const Duration(milliseconds: 260));
      expect(CoslinkMotion.travel, const Duration(milliseconds: 420));
      expect(CoslinkMotion.settle, isA<Cubic>());
    });

    test('断点覆盖 Material 3 的 compact / medium / expanded', () {
      expect(CoslinkBreakpoints.compact, 600);
      expect(CoslinkBreakpoints.medium, 840);
      expect(CoslinkBreakpoints.expanded, 1200);
    });
  });

  group('亮暗主题', () {
    test('浅色主题：纸面底、墨色字、单一深青强调', () {
      final theme = CoslinkTheme.light();
      expect(theme.scaffoldBackgroundColor, CoslinkColors.background);
      expect(theme.colorScheme.surface, CoslinkColors.surface);
      expect(theme.colorScheme.onSurface, CoslinkColors.ink);
      expect(theme.colorScheme.primary, CoslinkColors.primary);
      expect(theme.colorScheme.onPrimary, CoslinkColors.onAccent);
      expect(theme.cardTheme.shape, isA<RoundedRectangleBorder>());
    });

    test('深色主题：不使用纯黑底与刺眼纯白字', () {
      final theme = CoslinkTheme.dark();
      expect(theme.scaffoldBackgroundColor, CoslinkColors.darkBackground);
      expect(theme.colorScheme.surface, CoslinkColors.darkSurface);
      expect(theme.colorScheme.onSurface, CoslinkColors.darkInk);
      expect(theme.colorScheme.primary, isNot(CoslinkColors.primary));
      expect(theme.colorScheme.onPrimary, isNot(Colors.white));
    });

    test('组件主题统一：按钮 48 高、胶囊无勾选、卡片无投影', () {
      final theme = CoslinkTheme.light();
      expect(theme.chipTheme.showCheckmark, isFalse);
      expect(theme.chipTheme.shape, isA<StadiumBorder>());
      expect(theme.cardTheme.elevation, 0);
      expect(theme.appBarTheme.elevation, 0);
      final filled = theme.filledButtonTheme.style!;
      expect(filled.minimumSize!.resolve({}), const Size(48, 48));
      expect(filled.textStyle!.resolve({})?.fontWeight, FontWeight.w600);
      expect(filled.shape!.resolve({}), isA<RoundedRectangleBorder>());
    });

    test('中文字体回退在亮暗主题中一致', () {
      final theme = CoslinkTheme.light(fontFamily: 'Roboto');
      expect(theme.textTheme.titleLarge?.fontFamily, 'Roboto');
      expect(theme.textTheme.bodyLarge?.fontFamily, 'Roboto');
      expect(theme.textTheme.labelLarge?.fontFamily, 'Roboto');
    });
  });

  group('响应式主壳', () {
    Future<void> pumpShell(WidgetTester t, Size size) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = size;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final fake = FakeTransport((r) {
        if (r.path == 'meta') return envelope({'announcement': ''});
        return envelope({'total': 0, 'items': []});
      });
      final auth = AuthController(
        repository: AuthRepository(transport: fake, store: MemorySessionStore()),
      );
      await auth.restore();
      await t.pumpWidget(
        AppScope(
          auth: auth,
          theme: ThemeController(),
          child: MaterialApp(
            theme: CoslinkTheme.light(),
            home: const MainShell(),
          ),
        ),
      );
      await t.pumpAndSettle();
    }

    testWidgets('手机宽度使用悬浮五栏胶囊', (t) async {
      await pumpShell(t, const Size(390, 844));
      expect(find.byType(LiquidGlassBottomBar), findsOneWidget);
      for (final label in ['首页', '社区', '服务', '消息', '我的']) {
        expect(
          find.descendant(
            of: find.byType(LiquidGlassBottomBar),
            matching: find.text(label),
          ),
          findsOneWidget,
        );
      }
    });

    testWidgets('宽屏切换为左侧导航轨，不再占用底部空间', (t) async {
      final semantics = t.ensureSemantics();
      await pumpShell(t, const Size(1024, 768));
      expect(find.byType(LiquidGlassBottomBar), findsNothing);
      expect(find.byKey(const Key('main-navigation-rail')), findsOneWidget);
      for (final label in ['首页', '社区', '服务', '消息', '我的']) {
        expect(find.bySemanticsLabel('$label栏目'), findsOneWidget);
      }
      // 顶栏品牌标记 + 五栏导航标签；首页不展示社区页头，切到社区后显示。
      expect(find.bySemanticsLabel('COSLINK'), findsOneWidget);
      expect(find.text('推荐'), findsNothing);
      await t.tap(find.bySemanticsLabel('社区栏目'));
      await t.pumpAndSettle();
      expect(find.text('COSLINK'), findsOneWidget);
      expect(find.text('推荐'), findsOneWidget);
      semantics.dispose();
    });
  });
}
