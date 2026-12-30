import 'dart:typed_data';

import 'package:coslink_flutter/core/api/api_client.dart';
import 'package:coslink_flutter/core/auth/auth_controller.dart';
import 'package:coslink_flutter/core/auth/auth_repository.dart';
import 'package:coslink_flutter/core/auth/session_store.dart';
import 'package:coslink_flutter/core/models/service_models.dart';
import 'package:coslink_flutter/core/state/app_scope.dart';
import 'package:coslink_flutter/core/state/theme_controller.dart';
import 'package:coslink_flutter/core/theme/coslink_theme.dart';
import 'package:coslink_flutter/features/services/market_repository.dart';
import 'package:coslink_flutter/features/services/service_owner_repository.dart';
import 'package:coslink_flutter/features/services/services_screen.dart';
import 'package:coslink_flutter/shared/widgets/editorial.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_transport.dart';

Map<String, dynamic> _userJson() => {
  'id': 7,
  'nickname': '小树',
  'email': 'tree@example.org',
  'roles': ['user', 'creator'],
  'city': '合肥',
  'bio': '拍照的人',
  'avatar': null,
};

Map<String, dynamic> _authEnvelope() => envelope({
  'user': _userJson(),
  'access_token': 'access-1',
  'refresh_token': 'refresh-1',
});

Map<String, dynamic> _categoryJson({
  int id = 5,
  String code = 'photography',
  String name = '摄影',
  String? creatorType = 'photographer',
}) => {'id': id, 'code': code, 'name': name, 'creator_type': creatorType};

Map<String, dynamic> _cardJson({
  int id = 1,
  String title = '城市夜景拍摄',
  int priceFen = 29900,
}) => {
  'id': id,
  'creator_profile_id': 3,
  'creator_type': 'photographer',
  'display_name': '影',
  'category_code': 'photography',
  'category_name': '摄影',
  'title': title,
  'description': '含外景与精修',
  'city': '合肥',
  'service_mode': 'flexible',
  'price_fen': priceFen,
  'has_cover': true,
  'created_at': '2026-12-01T00:00:00Z',
};

Map<String, dynamic> _packageJson({
  int id = 11,
  String name = '基础套餐',
  String description = '1 小时',
  int priceFen = 29900,
  int minutes = 60,
}) => {
  'id': id,
  'name': name,
  'description': description,
  'price_fen': priceFen,
  'duration_minutes': minutes,
};

Map<String, dynamic> _detailJson({int id = 9, String? cover}) => {
  'id': id,
  'creator_profile_id': 3,
  'creator_user_id': 7,
  'creator_type': 'photographer',
  'display_name': '影',
  'creator_city': '合肥',
  'category_code': 'photography',
  'category_name': '摄影',
  'title': '城市夜景拍摄',
  'description': '含外景与精修',
  'city': '合肥',
  'service_mode': 'flexible',
  'cover': cover,
  'packages': [
    _packageJson(),
    _packageJson(
      id: 12,
      name: '进阶套餐',
      description: '',
      priceFen: 59900,
      minutes: 120,
    ),
  ],
  'created_at': '2026-12-01T00:00:00Z',
};

Map<String, dynamic> _ownedJson({
  int id = 8,
  String status = 'draft',
  String? cover,
  String? reviewReason,
  int activeBookings = 2,
}) => {
  'id': id,
  'creator_profile_id': 3,
  'creator_type': 'photographer',
  'category_id': 5,
  'category_code': 'photography',
  'category_name': '摄影',
  'title': '城市夜景拍摄',
  'description': '含外景与精修',
  'city': '合肥',
  'service_mode': 'flexible',
  'status': status,
  'review_reason': reviewReason,
  'cover': cover,
  'packages': [_packageJson()],
  'active_bookings': activeBookings,
  'created_at': '2026-12-01T00:00:00Z',
  'updated_at': '2026-12-02T00:00:00Z',
};

Future<AuthRepository> _signedIn(FakeTransport fake) async {
  final auth = AuthRepository(transport: fake, store: MemorySessionStore());
  await auth.login('tree@example.org', 'password1234');
  return auth;
}

void main() {
  test('案例与范围：详情、本人读取、上传和删除', () async {
    final photo = {'id': 8, 'image': 'data:image/jpeg;base64,YQ=='};
    final detail = ServiceDetail.fromJson({
      ..._detailJson(),
      'service_area': '全城',
      'images': [photo],
    });
    expect(detail.area, '全城');
    expect(detail.images.single.id, 8);
    final fake = FakeTransport((r) {
      if (r.path == 'auth/login') return _authEnvelope();
      expect(r.bearer, 'access-1');
      if (r.method == 'DELETE') {
        expect(r.path, 'services/9/images/8');
        return envelope({'deleted': true});
      }
      expect(r.path, 'services/9/images');
      if (r.method == 'POST') {
        expect(r.form!.file!.field, 'image');
        return envelope(photo);
      }
      return envelope({
        'items': [photo],
      });
    });
    final repo = ServiceOwnerRepository(await _signedIn(fake));
    expect((await repo.gallery(9)).single.image, photo['image']);
    expect((await repo.addPhoto(9, Uint8List(1))).id, 8);
    await repo.removePhoto(9, 8);
  });
  test('收藏读写和分页都携带用户身份', () async {
    final fake = FakeTransport((r) {
      if (r.path == 'auth/login') return _authEnvelope();
      expect(r.bearer, 'access-1');
      if (r.path == 'services/favorites') {
        expect(r.query, {'page': '2'});
        return envelope({
          'total': 21,
          'items': [_cardJson()],
        });
      }
      expect(r.path, 'services/8/favorite');
      return envelope({'favorited': r.method == 'POST'});
    });
    final market = MarketRepository(await _signedIn(fake));
    expect(await market.favorite(8), false);
    expect(await market.favorite(8, setTo: true), true);
    expect(await market.favorite(8, setTo: false), false);
    expect((await market.favorites(2)).items.single.id, 1);
    expect(fake.requests.skip(1).map((r) => r.method), [
      'GET',
      'POST',
      'DELETE',
      'GET',
    ]);
  });
  test('服务评分、评价分页与评价接口解析', () async {
    final card = ServiceCardItem.fromJson({
      ..._cardJson(),
      'rating_average': 4.5,
      'review_count': 2,
    });
    expect(card.ratingAverage, 4.5);
    expect(card.reviewCount, 2);
    final detail = ServiceDetail.fromJson({
      ..._detailJson(),
      'rating_average': null,
      'review_count': 0,
    });
    expect(detail.ratingAverage, isNull);
    expect(detail.reviewCount, 0);

    final fake = FakeTransport((request) {
      if (request.path == 'auth/login') return _authEnvelope();
      expect(request.bearer, 'access-1');
      expect(request.method, 'GET');
      expect(request.path, 'services/9/reviews');
      expect(request.query, {'page': '2'});
      return envelope({
        'total': 21,
        'average': 4.6,
        'count': 21,
        'distribution': {'5': 15, '4': 4, '2': 2},
        'items': [
          {
            'id': 3,
            'rating': 5,
            'content': '很满意',
            'package_name': '基础套餐',
            'author': {'id': 8, 'nickname': '小树'},
            'is_mine': true,
            'created_at': '2026-12-03T00:00:00Z',
          },
        ],
      });
    });
    final page = await MarketRepository(await _signedIn(fake))
        .serviceReviews(9, page: 2);
    expect(page.total, 21);
    expect(page.count, 21);
    expect(page.average, 4.6);
    expect(page.distribution[5], 15);
    expect(page.distribution[4], 4);
    expect(page.distribution[2], 2);
    expect(page.items.single.rating, 5);
    expect(page.items.single.content, '很满意');
    expect(page.items.single.packageName, '基础套餐');
    expect(page.items.single.authorNickname, '小树');
    expect(page.items.single.isMine, isTrue);
  });

  group('服务模型解析', () {
    test('Category 解析并兼容空 creator_type', () {
      final category = Category.fromJson(_categoryJson());
      expect(category.id, 5);
      expect(category.code, 'photography');
      expect(category.name, '摄影');
      expect(category.creatorType, 'photographer');
      expect(_categoryJson(creatorType: null)['creator_type'], isNull);
      final plain = Category.fromJson(_categoryJson(creatorType: null));
      expect(plain.creatorType, isNull);
    });

    test('ServiceCardItem 与 ServicePackage 解析', () {
      final item = ServiceCardItem.fromJson(_cardJson());
      expect(item.id, 1);
      expect(item.creatorProfileId, 3);
      expect(item.creatorType, 'photographer');
      expect(item.displayName, '影');
      expect(item.categoryCode, 'photography');
      expect(item.categoryName, '摄影');
      expect(item.title, '城市夜景拍摄');
      expect(item.description, '含外景与精修');
      expect(item.city, '合肥');
      expect(item.serviceMode, 'flexible');
      expect(item.priceFen, 29900);
      expect(item.hasCover, isTrue);
      expect(item.quote, '¥299 起');

      final pkg = ServicePackage.fromJson(_packageJson());
      expect(pkg.name, '基础套餐');
      expect(pkg.priceFen, 29900);
      expect(pkg.quote, '¥299');
      expect(pkg.duration, '60 分钟');
      expect(serviceModeLabel('flexible'), '线上线下均可');
      expect(serviceModeLabel('online'), '线上');
      expect(serviceStatusLabel('pending'), '审核中');
    });

    test('ServiceDetail 解析套餐与最低价', () {
      final detail = ServiceDetail.fromJson(
        _detailJson(cover: 'data:image/jpeg;base64,aGVsbG8='),
      );
      expect(detail.id, 9);
      expect(detail.creatorProfileId, 3);
      expect(detail.creatorUserId, 7);
      expect(detail.displayName, '影');
      expect(detail.creatorCity, '合肥');
      expect(detail.cover, 'data:image/jpeg;base64,aGVsbG8=');
      expect(detail.packages.length, 2);
      expect(detail.packages.first.quote, '¥299');
      expect(detail.packages.last.duration, '120 分钟');
      expect(detail.quote, '¥299 起');

      final empty = ServiceDetail.fromJson({
        ..._detailJson(),
        'packages': <Map<String, dynamic>>[],
      });
      expect(empty.quote, '价格面议');
    });

    test('OwnedService 解析状态判定与可选字段', () {
      final draft = OwnedService.fromJson(_ownedJson());
      expect(draft.id, 8);
      expect(draft.categoryId, 5);
      expect(draft.statusLabel, '草稿');
      expect(draft.editable, isTrue);
      expect(draft.submittable, isTrue);
      expect(draft.coverEditable, isTrue);
      expect(draft.quote, '¥299 起');
      expect(draft.activeBookings, 2);
      expect(draft.reviewReason, '');
      expect(draft.cover, isNull);
      expect(draft.packages.single.duration, '60 分钟');

      final pending = OwnedService.fromJson(_ownedJson(status: 'pending'));
      expect(pending.statusLabel, '审核中');
      expect(pending.editable, isFalse);
      expect(pending.submittable, isFalse);
      expect(pending.coverEditable, isFalse);

      final rejected = OwnedService.fromJson(
        _ownedJson(
          status: 'rejected',
          reviewReason: '封面不清晰',
          cover: 'data:image/jpeg;base64,aGVsbG8=',
        ),
      );
      expect(rejected.statusLabel, '已驳回');
      expect(rejected.reviewReason, '封面不清晰');
      expect(rejected.cover, 'data:image/jpeg;base64,aGVsbG8=');
      expect(rejected.editable, isTrue);
      expect(rejected.submittable, isTrue);
      expect(rejected.coverEditable, isTrue);

      final published = OwnedService.fromJson(_ownedJson(status: 'published'));
      expect(published.statusLabel, '已发布');
      expect(published.editable, isTrue);
      expect(published.submittable, isFalse);
      expect(published.coverEditable, isFalse);

      final offline = OwnedService.fromJson(_ownedJson(status: 'offline'));
      expect(offline.statusLabel, '已下架');
      expect(offline.submittable, isTrue);
      expect(offline.coverEditable, isTrue);

      final noPackages = OwnedService.fromJson({
        ..._ownedJson(),
        'packages': <Map<String, dynamic>>[],
      });
      expect(noPackages.quote, '未配置套餐');
    });
  });

  group('MarketRepository', () {
    test('categories GET services/categories 并经 data.items 解析', () async {
      final fake = FakeTransport((request) async {
        expect(request.method, 'GET');
        expect(request.path, 'services/categories');
        expect(request.query, isNull);
        expect(request.bearer, isNull);
        return envelope({
          'items': [
            _categoryJson(),
            _categoryJson(id: 6, code: 'makeup', name: '妆造', creatorType: null),
          ],
        });
      });
      final repo = MarketRepository(
        AuthRepository(transport: fake, store: MemorySessionStore()),
      );
      final categories = await repo.categories();
      expect(categories.length, 2);
      expect(categories.first.id, 5);
      expect(categories.first.code, 'photography');
      expect(categories.first.name, '摄影');
      expect(categories.first.creatorType, 'photographer');
      expect(categories.last.creatorType, isNull);
      expect(fake.requests.length, 1);
    });

    test(
      'listServices 传递 page/category/city/sort/min_price/max_price 并解析分页',
      () async {
        final fake = FakeTransport((request) async {
          expect(request.method, 'GET');
          expect(request.path, 'services');
          expect(request.bearer, isNull);
          expect(request.query, {
            'page': '2',
            'category': 'photography',
            'city': '合肥',
            'sort': 'price_asc',
            'min_price': '10000',
            'max_price': '50000',
          });
          return envelope({
            'total': 21,
            'items': [
              _cardJson(),
              _cardJson(id: 2, title: '外景正片', priceFen: 49900),
            ],
          });
        });
        final repo = MarketRepository(
          AuthRepository(transport: fake, store: MemorySessionStore()),
        );
        final page = await repo.listServices(
          category: 'photography',
          city: ' 合肥 ',
          sort: 'price_asc',
          minPriceFen: 10000,
          maxPriceFen: 50000,
          page: 2,
        );
        expect(page.total, 21);
        expect(page.items.length, 2);
        expect(page.items.first.title, '城市夜景拍摄');
        expect(page.items.first.quote, '¥299 起');
        expect(page.items.last.priceFen, 49900);
        expect(fake.requests.length, 1);
      },
    );

    test('listServices 默认参数不携带价格条件', () async {
      final fake = FakeTransport((request) async {
        expect(request.method, 'GET');
        expect(request.path, 'services');
        expect(request.query, {
          'page': '1',
          'category': '',
          'city': '',
          'sort': 'latest',
        });
        expect(request.query!.containsKey('min_price'), isFalse);
        expect(request.query!.containsKey('max_price'), isFalse);
        return envelope({'total': 0, 'items': <Map<String, dynamic>>[]});
      });
      final repo = MarketRepository(
        AuthRepository(transport: fake, store: MemorySessionStore()),
      );
      final page = await repo.listServices();
      expect(page.total, 0);
      expect(page.items, isEmpty);
    });

    test('serviceDetail GET services/{id} 并解析详情', () async {
      final fake = FakeTransport((request) async {
        expect(request.method, 'GET');
        expect(request.path, 'services/9');
        expect(request.bearer, isNull);
        return envelope(_detailJson());
      });
      final repo = MarketRepository(
        AuthRepository(transport: fake, store: MemorySessionStore()),
      );
      final detail = await repo.serviceDetail(9);
      expect(detail.id, 9);
      expect(detail.displayName, '影');
      expect(detail.packages.length, 2);
      expect(detail.quote, '¥299 起');
      expect(detail.cover, isNull);
    });

    test('serviceDetail 404 由 ApiException 抛出并透传服务端文案', () async {
      final fake = FakeTransport((request) async {
        throw apiFailure(404, '服务不存在或已下架');
      });
      final repo = MarketRepository(
        AuthRepository(transport: fake, store: MemorySessionStore()),
      );
      try {
        await repo.serviceDetail(99);
        fail('应当抛出 ApiException');
      } catch (error) {
        expect(error, isA<ApiException>());
        expect((error as ApiException).status, 404);
        expect(failureMessage(error), '服务不存在或已下架');
      }
    });
  });

  group('ServiceOwnerRepository', () {
    test('mine 带令牌 GET services/mine 并解析我的服务', () async {
      final fake = FakeTransport((request) async {
        if (request.path == 'auth/login') return _authEnvelope();
        if (request.method == 'GET' && request.path == 'services/mine') {
          return envelope({
            'items': [
              _ownedJson(),
              _ownedJson(
                id: 9,
                status: 'rejected',
                cover: 'data:image/jpeg;base64,aGVsbG8=',
                reviewReason: '封面不清晰',
              ),
            ],
          });
        }
        throw StateError('unexpected ${request.method} ${request.path}');
      });
      final owner = ServiceOwnerRepository(await _signedIn(fake));
      final items = await owner.mine();
      expect(items.length, 2);
      expect(items.first.id, 8);
      expect(items.first.statusLabel, '草稿');
      expect(items.first.activeBookings, 2);
      expect(items.last.status, 'rejected');
      expect(items.last.reviewReason, '封面不清晰');
      expect(items.last.cover, 'data:image/jpeg;base64,aGVsbG8=');
      final call = fake.requests.singleWhere((r) => r.path == 'services/mine');
      expect(call.method, 'GET');
      expect(call.bearer, 'access-1');
      expect(call.body, isNull);
    });

    test('create/update 的方法、路径、body 与返回值', () async {
      final payload = <String, dynamic>{
        'creator_profile_id': 3,
        'category_id': 5,
        'title': '城市夜景拍摄',
        'description': '含外景与精修',
        'city': '合肥',
        'service_mode': 'flexible',
        'packages': [
          {
            'name': '基础套餐',
            'description': '',
            'price_fen': 29900,
            'duration_minutes': 60,
          },
        ],
      };
      final updated = <String, dynamic>{...payload, 'title': '城市夜景拍摄（修订）'};
      final fake = FakeTransport((request) async {
        if (request.path == 'auth/login') return _authEnvelope();
        if (request.method == 'POST' && request.path == 'services') {
          return envelope({'id': 15});
        }
        if (request.method == 'PUT' && request.path == 'services/15') {
          return envelope({'status': 'draft'});
        }
        throw StateError('unexpected ${request.method} ${request.path}');
      });
      final owner = ServiceOwnerRepository(await _signedIn(fake));
      expect(await owner.create(payload), 15);
      expect(await owner.update(15, updated), 'draft');
      final calls = fake.requests
          .where((r) => r.path != 'auth/login')
          .toList(growable: false);
      expect(calls.length, 2);
      expect(calls[0].method, 'POST');
      expect(calls[0].path, 'services');
      expect(calls[0].bearer, 'access-1');
      expect(calls[0].body, payload);
      expect(calls[1].method, 'PUT');
      expect(calls[1].path, 'services/15');
      expect(calls[1].bearer, 'access-1');
      expect(calls[1].body, updated);
    });

    test('submit/offline 的 POST 路径、空 body 与状态返回', () async {
      final fake = FakeTransport((request) async {
        if (request.path == 'auth/login') return _authEnvelope();
        if (request.method == 'POST' && request.path == 'services/8/submit') {
          return envelope({'status': 'pending'});
        }
        if (request.method == 'POST' && request.path == 'services/8/offline') {
          return envelope({'status': 'offline'});
        }
        throw StateError('unexpected ${request.method} ${request.path}');
      });
      final owner = ServiceOwnerRepository(await _signedIn(fake));
      expect(await owner.submit(8), 'pending');
      expect(await owner.offline(8), 'offline');
      final calls = fake.requests
          .where((r) => r.path != 'auth/login')
          .toList(growable: false);
      expect(calls.length, 2);
      expect(calls[0].method, 'POST');
      expect(calls[0].path, 'services/8/submit');
      expect(calls[0].body, isNotNull);
      expect(calls[0].body, isEmpty);
      expect(calls[0].bearer, 'access-1');
      expect(calls[1].method, 'POST');
      expect(calls[1].path, 'services/8/offline');
      expect(calls[1].body, isNotNull);
      expect(calls[1].body, isEmpty);
      expect(calls[1].bearer, 'access-1');
    });

    test(
      'uploadCover 以 image 字段 multipart 上传并返回可空封面；deleteCover 走 DELETE',
      () async {
        final jpeg = Uint8List.fromList([1, 2, 3, 4]);
        final fake = FakeTransport((request) async {
          if (request.path == 'auth/login') return _authEnvelope();
          if (request.method == 'POST' && request.path == 'services/8/cover') {
            return envelope({'cover': 'data:image/jpeg;base64,aGVsbG8='});
          }
          if (request.method == 'POST' && request.path == 'services/9/cover') {
            return envelope({'cover': null});
          }
          if (request.method == 'DELETE' &&
              request.path == 'services/8/cover') {
            return envelope(<String, dynamic>{});
          }
          throw StateError('unexpected ${request.method} ${request.path}');
        });
        final owner = ServiceOwnerRepository(await _signedIn(fake));
        expect(
          await owner.uploadCover(8, jpeg),
          'data:image/jpeg;base64,aGVsbG8=',
        );
        expect(await owner.uploadCover(9, jpeg), isNull);
        await owner.deleteCover(8);

        final upload = fake.requests.singleWhere(
          (r) => r.method == 'POST' && r.path == 'services/8/cover',
        );
        expect(upload.bearer, 'access-1');
        expect(upload.form, isNotNull);
        expect(upload.form!.fields, isEmpty);
        expect(upload.form!.file, isNotNull);
        expect(upload.form!.file!.field, 'image');
        expect(upload.form!.file!.bytes, jpeg);

        final delete = fake.requests.singleWhere((r) => r.method == 'DELETE');
        expect(delete.path, 'services/8/cover');
        expect(delete.bearer, 'access-1');
        expect(delete.body, isNull);
      },
    );

    test('失败文案透传：ApiException 与 TransportException', () async {
      final fake = FakeTransport((request) async {
        if (request.path == 'auth/login') return _authEnvelope();
        if (request.path == 'services/8/submit') {
          throw apiFailure(409, '当前状态不允许提交审核');
        }
        throw const TransportException('连接被拒绝或网络不可达');
      });
      final owner = ServiceOwnerRepository(await _signedIn(fake));
      try {
        await owner.submit(8);
        fail('应当抛出 ApiException');
      } catch (error) {
        expect(error, isA<ApiException>());
        expect((error as ApiException).status, 409);
        expect(failureMessage(error), '当前状态不允许提交审核');
      }
      try {
        await owner.mine();
        fail('应当抛出 TransportException');
      } catch (error) {
        expect(error, isA<TransportException>());
        expect(failureMessage(error), '无法连接服务器，请检查网络');
      }
    });
  });

  group('ServicesScreen 精简布局与筛选弹窗', () {
    Future<FakeTransport> mountServices(
      WidgetTester tester, {
      bool signedIn = false,
    }) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(411, 891);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final fake = FakeTransport((request) async {
        if (request.path == 'users/profile') return envelope(_userJson());
        if (request.path == 'services/categories') {
          return envelope({
            'items': [
              _categoryJson(id: 1, code: 'wig', name: '假发'),
              _categoryJson(id: 2, code: 'makeup', name: '妆造'),
              _categoryJson(id: 3, code: 'photography', name: '摄影'),
              _categoryJson(id: 4, code: 'costume', name: '服装'),
              _categoryJson(id: 5, code: 'props', name: '道具'),
              _categoryJson(id: 6, code: 'other', name: '其他'),
            ],
          });
        }
        if (request.path == 'services') {
          return envelope({
            'total': 1,
            'items': [_cardJson(id: 101)],
          });
        }
        if (request.path == 'exhibitions/cities') {
          return envelope({
            'items': [
              {'code': 'hefei', 'name': '合肥', 'count': 1},
              {'code': 'shanghai', 'name': '上海', 'count': 2},
            ],
          });
        }
        if (request.path == 'exhibitions') {
          return envelope({
            'total': 1,
            'items': [
              {
                'id': 501,
                'title': '合肥冬日动漫嘉年华',
                'description': '同好聚会',
                'city_code': 'hefei',
                'city_name': '合肥',
                'venue_name': '滨湖会展中心',
                'address': '锦绣大道',
                'start_at': '2027-01-10T09:00:00Z',
                'end_at': '2027-01-11T17:00:00Z',
                'organizer_name': 'COSLINK 官方',
                'source_type': 'official',
                'source_label': '平台官方',
                'review_status': 'approved',
                'status': 'published',
                'state': 'approved',
                'state_label': '已通过',
                'is_public': true,
                'favorite_count': 12,
                'favorited': false,
                'is_mine': false,
                'can_edit': false,
              },
            ],
          });
        }
        throw StateError('unexpected ${request.method} ${request.path}');
      });
      final store = MemorySessionStore();
      if (signedIn) await store.write(const Tokens('access-1', 'refresh-1'));
      final auth = AuthController(
        repository: AuthRepository(transport: fake, store: store),
      );
      await auth.restore();
      await tester.pumpWidget(
        AppScope(
          auth: auth,
          theme: ThemeController(),
          child: MaterialApp(
            theme: CoslinkTheme.light(),
            home: const Scaffold(body: ServicesScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return fake;
    }

    testWidgets('顶部直接展示图标分类栏与像框卡片，不含冗余标语与城市输入框', (tester) async {
      final fake = await mountServices(tester);
      expect(find.text('创作服务市场'), findsNothing);
      expect(find.text('城市（留空不限）'), findsNothing);
      expect(find.text('全部'), findsOneWidget);
      expect(find.text('摄影'), findsOneWidget);
      expect(find.byKey(const Key('services-filter-button')), findsOneWidget);
      expect(find.byType(GalleryFrame), findsOneWidget);
      expect(find.byKey(const Key('service-card-101')), findsOneWidget);

      await tester.tap(find.text('摄影'));
      await tester.pumpAndSettle();
      final last = fake.requests.lastWhere((r) => r.path == 'services');
      expect(last.query?['category'], 'photography');
    });

    testWidgets('右上角筛选弹窗支持排序、价格区间与同城（来自我的资料）', (tester) async {
      final fake = await mountServices(tester, signedIn: true);
      await tester.tap(find.byKey(const Key('services-filter-button')));
      await tester.pumpAndSettle();

      expect(find.text('筛选与排序'), findsOneWidget);
      expect(find.text('同城（合肥）'), findsOneWidget);

      await tester.tap(find.text('价格从低到高'));
      await tester.tap(find.text('同城（合肥）'));
      await tester.enterText(
        find.widgetWithText(TextField, '最低价（元）'),
        '100',
      );
      await tester.enterText(
        find.widgetWithText(TextField, '最高价（元）'),
        '500',
      );
      await tester.tap(find.text('应用筛选'));
      await tester.pumpAndSettle();

      final last = fake.requests.lastWhere((r) => r.path == 'services');
      expect(last.query?['sort'], 'price_asc');
      expect(last.query?['city'], '合肥');
      expect(last.query?['min_price'], '10000');
      expect(last.query?['max_price'], '50000');
      expect(find.textContaining('同城 · 合肥'), findsOneWidget);
    });

    testWidgets('顶部分类栏集成漫展，可查看漫展像框卡片并通过右上角筛选时间与城市', (tester) async {
      final fake = await mountServices(tester);
      expect(find.text('漫展'), findsOneWidget);

      await tester.tap(find.text('漫展'));
      await tester.pumpAndSettle();

      expect(find.text('合肥冬日动漫嘉年华'), findsOneWidget);
      expect(find.byKey(const Key('service-exhibition-card-501')), findsOneWidget);
      expect(find.byKey(const Key('services-submit-exhibition')), findsOneWidget);

      await tester.tap(find.byKey(const Key('services-filter-button')));
      await tester.pumpAndSettle();
      expect(find.text('筛选漫展'), findsOneWidget);

      await tester.tap(find.text('进行中'));
      await tester.tap(find.text('合肥 (1)'));
      await tester.tap(find.text('应用筛选'));
      await tester.pumpAndSettle();

      final last = fake.requests.lastWhere((r) => r.path == 'exhibitions');
      expect(last.query?['time'], 'ongoing');
      expect(last.query?['city'], 'hefei');
      expect(find.textContaining('合肥  ·  进行中'), findsOneWidget);
    });
  });
}
