import 'dart:async';

import 'package:coslink_flutter/core/api/api_client.dart';
import 'package:coslink_flutter/core/auth/auth_repository.dart';
import 'package:coslink_flutter/core/auth/session_store.dart';
import 'package:coslink_flutter/features/creators/follow_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_transport.dart';

Future<({AuthRepository auth, FakeTransport transport})> _signedInAuth(
  FutureOr<Map<String, dynamic>> Function(FakeRequest request) handler,
) async {
  final transport = FakeTransport((request) {
    if (request.method == 'POST' && request.path == 'auth/login') {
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
    return handler(request);
  });
  final auth = AuthRepository(
    transport: transport,
    store: MemorySessionStore(),
  );
  await auth.login('tree@example.com', 'password1234');
  return (auth: auth, transport: transport);
}

void main() {
  group('FollowRepository', () {
    test('follow 发送 POST users/{id}/follow 并解析关注态与粉丝数', () async {
      final (:auth, :transport) = await _signedInAuth((request) async {
        expect(request.method, 'POST');
        expect(request.path, 'users/5/follow');
        expect(request.body, const <String, dynamic>{});
        expect(request.bearer, 'access-1');
        return envelope({'following': true, 'followers_count': 3});
      });
      final result = await FollowRepository(auth).follow(5);
      expect(result.following, isTrue);
      expect(result.followersCount, 3);
      expect(transport.requests.last.method, 'POST');
    });

    test('unfollow 发送 DELETE users/{id}/follow 且不携带请求体', () async {
      final (:auth, :transport) = await _signedInAuth((request) async {
        expect(request.method, 'DELETE');
        expect(request.path, 'users/5/follow');
        expect(request.body, isNull);
        expect(request.bearer, 'access-1');
        return envelope({'following': false, 'followers_count': 2});
      });
      final result = await FollowRepository(auth).unfollow(5);
      expect(result.following, isFalse);
      expect(result.followersCount, 2);
      expect(transport.requests.last.method, 'DELETE');
    });

    test('响应字段缺失或异常时安全容错', () {
      final malformed = FollowResult.fromJson(const <String, dynamic>{
        'following': 'yes',
        'followers_count': -4,
      });
      expect(malformed.following, isFalse);
      expect(malformed.followersCount, 0);

      final parsed = FollowResult.fromJson(const <String, dynamic>{
        'following': 1,
        'followers_count': '12',
      });
      expect(parsed.following, isTrue);
      expect(parsed.followersCount, 12);
    });

    test('非法 userId 不发请求', () async {
      final (:auth, :transport) = await _signedInAuth((request) async {
        fail('非法 userId 不应发起网络请求');
      });
      final repo = FollowRepository(auth);
      await expectLater(repo.follow(0), throwsArgumentError);
      await expectLater(repo.unfollow(-1), throwsArgumentError);
      expect(transport.requests.map((r) => r.path), ['auth/login']);
    });

    test('ApiException 原样透传服务端原因', () async {
      final auth = (await _signedInAuth((request) async {
        throw apiFailure(422, '对方账号不可用');
      })).auth;
      final matcher = throwsA(
        isA<ApiException>()
            .having((error) => error.message, 'message', '对方账号不可用')
            .having((error) => error.status, 'status', 422),
      );
      await expectLater(FollowRepository(auth).follow(5), matcher);
    });

    test('未登录时拒绝并抛出 401', () async {
      final transport = FakeTransport((request) async {
        fail('未登录不应发起网络请求');
      });
      final auth = AuthRepository(
        transport: transport,
        store: MemorySessionStore(),
      );
      await expectLater(
        FollowRepository(auth).follow(5),
        throwsA(
          isA<ApiException>().having((error) => error.status, 'status', 401),
        ),
      );
      expect(transport.requests, isEmpty);
    });
  });
}
