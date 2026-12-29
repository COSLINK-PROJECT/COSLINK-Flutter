import 'package:coslink_flutter/core/auth/auth_controller.dart';
import 'package:coslink_flutter/core/api/api_client.dart';
import 'package:coslink_flutter/core/auth/auth_repository.dart';
import 'package:coslink_flutter/core/auth/session_store.dart';
import 'package:coslink_flutter/core/models/account_session.dart';
import 'package:coslink_flutter/core/models/user.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_transport.dart';

Map<String, dynamic> _user({
  int id = 21,
  String? email = 'tree@example.org',
  String? phone,
}) => {
  'id': id,
  'nickname': '小树',
  'email': email,
  'phone': phone,
  'roles': ['user'],
  'city': '合肥',
  'bio': '',
  'avatar': null,
};

Map<String, dynamic> _auth({
  String access = 'access-1',
  String refresh = 'refresh-1',
  String? phone,
}) => envelope({
  'user': _user(phone: phone),
  'access_token': access,
  'refresh_token': refresh,
});

Map<String, dynamic> _session({
  String id = 'a',
  bool current = false,
  String name = 'Pixel 8',
  String platform = 'android',
}) => {
  'id': id,
  'current': current,
  'device_name': name,
  'platform': platform,
  'ip': '127.0.0.1',
  'created_at': '2026-12-30T01:00:00Z',
  'last_active_at': '2026-12-30T01:30:00Z',
  'expires_at': '2027-01-13T01:00:00Z',
};

void main() {
  group('User 账号标识', () {
    test('账号标识优先邮箱，其次手机号；缺失字段安全解析', () {
      final emailUser = User.fromJson(_user());
      expect(emailUser.email, 'tree@example.org');
      expect(emailUser.phone, '');
      expect(emailUser.accountLabel, 'tree@example.org');

      final phoneUser = User.fromJson(_user(email: null, phone: '13800000000'));
      expect(phoneUser.email, '');
      expect(phoneUser.phone, '13800000000');
      expect(phoneUser.accountLabel, '13800000000');

      final empty = User.fromJson({'id': 1, 'nickname': 'n', 'roles': []});
      expect(empty.accountLabel, '');
      expect(empty.phone, '');
      expect(empty.email, '');
    });
  });

  group('AccountSession 模型', () {
    test('解析当前设备、平台标签与时间', () {
      final session = AccountSession.fromJson({
        ..._session(current: true),
        'created_at': '2026-12-29T16:00:00Z',
      });
      expect(session.id, 'a');
      expect(session.current, isTrue);
      expect(session.deviceName, 'Pixel 8');
      expect(session.platformLabel, 'Android');
      expect(session.isAndroid, isTrue);
      expect(session.ip, '127.0.0.1');
      expect(session.loginTime, contains('12月30日'));
      expect(session.activeTime, isNotEmpty);

      final ios = AccountSession.fromJson(_session(platform: 'ios'));
      expect(ios.platformLabel, 'iOS');
      expect(ios.isIos, isTrue);
      expect(AccountSession.fromJson(_session(platform: 'x')).platformLabel, '设备');
    });

    test('AccountPrivacy 仅接受明确布尔值；缺省允许新私信且不公开城市', () {
      expect(
        AccountPrivacy.fromJson({}).allowMessages,
        isTrue,
      );
      expect(AccountPrivacy.fromJson({}).showCity, isFalse);
      expect(
        AccountPrivacy.fromJson({
          'allow_messages': false,
          'show_city': true,
        }).showCity,
        isTrue,
      );
      expect(
        AccountPrivacy.fromJson({'allow_messages': 'false'}).allowMessages,
        isTrue,
      );
    });
  });

  group('AuthRepository 账号接口', () {
    test('密码登录支持手机号并按手机号提交；邮箱登录保持原请求；携带设备头', () async {
      final fake = FakeTransport((request) {
        if (request.path == 'auth/login') {
          return _auth(phone: request.body!['phone'] == null ? null : '13800000000');
        }
        throw StateError('unexpected ${request.path}');
      });
      final repo = AuthRepository(transport: fake, store: MemorySessionStore());
      await repo.login(' 13800000000 ', 'password1234');
      expect(fake.requests.single.body, {
        'phone': '13800000000',
        'password': 'password1234',
      });
      expect(fake.requests.single.headers['X-Device-Name'], isNotEmpty);
      expect(fake.requests.single.headers['X-Platform'], isNotEmpty);

      await repo.login('tree@example.org', 'password1234');
      expect(fake.requests.last.body, {
        'email': 'tree@example.org',
        'password': 'password1234',
      });
    });

    test('验证码登录与发送：手机号走 sms，邮箱走 email；注册字段兼容', () async {
      final fake = FakeTransport((request) {
        if (request.path == 'auth/sms/send') return envelope({'delivery': 'file'});
        if (request.path == 'auth/email/send') return envelope({'delivery': 'file'});
        if (request.path == 'auth/login') return _auth();
        if (request.path == 'auth/register') return _auth();
        throw StateError('unexpected ${request.method} ${request.path}');
      });
      final repo = AuthRepository(transport: fake, store: MemorySessionStore());

      expect(await repo.sendCode('13800000000'), isTrue);
      expect(fake.requests.last.path, 'auth/sms/send');
      expect(fake.requests.last.body, {'phone': '13800000000'});
      expect(await repo.sendCode('tree@example.org'), isTrue);
      expect(fake.requests.last.path, 'auth/email/send');
      expect(fake.requests.last.body, {'email': 'tree@example.org'});

      await repo.loginWithCode('13800000000', '123456');
      expect(fake.requests.last.body, {
        'phone': '13800000000',
        'sms_code': '123456',
      });
      await repo.loginWithCode('tree@example.org', '654321');
      expect(fake.requests.last.body, {
        'email': 'tree@example.org',
        'code': '654321',
      });

      await repo.register(
        phone: '13800000000',
        password: 'password1234',
        nickname: ' 阿青 ',
        code: '123456',
      );
      expect(fake.requests.last.body, {
        'phone': '13800000000',
        'password': 'password1234',
        'nickname': '阿青',
        'sms_code': '123456',
      });
      await repo.register(
        email: 'tree@example.org',
        password: 'password1234',
        nickname: '阿青',
        code: '123456',
      );
      expect(fake.requests.last.body, {
        'email': 'tree@example.org',
        'password': 'password1234',
        'nickname': '阿青',
        'code': '123456',
      });
    });

    test('注册拒绝同时提交或缺失邮箱与手机号，且不发请求', () async {
      final fake = FakeTransport((request) => throw StateError('no request'));
      final repo = AuthRepository(transport: fake, store: MemorySessionStore());
      await expectLater(
        repo.register(
          email: 'a@b.c',
          phone: '13800000000',
          password: 'password1234',
          nickname: 'n',
          code: '123456',
        ),
        throwsA(isA<Exception>()),
      );
      await expectLater(
        repo.register(password: 'password1234', nickname: 'n', code: '123456'),
        throwsA(isA<Exception>()),
      );
      expect(fake.requests, isEmpty);
    });

    test('重置密码提交目标与验证码；成功后不改本地会话（未登录场景）', () async {
      final fake = FakeTransport((request) {
        if (request.path == 'auth/password/reset') return envelope({'reset': true});
        throw StateError('unexpected ${request.path}');
      });
      final repo = AuthRepository(transport: fake, store: MemorySessionStore());
      await repo.resetPassword('13800000000', '123456', 'newpassword1');
      expect(fake.requests.last.body, {
        'phone': '13800000000',
        'sms_code': '123456',
        'password': 'newpassword1',
      });
      await repo.resetPassword('tree@example.org', '654321', 'newpassword1');
      expect(fake.requests.last.body, {
        'email': 'tree@example.org',
        'code': '654321',
        'password': 'newpassword1',
      });
    });

    test('sessions 解包 items；revokeSession 发送 DELETE；未登录抛出 401 不发请求', () async {
      final fake = FakeTransport((request) {
        if (request.path == 'auth/login') return _auth();
        if (request.path == 'auth/sessions') {
          if (request.method == 'GET') {
            return envelope({
              'total': 2,
              'items': [
                _session(current: true),
                _session(id: 'b', name: 'iPad Air', platform: 'ios'),
              ],
            });
          }
          throw StateError('unexpected ${request.method}');
        }
        if (request.path == 'auth/sessions/b') {
          expect(request.method, 'DELETE');
          return envelope({'revoked': 1});
        }
        throw StateError('unexpected ${request.path}');
      });
      final repo = AuthRepository(transport: fake, store: MemorySessionStore());
      await expectLater(repo.sessions(), throwsA(isA<Exception>()));
      await repo.login('tree@example.org', 'password1234');
      final items = await repo.sessions();
      expect(items.length, 2);
      expect(items[0]['current'], isTrue);
      expect(items[1]['device_name'], 'iPad Air');
      await repo.revokeSession('b');
      expect(fake.requests.last.method, 'DELETE');
      expect(fake.requests.last.bearer, 'access-1');
    });

    test('隐私读取 GET /users/privacy，保存 PUT 提交两个布尔值', () async {
      final fake = FakeTransport((request) {
        if (request.path == 'auth/login') return _auth();
        if (request.path == 'users/privacy') {
          if (request.method == 'GET') {
            return envelope({'allow_messages': true, 'show_city': false});
          }
          expect(request.method, 'PUT');
          expect(request.body, {'allow_messages': false, 'show_city': true});
          return envelope({'allow_messages': false, 'show_city': true});
        }
        throw StateError('unexpected ${request.path}');
      });
      final repo = AuthRepository(transport: fake, store: MemorySessionStore());
      await repo.login('tree@example.org', 'password1234');
      expect((await repo.privacy())['show_city'], isFalse);
      final saved = await repo.savePrivacy(allowMessages: false, showCity: true);
      expect(saved['allow_messages'], isFalse);
      expect(fake.requests.last.bearer, 'access-1');
    });

    test('注销成功后清除本地会话；密码错误保留会话并透传错误', () async {
      final store = MemorySessionStore();
      var fail = true;
      final fake = FakeTransport((request) {
        if (request.path == 'auth/login') return _auth();
        if (request.path == 'auth/deactivate') {
          if (fail) throw apiFailure(422, '密码不正确');
          return envelope({'deactivated': true});
        }
        throw StateError('unexpected ${request.path}');
      });
      final repo = AuthRepository(transport: fake, store: store);
      await repo.login('tree@example.org', 'password1234');
      await expectLater(
        repo.deactivate('wrongpassword'),
        throwsA(isA<Exception>().having((e) => e.toString(), 'message', '密码不正确')),
      );
      expect(repo.signedIn, isTrue);
      fail = false;
      await repo.deactivate('password1234');
      expect(repo.signedIn, isFalse);
      expect(await store.read(), isNull);
    });

    test('刷新请求携带设备头，保留轮换重放', () async {
      final fake = FakeTransport((request) {
        if (request.path == 'auth/login') return _auth();
        if (request.path == 'auth/refresh') {
          expect(request.body, {'refresh_token': 'refresh-1'});
          expect(request.headers['X-Device-Name'], isNotEmpty);
          throw apiFailure(401, 'expired');
        }
        if (request.path == 'users/profile') {
          expect(request.bearer, 'access-1');
          throw apiFailure(401, 'expired');
        }
        throw StateError('unexpected ${request.path}');
      });
      final repo = AuthRepository(transport: fake, store: MemorySessionStore());
      await repo.login('tree@example.org', 'password1234');
      await expectLater(repo.me(), throwsA(isA<ApiException>()));
      expect(fake.requests.where((r) => r.path == 'auth/refresh').length, 1);
    });
  });

  group('AuthController 账号动作', () {
    test('验证码登录后拉取资料；验证码提示区分邮箱与短信目录', () async {
      final fake = FakeTransport((request) {
        if (request.path == 'auth/sms/send') return envelope({'delivery': 'file'});
        if (request.path == 'auth/login') return _auth(phone: '13800000000');
        if (request.path == 'users/profile') {
          return envelope(_user(email: null, phone: '13800000000'));
        }
        throw StateError('unexpected ${request.path}');
      });
      final auth = AuthController(
        repository: AuthRepository(transport: fake, store: MemorySessionStore()),
      );
      await auth.sendCode('13800000000');
      expect(auth.state.notice, contains('runtime/sms'));
      await auth.loginWithCode('13800000000', '123456');
      expect(auth.state.signedIn, isTrue);
      expect(auth.state.user?.accountLabel, '13800000000');
      expect(fake.requests.last.path, 'users/profile');
    });

    test('设备、隐私、注销动作更新状态并保留错误语义', () async {
      final fake = FakeTransport((request) {
        if (request.path == 'auth/login') return _auth();
        if (request.path == 'users/profile') return envelope(_user());
        if (request.path == 'auth/sessions') {
          if (request.method == 'GET') {
            return envelope({
              'total': 2,
              'items': [_session(current: true), _session(id: 'b', name: 'iPad Air', platform: 'ios')],
            });
          }
        }
        if (request.path == 'auth/sessions/b') return envelope({'revoked': 1});
        if (request.path == 'users/privacy') {
          if (request.method == 'GET') {
            return envelope({'allow_messages': true, 'show_city': false});
          }
          return envelope({'allow_messages': false, 'show_city': true});
        }
        if (request.path == 'auth/deactivate') return envelope({'deactivated': true});
        throw StateError('unexpected ${request.path}');
      });
      final auth = AuthController(
        repository: AuthRepository(transport: fake, store: MemorySessionStore()),
      );
      await auth.login('tree@example.org', 'password1234');
      await auth.loadSessions();
      expect(auth.state.sessions.length, 2);
      expect(auth.state.sessions.first.current, isTrue);
      await auth.revokeSession('b');
      expect(auth.state.sessions.length, 2);
      expect(auth.state.notice, '已退出该设备');

      await auth.loadPrivacy();
      expect(auth.state.privacy?.showCity, isFalse);
      await auth.savePrivacy(allowMessages: false, showCity: true);
      expect(auth.state.privacy?.allowMessages, isFalse);
      expect(auth.state.notice, '隐私设置已保存');

      await auth.deactivate('password1234');
      expect(auth.state.signedIn, isFalse);
      expect(auth.state.sessions, isEmpty);
      expect(auth.state.privacy, isNull);
      expect(auth.state.notice, '账号已注销');
    });

    test('退出其他设备后刷新会话列表；刷新失败不覆盖退出成功', () async {
      var sessionsFail = false;
      final fake = FakeTransport((request) {
        if (request.path == 'auth/login') return _auth();
        if (request.path == 'users/profile') return envelope(_user());
        if (request.path == 'auth/logout-others') return envelope({'revoked': 2});
        if (request.path == 'auth/sessions') {
          if (sessionsFail) throw const TransportException('offline');
          return envelope({'total': 1, 'items': [_session(current: true)]});
        }
        throw StateError('unexpected ${request.path}');
      });
      final auth = AuthController(
        repository: AuthRepository(transport: fake, store: MemorySessionStore()),
      );
      await auth.login('tree@example.org', 'password1234');
      await auth.logoutOthers();
      expect(auth.state.notice, '已退出其他设备的 2 个会话');
      expect(auth.state.sessions.length, 1);
      expect(auth.state.error, isNull);

      sessionsFail = true;
      await auth.logoutOthers();
      expect(auth.state.notice, '已退出其他设备的 2 个会话');
      expect(auth.state.error, isNull);
    });

    test('注销密码错误保留登录态并展示错误；未登录不改变会话', () async {
      final fake = FakeTransport((request) {
        if (request.path == 'auth/login') return _auth();
        if (request.path == 'users/profile') return envelope(_user());
        if (request.path == 'auth/deactivate') throw apiFailure(422, '密码不正确');
        throw StateError('unexpected ${request.path}');
      });
      final auth = AuthController(
        repository: AuthRepository(transport: fake, store: MemorySessionStore()),
      );
      await auth.login('tree@example.org', 'password1234');
      await auth.deactivate('wrongpassword');
      expect(auth.state.signedIn, isTrue);
      expect(auth.state.error, '密码不正确');
    });
  });
}
