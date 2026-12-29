import 'dart:typed_data';

import 'package:coslink_flutter/core/api/api_client.dart';
import 'package:coslink_flutter/core/auth/auth_repository.dart';
import 'package:coslink_flutter/core/models/product_models.dart';
import 'package:coslink_flutter/features/products/product_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_transport.dart';

const _category = {'id': 1, 'code': 'wig', 'name': '假发', 'sort_order': 1};
const _user = {'id': 7, 'nickname': '小树', 'city': '合肥'};
const _item = <String, dynamic>{
  'id': 3,
  'title': '银色假发',
  'category_id': 1,
  'category_name': '假发',
  'category_code': 'wig',
  'description': '可调节',
  'trade_type': 'rental',
  'city': '合肥',
  'seller': {'id': 9, 'nickname': '小白'},
  'price_fen': '8800',
  'favorite_count': '3',
};
const _input = ProductInput(
  categoryId: 1,
  title: ' 银色假发 ',
  description: '可调节',
  tradeType: 'rental',
  city: ' 合肥 ',
);
const _image = {'id': 2, 'image': 'invalid!', 'sort_order': 0};
void main() {
  test('模型容错、图片顺序与状态权限', () {
    final item = ProductDetail.fromJson({
      ..._item,
      'images': [
        null,
        {'id': 1, 'image': 'second', 'sort_order': '1'},
        _image,
      ],
      'is_mine': '1',
    });
    expect(item.seller.displayName, '小白');
    expect(item.isMine, isTrue);
    expect(item.images.first.id, 2);
    expect(item.favoriteCount, 3);
    expect(formatPrice(item.priceFen), '¥88');
    expect(formatPrice(0), '¥0');
    expect(formatPrice(null), '面议');
    expect(productTradeTypeLabel(item.tradeType), '租赁协商');
    expect(productStatusLabel('pending'), '待审核');
    final bad = OwnedProduct.fromJson({
      'images': false,
      'price_fen': 'bad',
      'favorite_count': -1,
      'status': 'pending',
    });
    expect(bad.images, isEmpty);
    expect(bad.priceFen, isNull);
    expect(bad.favoriteCount, 0);
    expect(bad.editable, isFalse);
    expect(bad.submittable, isFalse);
    for (final s in ['offline', 'draft', 'rejected', 'published']) {
      final p = OwnedProduct.fromJson({'status': s});
      expect(p.editable, isTrue);
      expect(p.submittable, s != 'published');
    }
  });
  test('公开筛选字段、匿名访问、页码及非法参数拦截', () async {
    final fake = FakeTransport(
      (r) => envelope({
        'items': [r.path == 'products' ? _item : _category],
        'total': '21',
      }),
    );
    final repo = ProductRepository(AuthRepository(transport: fake));
    expect((await repo.categories()).single.code, 'wig');
    expect(fake.requests.first.path, 'products/categories');
    final page = await repo.list(
      query: const ProductQuery(
        city: ' 合肥 ',
        category: 'wig',
        tradeType: 'rental',
        keyword: ' 银 ',
        minPriceFen: 0,
        maxPriceFen: 8800,
        sort: 'price_asc',
      ),
      page: 2,
    );
    expect(page.total, 21);
    expect(page.items.single.id, 3);
    expect(fake.requests.last.query, {
      'city': '合肥',
      'category': 'wig',
      'trade_type': 'rental',
      'keyword': '银',
      'min_price': '0',
      'max_price': '8800',
      'sort': 'price_asc',
      'page': '2',
    });
    await repo.detail(3);
    expect(fake.requests.last.path, 'products/3');
    expect(
      fake.requests.every((r) => r.method == 'GET' && r.bearer == null),
      isTrue,
    );
    await expectLater(repo.mine(), throwsA(isA<ApiException>()));
    await expectLater(repo.list(page: 0), throwsArgumentError);
    await expectLater(
      repo.list(query: const ProductQuery(minPriceFen: 2, maxPriceFen: 1)),
      throwsA(isA<ApiException>()),
    );
    expect(fake.requests.length, 3);
  });
  test('登录读写、收藏幂等、草稿、图片与状态接口及错误透传', () async {
    final fake = FakeTransport((r) {
      if (r.path == 'auth/login') {
        return envelope({
          'user': _user,
          'access_token': 'a',
          'refresh_token': 'b',
        });
      }
      if (r.path.endsWith('/favorite')) {
        return envelope({
          'favorited': r.method == 'POST',
          'favorite_count': r.method == 'POST' ? 4 : 3,
        });
      }
      if (r.path.contains('/images')) {
        return envelope({
          'images': r.method == 'POST' ? [_image] : [],
        });
      }
      if (r.path == 'products/4/submit') throw apiFailure(409, '当前状态不可提交审核');
      return envelope({
        ..._item,
        'items': [_item],
        'deleted': true,
        'status': 'draft',
      });
    });
    final auth = AuthRepository(transport: fake);
    await auth.login('a@b', 'password1234');
    final repo = ProductRepository(auth);
    await repo.detail(3);
    await repo.mine();
    await repo.favorites(page: 2);
    expect(fake.requests.last.query, {'page': '2'});
    for (final value in [true, true, false, false]) {
      final result = await repo.setFavorite(3, value);
      expect(result.favorited, value);
      expect(result.favoriteCount, value ? 4 : 3);
    }
    expect(await repo.save(_input), 3);
    expect(fake.requests.last.body, {
      'category_id': 1,
      'title': '银色假发',
      'city': '合肥',
      'description': '可调节',
      'trade_type': 'rental',
      'price_fen': null,
    });
    await repo.save(_input, id: 3);
    final bytes = Uint8List.fromList([1, 2]);
    expect((await repo.uploadImage(3, bytes)).single.id, 2);
    expect(fake.requests.last.form!.file!.field, 'image');
    expect(fake.requests.last.form!.file!.bytes, bytes);
    expect(await repo.deleteImage(3, 2), isEmpty);
    await repo.submit(3);
    expect(fake.requests.last.body, isEmpty);
    await repo.offline(3);
    await repo.delete(3);
    expect(fake.requests.skip(1).every((r) => r.bearer == 'a'), isTrue);
    expect(fake.requests.skip(1).map((r) => '${r.method} ${r.path}'), [
      'GET products/3',
      'GET products/mine',
      'GET products/favorites/mine',
      'POST products/3/favorite',
      'POST products/3/favorite',
      'DELETE products/3/favorite',
      'DELETE products/3/favorite',
      'POST products',
      'PUT products/3',
      'POST products/3/images',
      'DELETE products/3/images/2',
      'POST products/3/submit',
      'POST products/3/offline',
      'DELETE products/3',
    ]);
    await expectLater(
      repo.submit(4),
      throwsA(
        isA<ApiException>().having(failureMessage, 'message', '当前状态不可提交审核'),
      ),
    );
  });
}
