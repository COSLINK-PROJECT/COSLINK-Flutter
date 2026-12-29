import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:coslink_flutter/core/api/api_client.dart';
import 'package:coslink_flutter/core/auth/auth_repository.dart';
import 'package:coslink_flutter/core/auth/session_store.dart';
import 'package:coslink_flutter/core/models/creator_models.dart';
import 'package:coslink_flutter/core/models/service_models.dart';
import 'package:coslink_flutter/core/models/user.dart';
import 'package:coslink_flutter/core/repositories/creator_repository.dart';
import 'package:coslink_flutter/core/utils/format.dart';
import 'package:coslink_flutter/core/utils/json_utils.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_transport.dart';

class _FailingStore implements SessionStore {
  final MemorySessionStore _inner = MemorySessionStore();

  @override
  Future<Tokens?> read() => _inner.read();

  @override
  Future<bool> write(Tokens tokens) async => false;

  @override
  Future<void> clear() => _inner.clear();
}

Map<String, dynamic> _userJson({int id = 7, bool creator = true}) => {
  'id': id,
  'nickname': '小树',
  'email': 'tree@example.org',
  'roles': creator ? ['user', 'creator'] : ['user'],
  'city': '合肥',
  'bio': '拍照的人',
  'avatar': null,
};

Map<String, dynamic> _authEnvelope(String suffix, {bool creator = true}) =>
    envelope({
      'user': _userJson(creator: creator),
      'access_token': 'access-$suffix',
      'refresh_token': 'refresh-$suffix',
    });

void main() {
  group('金额与码点格式化', () {
    test('yuan 去掉多余零并保留两位小数', () {
      expect(yuan(0), '0');
      expect(yuan(10000), '100');
      expect(yuan(12340), '123.4');
      expect(yuan(12345), '123.45');
      expect(yuan(99), '0.99');
    });

    test('priceFenFromInput 解析元为整数分', () {
      expect(priceFenFromInput('0'), 0);
      expect(priceFenFromInput('123.4'), 12340);
      expect(priceFenFromInput('123.45'), 12345);
      expect(priceFenFromInput(' 999999.99 '), 99999999);
      expect(priceFenFromInput(''), isNull);
      expect(priceFenFromInput('12.345'), isNull);
      expect(priceFenFromInput('1000000'), isNull);
      expect(priceFenFromInput('-1'), isNull);
      expect(priceFenFromInput('abc'), isNull);
    });

    test('codePointLength 按 Unicode 码点计数', () {
      expect(codePointLength('你好'), 2);
      expect(codePointLength('😀'), 1);
      expect(codePointLength('a😀b'), 3);
    });
  });

  group('时间格式化', () {
    test('formatTimeRange 同日与跨日', () {
      final start = DateTime(2026, 12, 30, 10);
      final end = DateTime(2026, 12, 30, 11);
      expect(
        formatTimeRange(start.toIso8601String(), end.toIso8601String()),
        '12月30日 周三 10:00–11:00',
      );
      final nextDay = DateTime(2026, 12, 31, 0, 30);
      final ranged = formatTimeRange(
        start.toIso8601String(),
        nextDay.toIso8601String(),
      );
      expect(ranged, contains('–'));
      expect(ranged, contains('12月30日'));
      expect(ranged, contains('12月31日'));
    });

    test('formatChatTime 当天/昨天/同年/跨年', () {
      final now = DateTime(2026, 12, 30, 12);
      expect(
        formatChatTime(
          DateTime(2026, 12, 30, 9, 5).toIso8601String(),
          now: now,
        ),
        '09:05',
      );
      expect(
        formatChatTime(
          DateTime(2026, 12, 29, 21, 30).toIso8601String(),
          now: now,
        ),
        '昨天 21:30',
      );
      expect(
        formatChatTime(DateTime(2026, 3, 2, 8, 0).toIso8601String(), now: now),
        '03-02 08:00',
      );
      expect(
        formatChatTime(DateTime(2025, 3, 2, 8, 0).toIso8601String(), now: now),
        '2025-03-02 08:00',
      );
    });

    test('formatConversationTime 与 formatCommunityTime', () {
      final now = DateTime(2026, 12, 30, 12);
      final today = DateTime(2026, 12, 30, 8, 5).toIso8601String();
      final yesterday = DateTime(2026, 12, 29, 8, 5).toIso8601String();
      final sameYear = DateTime(2026, 11, 2, 8, 5).toIso8601String();
      expect(formatConversationTime(today, now: now), '08:05');
      expect(formatConversationTime(yesterday, now: now), '昨天');
      expect(formatConversationTime(sameYear, now: now), '11-02');
      expect(formatCommunityTime(today, now: now), '08:05');
      expect(formatCommunityTime(yesterday, now: now), '昨天 08:05');
      expect(formatCommunityTime(sameYear, now: now), '11-02 08:05');
    });

    test('scheduleIsoRange 生成带时区偏移的时间并校验时长', () {
      final range = scheduleIsoRange('2026-12-31', '10:00', 90);
      expect(range, isNotNull);
      final start = parseInstant(range!.start)!;
      final end = parseInstant(range.end)!;
      expect(end.difference(start).inMinutes, 90);
      expect(
        RegExp(r'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}[+-]\d{2}:\d{2}$')
            .hasMatch(range.start),
        isTrue,
      );
      expect(scheduleIsoRange('2026-12-31', '10:00', 14), isNull);
      expect(scheduleIsoRange('2026-12-31', '10:00', 1441), isNull);
      expect(scheduleIsoRange('2026-02-30', '10:00', 60), isNull);
      expect(scheduleIsoRange('bad', '10:00', 60), isNull);
      expect(slotMinutes(range.start, range.end), 90);
    });
  });

  group('核心模型解析', () {
    test('User.fromJson 解析 roles/creator 与可空头像', () {
      final user = User.fromJson(_userJson());
      expect(user.id, 7);
      expect(user.creator, isTrue);
      expect(user.city, '合肥');
      expect(user.avatar, isNull);
      final plain = User.fromJson({
        ..._userJson(creator: false),
        'avatar': 'aGVsbG8=',
      });
      expect(plain.creator, isFalse);
      expect(plain.avatar, 'aGVsbG8=');
    });

    test('Creator 与 CreatorHistory', () {
      final creator = Creator.fromJson({
        'id': 3,
        'creator_type': 'makeup_artist',
        'display_name': '阿妆',
        'service_city': '合肥',
        'introduction': '约妆',
        'service_title': '角色妆造',
        'price_fen': 19900,
      });
      expect(creator.role, '妆娘');
      expect(creator.quote, '¥199 起');
      expect(creator.amount, '199');
      final noPrice = Creator.fromJson({
        ...creatorToJson(creator),
        'price_fen': null,
      });
      expect(noPrice.quote, '价格面议');

      final history = CreatorHistory(
        records: [
          ApplicationRecord(
            creator: creator,
            status: 'approved',
            reason: '',
            date: '2026-12-01',
          ),
          ApplicationRecord(
            creator: Creator.fromJson({
              ...creatorToJson(creator),
              'creator_type': 'photographer',
              'id': 4,
            }),
            status: 'rejected',
            reason: '作品不清晰',
            date: '2026-12-02',
          ),
        ],
        profiles: const [],
      );
      expect(history.occupied, {'makeup_artist'});
      expect(history.records[1].rejected, isTrue);
      expect(history.records[1].statusLabel, '已驳回');
      expect(
        ApplicationRecord.fromJson({
          ...creatorToJson(creator),
          'status': 'approved',
          'created_at': '2026-12-03T10:00:00Z',
        }).date,
        '2026-12-03',
      );
    });

    test('服务模型解析与状态判定', () {
      final detail = ServiceDetail.fromJson({
        'id': 1,
        'creator_profile_id': 3,
        'creator_user_id': 9,
        'creator_type': 'photographer',
        'display_name': '影',
        'creator_city': '合肥',
        'category_code': 'photography',
        'category_name': '摄影',
        'title': '正片',
        'description': '外景',
        'city': '合肥',
        'service_mode': 'flexible',
        'has_cover': true,
        'cover': null,
        'packages': [
          {
            'id': 11,
            'name': '基础',
            'description': '',
            'price_fen': 29900,
            'duration_minutes': 60,
          },
          {
            'id': 12,
            'name': '进阶',
            'description': '含精修',
            'price_fen': 59900,
            'duration_minutes': 120,
          },
        ],
        'created_at': '2026-12-01T00:00:00Z',
      });
      expect(detail.quote, '¥299 起');
      expect(detail.packages.length, 2);
      expect(detail.packages[1].duration, '120 分钟');
      expect(serviceModeLabel('flexible'), '线上线下均可');
      expect(serviceStatusLabel('pending'), '审核中');

      final draft = OwnedService.fromJson({
        'id': 2,
        'creator_profile_id': 3,
        'creator_type': 'photographer',
        'category_id': 5,
        'category_code': 'photography',
        'category_name': '摄影',
        'title': '正片',
        'description': '',
        'city': '合肥',
        'service_mode': 'online',
        'status': 'draft',
        'review_reason': null,
        'cover': null,
        'packages': [],
        'active_bookings': 0,
        'created_at': '',
        'updated_at': '',
      });
      expect(draft.editable, isTrue);
      expect(draft.submittable, isTrue);
      expect(draft.coverEditable, isTrue);
      expect(draft.quote, '未配置套餐');
      final pending = OwnedService.fromJson({
        'id': 3,
        'creator_profile_id': 3,
        'creator_type': 'photographer',
        'category_id': 5,
        'category_code': 'photography',
        'category_name': '摄影',
        'title': '正片',
        'description': '',
        'city': '合肥',
        'service_mode': 'online',
        'status': 'pending',
        'review_reason': null,
        'cover': null,
        'packages': [],
        'created_at': '',
        'updated_at': '',
      });
      expect(pending.editable, isFalse);
      expect(pending.submittable, isFalse);
      expect(pending.coverEditable, isFalse);
    });

    test('json 工具容错', () {
      expect(asInt('12'), 12);
      expect(asInt(null, fallback: 5), 5);
      expect(asBool('true'), isTrue);
      expect(asNullableString('  '), isNull);
      expect(asNullableString('null'), isNull);
      expect(asJsonList({'a': 1}), isEmpty);
      expect(asJsonMap(null), isEmpty);
    });
  });

  group('MultipartForm', () {
    test('编码字段与文件并带 boundary', () {
      final form = MultipartForm(
        fields: {'body': '你好'},
        file: MultipartFile(
          field: 'image',
          bytes: Uint8List.fromList([1, 2, 3]),
        ),
      );
      final built = form.build();
      final text = utf8.decode(built.bytes, allowMalformed: true);
      expect(
        built.contentType,
        startsWith('multipart/form-data; boundary=coslink-'),
      );
      expect(text, contains('name="body"'));
      expect(text, contains('你好'));
      expect(text, contains('name="image"; filename="image.jpg"'));
      expect(text, contains('Content-Type: image/jpeg'));
      expect(
        text,
        contains('--${built.contentType.split('boundary=').last}--'),
      );
    });
  });

  group('AuthRepository', () {
    test('login 写入令牌并返回用户；sendCode 识别 file 模式', () async {
      final store = MemorySessionStore();
      final fake = FakeTransport((request) async {
        if (request.path == 'auth/email/send') {
          return envelope({'delivery': 'file'});
        }
        if (request.path == 'auth/login') return _authEnvelope('1');
        if (request.path == 'users/profile') return envelope(_userJson());
        throw StateError('unexpected ${request.path}');
      });
      final repo = AuthRepository(transport: fake, store: store);
      expect(await repo.sendCode('tree@example.org'), isTrue);
      expect(fake.requests.single.body, {'email': 'tree@example.org'});
      final user = await repo.login('tree@example.org', 'password1234');
      expect(user.creator, isTrue);
      expect(repo.signedIn, isTrue);
      expect(repo.temporary, isFalse);
      expect((await store.read())!.access, 'access-1');
      expect((await store.read())!.refresh, 'refresh-1');
      expect(fake.requests[1].path, 'auth/login');
      expect(fake.requests[1].body, {
        'email': 'tree@example.org',
        'password': 'password1234',
      });
      expect(fake.requests[1].bearer, isNull);
    });

    test('登录失败不改变会话', () async {
      final fake = FakeTransport((request) async {
        throw apiFailure(401, '账号或密码错误，或账号已停用');
      });
      final repo = AuthRepository(transport: fake, store: MemorySessionStore());
      await expectLater(
        repo.login('a@b.c', 'password1234'),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            '账号或密码错误，或账号已停用',
          ),
        ),
      );
      expect(repo.signedIn, isFalse);
    });

    test('restore 读取令牌并调用 users/profile', () async {
      final store = MemorySessionStore();
      await store.write(const Tokens('access-old', 'refresh-old'));
      final fake = FakeTransport((request) async {
        expect(request.path, 'users/profile');
        expect(request.bearer, 'access-old');
        return envelope(_userJson());
      });
      final repo = AuthRepository(transport: fake, store: store);
      final user = await repo.restore();
      expect(user!.nickname, '小树');
      expect(repo.signedIn, isTrue);
    });

    test('安全存储写入失败时降级为临时会话', () async {
      final fake = FakeTransport((request) async {
        if (request.path == 'auth/login') return _authEnvelope('1');
        return envelope(_userJson());
      });
      final repo = AuthRepository(transport: fake, store: _FailingStore());
      await repo.login('a@b.c', 'password1234');
      expect(repo.signedIn, isTrue);
      expect(repo.temporary, isTrue);
    });

    test('并发 401 只刷新一次 refresh token，并在重放时保留请求体与幂等头', () async {
      final store = MemorySessionStore();
      final gate = Completer<void>();
      var refreshCount = 0;
      var profileCalls = 0;
      final fake = FakeTransport((request) async {
        if (request.path == 'auth/login') return _authEnvelope('old');
        if (request.path == 'auth/refresh') {
          refreshCount++;
          expect(request.bearer, isNull);
          expect(request.body, {'refresh_token': 'refresh-old'});
          await gate.future;
          return _authEnvelope('new');
        }
        if (request.path == 'bookings/5/accept') {
          if (request.bearer == 'access-old') {
            profileCalls++;
            throw apiFailure(401, 'token expired');
          }
          expect(request.bearer, 'access-new');
          expect(request.headers['Idempotency-Key'], 'idem-1');
          expect(request.body, {'reason': 'ok'});
          return envelope({'id': 5});
        }
        throw StateError('unexpected ${request.path}');
      });
      final repo = AuthRepository(transport: fake, store: store);
      await repo.login('a@b.c', 'password1234');

      final f1 = repo.authorized(
        'bookings/5/accept',
        method: 'POST',
        body: {'reason': 'ok'},
        headers: {'Idempotency-Key': 'idem-1'},
      );
      final f2 = repo.authorized(
        'bookings/5/accept',
        method: 'POST',
        body: {'reason': 'ok'},
        headers: {'Idempotency-Key': 'idem-1'},
      );
      // 让两个请求都先收到 401 并进入刷新等待。
      await Future<void>.delayed(const Duration(milliseconds: 10));
      gate.complete();
      final results = await Future.wait([f1, f2]);
      expect(results.every((r) => r['id'] == 5), isTrue);
      expect(refreshCount, 1);
      expect(profileCalls, 2);
      expect((await store.read())!.refresh, 'refresh-new');
      final replay = fake.requests
          .where((r) => r.path == 'bookings/5/accept')
          .toList();
      expect(replay.length, 4);
      expect(replay[2].headers['Idempotency-Key'], 'idem-1');
      expect(replay[3].body, {'reason': 'ok'});
    });

    test('刷新返回 401 时清除会话并抛出 401', () async {
      final store = MemorySessionStore();
      final fake = FakeTransport((request) async {
        if (request.path == 'auth/login') return _authEnvelope('old');
        if (request.path == 'auth/refresh') {
          throw apiFailure(401, 'refresh expired');
        }
        if (request.path == 'users/profile') throw apiFailure(401, 'expired');
        throw StateError('unexpected');
      });
      final repo = AuthRepository(transport: fake, store: store);
      await repo.login('a@b.c', 'password1234');
      await expectLater(
        repo.me(),
        throwsA(isA<ApiException>().having((e) => e.status, 'status', 401)),
      );
      expect(repo.signedIn, isFalse);
      expect(await store.read(), isNull);
    });

    test('刷新网络失败保留会话，后续可重试', () async {
      var refreshAttempt = 0;
      final fake = FakeTransport((request) async {
        if (request.path == 'auth/login') return _authEnvelope('old');
        if (request.path == 'auth/refresh') {
          refreshAttempt++;
          if (refreshAttempt == 1) {
            throw const TransportException('网络中断');
          }
          return _authEnvelope('new');
        }
        if (request.path == 'users/profile') {
          if (request.bearer == 'access-old') throw apiFailure(401, 'expired');
          return envelope(_userJson());
        }
        throw StateError('unexpected');
      });
      final repo = AuthRepository(transport: fake, store: MemorySessionStore());
      await repo.login('a@b.c', 'password1234');
      await expectLater(repo.me(), throwsA(isA<TransportException>()));
      expect(repo.signedIn, isTrue);
      final user = await repo.me();
      expect(user.id, 7);
      expect(refreshAttempt, 2);
      expect(repo.signedIn, isTrue);
    });

    test('optional 未登录不带令牌；登录失效时降级匿名读取', () async {
      final store = MemorySessionStore();
      final fake = FakeTransport((request) async {
        if (request.path == 'auth/login') return _authEnvelope('old');
        if (request.path == 'auth/refresh') {
          throw apiFailure(401, 'refresh expired');
        }
        if (request.path == 'community/posts') {
          if (request.bearer == null) {
            return envelope({'total': 0, 'items': []});
          }
          if (request.bearer == 'access-old') throw apiFailure(401, 'expired');
        }
        throw StateError('unexpected ${request.path} ${request.bearer}');
      });
      final repo = AuthRepository(transport: fake, store: store);
      final anonymous = await repo.optional('community/posts');
      expect(anonymous['total'], 0);
      expect(fake.requests.last.bearer, isNull);

      await repo.login('a@b.c', 'password1234');
      final fallback = await repo.optional('community/posts');
      expect(fallback['total'], 0);
      expect(repo.signedIn, isFalse);
      final calls = fake.requests
          .where((r) => r.path == 'community/posts')
          .toList();
      expect(calls.map((r) => r.bearer).toList(), [null, 'access-old', null]);
    });

    test('multipart 上传 401 重放复用同一份表单字节', () async {
      final jpeg = Uint8List.fromList([9, 8, 7]);
      final fake = FakeTransport((request) async {
        if (request.path == 'auth/login') return _authEnvelope('old');
        if (request.path == 'auth/refresh') return _authEnvelope('new');
        if (request.path == 'users/profile' && request.form != null) {
          if (request.bearer == 'access-old') throw apiFailure(401, 'expired');
          return envelope({..._userJson(), 'nickname': '新名字'});
        }
        throw StateError('unexpected ${request.path}');
      });
      final repo = AuthRepository(transport: fake, store: MemorySessionStore());
      await repo.login('a@b.c', 'password1234');
      final data = await repo.upload(
        'users/profile',
        fields: {
          'nickname': '新名字',
          'city': '',
          'bio': '',
          'remove_avatar': '0',
        },
        file: MultipartFile(field: 'avatar', bytes: jpeg),
      );
      expect(data['nickname'], '新名字');
      final uploads = fake.requests
          .where((r) => r.path == 'users/profile')
          .toList();
      expect(uploads.length, 2);
      expect(uploads[0].form!.file!.bytes, jpeg);
      expect(uploads[1].form!.file!.bytes, jpeg);
      expect(uploads[1].form!.fields['nickname'], '新名字');
    });

    test('changePassword 成功清会话；logout 即使服务端失败也清会话', () async {
      final store = MemorySessionStore();
      var logoutFails = false;
      final fake = FakeTransport((request) async {
        if (request.path == 'auth/login') return _authEnvelope('1');
        if (request.path == 'auth/password') {
          expect(request.method, 'POST');
          expect(request.body, {
            'old_password': 'oldpassword1',
            'password': 'newpassword1',
          });
          // 真实 PHP 响应：self::ok() 序列化为 data: []（空数组而非对象）。
          return envelope(const <Object?>[]);
        }
        if (request.path == 'auth/logout') {
          if (logoutFails) throw const TransportException('断网');
          // 真实 PHP 响应：self::ok() 序列化为 data: []。
          return envelope(const <Object?>[]);
        }
        throw StateError('unexpected');
      });
      final repo = AuthRepository(transport: fake, store: store);
      await repo.login('a@b.c', 'password1234');
      await repo.changePassword('oldpassword1', 'newpassword1');
      expect(repo.signedIn, isFalse);
      expect(await store.read(), isNull);

      await repo.login('a@b.c', 'password1234');
      logoutFails = true;
      await expectLater(repo.logout(), throwsA(isA<TransportException>()));
      expect(repo.signedIn, isFalse);
      expect(await store.read(), isNull);
    });

    test('logoutOthers 返回撤销数量并保留会话', () async {
      final fake = FakeTransport((request) async {
        if (request.path == 'auth/login') return _authEnvelope('1');
        if (request.path == 'auth/logout-others') {
          expect(request.method, 'POST');
          expect(request.body, isEmpty);
          return envelope({'revoked': 3});
        }
        throw StateError('unexpected');
      });
      final repo = AuthRepository(transport: fake, store: MemorySessionStore());
      await repo.login('a@b.c', 'password1234');
      expect(await repo.logoutOthers(), 3);
      expect(repo.signedIn, isTrue);
    });
  });

  group('CreatorRepository', () {
    test('mine 解析申请与主页，submit 上传 evidence', () async {
      final fake = FakeTransport((request) async {
        if (request.path == 'auth/login') return _authEnvelope('1');
        if (request.path == 'creators/me') {
          expect(request.bearer, 'access-1');
          return envelope({
            'applications': [
              {
                'id': 1,
                'creator_type': 'makeup_artist',
                'display_name': '阿妆',
                'service_city': '合肥',
                'introduction': '约妆',
                'service_title': '角色妆造',
                'price_fen': 19900,
                'status': 'approved',
                'created_at': '2026-12-01T08:00:00Z',
              },
              {
                'id': 2,
                'creator_type': 'photographer',
                'display_name': '影',
                'service_city': '合肥',
                'introduction': '拍照',
                'service_title': '',
                'price_fen': null,
                'status': 'rejected',
                'review_reason': '作品不清晰',
                'created_at': '2026-12-02T08:00:00Z',
              },
            ],
            'profiles': [
              {
                'id': 10,
                'creator_type': 'makeup_artist',
                'display_name': '阿妆',
                'service_city': '合肥',
                'introduction': '约妆',
                'service_title': '角色妆造',
                'price_fen': 19900,
              },
            ],
          });
        }
        if (request.path == 'creators/apply') {
          expect(request.form!.fields['creator_type'], 'photographer');
          expect(request.form!.file!.field, 'evidence');
          expect(request.form!.file!.bytes, [1, 2, 3]);
          return envelope({'id': 9});
        }
        throw StateError('unexpected ${request.path}');
      });
      final auth = AuthRepository(transport: fake, store: MemorySessionStore());
      await auth.login('a@b.c', 'password1234');
      final repo = CreatorRepository(auth);
      final history = await repo.mine();
      expect(history.records.length, 2);
      expect(history.records[1].reason, '作品不清晰');
      expect(history.records[1].date, '2026-12-02');
      expect(history.profiles.single.id, 10);
      expect(history.occupied, {'makeup_artist'});
      await repo.submit({
        'creator_type': 'photographer',
        'display_name': '影',
      }, Uint8List.fromList([1, 2, 3]));
      expect(fake.requests.last.method, 'POST');
      expect(fake.requests.last.bearer, 'access-1');
    });
  });
}

Map<String, dynamic> creatorToJson(Creator creator) => {
  'id': creator.id,
  'creator_type': creator.type,
  'display_name': creator.name,
  'service_city': creator.city,
  'introduction': creator.bio,
  'service_title': creator.title,
  'price_fen': creator.priceFen,
};
