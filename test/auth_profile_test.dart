import 'dart:convert';

import 'package:coslink_flutter/core/auth/auth_controller.dart';
import 'package:coslink_flutter/core/auth/auth_repository.dart';
import 'package:coslink_flutter/core/auth/session_store.dart';
import 'package:coslink_flutter/core/state/app_scope.dart';
import 'package:coslink_flutter/core/state/theme_controller.dart';
import 'package:coslink_flutter/core/theme/coslink_theme.dart';
import 'package:coslink_flutter/features/auth/auth_form.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_transport.dart';

AuthController _controllerWith(FakeTransport transport) => AuthController(
  repository: AuthRepository(transport: transport, store: MemorySessionStore()),
);

Widget _host(AuthController auth) => AppScope(
  auth: auth,
  theme: ThemeController(),
  child: MaterialApp(
    theme: CoslinkTheme.light(),
    home: const Scaffold(
      body: SingleChildScrollView(
        padding: EdgeInsets.all(16),
        child: AuthForm(),
      ),
    ),
  ),
);

void main() {
  group('isValidEmail', () {
    test('trim 后长度 3–120 且包含 @', () {
      expect(isValidEmail(''), isFalse);
      expect(isValidEmail('@'), isFalse);
      expect(isValidEmail('ab'), isFalse);
      expect(isValidEmail('a@'), isFalse);
      expect(isValidEmail('a@b'), isTrue);
      expect(isValidEmail('  tree@example.com  '), isTrue);
      expect(isValidEmail('  @  '), isFalse);
      expect(isValidEmail('coslink.user'), isFalse);

      final maxValid = '${'a' * 118}@b';
      expect(maxValid.length, 120);
      expect(isValidEmail(maxValid), isTrue);

      final tooLong = '${'a' * 119}@b';
      expect(tooLong.length, 121);
      expect(isValidEmail(tooLong), isFalse);
    });
  });

  group('isValidPassword', () {
    test('ASCII 边界：9/10/72/73 字节', () {
      expect(isValidPassword(''), isFalse);
      expect(isValidPassword('a' * 9), isFalse);
      expect(isValidPassword('a' * 10), isTrue);
      expect(isValidPassword('a' * 72), isTrue);
      expect(isValidPassword('a' * 73), isFalse);
    });

    test('中文字符按 UTF-8 字节计数', () {
      expect(utf8.encode('中').length, 3);
      expect(isValidPassword('中' * 3), isFalse); // 9 字节
      expect(isValidPassword('中' * 4), isTrue); // 12 字节
      expect(isValidPassword('中' * 24), isTrue); // 72 字节
      expect(isValidPassword('中' * 25), isFalse); // 75 字节
    });

    test('emoji 按 4 字节计数', () {
      expect(utf8.encode('😀').length, 4);
      expect(isValidPassword('😀' * 2), isFalse); // 8 字节
      expect(isValidPassword('${'😀' * 2}ab'), isTrue); // 10 字节
      expect(isValidPassword('😀' * 18), isTrue); // 72 字节
      expect(isValidPassword('😀' * 19), isFalse); // 76 字节
      expect(isValidPassword('密码abc123'), isTrue); // 12 字节
    });
  });

  testWidgets('AuthForm 校验邮箱与密码并在提交后调用登录接口', (tester) async {
    final transport = FakeTransport((request) {
      if (request.path == 'auth/login') {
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
      if (request.path == 'users/profile') {
        return envelope({
          'id': 7,
          'nickname': '小树',
          'email': 'tree@example.com',
          'roles': ['user'],
        });
      }
      throw StateError('unexpected ${request.method} ${request.path}');
    });
    final auth = _controllerWith(transport);
    await tester.pumpWidget(_host(auth));

    expect(find.text('邮箱登录'), findsOneWidget);
    final submit = find.widgetWithText(FilledButton, '登录');
    expect(submit, findsOneWidget);
    expect(tester.widget<FilledButton>(submit).onPressed, isNull);

    await tester.enterText(
      find.byKey(const ValueKey('auth-email')),
      ' tree@example.com ',
    );
    await tester.enterText(
      find.byKey(const ValueKey('auth-password')),
      '123456789',
    );
    await tester.pump();
    expect(find.text('密码长度为 10–72 字节'), findsOneWidget);
    expect(tester.widget<FilledButton>(submit).onPressed, isNull);

    await tester.enterText(
      find.byKey(const ValueKey('auth-password')),
      '1234567890',
    );
    await tester.pump();
    expect(find.text('密码长度为 10–72 字节'), findsNothing);
    expect(tester.widget<FilledButton>(submit).onPressed, isNotNull);

    await tester.tap(submit);
    await tester.pumpAndSettle();

    final login = transport.requests.firstWhere((r) => r.path == 'auth/login');
    expect(login.method, 'POST');
    expect(login.body, {'email': 'tree@example.com', 'password': '1234567890'});
    expect(auth.state.signedIn, isTrue);
    expect(auth.state.user?.nickname, '小树');
  });

  testWidgets('AuthForm 注册模式发送验证码、过滤非数字并调用注册接口', (tester) async {
    final transport = FakeTransport((request) {
      if (request.path == 'auth/email/send') {
        return envelope({'delivery': 'file'});
      }
      if (request.path == 'auth/register') {
        return envelope({
          'user': {
            'id': 9,
            'nickname': '阿青',
            'email': 'qing@example.com',
            'roles': <String>[],
          },
          'access_token': 'a',
          'refresh_token': 'r',
        });
      }
      throw StateError('unexpected ${request.method} ${request.path}');
    });
    final auth = _controllerWith(transport);
    await tester.pumpWidget(_host(auth));

    await tester.tap(find.text('注册账号'));
    await tester.pumpAndSettle();
    expect(find.text('创建账号'), findsOneWidget);
    expect(find.text('返回登录'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('auth-email')),
      'qing@example.com',
    );
    await tester.pump();
    final sendCode = find.widgetWithText(FilledButton, '发送验证码');
    expect(sendCode, findsOneWidget);
    expect(tester.widget<FilledButton>(sendCode).onPressed, isNotNull);
    await tester.ensureVisible(sendCode);
    await tester.tap(sendCode);
    await tester.pumpAndSettle();
    expect(
      find.text('本地调试：验证码已写入 PHP 项目的 runtime/mail 目录，10 分钟内有效。'),
      findsOneWidget,
    );

    await tester.enterText(find.byKey(const ValueKey('auth-nickname')), '阿青');
    await tester.pump();
    await tester.enterText(
      find.byKey(const ValueKey('auth-code')),
      'a1b2c3d4e5f6g7',
    );
    await tester.pump();
    await tester.enterText(
      find.byKey(const ValueKey('auth-password')),
      '1234567890',
    );
    await tester.pump();

    final submit = find.widgetWithText(FilledButton, '注册并登录');
    expect(submit, findsOneWidget);
    expect(tester.widget<FilledButton>(submit).onPressed, isNotNull);
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();

    final register = transport.requests.firstWhere(
      (r) => r.path == 'auth/register',
    );
    expect(register.method, 'POST');
    expect(register.body, {
      'email': 'qing@example.com',
      'password': '1234567890',
      'nickname': '阿青',
      'code': '123456',
    });
    expect(auth.state.signedIn, isTrue);
    expect(auth.state.user?.id, 9);

    // 切换回登录模式会清空验证码并 dismiss 提示。
    await tester.ensureVisible(find.text('返回登录'));
    await tester.tap(find.text('返回登录'));
    await tester.pumpAndSettle();
    expect(find.text('邮箱登录'), findsOneWidget);
    expect(find.text('验证码'), findsNothing);
  });
}
