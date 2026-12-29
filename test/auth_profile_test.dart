import 'dart:convert';

import 'package:coslink_flutter/core/auth/auth_controller.dart';
import 'package:coslink_flutter/core/auth/auth_repository.dart';
import 'package:coslink_flutter/core/auth/session_store.dart';
import 'package:coslink_flutter/core/state/app_scope.dart';
import 'package:coslink_flutter/core/state/theme_controller.dart';
import 'package:coslink_flutter/core/theme/coslink_theme.dart';
import 'package:coslink_flutter/features/auth/auth_form.dart';
import 'package:coslink_flutter/shared/widgets/detail_scaffold.dart';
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

Map<String, dynamic> _profile({
  int id = 7,
  String nickname = '小树',
  String? email = 'tree@example.com',
  String? phone,
}) => {
  'id': id,
  'nickname': nickname,
  'email': email,
  'phone': phone,
  'roles': ['user'],
  'city': '合肥',
  'bio': '',
  'avatar': null,
};

Map<String, dynamic> _authEnvelope({
  String? email = 'tree@example.com',
  String? phone,
  String nickname = '小树',
}) => envelope({
  'user': _profile(email: email, phone: phone, nickname: nickname),
  'access_token': 'access-1',
  'refresh_token': 'refresh-1',
});

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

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

  group('isValidPhone / isValidAccount', () {
    test('仅接受 11 位中国大陆手机号', () {
      expect(isValidPhone(''), isFalse);
      expect(isValidPhone('13800000000'), isTrue);
      expect(isValidPhone(' 13800000000 '), isTrue);
      expect(isValidPhone('12800000000'), isFalse);
      expect(isValidPhone('1380000000'), isFalse);
      expect(isValidPhone('138000000001'), isFalse);
      expect(isValidPhone('1380000000a'), isFalse);
    });

    test('账号输入接受邮箱或手机号', () {
      expect(isValidAccount('tree@example.com'), isTrue);
      expect(isValidAccount('13800000000'), isTrue);
      expect(isValidAccount('tree'), isFalse);
      expect(isValidAccount(''), isFalse);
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

  testWidgets('账号登录：邮箱或手机号均可，校验通过后调用登录并拉取资料', (tester) async {
    final transport = FakeTransport((request) {
      if (request.path == 'auth/login') {
        return _authEnvelope(phone: request.body!['phone'] == null ? null : '13800000000');
      }
      if (request.path == 'users/profile') {
        return envelope(_profile(phone: '13800000000', email: null));
      }
      throw StateError('unexpected ${request.method} ${request.path}');
    });
    final auth = _controllerWith(transport);
    await tester.pumpWidget(_host(auth));

    expect(find.text('账号登录'), findsOneWidget);
    expect(find.byKey(const ValueKey('auth-account')), findsOneWidget);
    expect(find.byKey(const ValueKey('auth-password')), findsOneWidget);
    final submit = find.byKey(const ValueKey('auth-submit'));
    expect(tester.widget<FilledButton>(submit).onPressed, isNull);

    // 非法账号给出提示；密码不足 10 字节也禁用提交。
    await tester.enterText(find.byKey(const ValueKey('auth-account')), 'tree');
    await tester.enterText(find.byKey(const ValueKey('auth-password')), '123456789');
    await tester.pump();
    expect(find.text('请输入正确的邮箱或 11 位手机号'), findsOneWidget);
    expect(find.text('密码长度为 10–72 字节'), findsOneWidget);
    expect(tester.widget<FilledButton>(submit).onPressed, isNull);

    // 邮箱 + 合法密码。
    await tester.enterText(
      find.byKey(const ValueKey('auth-account')),
      ' tree@example.com ',
    );
    await tester.enterText(find.byKey(const ValueKey('auth-password')), '1234567890');
    await tester.pump();
    expect(find.text('请输入正确的邮箱或 11 位手机号'), findsNothing);
    expect(tester.widget<FilledButton>(submit).onPressed, isNotNull);
    await _tapVisible(tester, submit);

    var login = transport.requests.firstWhere((r) => r.path == 'auth/login');
    expect(login.method, 'POST');
    expect(login.body, {'email': 'tree@example.com', 'password': '1234567890'});
    expect(login.headers['X-Device-Name'], isNotEmpty);
    expect(auth.state.signedIn, isTrue);
    expect(auth.state.user?.nickname, '小树');
    expect(transport.requests.any((r) => r.path == 'users/profile'), isTrue);

    // 手机号密码登录：按 phone 字段提交。
    final phoneTransport = FakeTransport((request) {
      if (request.path == 'auth/login') return _authEnvelope(email: null, phone: '13800000000');
      if (request.path == 'users/profile') return envelope(_profile(email: null, phone: '13800000000'));
      throw StateError('unexpected ${request.path}');
    });
    final phoneAuth = _controllerWith(phoneTransport);
    await tester.pumpWidget(_host(phoneAuth));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('auth-account')), '13800000000');
    await tester.enterText(find.byKey(const ValueKey('auth-password')), '1234567890');
    await tester.pump();
    await _tapVisible(tester, find.byKey(const ValueKey('auth-submit')));
    login = phoneTransport.requests.firstWhere((r) => r.path == 'auth/login');
    expect(login.body, {'phone': '13800000000', 'password': '1234567890'});
    expect(phoneAuth.state.user?.accountLabel, '13800000000');
  });

  testWidgets('邮箱注册：发送验证码、过滤非数字、提交后登录并切回登录清空验证码', (tester) async {
    final transport = FakeTransport((request) {
      if (request.path == 'auth/email/send') return envelope({'delivery': 'file'});
      if (request.path == 'auth/register') return _authEnvelope(email: 'qing@example.com', nickname: '阿青');
      if (request.path == 'users/profile') return envelope(_profile(email: 'qing@example.com', nickname: '阿青'));
      throw StateError('unexpected ${request.method} ${request.path}');
    });
    final auth = _controllerWith(transport);
    await tester.pumpWidget(_host(auth));

    await _tapVisible(tester, find.text('注册账号'));
    expect(find.text('创建账号'), findsOneWidget);
    expect(find.text('返回登录'), findsOneWidget);
    expect(find.byKey(const ValueKey('auth-target')), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('auth-target')),
      'qing@example.com',
    );
    await tester.pump();
    final sendCode = find.byKey(const ValueKey('auth-send-code'));
    expect(tester.widget<FilledButton>(sendCode).onPressed, isNotNull);
    await _tapVisible(tester, sendCode);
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
    await tester.enterText(find.byKey(const ValueKey('auth-password')), '1234567890');
    await tester.pump();

    final submit = find.byKey(const ValueKey('auth-submit'));
    expect(tester.widget<FilledButton>(submit).onPressed, isNotNull);
    await _tapVisible(tester, submit);

    final register = transport.requests.firstWhere((r) => r.path == 'auth/register');
    expect(register.method, 'POST');
    expect(register.body, {
      'email': 'qing@example.com',
      'password': '1234567890',
      'nickname': '阿青',
      'code': '123456',
    });
    expect(auth.state.signedIn, isTrue);
    expect(auth.state.user?.id, 7);

    // 切换模式会清空验证码和密码。
    await _tapVisible(tester, find.text('返回登录'));
    expect(find.text('账号登录'), findsOneWidget);
    expect(find.byKey(const ValueKey('auth-code')), findsNothing);
  });

  testWidgets('手机号注册：切换通道后走短信接口并提交 phone + sms_code', (tester) async {
    final transport = FakeTransport((request) {
      if (request.path == 'auth/sms/send') return envelope({'delivery': 'file'});
      if (request.path == 'auth/register') return _authEnvelope(email: null, phone: '13800000000', nickname: '手机用户');
      if (request.path == 'users/profile') return envelope(_profile(email: null, phone: '13800000000', nickname: '手机用户'));
      throw StateError('unexpected ${request.method} ${request.path}');
    });
    final auth = _controllerWith(transport);
    await tester.pumpWidget(_host(auth));
    await _tapVisible(tester, find.text('注册账号'));
    await _tapVisible(tester, find.byKey(const ValueKey('auth-channel-phone')));

    expect(find.text('手机号'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('auth-target')), '12800000000');
    await tester.pump();
    expect(find.text('请输入正确的 11 位手机号'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byKey(const ValueKey('auth-send-code'))).onPressed,
      isNull,
    );

    await tester.enterText(find.byKey(const ValueKey('auth-target')), '13800000000');
    await tester.pump();
    await _tapVisible(tester, find.byKey(const ValueKey('auth-send-code')));
    expect(
      find.text('本地调试：验证码已写入 PHP 项目的 runtime/sms 目录，10 分钟内有效。'),
      findsOneWidget,
    );
    expect(transport.requests.last.path, 'auth/sms/send');
    expect(transport.requests.last.body, {'phone': '13800000000'});

    await tester.enterText(find.byKey(const ValueKey('auth-nickname')), '手机用户');
    await tester.pump();
    await tester.enterText(find.byKey(const ValueKey('auth-code')), '123456');
    await tester.enterText(find.byKey(const ValueKey('auth-password')), '1234567890');
    await tester.pump();
    await _tapVisible(tester, find.byKey(const ValueKey('auth-submit')));

    final register = transport.requests.firstWhere((r) => r.path == 'auth/register');
    expect(register.body, {
      'phone': '13800000000',
      'password': '1234567890',
      'nickname': '手机用户',
      'sms_code': '123456',
    });
    expect(auth.state.user?.accountLabel, '13800000000');
  });

  testWidgets('验证码登录：默认短信，发送验证码后提交 phone + sms_code 并拉取资料', (tester) async {
    final transport = FakeTransport((request) {
      if (request.path == 'auth/sms/send') return envelope({'delivery': 'file'});
      if (request.path == 'auth/login') return _authEnvelope(email: null, phone: '13800000000');
      if (request.path == 'users/profile') return envelope(_profile(email: null, phone: '13800000000'));
      throw StateError('unexpected ${request.method} ${request.path}');
    });
    final auth = _controllerWith(transport);
    await tester.pumpWidget(_host(auth));

    await _tapVisible(tester, find.text('验证码登录'));
    expect(find.text('验证码登录'), findsWidgets);
    expect(find.byKey(const ValueKey('auth-password')), findsNothing);
    expect(find.byKey(const ValueKey('auth-target')), findsOneWidget);
    // 默认手机号通道。
    await tester.enterText(find.byKey(const ValueKey('auth-target')), '13800000000');
    await tester.pump();
    await _tapVisible(tester, find.byKey(const ValueKey('auth-send-code')));
    await tester.enterText(find.byKey(const ValueKey('auth-code')), '654321');
    await tester.pump();
    final submit = find.byKey(const ValueKey('auth-submit'));
    expect(tester.widget<FilledButton>(submit).onPressed, isNotNull);
    await _tapVisible(tester, submit);

    final login = transport.requests.firstWhere((r) => r.path == 'auth/login');
    expect(login.body, {'phone': '13800000000', 'sms_code': '654321'});
    expect(transport.requests.last.path, 'users/profile');
    expect(auth.state.signedIn, isTrue);
    expect(auth.state.user?.phone, '13800000000');

    // 切换回密码登录与邮箱通道。
    await _tapVisible(tester, find.byKey(const ValueKey('auth-mode-code')));
    expect(find.text('账号登录'), findsOneWidget);
    await _tapVisible(tester, find.text('验证码登录'));
    await _tapVisible(tester, find.byKey(const ValueKey('auth-channel-email')));
    final targetField = tester.widget<AppTextField>(
      find.byKey(const ValueKey('auth-target')),
    );
    expect(targetField.label, '邮箱');
  });

  testWidgets('找回密码：校验两次密码、调用重置接口，成功后回登录并带入账号', (tester) async {
    final transport = FakeTransport((request) {
      if (request.path == 'auth/email/send') return envelope({'delivery': 'file'});
      if (request.path == 'auth/password/reset') return envelope({'reset': true});
      throw StateError('unexpected ${request.method} ${request.path}');
    });
    final auth = _controllerWith(transport);
    await tester.pumpWidget(_host(auth));

    await _tapVisible(tester, find.text('忘记密码？'));
    expect(find.text('重置密码'), findsWidgets);
    expect(find.byKey(const ValueKey('auth-confirm')), findsOneWidget);
    expect(find.byKey(const ValueKey('auth-nickname')), findsNothing);

    await tester.enterText(
      find.byKey(const ValueKey('auth-target')),
      'tree@example.com',
    );
    await tester.pump();
    await _tapVisible(tester, find.byKey(const ValueKey('auth-send-code')));
    expect(transport.requests.last.path, 'auth/email/send');
    await tester.enterText(find.byKey(const ValueKey('auth-code')), '123456');
    await tester.enterText(find.byKey(const ValueKey('auth-password')), 'newpassword1');
    await tester.enterText(find.byKey(const ValueKey('auth-confirm')), 'newpassword2');
    await tester.pump();
    expect(find.text('两次密码不一致'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byKey(const ValueKey('auth-submit'))).onPressed,
      isNull,
    );

    await tester.enterText(find.byKey(const ValueKey('auth-confirm')), 'newpassword1');
    await tester.pump();
    expect(find.text('两次密码不一致'), findsNothing);
    await _tapVisible(tester, find.byKey(const ValueKey('auth-submit')));

    final reset = transport.requests.firstWhere((r) => r.path == 'auth/password/reset');
    expect(reset.body, {
      'email': 'tree@example.com',
      'code': '123456',
      'password': 'newpassword1',
    });
    // 成功回到密码登录，带入账号并保留成功提示。
    expect(find.text('账号登录'), findsOneWidget);
    expect(
      find.text('密码已重置，请使用新密码登录。'),
      findsOneWidget,
    );
    final account = tester.widget<AppTextField>(
      find.byKey(const ValueKey('auth-account')),
    );
    expect(account.controller!.text, 'tree@example.com');
    expect(auth.state.signedIn, isFalse);
  });
}
