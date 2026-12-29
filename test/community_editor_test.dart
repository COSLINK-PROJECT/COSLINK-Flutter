import 'dart:convert';
import 'dart:io';

import 'package:coslink_flutter/core/auth/auth_controller.dart';
import 'package:coslink_flutter/core/auth/auth_repository.dart';
import 'package:coslink_flutter/core/auth/session_store.dart';
import 'package:coslink_flutter/core/models/community_models.dart';
import 'package:coslink_flutter/core/state/app_scope.dart';
import 'package:coslink_flutter/core/state/theme_controller.dart';
import 'package:coslink_flutter/core/theme/coslink_theme.dart';
import 'package:coslink_flutter/features/community/community_create_screen.dart';
import 'package:coslink_flutter/features/community/community_events.dart';
import 'package:coslink_flutter/features/community/post_detail_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_transport.dart';

const _user = {'id': 7, 'nickname': '小树', 'email': 'tree@example.org'};
const _post = {'id': 21, 'author': _user, 'body': '拍摄日记', 'is_mine': true};
const _creator = {
  'id': 3,
  'user_id': 8,
  'display_name': '夏日胶片',
  'service_city': '成都',
  'creator_type': 'photographer',
};

class _Editor {
  CommunityPost? result;
  bool failSubmit = false;
  late final transport = FakeTransport((request) {
    switch (request.path) {
      case 'users/profile':
        return envelope(_user);
      case 'community/topics':
        return envelope({
          'items': [
            {'id': 6, 'name': '夜景', 'post_count': 10},
          ],
        });
      case 'community/creators':
        return envelope({
          'total': 1,
          'items': [_creator],
        });
      case 'community/posts/21/comments':
        return envelope({'total': 0, 'items': []});
      case 'community/posts/21':
      case 'community/posts':
        if (failSubmit && request.method != 'GET') {
          throw apiFailure(422, '请检查动态内容');
        }
        return envelope({
          ..._post,
          ...?request.body,
          'body':
              request.form?.fields['body'] ??
              request.body?['body'] ??
              _post['body'],
        });
      default:
        throw StateError('Unexpected $request');
    }
  });

  FakeRequest get submission =>
      transport.requests.singleWhere((r) => r.method != 'GET');

  Future<void> open(WidgetTester tester, {CommunityPost? initial}) async {
    tester.view.physicalSize = const Size(1200, 2700);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    // 使用真实样例字节，避免测试时钟先于引擎的异步资源加载结束。
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMessageHandler('flutter/assets', (message) async {
      final path = utf8.decode(Uint8List.sublistView(message!));
      if (path != 'assets/sample.jpg' && path != 'assets/sample_video.mp4') {
        return null;
      }
      return ByteData.sublistView(File(path).readAsBytesSync());
    });
    addTearDown(() => messenger.setMockMessageHandler('flutter/assets', null));
    final store = MemorySessionStore();
    await store.write(const Tokens('access', 'refresh'));
    final auth = AuthController(
      repository: AuthRepository(transport: transport, store: store),
    );
    await auth.restore();
    await tester.pumpWidget(
      AppScope(
        auth: auth,
        theme: ThemeController(),
        child: MaterialApp(
          theme: CoslinkTheme.light(),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  result = await Navigator.of(context).push<CommunityPost>(
                    MaterialPageRoute(
                      builder: (_) =>
                          CommunityCreateScreen(initialPost: initial),
                    ),
                  );
                },
                child: const Text('打开编辑器'),
              ),
            ),
          ),
        ),
      ),
    );
    await _tap(tester, find.text('打开编辑器'));
  }
}

Future<void> _tap(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  final body = find.byKey(const Key('community-body'));
  final title = find.byKey(const Key('community-title'));
  final topic = find.byKey(const Key('community-topic'));
  final search = find.byKey(const Key('creator-search'));
  final publish = find.widgetWithText(FilledButton, '发布动态');

  testWidgets('图文发布：重复添加图片、移除、话题去重、搜索关联创作者并替换为详情', (tester) async {
    final editor = _Editor();
    final revision = communityContentRevision.value;
    await editor.open(tester);
    expect(find.byType(TextField), findsOneWidget);
    await tester.enterText(body, '  拍摄日记  ');
    for (var i = 0; i < 3; i++) {
      await _tap(tester, find.text('调试示例图'));
    }
    await _tap(tester, find.byTooltip('移除图片 2'));
    expect(find.text('2 / 9'), findsOneWidget);
    await _tap(tester, find.text('添加话题'));
    await _tap(tester, find.text('#夜景'));
    await tester.enterText(topic, '夜景 #人像，夏天');
    await _tap(tester, find.byTooltip('添加'));
    expect(find.text('#人像'), findsOneWidget);
    await _tap(tester, find.text('关联创作者'));
    await tester.enterText(search, '夏日');
    await _tap(tester, find.byTooltip('搜索'));
    expect(editor.transport.requests.last.query?['q'], '夏日');
    await _tap(tester, find.text('夏日胶片'));
    await _tap(tester, find.text('完成'));
    await _tap(tester, publish);
    final form = editor.submission.form!;
    expect(form.files.map((f) => f.field), ['images[]', 'images[]']);
    expect(form.fields['body'], '拍摄日记');
    expect(jsonDecode(form.fields['topics']!), ['夜景', '人像', '夏天']);
    expect(jsonDecode(form.fields['creators']!), [
      {'creator_id': 3, 'relation_type': 'photographer'},
    ]);
    expect(communityContentRevision.value, revision + 1);
    expect(find.byType(PostDetailScreen), findsOneWidget);
    await _tap(tester, find.byTooltip('返回'));
    expect(find.text('打开编辑器'), findsOneWidget);
  });

  testWidgets('作品必填标题、正文按码点限制、话题超限不发送', (tester) async {
    final editor = _Editor();
    await editor.open(tester);
    await _tap(tester, find.text(communityPostTypeLabel(workShowcase)));
    await tester.enterText(body, '夜景');
    await tester.pump();
    expect(tester.widget<FilledButton>(publish).onPressed, isNull);
    await tester.enterText(body, '😀' * 2001);
    await tester.pump();
    expect(tester.widget<TextField>(body).controller!.text, '夜景');
    await tester.enterText(title, '暮色');
    await _tap(tester, find.text('添加话题'));
    await tester.enterText(topic, '一 二 三 四 五 六');
    await _tap(tester, publish);
    expect(find.textContaining('最多添加 5'), findsOneWidget);
    expect(editor.transport.requests.where((r) => r.method != 'GET'), isEmpty);
  });

  testWidgets('视频必选；原生超限不读取文件，示例视频带封面且不混传图片', (tester) async {
    final editor = _Editor()..failSubmit = true;
    await editor.open(tester);
    await tester.enterText(body, '拍摄日记');
    await _tap(tester, find.text('调试示例图'));
    await _tap(tester, find.text(communityPostTypeLabel(videoPost)));
    expect(tester.widget<FilledButton>(publish).onPressed, isNull);
    const channel = MethodChannel('coslink/native');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      channel,
      (_) async => {
        'path': '/not-read.mp4',
        'filename': 'clip.mp4',
        'size_bytes': maxVideoBytes + 1,
      },
    );
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await _tap(tester, find.text('选择视频'));
    expect(find.text('视频不能超过 20 MB'), findsOneWidget);
    await _tap(tester, find.text('调试示例视频'));
    await _tap(tester, find.text('调试示例图'));
    await _tap(tester, publish);
    final form = editor.submission.form!;
    expect(form.fields['post_type'], videoPost);
    expect(form.files.map((f) => f.field), ['video', 'cover']);
    expect(find.text('请检查动态内容'), findsOneWidget);
    expect(find.text('sample_video.mp4'), findsOneWidget);
    expect(tester.widget<FilledButton>(publish).onPressed, isNotNull);
  });

  testWidgets('编辑预填、只读媒体、清空标题、返回 PUT 更新对象', (tester) async {
    final editor = _Editor();
    await editor.open(
      tester,
      initial: CommunityPost.fromJson({
        ..._post,
        'title': '夜色',
        'topics': [
          {'id': 2, 'name': '灯光'},
        ],
        'creators': [
          {..._creator, 'creator_id': 3, 'relation_type': 'photographer'},
        ],
      }),
    );
    expect(find.text('编辑动态'), findsOneWidget);
    expect(find.text('#灯光'), findsOneWidget);
    expect(find.text('夏日胶片'), findsOneWidget);
    expect(find.text('选择图片'), findsNothing);
    expect(find.text(communityPostTypeLabel(videoPost)), findsNothing);
    expect(tester.widget<TextField>(title).controller!.text, '夜色');
    expect(tester.widget<TextField>(body).controller!.text, '拍摄日记');
    await tester.enterText(title, '');
    await tester.enterText(body, '补充拍摄地点');
    await _tap(tester, find.text('保存修改'));
    expect(editor.submission.method, 'PUT');
    expect(editor.submission.path, 'community/posts/21');
    expect(editor.submission.body, {
      'post_type': imagePost,
      'title': '',
      'body': '补充拍摄地点',
      'topics': ['灯光'],
      'creators': [
        {'creator_id': 3, 'relation_type': 'photographer'},
      ],
    });
    expect(editor.result?.body, '补充拍摄地点');
    expect(find.text('打开编辑器'), findsOneWidget);
  });
}
