import 'dart:io';
import 'dart:ui' as ui;

import 'package:coslink_flutter/core/auth/auth_controller.dart';
import 'package:coslink_flutter/core/auth/auth_repository.dart';
import 'package:coslink_flutter/core/auth/session_store.dart';
import 'package:coslink_flutter/core/state/app_scope.dart';
import 'package:coslink_flutter/core/state/theme_controller.dart';
import 'package:coslink_flutter/core/theme/coslink_theme.dart';
import 'package:coslink_flutter/features/bookings/bookings_screen.dart';
import 'package:coslink_flutter/features/exhibitions/exhibitions_screen.dart';
import 'package:coslink_flutter/features/messages/messages_screen.dart';
import 'package:coslink_flutter/features/profile/profile_screen.dart';
import 'package:coslink_flutter/features/settings/settings_screen.dart';
import 'package:coslink_flutter/features/products/products_screen.dart';
import 'package:coslink_flutter/features/services/services_screen.dart';
import 'package:coslink_flutter/features/shell/main_shell.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../test/support/fake_transport.dart';

String? _out;
bool _dark = false;

Future<void> _loadFont() async {
  final cjk = File(
    Platform.environment['PREVIEW_CJK_FONT'] ?? '/tmp/NotoSansSC.ttf',
  );
  if (cjk.existsSync()) {
    final bytes = cjk.readAsBytesSync();
    for (final name in ['NotoSC', 'Roboto']) {
      final loader = FontLoader(name)
        ..addFont(Future.value(ByteData.view(bytes.buffer)));
      await loader.load();
    }
  }
  final flutterRoot =
      Platform.environment['FLUTTER_ROOT'] ?? '/Volumes/Samsung/vibetools/flutter';
  final icons = File(
    '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  );
  if (icons.existsSync()) {
    final iconLoader = FontLoader('MaterialIcons')
      ..addFont(Future.value(ByteData.view(icons.readAsBytesSync().buffer)));
    await iconLoader.load();
  }
}

Map<String, dynamic> _user() => {
  'id': 7,
  'nickname': '小树',
  'email': 'tree@example.org',
  'roles': ['user', 'creator'],
  'city': '合肥',
  'bio': '拍照的人',
  'avatar': null,
};

final _png = 'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVQIW2P4//8/AwAI/AL+KDvXGAAAAABJRU5ErkJggg==';

Map<String, dynamic> _post(int i) => {
  'id': i,
  'author': {'id': 3, 'nickname': ['橙子', '阿青', '小满'][i % 3]},
  'title': ['周末去拍了一组城市夜景', '第一次出 cos 的正片', '妆造练习记录'][i % 3],
  'body': '最近在练习妆造，记录一下过程和心得，欢迎交流。',
  'post_type': 'WORK_SHOWCASE',
  'status': 'published',
  'like_count': 12 + i,
  'comment_count': 3 + i,
  'favorite_count': 2 + i,
  'topics': [{'id': 1, 'name': '摄影'}, {'id': 2, 'name': '妆造'}],
  'image': i == 1 ? _png : null,
  'media': i == 1 ? [] : [],
  'created_at': '2026-12-29T10:00:00Z',
};

Future<AuthController> _auth({bool guest = false}) async {
  final store = MemorySessionStore();
  if (!guest) await store.write(const Tokens('access-1', 'refresh-1'));
  final fake = FakeTransport((r) {
    switch (r.path) {
      case 'meta':
        return envelope({'announcement': '周末展会报名开放，欢迎同好参加'});
      case 'users/profile':
        return envelope(_user());
      case 'community/feed':
      case 'community/posts':
        return envelope({'total': 6, 'items': [for (var i = 1; i <= 6; i++) _post(i)]});
      case 'community/topics':
        return envelope({'items': [{'id': 1, 'name': '摄影', 'post_count': 12}, {'id': 2, 'name': '妆造', 'post_count': 8}]});
      case 'services/categories':
        return envelope({'items': [{'id': 1, 'code': 'makeup', 'name': '妆造'}, {'id': 2, 'code': 'photo', 'name': '摄影'}]});
      case 'services':
        return envelope({'total': 3, 'items': [
          {'id': 1, 'creator_profile_id': 2, 'creator_type': 'photographer', 'display_name': '白露', 'category_code': 'photo', 'category_name': '摄影', 'title': '城市夜景人像约拍', 'description': '两小时外景拍摄，含 20 张精修。', 'city': '合肥', 'service_mode': 'offline', 'price_fen': 29900, 'rating_average': 4.8, 'review_count': 12, 'has_cover': false, 'created_at': '2026-12-20T10:00:00Z'},
          {'id': 2, 'creator_profile_id': 3, 'creator_type': 'makeup', 'display_name': '青禾', 'category_code': 'makeup', 'category_name': '妆造', 'title': '日常妆造与发型设计', 'description': '可上门，含妆面与发型。', 'city': '上海', 'service_mode': 'online', 'price_fen': 16800, 'rating_average': 4.6, 'review_count': 5, 'has_cover': false, 'created_at': '2026-12-18T10:00:00Z'},
        ]});
      case 'notifications':
        return envelope({'unread': 2, 'total': 2, 'category': 'all', 'unread_counts': {'all': 2, 'interaction': 1, 'booking': 1, 'system': 0}, 'items': [
          {'id': 1, 'kind': 'community_like', 'title': '收到新的点赞', 'body': '阿青 赞了你的动态', 'actor': {'id': 3, 'nickname': '阿青'}, 'target_type': 'post', 'target_id': 2, 'read': false, 'created_at': '2026-12-29T10:00:00Z'},
          {'id': 2, 'kind': 'booking_created', 'title': '新的预约', 'body': '橙子 预约了 城市夜景人像约拍', 'target_type': 'booking', 'target_id': 9, 'read': true, 'created_at': '2026-12-28T10:00:00Z'},
        ]});
      case 'conversations':
        return envelope({'total': 1, 'items': []});
      case 'products/categories':
        return envelope({'items': []});
      case 'products':
        return envelope({'total': 0, 'items': []});
      default:
        return envelope({'items': [], 'total': 0});
    }
  });
  final auth = AuthController(repository: AuthRepository(transport: fake, store: store));
  await auth.restore();
  return auth;
}

Future<void> _shot(WidgetTester t, GlobalKey key, String name) async {
  await t.pumpAndSettle();
  final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final img = await t.runAsync(() => boundary.toImage(pixelRatio: 2));
  final data = await t.runAsync(() => img!.toByteData(format: ui.ImageByteFormat.png));
  File('$_out/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
}

Widget _host(AuthController auth, Widget home, GlobalKey key) => AppScope(
  auth: auth,
  theme: ThemeController(),
  child: Builder(
    builder: (context) {
      final light = CoslinkTheme.light(fontFamily: 'Roboto');
      final dark = CoslinkTheme.dark(fontFamily: 'Roboto');
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: light,
        darkTheme: dark,
        themeMode: _dark ? ThemeMode.dark : ThemeMode.light,
        home: RepaintBoundary(key: key, child: home),
      );
    },
  ),
);

/// 可选的界面预览截图工具（不随 `flutter test` 默认运行）：
/// `SHOT_DIR=/tmp/shots flutter test tool/design_preview_test.dart`
/// `SHOT_DARK=1 SHOT_DIR=/tmp/shots-dark flutter test tool/design_preview_test.dart`
void main() {
  final enabled =
      Platform.environment['SHOT_DIR'] != null ||
      Platform.environment['SHOT_DARK'] != null;
  setUpAll(() async {
    if (!enabled) return;
    _out = Platform.environment['SHOT_DIR'] ?? '/tmp/coslink-design-1230/wip';
    Directory(_out!).createSync(recursive: true);
    _dark = Platform.environment['SHOT_DARK'] == '1';
    await _loadFont();
  });

  Future<void> run(WidgetTester t, String name, Widget home) async {
    if (!enabled) return;
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(390, 844);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final auth = await _auth();
    final key = GlobalKey();
    await t.pumpWidget(_host(auth, home, key));
    await t.pumpAndSettle();
    await _shot(t, key, name);
  }

  testWidgets('home', (t) => run(t, 'home', const MainShell()));
  testWidgets('narrow-home', (t) async {
    if (!enabled) return;
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 720);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final auth = await _auth();
    final key = GlobalKey();
    await t.pumpWidget(_host(auth, const MainShell(), key));
    await t.pumpAndSettle();
    await _shot(t, key, 'narrow-home');
  });
  testWidgets('wide-home', (t) async {
    if (!enabled) return;
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(1024, 768);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final auth = await _auth();
    final key = GlobalKey();
    await t.pumpWidget(_host(auth, const MainShell(), key));
    await t.pumpAndSettle();
    await _shot(t, key, 'wide-home');
  });
  testWidgets('services', (t) => run(t, 'services', const Scaffold(body: ServicesScreen())));
  testWidgets('messages', (t) => run(t, 'messages', const Scaffold(body: MessagesScreen())));
  testWidgets('products', (t) => run(t, 'products', const ProductsScreen()));
  testWidgets('profile', (t) => run(t, 'profile', const Scaffold(body: ProfileScreen())));
  testWidgets('exhibitions', (t) => run(t, 'exhibitions', const ExhibitionsScreen()));
  testWidgets('bookings', (t) => run(t, 'bookings', const BookingsScreen(initialRole: 'customer')));
  testWidgets('settings', (t) => run(t, 'settings', const SettingsScreen()));
  testWidgets('guest-profile', (t) async {
    if (!enabled) return;
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(390, 844);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final auth = await _auth(guest: true);
    final key = GlobalKey();
    await t.pumpWidget(_host(auth, const Scaffold(body: ProfileScreen()), key));
    await t.pumpAndSettle();
    await _shot(t, key, 'guest-profile');
  });
}
