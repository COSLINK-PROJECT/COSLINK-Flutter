import 'package:coslink_flutter/core/dev/hot_update_banner.dart';
import 'package:coslink_flutter/core/theme/coslink_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeHotUpdateClient implements HotUpdateClient {
  HotUpdateStatus status = const HotUpdateStatus(
    version: 'v1',
    appliedVersion: 'v1',
    hasUpdate: false,
    attached: true,
    reloading: false,
  );
  int reloadCalls = 0;
  bool lastFullRestart = false;
  bool failNext = false;

  @override
  Future<HotUpdateStatus> fetchStatus() async => status;

  @override
  Future<HotUpdateStatus> triggerReload({bool fullRestart = false}) async {
    reloadCalls++;
    lastFullRestart = fullRestart;
    if (failNext) {
      failNext = false;
      throw StateError('编译失败，请检查语法');
    }
    status = HotUpdateStatus(
      version: status.version,
      appliedVersion: status.version,
      hasUpdate: false,
      attached: true,
      reloading: false,
    );
    return status;
  }

  @override
  void close() {}
}

void main() {
  testWidgets('未配置热更新地址时完全不渲染更新条', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: CoslinkTheme.light(),
        home: const HotUpdateOverlay(
          baseUrl: '',
          child: Scaffold(body: Center(child: Text('主内容'))),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('主内容'), findsOneWidget);
    expect(find.byKey(const Key('hot-update-banner')), findsNothing);
  });

  testWidgets('检测到新版本时全局显示提示条，点击加载新版本触发热更新并收起', (tester) async {
    final client = _FakeHotUpdateClient()
      ..status = const HotUpdateStatus(
        version: 'v2',
        appliedVersion: 'v1',
        hasUpdate: true,
        attached: true,
        reloading: false,
        changedFiles: ['lib/features/profile/profile_screen.dart'],
      );

    await tester.pumpWidget(
      MaterialApp(
        theme: CoslinkTheme.dark(),
        builder: (context, child) => HotUpdateOverlay(
          client: client,
          pollInterval: const Duration(hours: 1),
          child: child ?? const SizedBox.shrink(),
        ),
        home: const Scaffold(body: Center(child: Text('页面主体'))),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('hot-update-banner')), findsOneWidget);
    expect(find.text('App 有新版本'), findsOneWidget);
    expect(find.text('profile_screen.dart 已更新'), findsOneWidget);
    expect(find.text('加载新版本'), findsOneWidget);

    await tester.tap(find.byKey(const Key('hot-update-apply')));
    await tester.pumpAndSettle();

    expect(client.reloadCalls, 1);
    expect(client.lastFullRestart, isFalse);
    expect(find.byKey(const Key('hot-update-banner')), findsNothing);
  });

  testWidgets('热更新失败时保留提示条并展示错误，稍后关闭后遇到更新版本会再次出现', (tester) async {
    final client = _FakeHotUpdateClient()
      ..status = const HotUpdateStatus(
        version: 'v2',
        appliedVersion: 'v1',
        hasUpdate: true,
        attached: true,
        reloading: false,
      )
      ..failNext = true;

    await tester.pumpWidget(
      MaterialApp(
        theme: CoslinkTheme.light(),
        home: HotUpdateOverlay(
          client: client,
          pollInterval: const Duration(milliseconds: 200),
          child: const Scaffold(body: Center(child: Text('页面主体'))),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    await tester.tap(find.byKey(const Key('hot-update-apply')));
    await tester.pump();
    await tester.pump();
    expect(find.text('编译失败，请检查语法'), findsOneWidget);

    await tester.tap(find.byKey(const Key('hot-update-dismiss')));
    await tester.pump();
    expect(find.byKey(const Key('hot-update-banner')), findsNothing);

    client.status = const HotUpdateStatus(
      version: 'v3',
      appliedVersion: 'v1',
      hasUpdate: true,
      attached: true,
      reloading: false,
      changedFiles: ['lib/a.dart', 'lib/b.dart'],
    );
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pump();
    expect(find.byKey(const Key('hot-update-banner')), findsOneWidget);
    expect(find.text('a.dart 等 2 个文件已更新'), findsOneWidget);
  });
}
