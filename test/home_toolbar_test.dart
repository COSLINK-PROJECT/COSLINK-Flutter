import 'package:coslink_flutter/core/auth/auth_controller.dart';
import 'package:coslink_flutter/core/auth/auth_repository.dart';
import 'package:coslink_flutter/core/state/app_scope.dart';
import 'package:coslink_flutter/core/state/theme_controller.dart';
import 'package:coslink_flutter/core/theme/coslink_theme.dart';
import 'package:coslink_flutter/features/home/home_toolbar.dart';
import 'package:coslink_flutter/shared/widgets/author_avatar.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_transport.dart';

void main() {
  testWidgets('首页头像随登录更新，按城市进入真实创作者搜索，公告独立于消息', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 720);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    var avatar = 'invalid!';
    var notice = '  周末展会开放报名  ';
    final fake = FakeTransport(
      (r) => switch (r.path) {
        'auth/login' => envelope({
          'access_token': 'a',
          'refresh_token': 'b',
          'user': {'id': 2},
        }),
        'users/profile' => envelope({
          'id': 2,
          'nickname': '青禾',
          'avatar': avatar,
        }),
        'creators' => envelope({'total': 0, 'items': []}),
        'meta' => envelope({'announcement': notice}),
        _ => throw StateError(r.path),
      },
    );
    final auth = AuthController(repository: AuthRepository(transport: fake));
    await auth.restore();
    await t.pumpWidget(
      AppScope(
        auth: auth,
        theme: ThemeController(),
        child: MaterialApp(
          theme: CoslinkTheme.dark(),
          home: Scaffold(body: HomeToolbar(onServices: () {})),
        ),
      ),
    );
    expect(t.widget<AuthorAvatar>(find.byType(AuthorAvatar)).name, '游客');
    await auth.login('a@b.com', 'password1234');
    await t.pumpAndSettle();
    expect(t.widget<AuthorAvatar>(find.byType(AuthorAvatar)).name, '青禾');
    avatar = 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVQIW2P4//8/AwAI/AL+KDvXGAAAAABJRU5ErkJggg==';
    await auth.refreshProfile();
    await t.pump();
    expect(t.widget<Image>(find.byType(Image)).image, isA<MemoryImage>());
    await t.tap(find.byKey(const Key('home-search')));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), ' 合肥 ');
    await t.testTextInput.receiveAction(TextInputAction.search);
    await t.pumpAndSettle();
    expect(find.text('找创作者'), findsOneWidget);
    expect(fake.requests.last.query?['city'], '合肥');
    await t.tap(find.byTooltip('返回'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('站内公告'));
    await t.pumpAndSettle();
    expect(fake.requests.last.path, 'meta');
    expect(fake.requests.last.bearer, isNull);
    expect(find.text('周末展会开放报名'), findsOneWidget);
    await t.tap(find.byTooltip('关闭'));
    await t.pumpAndSettle();
    notice = '  ';
    await t.tap(find.byTooltip('站内公告'));
    await t.pumpAndSettle();
    expect(find.text('暂无新公告'), findsOneWidget);
  });
}
