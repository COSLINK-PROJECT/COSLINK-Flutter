import 'package:coslink_flutter/core/auth/auth_controller.dart';
import 'package:coslink_flutter/core/auth/auth_repository.dart';
import 'package:coslink_flutter/core/auth/session_store.dart';
import 'package:coslink_flutter/core/state/app_scope.dart';
import 'package:coslink_flutter/core/state/theme_controller.dart';
import 'package:coslink_flutter/core/theme/coslink_theme.dart';
import 'package:coslink_flutter/features/creators/public_creator_screen.dart';
import 'package:coslink_flutter/features/profile/profile_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_transport.dart';

AuthController _controller(FakeTransport transport) => AuthController(
  repository: AuthRepository(transport: transport, store: MemorySessionStore()),
);

Widget _host(AuthController auth, Widget home) => AppScope(
  auth: auth,
  theme: ThemeController(),
  child: MaterialApp(theme: CoslinkTheme.light(), home: home),
);

Map<String, dynamic> _phoneUser() => {
  'id': 7,
  'nickname': '手机用户',
  'email': null,
  'phone': '13800000000',
  'roles': ['user'],
  'city': '合肥',
  'bio': '用手机号注册',
  'avatar': null,
};

void main() {
  testWidgets('手机号账号在「我的」页展示手机号而不是空邮箱', (tester) async {
    final transport = FakeTransport((request) {
      if (request.path == 'auth/login') {
        return envelope({
          'user': _phoneUser(),
          'access_token': 'access-1',
          'refresh_token': 'refresh-1',
        });
      }
      if (request.path == 'users/profile') return envelope(_phoneUser());
      throw StateError('unexpected ${request.method} ${request.path}');
    });
    final auth = _controller(transport);
    await auth.login('13800000000', 'password1234');
    await tester.binding.setSurfaceSize(const Size(420, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      _host(auth, const Scaffold(body: ProfileScreen())),
    );
    await tester.pumpAndSettle();

    expect(find.text('手机用户'), findsOneWidget);
    expect(find.text('13800000000'), findsOneWidget);
    expect(find.text('账号与创作足迹'), findsOneWidget);
  });

  testWidgets('创作者主页仅在开启隐私后显示个人所在城市，并保留服务城市', (tester) async {
    Future<void> pumpCreator({String? city}) async {
      final transport = FakeTransport((request) {
        if (request.path == 'creators/3') {
          return envelope({
            'id': 3,
            'creator_type': 'photographer',
            'display_name': '手机摄影',
            'service_city': '芜湖',
            'introduction': '约拍',
            'service_title': '正片约拍',
            'price_fen': 19900,
            'rating_average': null,
            'review_count': 0,
            'services': [],
            'city': city,
          });
        }
        throw StateError('unexpected ${request.method} ${request.path}');
      });
      final auth = _controller(transport);
      await tester.pumpWidget(
        _host(
          auth,
          PublicCreatorScreen(key: ValueKey(city), creatorId: 3),
        ),
      );
      await tester.pumpAndSettle();
    }

    await pumpCreator(city: null);
    expect(find.text('服务城市 · 芜湖'), findsOneWidget);
    expect(find.textContaining('所在城市'), findsNothing);

    await pumpCreator(city: '合肥');
    expect(find.text('服务城市 · 芜湖'), findsOneWidget);
    expect(find.text('所在城市 · 合肥'), findsOneWidget);
  });
}
