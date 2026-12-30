import 'package:coslink_flutter/core/auth/auth_controller.dart';
import 'package:coslink_flutter/core/auth/auth_repository.dart';
import 'package:coslink_flutter/core/auth/session_store.dart';
import 'package:coslink_flutter/core/state/app_scope.dart';
import 'package:coslink_flutter/core/state/theme_controller.dart';
import 'package:coslink_flutter/core/theme/coslink_theme.dart';
import 'package:coslink_flutter/features/home/home_screen.dart';
import 'package:coslink_flutter/features/shell/main_shell.dart';
import 'package:coslink_flutter/shared/widgets/data_image.dart';
import 'package:coslink_flutter/shared/widgets/liquid_glass_bottom_bar.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_transport.dart';

Future<FakeTransport> mount(WidgetTester t, {bool empty = false}) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = const Size(375, 812);
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  final fake = FakeTransport((r) {
    if (r.path == 'meta') return envelope({'announcement': '周末展会报名开放'});
    if (r.path == 'community/feed' && !empty) {
      return envelope({
        'total': 6,
        'items': [
          for (var i = 1; i <= 6; i++)
            {
              'id': i,
              'author': {'id': 3, 'nickname': '橙子'},
              'body': '创作日记 $i',
              'status': 'published',
              if (i == 2) 'image': 'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVQIW2P4//8/AwAI/AL+KDvXGAAAAABJRU5ErkJggg==',
            },
        ],
      });
    }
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
      child: MaterialApp(theme: CoslinkTheme.light(), home: const MainShell()),
    ),
  );
  await t.pumpAndSettle();
  return fake;
}

int selected(WidgetTester t) => t
    .widget<LiquidGlassBottomBar>(find.byType(LiquidGlassBottomBar))
    .currentIndex;
Finder nav(String text) => find.descendant(
  of: find.byType(LiquidGlassBottomBar),
  matching: find.text(text),
);
Finder shortcut(String text) =>
    find.descendant(of: find.byType(HomeHeader), matching: find.text(text));

void main() {
  testWidgets('公告可打开全文，阅读时暂停自动轮播，关闭后展示照片', (t) async {
    await mount(t);
    await t.tap(find.text('周末展会报名开放'));
    await t.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    await t.pump(const Duration(seconds: 6));
    await t.tap(find.text('关闭'));
    await t.pumpAndSettle();
    expect(shortcut('周末展会报名开放').hitTestable(), findsOneWidget);
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
    expect(shortcut('创作日记 2').hitTestable(), findsOneWidget);
    expect(selected(t), 0);
  });
  testWidgets('横滑公告查看推荐照片不切换底栏，点社区快捷入口收起头部', (t) async {
    await mount(t);
    final carousel = find.descendant(
      of: find.byType(HomeHeader),
      matching: find.byType(PageView),
    );
    await t.drag(carousel, const Offset(-300, 0));
    await t.pumpAndSettle();
    expect(
      find.descendant(of: carousel, matching: find.byType(RemoteOrDataImage)),
      findsOneWidget,
    );
    expect(selected(t), 0);
    await t.tap(shortcut('社区').last);
    await t.pumpAndSettle();
    expect(selected(t), 1);
  });
  testWidgets('上滑进入社区后上滑停在顶部并触发刷新，仅点底栏首页恢复头部', (t) async {
    final fake = await mount(t);
    expect(selected(t), 0);
    expect(find.text('接口联调'), findsNothing);
    expect(find.textContaining('周末展会报名开放'), findsWidgets);
    expect(find.text('创作日记 1'), findsOneWidget);
    // 首页态不显示社区页头（标题、发布按钮与推荐/最新/热点栏）。
    expect(find.text('登录后发布动态'), findsNothing);
    expect(find.text('推荐'), findsNothing);
    // 半程滚动仍可见首页上半部分时，继续保持隐藏。
    await t.dragFrom(const Offset(185, 660), const Offset(0, -140));
    await t.pumpAndSettle();
    expect(selected(t), 0);
    expect(find.text('登录后发布动态'), findsNothing);
    expect(find.text('推荐'), findsNothing);
    // 完全隐藏首页上半部分并切到社区后，再显示社区页头。
    await t.dragFrom(const Offset(185, 660), const Offset(0, -300));
    await t.pumpAndSettle();
    expect(selected(t), 1);
    expect(shortcut('今日热点').hitTestable(), findsNothing);
    expect(find.text('登录后发布动态').hitTestable(), findsOneWidget);
    expect(find.text('推荐').hitTestable(), findsOneWidget);
    expect(
      fake.requests.where((r) => r.path == 'community/feed'),
      hasLength(1),
    );
    // 切入社区后再向下浏览一段并滑回顶部：不会自动退回首页，到顶后再下拉触发刷新社区。
    await t.dragFrom(const Offset(185, 620), const Offset(0, -260));
    await t.pumpAndSettle();
    expect(selected(t), 1);
    await t.dragFrom(const Offset(185, 300), const Offset(0, 360));
    await t.pumpAndSettle();
    expect(selected(t), 1);
    expect(shortcut('今日热点'), findsNothing);
    // 已回到社区顶部，再往下拉即触发下拉刷新。
    await t.dragFrom(const Offset(185, 300), const Offset(0, 360));
    await t.pumpAndSettle();
    expect(selected(t), 1);
    expect(shortcut('今日热点'), findsNothing);
    expect(find.text('登录后发布动态').hitTestable(), findsOneWidget);
    expect(
      fake.requests.where((r) => r.path == 'community/feed'),
      hasLength(2),
    );
    // 点击底栏「首页」才恢复首页头部，且不额外重拉动态流。
    await t.tap(nav('首页'));
    await t.pumpAndSettle();
    expect(selected(t), 0);
    expect(shortcut('今日热点').hitTestable(), findsOneWidget);
    expect(find.text('登录后发布动态'), findsNothing);
    expect(find.text('推荐'), findsNothing);
    expect(
      fake.requests.where((r) => r.path == 'community/feed'),
      hasLength(2),
    );
    expect(fake.requests.any((r) => r.path == 'health'), isFalse);
  });
  testWidgets('空列表切到社区后下拉触发刷新不回首页，点底栏首页可返回并进服务和热点', (t) async {
    final fake = await mount(t, empty: true);
    await t.tap(nav('社区'));
    await t.pumpAndSettle();
    expect(selected(t), 1);
    expect(
      fake.requests.where((r) => r.path == 'community/feed'),
      hasLength(1),
    );
    // 顶部下拉刷新社区，不自动切回首页。
    await t.dragFrom(const Offset(120, 250), const Offset(0, 360));
    await t.pumpAndSettle();
    expect(selected(t), 1);
    expect(
      fake.requests.where((r) => r.path == 'community/feed'),
      hasLength(2),
    );
    await t.tap(nav('首页'));
    await t.pumpAndSettle();
    expect(selected(t), 0);
    await t.tap(shortcut('服务').last);
    await t.pumpAndSettle();
    expect(selected(t), 2);
    await t.tap(nav('首页'));
    await t.pumpAndSettle();
    await t.tap(shortcut('今日热点').last);
    await t.pumpAndSettle();
    expect(selected(t), 1);
    expect(find.text('今天还没有热门动态'), findsOneWidget);
    final feeds = fake.requests.where((r) => r.path == 'community/feed');
    expect(feeds, hasLength(3));
    expect(feeds.first.query?['today'], isNull);
    expect(feeds.last.query, {'page': '1', 'today': '1'});
  });
}
