import 'package:coslink_flutter/core/auth/auth_controller.dart';
import 'package:coslink_flutter/core/state/app_scope.dart';
import 'package:coslink_flutter/core/state/theme_controller.dart';
import 'package:coslink_flutter/core/theme/coslink_theme.dart';
import 'package:coslink_flutter/features/products/products_screen.dart';
import 'package:coslink_flutter/features/products/my_products_screen.dart';
import 'package:coslink_flutter/features/products/product_detail_screen.dart';
import 'package:coslink_flutter/features/products/favorite_products_screen.dart';
import 'package:coslink_flutter/features/home/home_screen.dart';
import 'package:coslink_flutter/features/profile/profile_screen.dart';
import 'package:coslink_flutter/features/notifications/notification_models.dart';
import 'package:coslink_flutter/shared/widgets/photo_picker.dart';
import 'package:material_ui/material_ui.dart';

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
  _widgetTests();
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

  testWidgets('首页商品入口、我的菜单与发布新商品提交审核', (t) async {
    t.view.physicalSize = const Size(400, 1250);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final fake = FakeTransport((r) {
      if (r.path == 'auth/login') {
        return envelope({
          'user': _user,
          'access_token': 'a',
          'refresh_token': 'b',
        });
      }
      if (r.path == 'users/profile') return envelope(_user);
      if (r.path == 'products/categories') {
        return envelope({
          'items': [_category],
        });
      }
      if (r.path == 'products/mine') {
        return envelope({
          'items': [
            {'id': 3, 'title': '银色假发', 'status': 'draft', 'images': []},
          ],
        });
      }
      if (r.path == 'products' && r.method == 'GET') {
        return envelope({'items': [], 'total': 0});
      }
      if (r.method == 'POST' && r.path == 'products') {
        return envelope({'id': 50, 'status': 'draft'});
      }
      if (r.path == 'products/50/images') {
        return envelope({
          'images': [
            {'id': 8, 'image': 'invalid!', 'sort_order': 0},
          ],
        });
      }
      if (r.path == 'products/50/submit') {
        return envelope({'status': 'pending'});
      }
      throw StateError('${r.method} ${r.path}');
    });
    final auth = AuthController(repository: AuthRepository(transport: fake));
    await auth.restore();
    await auth.login('a@b.com', 'password1234');
    final theme = ThemeController();
    await t.pumpWidget(
      AppScope(
        auth: auth,
        theme: theme,
        child: MaterialApp(
          theme: CoslinkTheme.light(),
          home: Scaffold(
            body: HomeHeader(
              onCommunity: () {},
              onServices: () {},
              onHot: () {},
              announcement: null,
              photos: const [],
              onPost: (_) {},
              active: false,
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('今日热点'), findsOneWidget);
    await t.tap(find.text('商品'));
    await t.pumpAndSettle();
    expect(find.text('商品市场'), findsOneWidget);
    await _tap(t, '发布商品');
    expect(find.text('发布商品'), findsOneWidget);
    await _tap(t, '提交审核');
    expect(find.text('请选择启用中的商品分类'), findsOneWidget);
    await _tap(t, '假发');
    await t.enterText(find.byType(TextField).at(0), '新假发  ');
    await t.enterText(find.byType(TextField).at(1), '99.5');
    await t.enterText(find.byType(TextField).at(3), '全新未拆');
    await _tap(t, '提交审核');
    expect(find.text('请至少上传一张商品图片'), findsOneWidget);
    t
        .widget<PhotoPicker>(find.byType(PhotoPicker))
        .onPicked(Uint8List.fromList([9, 8, 7]));
    await t.pumpAndSettle();
    expect(find.text('1 / 5'), findsOneWidget);
    await _tap(t, '提交审核');
    expect(find.text('已提交审核，请等待管理员审核'), findsOneWidget);
    expect(find.text('商品市场'), findsOneWidget);
    final create = fake.requests.singleWhere(
      (r) => r.method == 'POST' && r.path == 'products',
    );
    expect(create.body, {
      'category_id': 1,
      'title': '新假发',
      'description': '全新未拆',
      'city': '合肥',
      'trade_type': 'online',
      'price_fen': 9950,
    });
    final upload = fake.requests.singleWhere(
      (r) => r.path == 'products/50/images',
    );
    expect(upload.form!.file!.field, 'image');
    expect(upload.form!.file!.bytes, [9, 8, 7]);
    expect(fake.requests.last.path, 'products');
    expect(
      fake.requests.where((r) => r.path == 'products/50/submit').single.method,
      'POST',
    );
  });
  testWidgets('我的菜单进入我的商品与我的收藏', (t) async {
    await _mount(t, const Scaffold(body: ProfileScreen()), (r) {
      if (r.path == 'products/mine') {
        return {
          'items': [
            {'id': 3, 'title': '银色假发', 'status': 'draft', 'images': []},
          ],
        };
      }
      if (r.path == 'products/favorites/mine') {
        return {
          'items': [_item],
          'total': 1,
        };
      }
      throw StateError('${r.method} ${r.path}');
    });
    await _tap(t, '我的商品');
    expect(find.text('银色假发'), findsOneWidget);
    expect(find.text('发布新商品'), findsOneWidget);
    await t.tap(find.byTooltip('返回'));
    await t.pumpAndSettle();
    await _tap(t, '我的收藏');
    expect(find.text('共 1 件商品  ·  第 1 页'), findsOneWidget);
    expect(find.text('银色假发'), findsOneWidget);
  });
  testWidgets('已发布商品编辑提示转草稿，保存后可改图', (t) async {
    var published = true;
    await _mount(t, const MyProductsScreen(), (r) {
      if (r.path == 'products/mine') {
        return {
          'items': [
            {
              ..._item,
              'status': published ? 'published' : 'draft',
              'images': [_image],
            },
          ],
        };
      }
      if (r.method == 'PUT' && r.path == 'products/3') {
        published = false;
        return {'id': 3, 'status': 'draft'};
      }
      throw StateError('${r.method} ${r.path}');
    });
    await _tap(t, '编辑');
    expect(find.text('修改已发布商品将转为草稿，需重新提交审核。'), findsOneWidget);
    expect(find.text('已发布商品不可直接修改图片；保存草稿转草稿后可重新编辑图片。'), findsOneWidget);
    expect(
      t.widget<TextButton>(find.widgetWithText(TextButton, '删除图片')).onPressed,
      isNull,
    );
    expect(find.text('添加图片'), findsNothing);
    await _tap(t, '保存草稿');
    expect(find.text('草稿已保存'), findsOneWidget);
    expect(find.text('修改已发布商品将转为草稿，需重新提交审核。'), findsNothing);
    expect(
      t.widget<TextButton>(find.widgetWithText(TextButton, '删除图片')).onPressed,
      isNotNull,
    );
    expect(find.text('添加图片'), findsOneWidget);
    await t.tap(find.byTooltip('返回'));
    await t.pumpAndSettle();
    expect(find.text('草稿'), findsOneWidget);
  });
  testWidgets('我的商品操作失败展示服务端消息并刷新，删除需确认', (t) async {
    var alive = true;
    final fake = await _mount(t, const MyProductsScreen(), (r) {
      if (r.path == 'products/mine') {
        return {
          'items': [
            if (alive) {..._item, 'status': 'draft', 'images': []},
          ],
        };
      }
      if (r.path == 'products/3/submit') throw apiFailure(409, '当前状态不可提交审核');
      if (r.method == 'DELETE' && r.path == 'products/3') {
        alive = false;
        return {'id': 3, 'deleted': true};
      }
      throw StateError('${r.method} ${r.path}');
    });
    await _tap(t, '提交审核');
    expect(find.text('当前状态不可提交审核'), findsOneWidget);
    expect(find.text('草稿'), findsOneWidget);
    expect(fake.requests.where((r) => r.path == 'products/mine').length, 2);
    await _tap(t, '删除');
    expect(find.text('删除这件商品？'), findsOneWidget);
    expect(find.text('删除后商品与收藏记录将一并移除，且无法恢复。'), findsOneWidget);
    await _tap(t, '确认删除');
    expect(find.text('商品已删除'), findsOneWidget);
    expect(find.text('还没有发布商品'), findsOneWidget);
    expect(fake.requests.last.path, 'products/mine');
  });
}

Future<FakeTransport> _mount(
  WidgetTester t,
  Widget screen,
  Map<String, dynamic> Function(FakeRequest) handler, {
  bool guest = false,
}) async {
  t.view.physicalSize = const Size(400, 1250);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  final fake = FakeTransport((r) {
    switch (r.path) {
      case 'auth/login':
        return envelope({
          'user': _user,
          'access_token': 'a',
          'refresh_token': 'b',
        });
      case 'users/profile':
        return envelope(_user);
      case 'products/categories':
        return envelope({
          'items': [_category],
        });
      default:
        return envelope(handler(r));
    }
  });
  final auth = AuthController(repository: AuthRepository(transport: fake));
  await auth.restore();
  if (!guest) await auth.login('a@b', 'password1234');
  await t.pumpWidget(
    AppScope(
      auth: auth,
      theme: ThemeController(),
      child: MaterialApp(
        theme: guest ? CoslinkTheme.dark() : CoslinkTheme.light(),
        home: screen,
      ),
    ),
  );
  await t.pumpAndSettle();
  return fake;
}

Future<void> _tap(WidgetTester t, String label) async {
  final finder = find.text(label).first;
  await t.ensureVisible(finder);
  await t.pumpAndSettle();
  await t.tap(finder);
  await t.pumpAndSettle();
}

void _widgetTests() {
  test('商品通知标签', () {
    expect(notificationKindLabel('product_approved'), '商品审核');
    expect(notificationKindLabel('product_rejected'), '商品审核');
    expect(notificationKindLabel('product_offline'), '商品下架');
  });
  testWidgets('游客市场筛选、分页、详情登录重载和收藏', (t) async {
    final fake = await _mount(
      t,
      const ProductsScreen(),
      (r) => switch (r.path) {
        'products' => {
          'items': [_item],
          'total': 21,
        },
        'products/3' => _item,
        'products/3/favorite' => {'favorited': true, 'favorite_count': 9},
        _ => throw StateError(r.path),
      },
      guest: true,
    );
    await _tap(t, '假发');
    expect(fake.requests.last.query?['category'], 'wig');
    await t.enterText(find.byType(TextField).at(2), '1.09');
    await _tap(t, '查询');
    expect(fake.requests.last.query?['min_price'], '109');
    await _tap(t, '下一页');
    expect(fake.requests.last.query?['page'], '2');
    await _tap(t, '银色假发');
    await _tap(t, '联系卖家');
    expect(find.text('账号登录'), findsOneWidget);
    expect(fake.requests.every((r) => r.method == 'GET'), isTrue);
    await t.enterText(find.byKey(const ValueKey('auth-account')), 'a@b.com');
    await t.enterText(
      find.byKey(const ValueKey('auth-password')),
      'password1234',
    );
    await _tap(t, '登录');
    expect(
      fake.requests.where((r) => r.path == 'products/3').map((r) => r.bearer),
      [null, 'a'],
    );
    await _tap(t, '收藏 3');
    expect(find.text('已收藏 9'), findsOneWidget);
  });
  testWidgets('取消收藏后返回刷新为空', (t) async {
    var saved = true;
    await _mount(t, const FavoriteProductsScreen(), (r) {
      if (r.method == 'DELETE') {
        saved = false;
        return {'favorited': false, 'favorite_count': 1};
      }
      if (r.path == 'products/3') return {..._item, 'favorited_by_me': true};
      return {
        'items': [if (saved) _item],
        'total': saved ? 1 : 0,
      };
    });
    await _tap(t, '银色假发');
    await _tap(t, '已收藏 3');
    expect(find.text('收藏 1'), findsOneWidget);
    await t.tap(find.byTooltip('返回'));
    await t.pumpAndSettle();
    expect(find.text('还没有收藏商品'), findsOneWidget);
  });
  testWidgets('联系卖家只预填一次，刷新不自动发送', (t) async {
    final fake = await _mount(
      t,
      const ProductDetailScreen(productId: 3),
      (r) => switch (r.path) {
        'products/3' => _item,
        'conversations' => {'id': 6},
        'conversations/6/messages' => {'items': []},
        _ => throw StateError(r.path),
      },
    );
    await _tap(t, '联系卖家');
    expect(find.text('你好，我对商品「银色假发」感兴趣。'), findsOneWidget);
    await t.enterText(find.byType(TextField), '');
    await _tap(t, '刷新');
    expect(find.text('你好，我对商品「银色假发」感兴趣。'), findsNothing);
    expect(fake.requests.where((r) => r.path == 'conversations').single.body, {
      'peer_id': 9,
    });
    expect(
      fake.requests.where(
        (r) => r.path.endsWith('messages') && r.method == 'POST',
      ),
      isEmpty,
    );
    await t.tap(find.byTooltip('返回'));
    await t.pumpAndSettle();
  });
  testWidgets('本人商品隐藏联系卖家，下架后详情显示服务端错误', (t) async {
    var online = true;
    await _mount(t, const ProductDetailScreen(productId: 3), (r) {
      if (r.path == 'products/mine') {
        return {
          'items': [
            {..._item, 'status': 'published'},
          ],
        };
      }
      if (r.path.endsWith('offline')) {
        online = false;
        return {'status': 'offline'};
      }
      if (!online) throw apiFailure(404, '商品不存在或已下架');
      return {..._item, 'is_mine': true};
    });
    expect(find.text('联系卖家'), findsNothing);
    await _tap(t, '我的商品');
    await _tap(t, '下架');
    await _tap(t, '确认下架');
    await t.tap(find.byTooltip('返回'));
    await t.pumpAndSettle();
    expect(find.text('商品不存在或已下架'), findsOneWidget);
  });
  testWidgets('审核中仅查看，提交、编辑、删除均不可用', (t) async {
    await _mount(
      t,
      const MyProductsScreen(),
      (r) => {
        'items': [
          {..._item, 'status': 'pending'},
        ],
      },
    );
    expect(
      t.widget<TextButton>(find.widgetWithText(TextButton, '删除')).onPressed,
      isNull,
    );
    await _tap(t, '查看');
    expect(
      t
          .widget<FilledButton>(find.widgetWithText(FilledButton, '提交审核'))
          .onPressed,
      isNull,
    );
    expect(
      t
          .widgetList<TextField>(find.byType(TextField))
          .every((f) => f.enabled == false),
      isTrue,
    );
  });
  testWidgets('驳回编辑、图片校验、上传失败重试只传剩余图片、提交返回刷新', (t) async {
    var uploads = 0;
    final fake = await _mount(t, const MyProductsScreen(), (r) {
      if (r.path == 'products/mine') {
        return {
          'items': [
            {..._item, 'status': 'rejected', 'review_reason': '补图'},
          ],
        };
      }
      if (r.form != null) {
        uploads++;
        if (uploads == 2) throw apiFailure(422, '图片无法读取');
        return {
          'images': [_image],
        };
      }
      return {'id': 3, 'status': 'draft'};
    });
    await _tap(t, '编辑');
    expect(find.text('审核/处理说明：补图'), findsOneWidget);
    await _tap(t, '提交审核');
    expect(find.text('请至少上传一张商品图片'), findsOneWidget);
    for (final byte in [1, 2]) {
      t
          .widget<PhotoPicker>(find.byType(PhotoPicker))
          .onPicked(Uint8List.fromList([byte]));
      await t.pumpAndSettle();
    }
    await _tap(t, '保存草稿');
    expect(find.text('图片无法读取'), findsOneWidget);
    expect(find.text('移除'), findsOneWidget);
    await _tap(t, '保存草稿');
    expect(find.text('草稿已保存'), findsOneWidget);
    expect(
      fake.requests
          .where((r) => r.form != null)
          .map((r) => r.form!.file!.bytes.first),
      [1, 2, 2],
    );
    await _tap(t, '提交审核');
    expect(fake.requests.last.path, 'products/mine');
    expect(
      fake.requests.where((r) => r.path.endsWith('/submit')),
      hasLength(1),
    );
  });
}
