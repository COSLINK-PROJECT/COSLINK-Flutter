import 'dart:async';

import 'package:coslink_flutter/core/auth/auth_controller.dart';
import 'package:coslink_flutter/core/auth/auth_repository.dart';
import 'package:coslink_flutter/core/auth/session_store.dart';
import 'package:coslink_flutter/core/state/app_scope.dart';
import 'package:coslink_flutter/core/state/theme_controller.dart';
import 'package:coslink_flutter/core/theme/coslink_theme.dart';
import 'package:coslink_flutter/features/community/community_screen.dart';
import 'package:coslink_flutter/features/community/post_detail_screen.dart';
import 'package:coslink_flutter/features/community/user_profile_screen.dart';
import 'package:coslink_flutter/features/community/widgets/reaction_button.dart';
import 'package:coslink_flutter/features/profile/profile_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_transport.dart';

const _author = {'id': 3, 'nickname': '清晨'};
const _me = {'id': 7, 'nickname': '来客', 'email': 'me@example.org'};

class _Server {
  bool liked = false,
      failLike = false,
      favorite = false,
      following = false,
      blocked = false,
      mine = false,
      missing = false;
  String body = '园林里的第一场雪';
  final comments = <Map<String, dynamic>>[
    {'id': 8, 'author': _author, 'body': '拍于何时？', 'can_delete': true},
  ];
  Completer<void>? likeGate;
  late final transport = FakeTransport((request) async {
    if (request.path.endsWith('/like')) await likeGate?.future;
    return handle(request);
  });
  Map<String, dynamic> get post => {
    'id': 4,
    'title': '冬日',
    'body': body,
    'post_type': 'WORK_SHOWCASE',
    'author': mine ? _me : {..._author, 'followed_by_me': following},
    'is_mine': mine,
    'favorited_by_me': favorite,
    'favorite_count': favorite ? 1 : 0,
    'comment_count': comments.length,
    'topics': [
      {'id': 9, 'name': '雪景'},
    ],
    'creators': [
      {
        'creator_id': 5,
        'relation_type': 'photographer',
        'creator_type': 'photographer',
        'display_name': '白露',
        'user_id': 3,
      },
    ],
  };
  Map<String, dynamic> handle(FakeRequest r) {
    final add = r.method == 'POST';
    Map<String, dynamic> page(List<Object> list) =>
        envelope({'total': list.length, 'items': list});
    switch (r.path) {
      case 'users/profile':
        return envelope(_me);
      case 'community/topics':
        return page([
          {'id': 9, 'name': '雪景', 'post_count': 1},
        ]);
      case 'community/posts':
      case 'community/feed':
      case 'community/users/3/posts':
        return page(blocked ? [] : [post]);
      case 'community/mine':
        return page(mine ? [post] : []);
      case 'community/following':
        return page(following ? [post] : []);
      case 'community/favorites':
        return page(favorite ? [post] : []);
      case 'community/blocks':
        return page(
          blocked
              ? [
                  {'user': _author, 'created_at': '2026-12-28T00:00:00Z'},
                ]
              : [],
        );
      case 'community/posts/4':
        if (blocked) throw apiFailure(404, '帖子不存在');
        if (r.method == 'PUT') body = r.body!['body'] as String;
        return envelope(post);
      case 'community/posts/4/comments':
        if (!add) return page(comments);
        comments.add({
          'id': 11,
          'author': _me,
          'body': r.body!['body'],
          'parent_id': 8,
          'reply_to': _author,
          'is_mine': true,
        });
        return envelope(comments.last);
      case 'community/comments/8':
        comments.clear();
        return envelope({
          'id': 8,
          'removed_ids': [8, 11],
          'comment_count': 0,
        });
      case 'community/posts/4/like':
        if (failLike) throw apiFailure(409, '点赞失败，请重试');
        liked = add;
        return envelope({'liked': liked, 'like_count': liked ? 7 : 6});
      case 'community/posts/4/favorite':
        favorite = add;
        return envelope({
          'favorited': favorite,
          'favorite_count': favorite ? 1 : 0,
        });
      case 'community/users/3':
        if (missing) throw apiFailure(404, '用户不存在');
        return envelope({
          ..._author,
          'bio': '记录四季',
          'city': '杭州',
          'stats': {'followers': following ? 11 : 10, 'posts': 1},
          'followed_by_me': following,
          'blocked_by_me': blocked,
        });
      case 'users/3/follow':
        following = add;
        return envelope({
          'following': following,
          'followers_count': following ? 11 : 10,
        });
      case 'community/users/3/block':
        blocked = add;
        following = false;
        return envelope({'blocked': blocked});
      case 'community/reports':
        return envelope({'id': 12});
      case 'creators/5':
        return envelope({
          'id': 5,
          'display_name': '白露',
          'creator_type': 'photographer',
        });
      default:
        throw StateError('$r');
    }
  }
}

Future<void> _pump(
  WidgetTester t,
  _Server server,
  Widget page, {
  bool guest = false,
}) async {
  t.view.physicalSize = const Size(1080, 2700);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  final store = MemorySessionStore();
  if (!guest) await store.write(const Tokens('access', 'refresh'));
  final auth = AuthController(
    repository: AuthRepository(transport: server.transport, store: store),
  );
  await auth.restore();
  await t.pumpWidget(
    AppScope(
      auth: auth,
      theme: ThemeController(),
      child: MaterialApp(
        theme: CoslinkTheme.dark(),
        home: Scaffold(body: page),
      ),
    ),
  );
  await t.pumpAndSettle();
}

Future<void> _tap(WidgetTester t, String label) async {
  final target = find.text(label).first;
  await t.ensureVisible(target);
  await t.pumpAndSettle();
  await t.tap(target);
  await t.pumpAndSettle();
}

void main() {
  testWidgets('爱心和书签只在添加时短暂绘制特效，减少动态效果时跳过', (t) async {
    for (final favorite in [false, true]) {
      for (final reduced in [false, true]) {
        var active = false;
        await t.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: MediaQuery(
                data: MediaQueryData(disableAnimations: reduced),
                child: StatefulBuilder(
                  builder: (context, update) => ReactionButton(
                    favorite: favorite,
                    signedIn: true,
                    active: active,
                    count: active ? 1 : 0,
                    compact: true,
                    onPressed: () => update(() => active = !active),
                  ),
                ),
              ),
            ),
          ),
        );
        final button = find.byType(ReactionButton);
        final effect = find.descendant(
          of: button,
          matching: find.byWidgetPredicate(
            (w) => w is CustomPaint && w.foregroundPainter != null,
          ),
        );
        expect(effect, findsNothing);
        await t.tap(button);
        await t.pump();
        await t.pump(const Duration(milliseconds: 180));
        expect(effect, reduced ? findsNothing : findsOneWidget);
        await t.pumpAndSettle();
        expect(effect, findsNothing);
        expect(find.text('1'), findsOneWidget);
        await t.tap(button);
        await t.pump();
        await t.pump(const Duration(milliseconds: 75));
        expect(effect, findsNothing);
        await t.pumpAndSettle();
        expect(find.text('0'), findsOneWidget);
      }
    }
  });
  testWidgets('慢请求期间重复点赞只写一次，收藏不被阻塞或覆盖', (t) async {
    final server = _Server()..likeGate = Completer<void>();
    await _pump(t, server, const CommunityScreen());
    final like = find.byKey(const Key('feed-like-4'));
    final save = find.byKey(const Key('feed-favorite-4'));
    await t.tap(like);
    await t.pump();
    await t.tap(like);
    await t.tap(save);
    await t.pump(const Duration(milliseconds: 500));
    expect(server.favorite, isTrue);
    expect(
      server.transport.requests.where((r) => r.path.endsWith('/like')),
      hasLength(1),
    );
    server.likeGate!.complete();
    await t.pumpAndSettle();
    expect(find.descendant(of: save, matching: find.text('1')), findsOneWidget);
    expect(find.descendant(of: like, matching: find.text('7')), findsOneWidget);
  });
  testWidgets('时间线独立点赞收藏，回执校正计数，取消与失败回滚', (t) async {
    final server = _Server();
    await _pump(t, server, const CommunityScreen());
    final like = find.byKey(const Key('feed-like-4'));
    final save = find.byKey(const Key('feed-favorite-4'));
    await t.tap(like);
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(server.liked, isTrue);
    await t.pumpAndSettle();
    expect(find.descendant(of: like, matching: find.text('7')), findsOneWidget);
    await t.tap(save);
    await t.pumpAndSettle();
    expect(server.favorite, isTrue);
    await t.tap(like);
    await t.pumpAndSettle();
    expect(server.liked, isFalse);
    server.failLike = true;
    await t.tap(like);
    await t.pumpAndSettle();
    expect(find.textContaining('点赞失败'), findsOneWidget);
    expect(find.descendant(of: like, matching: find.text('6')), findsOneWidget);
    expect(find.descendant(of: save, matching: find.text('1')), findsOneWidget);
    await t.tap(save);
    await t.pumpAndSettle();
    expect(server.favorite, isFalse);
    expect(find.byType(PostDetailScreen), findsNothing);
    expect(
      server.transport.requests.where((r) => r.path == 'community/feed'),
      hasLength(1),
    );
  });
  testWidgets('切换到关注后旧点赞回执不会写入新列表', (t) async {
    final server = _Server()..likeGate = Completer<void>();
    await _pump(t, server, const CommunityScreen());
    await t.tap(find.byKey(const Key('feed-like-4')));
    await t.pump();
    await _tap(t, '关注');
    server.likeGate!.complete();
    await t.pumpAndSettle();
    expect(find.text('暂无关注动态'), findsOneWidget);
    expect(find.byKey(const Key('feed-like-4')), findsNothing);
  });
  testWidgets('游客点时间线收藏仅弹出登录', (t) async {
    final server = _Server();
    await _pump(t, server, const CommunityScreen(), guest: true);
    await t.tap(find.byKey(const Key('feed-favorite-4')));
    await t.pumpAndSettle();
    expect(find.text('账号登录'), findsOneWidget);
    expect(server.transport.requests.every((r) => r.method == 'GET'), isTrue);
  });
  testWidgets('推荐与最新可筛选，关注、我的分开请求', (t) async {
    final server = _Server();
    await _pump(t, server, const CommunityScreen());
    expect(find.text('作品展示'), findsOneWidget);
    expect(find.text('冬日'), findsOneWidget);
    await _tap(t, '#雪景');
    expect(server.transport.requests.last.query?['topic_id'], '9');
    await _tap(t, '最新');
    expect(server.transport.requests.last.path, 'community/posts');
    await _tap(t, '全部');
    expect(server.transport.requests.last.query?['topic_id'], isNull);
    await _tap(t, '关注');
    expect(find.text('暂无关注动态'), findsOneWidget);
    await _tap(t, '我的');
    expect(find.text('你还没有发布动态'), findsOneWidget);
    await _tap(t, '推荐');
    await _tap(t, '清晨');
    expect(find.text('记录四季'), findsOneWidget);
  });
  testWidgets('游客只见公开栏，收藏展开登录且不写入', (t) async {
    final server = _Server();
    await _pump(t, server, const CommunityScreen(), guest: true);
    expect(find.text('关注'), findsNothing);
    expect(find.text('我的'), findsNothing);
    await _tap(t, '冬日');
    await _tap(t, '收藏 0');
    expect(find.byType(TextField), findsAtLeastNWidgets(2));
    expect(server.transport.requests.every((r) => r.method == 'GET'), isTrue);
  });
  testWidgets('动态关注、收藏、版权投诉与关联创作者跳转', (t) async {
    final server = _Server();
    await _pump(t, server, const PostDetailScreen(postId: 4));
    await _tap(t, '关注');
    expect(find.text('取消关注'), findsOneWidget);
    expect(server.following, isTrue);
    await _tap(t, '收藏 0');
    expect(find.text('已收藏 1'), findsOneWidget);
    await _tap(t, '已收藏 1');
    expect(server.favorite, isFalse);
    await _tap(t, '举报');
    await _tap(t, '版权投诉');
    await t.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      '原作发布于本月初',
    );
    await t.pump();
    await _tap(t, '提交举报');
    expect(server.transport.requests.last.body?['category'], 'copyright');
    await _tap(t, '白露');
    expect(find.text('创作者主页'), findsOneWidget);
    expect(server.transport.requests.last.path, 'creators/5');
  });
  testWidgets('取消回复、提交与删除根评论级联清理', (t) async {
    final server = _Server();
    await _pump(t, server, const PostDetailScreen(postId: 4));
    await _tap(t, '回复');
    expect(find.text('回复 @清晨'), findsOneWidget);
    await _tap(t, '取消回复');
    expect(find.text('回复 @清晨'), findsNothing);
    await _tap(t, '回复');
    await t.enterText(find.byType(TextField), '上周');
    await t.pump();
    await _tap(t, '发送回复');
    expect(server.transport.requests.last.body?['parent_id'], 8);
    expect(find.text('回复 @清晨'), findsOneWidget);
    expect(find.text('上周'), findsOneWidget);
    await _tap(t, '删除');
    await _tap(t, '确认删除');
    expect(find.text('上周'), findsNothing);
    expect(find.text('评论 · 0'), findsOneWidget);
  });
  testWidgets('用户主页关注与拉黑，黑名单确认解除后恢复作品', (t) async {
    final server = _Server();
    await _pump(t, server, const UserProfileScreen(userId: 3));
    await _tap(t, '关注用户');
    expect(find.text('11'), findsOneWidget);
    await _tap(t, '取消关注');
    expect(find.text('10'), findsOneWidget);
    await _tap(t, '拉黑');
    await _tap(t, '确认拉黑');
    expect(find.text('你已拉黑该用户'), findsOneWidget);
    expect(find.text('冬日'), findsNothing);
    await t.tap(find.byTooltip('黑名单'));
    await t.pumpAndSettle();
    expect(find.textContaining('拉黑于'), findsOneWidget);
    await _tap(t, '解除拉黑');
    await _tap(t, '确认解除拉黑');
    expect(find.text('黑名单为空'), findsOneWidget);
    await t.tap(find.byTooltip('返回'));
    await t.pumpAndSettle();
    expect(find.text('冬日'), findsOneWidget);
  });
  testWidgets('从我的进入收藏再取消收藏', (t) async {
    final server = _Server()..favorite = true;
    await _pump(t, server, const ProfileScreen());
    await _tap(t, '社区收藏');
    await _tap(t, '取消收藏');
    expect(find.text('还没有收藏'), findsOneWidget);
    expect(server.favorite, isFalse);
  });
  testWidgets('用户不存在可重试', (t) async {
    final server = _Server()..missing = true;
    await _pump(t, server, const UserProfileScreen(userId: 3));
    expect(find.text('用户不存在'), findsOneWidget);
    server.missing = false;
    await _tap(t, '重新加载');
    expect(find.text('记录四季'), findsOneWidget);
  });
  testWidgets('编辑自己作品后回到详情显示新正文', (t) async {
    final server = _Server()..mine = true;
    await _pump(t, server, const PostDetailScreen(postId: 4));
    await _tap(t, '编辑动态');
    await t.enterText(find.byKey(const Key('community-body')), '落雪了');
    await t.pump();
    await t.scrollUntilVisible(
      find.text('保存修改'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await _tap(t, '保存修改');
    expect(find.text('动态详情'), findsOneWidget);
    expect(find.text('落雪了'), findsOneWidget);
  });
}
