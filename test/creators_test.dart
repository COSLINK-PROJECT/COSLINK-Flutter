import 'dart:typed_data';

import 'package:coslink_flutter/core/api/api_client.dart';
import 'package:coslink_flutter/core/auth/auth_controller.dart';
import 'package:coslink_flutter/core/auth/auth_repository.dart';
import 'package:coslink_flutter/core/auth/session_store.dart';
import 'package:coslink_flutter/core/models/creator_models.dart';
import 'package:coslink_flutter/core/repositories/creator_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_transport.dart';

Map<String, dynamic> _creatorJson({
  int id = 3,
  String type = 'makeup_artist',
  String name = '阿妆',
  String city = '合肥',
  String title = '角色妆造',
  String bio = '约妆',
  Object? priceFen = 19900,
}) => {
  'id': id,
  'creator_type': type,
  'display_name': name,
  'service_city': city,
  'introduction': bio,
  'service_title': title,
  'price_fen': priceFen,
};

Map<String, dynamic> _authEnvelope() => envelope({
  'user': {
    'id': 7,
    'nickname': '小树',
    'email': 'tree@example.org',
    'roles': ['user'],
    'city': '合肥',
    'bio': '',
    'avatar': null,
  },
  'access_token': 'access-1',
  'refresh_token': 'refresh-1',
});

Future<AuthRepository> _signedInAuth(FakeTransport fake) async {
  final auth = AuthRepository(transport: fake, store: MemorySessionStore());
  await auth.login('tree@example.org', 'password1234');
  return auth;
}

void main() {
  test('CreatorRepository search 发送筛选条件并解析分页', () async {
    final fake = FakeTransport((request) {
      if (request.path == 'auth/login') return _authEnvelope();
      if (request.path == 'creators') {
        expect(request.method, 'GET');
        expect(request.query, {
          'type': 'photographer',
          'city': '杭州',
          'page': '2',
        });
        return envelope({
          'total': 21,
          'items': [
            _creatorJson(id: 9, type: 'photographer', name: '影', city: '杭州'),
          ],
        });
      }
      throw StateError('unexpected ${request.method} ${request.path}');
    });
    final repository = CreatorRepository(await _signedInAuth(fake));
    final page = await repository.search(
      type: 'photographer',
      city: ' 杭州 ',
      page: 2,
    );
    expect(page.total, 21);
    expect(page.items.single.id, 9);
    expect(page.items.single.role, '摄影师');
  });

  test('CreatorRepository receivedReviews 携带用户身份并解析隐藏评价', () async {
    final fake = FakeTransport((request) {
      if (request.path == 'auth/login') return _authEnvelope();
      expect(request.method, 'GET');
      expect(request.path, 'creators/me/reviews');
      expect(request.query, {'page': '2'});
      expect(request.bearer, 'access-1');
      return envelope({
        'total': 21,
        'count': 20,
        'average': 4.6,
        'items': [
          {
            'id': 5,
            'rating': 2,
            'content': '与描述有出入',
            'status': 'hidden',
            'hidden_reason': '含不当用语',
            'service_id': 9,
            'service_title': '城市夜景拍摄',
            'package_name': '基础套餐',
            'author': {'id': 8, 'nickname': '小树'},
            'created_at': '2026-12-03T00:00:00Z',
          },
        ],
      });
    });
    final page = await CreatorRepository(await _signedInAuth(fake))
        .receivedReviews(page: 2);
    expect(page.total, 21);
    expect(page.count, 20);
    expect(page.average, 4.6);
    final review = page.items.single;
    expect(review.hidden, isTrue);
    expect(review.hiddenReason, '含不当用语');
    expect(review.serviceTitle, '城市夜景拍摄');
    expect(review.authorNickname, '小树');
    expect(review.packageName, '基础套餐');
  });

  group('Creator 模型', () {
    test('Creator.fromJson 解析字段、身份与金额展示', () {
      final creator = Creator.fromJson(_creatorJson());
      expect(creator.id, 3);
      expect(creator.type, 'makeup_artist');
      expect(creator.name, '阿妆');
      expect(creator.city, '合肥');
      expect(creator.bio, '约妆');
      expect(creator.title, '角色妆造');
      expect(creator.priceFen, 19900);
      expect(creator.role, '妆娘');
      expect(creator.amount, '199');
      expect(creator.quote, '¥199 起');

      final fractional = Creator.fromJson(_creatorJson(priceFen: 12345));
      expect(fractional.amount, '123.45');
      expect(fractional.quote, '¥123.45 起');

      final zero = Creator.fromJson(_creatorJson(priceFen: 0));
      expect(zero.amount, '0');
      expect(zero.quote, '¥0 起');

      final noPrice = Creator.fromJson(_creatorJson(priceFen: null));
      expect(noPrice.priceFen, isNull);
      expect(noPrice.amount, '');
      expect(noPrice.quote, '价格面议');

      final unknown = Creator.fromJson(_creatorJson(type: 'unknown_role'));
      expect(unknown.role, '创作者');

      final rated = Creator.fromJson({
        ..._creatorJson(),
        'rating_average': 4.8,
        'review_count': 12,
      });
      expect(rated.ratingAverage, 4.8);
      expect(rated.reviewCount, 12);
      final unrated = Creator.fromJson(_creatorJson());
      expect(unrated.ratingAverage, isNull);
      expect(unrated.reviewCount, 0);
    });
  });

  group('ApplicationRecord 模型', () {
    test('创建时间截取前 10 位日期并按状态映射标签', () {
      final approved = ApplicationRecord.fromJson({
        ..._creatorJson(),
        'status': 'approved',
        'review_reason': null,
        'created_at': '2026-12-01T08:30:00Z',
      });
      expect(approved.date, '2026-12-01');
      expect(approved.statusLabel, '已通过');
      expect(approved.approved, isTrue);
      expect(approved.rejected, isFalse);
      expect(approved.reason, '');
      expect(approved.creator.id, 3);

      final rejected = ApplicationRecord.fromJson({
        ..._creatorJson(id: 4, type: 'photographer'),
        'status': 'rejected',
        'review_reason': '作品图不清晰',
        'created_at': '2026-12-02 10:00:00',
      });
      expect(rejected.date, '2026-12-02');
      expect(rejected.statusLabel, '已驳回');
      expect(rejected.rejected, isTrue);
      expect(rejected.approved, isFalse);
      expect(rejected.reason, '作品图不清晰');

      final pending = ApplicationRecord.fromJson({
        ..._creatorJson(id: 5, type: 'wig_stylist'),
        'status': 'pending',
        'created_at': '2026-1',
      });
      expect(pending.date, '2026-1');
      expect(pending.statusLabel, '待审核');
      expect(pending.approved, isFalse);
      expect(pending.rejected, isFalse);
    });
  });

  group('CreatorHistory 模型', () {
    test('occupied 只占用未驳回的身份，profileFor 按身份找主页', () {
      final makeup = Creator.fromJson(
        _creatorJson(id: 3, type: 'makeup_artist'),
      );
      final photo = Creator.fromJson(_creatorJson(id: 4, type: 'photographer'));
      final wig = Creator.fromJson(_creatorJson(id: 5, type: 'wig_stylist'));
      final history = CreatorHistory(
        records: [
          ApplicationRecord(
            creator: makeup,
            status: 'approved',
            reason: '',
            date: '2026-12-01',
          ),
          ApplicationRecord(
            creator: photo,
            status: 'rejected',
            reason: '光线不足',
            date: '2026-12-02',
          ),
          ApplicationRecord(
            creator: wig,
            status: 'pending',
            reason: '',
            date: '2026-12-03',
          ),
        ],
        profiles: [makeup],
      );

      expect(history.occupied, {'makeup_artist', 'wig_stylist'});
      expect(history.occupied.contains('photographer'), isFalse);
      expect(history.profileFor('makeup_artist'), same(makeup));
      expect(history.profileFor('photographer'), isNull);
      expect(history.profileFor('wig_stylist'), isNull);
    });
  });

  group('CreatorRepository', () {
    test('mine 请求 GET creators/me 并解析申请记录与公开主页', () async {
      final fake = FakeTransport((request) {
        if (request.path == 'auth/login') return _authEnvelope();
        if (request.path == 'creators/me') {
          return envelope({
            'applications': [
              {
                ..._creatorJson(id: 11, type: 'makeup_artist'),
                'status': 'approved',
                'review_reason': null,
                'created_at': '2026-12-01T10:00:00Z',
              },
              {
                ..._creatorJson(
                  id: 12,
                  type: 'photographer',
                  name: '影',
                  title: '',
                  priceFen: null,
                ),
                'status': 'rejected',
                'review_reason': '作品图不清晰',
                'created_at': '2026-12-02T10:00:00Z',
              },
            ],
            'profiles': [
              _creatorJson(id: 21, type: 'makeup_artist', name: '阿妆'),
            ],
          });
        }
        throw StateError('unexpected ${request.method} ${request.path}');
      });
      final repository = CreatorRepository(await _signedInAuth(fake));

      final history = await repository.mine();

      final call = fake.requests.singleWhere((r) => r.path == 'creators/me');
      expect(call.method, 'GET');
      expect(call.bearer, 'access-1');
      expect(call.body, isNull);

      expect(history.records.length, 2);
      expect(history.records[0].creator.id, 11);
      expect(history.records[0].creator.role, '妆娘');
      expect(history.records[0].statusLabel, '已通过');
      expect(history.records[0].date, '2026-12-01');
      expect(history.records[1].creator.id, 12);
      expect(history.records[1].rejected, isTrue);
      expect(history.records[1].reason, '作品图不清晰');
      expect(history.records[1].creator.quote, '价格面议');
      expect(history.profiles.length, 1);
      expect(history.profiles.single.id, 21);
      expect(history.profiles.single.name, '阿妆');
      expect(history.occupied, {'makeup_artist'});
    });

    test('submit 以 multipart 上传 creators/apply，字段与作品图字节一致', () async {
      final fake = FakeTransport((request) {
        if (request.path == 'auth/login') return _authEnvelope();
        if (request.path == 'creators/apply') return envelope({'id': 31});
        throw StateError('unexpected ${request.method} ${request.path}');
      });
      final repository = CreatorRepository(await _signedInAuth(fake));
      final bytes = Uint8List.fromList([
        0xFF,
        0xD8,
        0xFF,
        0xE0,
        0x01,
        0x02,
        0x03,
      ]);
      final fields = <String, String>{
        'creator_type': 'photographer',
        'display_name': '影',
        'service_city': '合肥',
        'service_title': '正片约拍',
        'introduction': '擅长外景',
        'price_fen': '29900',
      };

      await repository.submit(fields, bytes);

      final call = fake.requests.singleWhere((r) => r.path == 'creators/apply');
      expect(call.method, 'POST');
      expect(call.bearer, 'access-1');
      expect(call.body, isNull);
      final form = call.form;
      expect(form, isNotNull);
      expect(form!.fields, fields);
      expect(form.fields.keys.toList(), [
        'creator_type',
        'display_name',
        'service_city',
        'service_title',
        'introduction',
        'price_fen',
      ]);
      expect(form.file, isNotNull);
      expect(form.file!.field, 'evidence');
      expect(form.file!.bytes, bytes);
      expect(form.file!.contentType, 'image/jpeg');
    });

    test('updateProfile 以 PUT creators/me 提交资料并解析返回主页', () async {
      final fake = FakeTransport((request) {
        if (request.path == 'auth/login') return _authEnvelope();
        if (request.path == 'creators/me' && request.method == 'PUT') {
          return envelope({
            'profile': _creatorJson(
              id: 21,
              name: '新名字',
              city: '杭州',
              title: '新标题',
              bio: '新介绍',
              priceFen: 28800,
            ),
          });
        }
        throw StateError('unexpected ${request.method} ${request.path}');
      });
      final repository = CreatorRepository(await _signedInAuth(fake));

      final updated = await repository.updateProfile(
        profileId: 21,
        displayName: ' 新名字 ',
        serviceCity: ' 杭州 ',
        introduction: ' 新介绍 ',
        serviceTitle: ' 新标题 ',
        priceFen: 28800,
      );

      final call = fake.requests.singleWhere((r) => r.path == 'creators/me');
      expect(call.method, 'PUT');
      expect(call.bearer, 'access-1');
      expect(call.body, {
        'creator_profile_id': 21,
        'display_name': '新名字',
        'service_city': '杭州',
        'introduction': '新介绍',
        'service_title': '新标题',
        'price_fen': 28800,
      });
      expect(updated.id, 21);
      expect(updated.name, '新名字');
      expect(updated.city, '杭州');
      expect(updated.title, '新标题');
      expect(updated.bio, '新介绍');
      expect(updated.priceFen, 28800);
    });

    test('updateProfile 允许清空参考起价（price_fen 显式传 null）', () async {
      final fake = FakeTransport((request) {
        if (request.path == 'auth/login') return _authEnvelope();
        if (request.path == 'creators/me' && request.method == 'PUT') {
          return envelope({
            'profile': _creatorJson(
              id: 21,
              name: '新名字',
              city: '杭州',
              title: '',
              priceFen: null,
            ),
          });
        }
        throw StateError('unexpected ${request.method} ${request.path}');
      });
      final repository = CreatorRepository(await _signedInAuth(fake));

      final updated = await repository.updateProfile(
        profileId: 21,
        displayName: '新名字',
        serviceCity: '杭州',
        introduction: '介绍',
        serviceTitle: '',
      );

      final call = fake.requests.singleWhere((r) => r.path == 'creators/me');
      expect(call.body!.containsKey('price_fen'), isTrue);
      expect(call.body!['price_fen'], isNull);
      expect(call.body!['service_title'], '');
      expect(updated.priceFen, isNull);
      expect(updated.quote, '价格面议');
    });

    test('updateProfile 透传服务端业务错误', () async {
      final fake = FakeTransport((request) {
        if (request.path == 'auth/login') return _authEnvelope();
        if (request.path == 'creators/me' && request.method == 'PUT') {
          throw const ApiException('创作者主页不存在', status: 404);
        }
        throw StateError('unexpected ${request.method} ${request.path}');
      });
      final repository = CreatorRepository(await _signedInAuth(fake));

      await expectLater(
        repository.updateProfile(
          profileId: 999,
          displayName: '新名字',
          serviceCity: '杭州',
          introduction: '介绍',
          serviceTitle: '',
        ),
        throwsA(
          isA<ApiException>()
              .having((e) => e.status, 'status', 404)
              .having((e) => e.message, 'message', '创作者主页不存在'),
        ),
      );
    });
  });

  group('AuthController 创作者资料更新', () {
    test('保存成功后刷新入驻记录并提示「创作者资料已更新」', () async {
      final fake = FakeTransport((request) {
        if (request.path == 'auth/login') return _authEnvelope();
        if (request.path == 'creators/me' && request.method == 'PUT') {
          return envelope({
            'profile': _creatorJson(
              id: 21,
              name: '新名字',
              city: '杭州',
              title: '新标题',
              bio: '新介绍',
              priceFen: 28800,
            ),
          });
        }
        if (request.path == 'creators/me' && request.method == 'GET') {
          return envelope({
            'applications': [
              {
                ..._creatorJson(
                  id: 21,
                  name: '新名字',
                  city: '杭州',
                  title: '新标题',
                  bio: '新介绍',
                  priceFen: 28800,
                ),
                'status': 'approved',
                'review_reason': null,
                'created_at': '2026-12-01T10:00:00Z',
              },
            ],
            'profiles': [
              _creatorJson(
                id: 21,
                name: '新名字',
                city: '杭州',
                title: '新标题',
                bio: '新介绍',
                priceFen: 28800,
              ),
            ],
          });
        }
        throw StateError('unexpected ${request.method} ${request.path}');
      });
      final repository = AuthRepository(
        transport: fake,
        store: MemorySessionStore(),
      );
      await repository.login('tree@example.org', 'password1234');
      final controller = AuthController(repository: repository);

      await controller.updateCreatorProfile(
        profileId: 21,
        name: '新名字',
        city: '杭州',
        title: '新标题',
        bio: '新介绍',
        priceFen: 28800,
      );

      expect(controller.state.error, isNull);
      expect(controller.state.notice, '创作者资料已更新');
      expect(controller.state.busy, isFalse);
      expect(controller.state.history, isNotNull);
      expect(controller.state.history!.profiles.single.name, '新名字');
      expect(controller.state.history!.records.single.creator.city, '杭州');
      final calls = fake.requests
          .where((r) => r.path == 'creators/me')
          .toList(growable: false);
      expect(calls.map((r) => r.method).toList(), ['PUT', 'GET']);
    });

    test('保存失败时保留错误、不清空已有记录', () async {
      final fake = FakeTransport((request) {
        if (request.path == 'auth/login') return _authEnvelope();
        if (request.path == 'creators/me' && request.method == 'PUT') {
          throw const ApiException(
            '请检查字段 display_name（1–100 个字符）',
            status: 422,
          );
        }
        throw StateError('unexpected ${request.method} ${request.path}');
      });
      final repository = AuthRepository(
        transport: fake,
        store: MemorySessionStore(),
      );
      await repository.login('tree@example.org', 'password1234');
      final controller = AuthController(repository: repository);

      await controller.updateCreatorProfile(
        profileId: 21,
        name: '',
        city: '杭州',
        title: '',
        bio: '介绍',
      );

      expect(controller.state.error, '请检查字段 display_name（1–100 个字符）');
      expect(controller.state.notice, isNull);
      expect(controller.state.busy, isFalse);
      expect(controller.state.history, isNull);
      expect(fake.requests.where((r) => r.path == 'creators/me').length, 1);
    });
  });
}
