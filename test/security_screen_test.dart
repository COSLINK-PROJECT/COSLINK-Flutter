import 'package:coslink_flutter/core/auth/auth_controller.dart';
import 'package:coslink_flutter/core/auth/auth_repository.dart';
import 'package:coslink_flutter/core/state/app_scope.dart';
import 'package:coslink_flutter/core/state/theme_controller.dart';
import 'package:coslink_flutter/features/settings/settings_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_transport.dart';

class _Fixture {
  int id = 1;
  bool failSave = false;
  final others = ['平板', '电脑'];
  late final transport = FakeTransport((r) {
    final user = {'id': id, 'phone': '1380000000$id'};
    switch (r.path) {
      case 'auth/login':
        return envelope({
          'user': user,
          'access_token': 'token',
          'refresh_token': 'refresh',
        });
      case 'users/profile':
        return envelope(user);
      case 'auth/sessions':
        return envelope({
          'items': [
            {'id': 'current', 'current': true, 'device_name': '手机$id'},
            for (final name in others)
              {
                'id': name == '平板' ? 'b' : 'c',
                'current': false,
                'device_name': name,
              },
          ],
        });
      case 'auth/sessions/b':
        others.remove('平板');
        return envelope({'revoked': 1});
      case 'auth/logout-others':
        others.clear();
        return envelope({'revoked': 1});
      case 'users/privacy':
        if (r.method == 'PUT' && failSave) throw apiFailure(422, '保存失败');
        return envelope(r.body ?? {'allow_messages': true, 'show_city': false});
      case 'auth/deactivate':
        if (r.body?['password'] != 'password123') {
          throw apiFailure(422, '密码不正确');
        }
        return envelope({'deactivated': true});
      case 'auth/logout':
      case 'auth/password':
        return envelope([]);
      default:
        throw StateError(r.path);
    }
  });
  late final auth = AuthController(
    repository: AuthRepository(transport: transport),
  );
  Future<void> open(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await auth.login('13800000001', 'password123');
    await tester.pumpWidget(
      AppScope(
        auth: auth,
        theme: ThemeController(),
        child: const MaterialApp(home: SettingsScreen()),
      ),
    );
    await tester.pumpAndSettle();
  }
}

void main() {
  late _Fixture fixture;
  setUp(() => fixture = _Fixture());
  testWidgets('手机号、当前设备、按会话撤销和批量退出', (tester) async {
    await fixture.open(tester);
    expect(find.text('13800000001'), findsOneWidget);
    expect(find.text('当前设备'), findsOneWidget);
    expect(find.text('撤销登录'), findsNWidgets(2));
    await tester.tap(find.text('撤销登录').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('确认撤销'));
    await tester.pumpAndSettle();
    expect(
      fixture.transport.requests.singleWhere((r) => r.method == 'DELETE').path,
      'auth/sessions/b',
    );
    expect(find.text('平板'), findsNothing);
    expect(find.text('电脑'), findsOneWidget);
    await tester.tap(find.text('退出其他设备'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('确认退出'));
    await tester.pumpAndSettle();
    expect(find.text('撤销登录'), findsNothing);
    expect(find.text('当前设备'), findsOneWidget);
  });
  testWidgets('隐私保存保留另一项，失败不改变已保存值', (tester) async {
    await fixture.open(tester);
    for (final label in ['允许他人向我发起新私信', '在创作者主页公开个人城市']) {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }
    expect(
      fixture.transport.requests
          .where((r) => r.method == 'PUT')
          .map((r) => r.body),
      [
        {'allow_messages': false, 'show_city': false},
        {'allow_messages': false, 'show_city': true},
      ],
    );
    fixture.failSave = true;
    await tester.tap(find.text('在创作者主页公开个人城市'));
    await tester.pumpAndSettle();
    expect(find.text('保存失败'), findsOneWidget);
    expect(
      tester.widget<SwitchListTile>(find.byType(SwitchListTile).last).value,
      isTrue,
    );
  });
  testWidgets('注销必须输入密码并确认，取消不提交，密码错误保留登录', (tester) async {
    await fixture.open(tester);
    final submit = find.widgetWithText(OutlinedButton, '申请注销账号');
    expect(tester.widget<OutlinedButton>(submit).onPressed, isNull);
    for (final action in ['取消', '确认注销', '确认注销']) {
      final count = fixture.transport.requests
          .where((r) => r.path == 'auth/deactivate')
          .length;
      await tester.enterText(
        find.byKey(const ValueKey('deactivate-password')),
        count == 0 ? 'wrongpassword' : 'password123',
      );
      await tester.pump();
      await tester.tap(submit);
      await tester.pumpAndSettle();
      await tester.tap(find.text(action));
      await tester.pumpAndSettle();
      if (action == '取消') {
        expect(
          fixture.transport.requests.where((r) => r.path == 'auth/deactivate'),
          isEmpty,
        );
      } else if (count == 0) {
        expect(find.text('密码不正确'), findsOneWidget);
        expect(fixture.auth.state.signedIn, isTrue);
      }
    }
    expect(fixture.auth.state.signedIn, isFalse);
    expect(find.text('账号已注销'), findsOneWidget);
  });
  testWidgets('退出切换账号后不残留密码和设备', (tester) async {
    await fixture.open(tester);
    await tester.enterText(find.byType(TextField).first, 'password123');
    await fixture.auth.logout();
    await tester.pumpAndSettle();
    expect(find.text('手机1'), findsNothing);
    fixture.id = 2;
    await fixture.auth.login('13800000002', 'password123');
    await tester.pumpAndSettle();
    expect(find.text('手机2'), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField).first).controller!.text,
      isEmpty,
    );
  });
}
