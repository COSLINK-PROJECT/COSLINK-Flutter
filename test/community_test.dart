import 'dart:typed_data';

import 'package:coslink_flutter/core/api/api_client.dart';
import 'package:coslink_flutter/core/auth/auth_controller.dart';
import 'package:coslink_flutter/core/auth/auth_repository.dart';
import 'package:coslink_flutter/core/auth/session_store.dart';
import 'package:coslink_flutter/core/models/community_models.dart';
import 'package:coslink_flutter/core/state/app_scope.dart';
import 'package:coslink_flutter/core/state/theme_controller.dart';
import 'package:coslink_flutter/core/theme/coslink_theme.dart';
import 'package:coslink_flutter/features/community/community_repository.dart';
import 'package:coslink_flutter/features/community/community_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_transport.dart';

Map<String, dynamic> _userJson() => {
  'id': 7,
  'nickname': '小树',
  'email': 'tree@example.org',
  'roles': ['user'],
  'city': '合肥',
  'bio': '',
  'avatar': null,
};

Map<String, dynamic> _loginResponse() => envelope({
  'user': _userJson(),
  'access_token': 'access-1',
  'refresh_token': 'refresh-1',
});

Future<AuthRepository> _signedInAuth(FakeTransport fake) async {
  final auth = AuthRepository(transport: fake, store: MemorySessionStore());
  await auth.login('tree@example.org', 'password1234');
  return auth;
}

Map<String, dynamic> _postJson({
  int id = 2,
  String body = '周末去拍了一组城市夜景',
  Object? image = 'data:image/jpeg;base64,aGVsbG8=',
  Map<String, dynamic>? author,
  String status = 'published',
  bool likedByMe = false,
  int likeCount = 1,
  int commentCount = 1,
  bool isMine = false,
  Object? createdAt = '2026-12-29T12:00:00Z',
  Object? updatedAt = '2026-12-29T12:00:00Z',
}) {
  return {
    'id': id,
    'body': body,
    'image': image,
    'author': author ?? {'id': 2, 'nickname': '小树'},
    'status': status,
    'liked_by_me': likedByMe,
    'like_count': likeCount,
    'comment_count': commentCount,
    'is_mine': isMine,
    'created_at': createdAt,
    'updated_at': updatedAt,
  };
}

Map<String, dynamic> _commentJson({
  int id = 9,
  int postId = 2,
  String body = '拍得真好',
  Map<String, dynamic>? author,
  String status = 'published',
  bool isMine = false,
  bool canDelete = false,
  Object? createdAt = '2026-12-29T12:30:00Z',
  Object? updatedAt = '2026-12-29T12:30:00Z',
}) {
  return {
    'id': id,
    'post_id': postId,
    'body': body,
    'author': author ?? {'id': 3, 'nickname': '阿光'},
    'status': status,
    'is_mine': isMine,
    'can_delete': canDelete,
    'created_at': createdAt,
    'updated_at': updatedAt,
  };
}

CommunityPost _postOf(
  int id, {
  String body = '正文',
  String status = 'published',
}) {
  return CommunityPost.fromJson(_postJson(id: id, body: body, status: status));
}

CommunityComment _commentOf(int id, {String body = '评论'}) {
  return CommunityComment.fromJson(_commentJson(id: id, body: body));
}

void main() {
  group('社区模型解析', () {
    test('CommunityPost 解析完整字段与 data URL 图片', () {
      final post = CommunityPost.fromJson(
        _postJson(likedByMe: true, likeCount: 4, commentCount: 3, isMine: true),
      );
      expect(post.id, 2);
      expect(post.body, '周末去拍了一组城市夜景');
      expect(post.image, 'data:image/jpeg;base64,aGVsbG8=');
      expect(post.author.id, 2);
      expect(post.author.nickname, '小树');
      expect(post.author.displayName, '小树');
      expect(post.author.initial, '小');
      expect(post.status, 'published');
      expect(post.isPublished, isTrue);
      expect(post.likedByMe, isTrue);
      expect(post.likeCount, 4);
      expect(post.commentCount, 3);
      expect(post.isMine, isTrue);
      expect(post.createdAt, DateTime.parse('2026-12-29T12:00:00Z'));
      expect(post.updatedAt, DateTime.parse('2026-12-29T12:00:00Z'));
    });

    test('CommunityPost 缺省字段与异常值安全容错', () {
      final post = CommunityPost.fromJson(const {
        'id': '8',
        'image': 'null',
        'like_count': -2,
        'comment_count': '3',
      });
      expect(post.id, 8);
      expect(post.body, '');
      expect(post.image, isNull);
      expect(post.author.id, 0);
      expect(post.author.nickname, 'COSLINK 用户');
      expect(post.author.displayName, 'COSLINK 用户');
      // 昵称为空白时按 Android 规则回退为「用户 {id}」。
      final blankName = CommunityPost.fromJson(const {
        'id': 1,
        'author': {'id': 5, 'nickname': '   '},
      });
      expect(blankName.author.displayName, '用户 5');
      expect(post.status, 'published');
      expect(post.isPublished, isTrue);
      expect(post.likedByMe, isFalse);
      expect(post.likeCount, 0);
      expect(post.commentCount, 3);
      expect(post.isMine, isFalse);
      expect(post.createdAt, isNull);
      expect(post.updatedAt, isNull);

      expect(
        CommunityPost.fromJson(const {'id': 1, 'image': ''}).image,
        isNull,
      );
      expect(
        CommunityPost.fromJson(const {'id': 1, 'image': '  null  '}).image,
        isNull,
      );
      expect(
        CommunityPost.fromJson(const {'id': 1, 'image': null}).image,
        isNull,
      );
      expect(
        CommunityPost.fromJson(const {
          'id': 1,
          'image': 'data:image/png;base64,abc',
        }).image,
        'data:image/png;base64,abc',
      );

      final hidden = CommunityPost.fromJson(const {
        'id': 1,
        'status': 'hidden',
      });
      expect(hidden.isPublished, isFalse);
      expect(communityStatusLabel(hidden.status), '已隐藏');

      final badAuthor = CommunityPost.fromJson(const {
        'id': 1,
        'author': 'oops',
      });
      expect(badAuthor.author.id, 0);
      expect(badAuthor.author.nickname, 'COSLINK 用户');

      final badTime = CommunityPost.fromJson(const {
        'id': 1,
        'created_at': 'not-a-date',
        'updated_at': 'null',
      });
      expect(badTime.createdAt, isNull);
      expect(badTime.updatedAt, isNull);
    });

    test('CommunityPost.copyWith 仅更新指定字段', () {
      final post = CommunityPost.fromJson(_postJson(commentCount: 2));
      final copied = post.copyWith(
        likedByMe: true,
        likeCount: 9,
        commentCount: 5,
      );
      expect(copied.likedByMe, isTrue);
      expect(copied.likeCount, 9);
      expect(copied.commentCount, 5);
      expect(copied.id, post.id);
      expect(copied.body, post.body);
      expect(copied.image, post.image);
      expect(copied.author.nickname, post.author.nickname);
      expect(copied.status, post.status);
      expect(copied.isMine, post.isMine);
      expect(copied.createdAt, post.createdAt);

      final partial = post.copyWith(likedByMe: true);
      expect(partial.likedByMe, isTrue);
      expect(partial.likeCount, post.likeCount);
      expect(partial.commentCount, post.commentCount);
      expect(post.copyWith().id, post.id);
    });

    test('CommunityComment 解析与缺省字段', () {
      final comment = CommunityComment.fromJson(
        _commentJson(isMine: true, canDelete: true),
      );
      expect(comment.id, 9);
      expect(comment.postId, 2);
      expect(comment.body, '拍得真好');
      expect(comment.author.id, 3);
      expect(comment.author.nickname, '阿光');
      expect(comment.status, 'published');
      expect(comment.isMine, isTrue);
      expect(comment.canDelete, isTrue);
      expect(comment.createdAt, DateTime.parse('2026-12-29T12:30:00Z'));
      expect(comment.updatedAt, DateTime.parse('2026-12-29T12:30:00Z'));

      final empty = CommunityComment.fromJson(const {'id': 1});
      expect(empty.id, 1);
      expect(empty.postId, 0);
      expect(empty.body, '');
      expect(empty.author.id, 0);
      expect(empty.author.nickname, 'COSLINK 用户');
      expect(empty.status, 'published');
      expect(empty.isMine, isFalse);
      expect(empty.canDelete, isFalse);
      expect(empty.createdAt, isNull);
      expect(empty.updatedAt, isNull);
    });

    test('CommunityPostPage / CommunityCommentPage 解析 items 与 total', () {
      final postPage = CommunityPostPage.fromJson({
        'total': 2,
        'items': [_postJson(id: 2), _postJson(id: 1), 'bad', 3],
      }, 4);
      expect(postPage.total, 2);
      expect(postPage.page, 4);
      expect(postPage.items.map((p) => p.id).toList(), [2, 1]);

      final tolerant = CommunityPostPage.fromJson(const {
        'total': '5',
        'items': 'bad',
      }, 1);
      expect(tolerant.total, 5);
      expect(tolerant.items, isEmpty);
      final empty = CommunityPostPage.fromJson(const {}, 2);
      expect(empty.total, 0);
      expect(empty.page, 2);
      expect(empty.items, isEmpty);

      final commentPage = CommunityCommentPage.fromJson({
        'total': '1',
        'items': [_commentJson(id: 9), null, 'bad'],
      }, 2);
      expect(commentPage.total, 1);
      expect(commentPage.page, 2);
      expect(commentPage.items.single.id, 9);
      final emptyComments = CommunityCommentPage.fromJson(const {}, 1);
      expect(emptyComments.total, 0);
      expect(emptyComments.page, 1);
      expect(emptyComments.items, isEmpty);
    });

    test('LikeResult / CommentDeletion / CommunityReportReceipt 解析', () {
      final liked = LikeResult.fromJson(const {'liked': true, 'like_count': 5});
      expect(liked.liked, isTrue);
      expect(liked.likeCount, 5);
      final unliked = LikeResult.fromJson(const {
        'liked': 'false',
        'like_count': -3,
      });
      expect(unliked.liked, isFalse);
      expect(unliked.likeCount, 0);
      final emptyLike = LikeResult.fromJson(const {});
      expect(emptyLike.liked, isFalse);
      expect(emptyLike.likeCount, 0);

      final deletion = CommentDeletion.fromJson(const {
        'id': '9',
        'comment_count': 4,
      });
      expect(deletion.id, 9);
      expect(deletion.commentCount, 4);
      final emptyDeletion = CommentDeletion.fromJson(const {});
      expect(emptyDeletion.id, 0);
      expect(emptyDeletion.commentCount, 0);

      final receipt = CommunityReportReceipt.fromJson(const {
        'id': 21,
        'target_type': 'comment',
        'target_id': 9,
        'post_id': 2,
        'status': 'open',
        'created_at': '2026-12-29T13:00:00Z',
      });
      expect(receipt.id, 21);
      expect(receipt.targetType, 'comment');
      expect(receipt.targetId, 9);
      expect(receipt.postId, 2);
      expect(receipt.status, 'open');
      expect(receipt.createdAt, DateTime.parse('2026-12-29T13:00:00Z'));

      final emptyReceipt = CommunityReportReceipt.fromJson(const {});
      expect(emptyReceipt.id, 0);
      expect(emptyReceipt.targetType, '');
      expect(emptyReceipt.targetId, 0);
      expect(emptyReceipt.postId, 0);
      expect(emptyReceipt.status, '');
      expect(emptyReceipt.createdAt, isNull);
    });

    test('状态标签、长度上限与码点计数', () {
      expect(communityStatusLabel('published'), '已发布');
      expect(communityStatusLabel('hidden'), '已隐藏');
      expect(communityStatusLabel('removed'), '已移除');
      expect(communityStatusLabel('pending'), 'pending');
      expect(communityStatusLabel(''), '');

      expect(maxPostLength, 2000);
      expect(maxCommentLength, 1000);
      expect(maxReportLength, 500);

      expect(communityCodePointLength('你好'), 2);
      expect(communityCodePointLength('😀'), 1);
      expect(communityCodePointLength('a😀b'), 3);
      expect(communityCodePointLength(''), 0);
      expect(communityCodePointLength('😀' * 2000), maxPostLength);
    });

    test('mergeCommunityPosts 按 id 去重并保留服务端顺序', () {
      final merged = mergeCommunityPosts(
        [_postOf(3), _postOf(2, body: '旧')],
        [_postOf(2, body: '新'), _postOf(1), _postOf(4)],
      );
      expect(merged.map((p) => p.id).toList(), [3, 2, 1, 4]);
      // 重复 id 保留先出现的（已有）数据。
      expect(merged[1].body, '旧');
      expect(
        mergeCommunityPosts(const [], [
          _postOf(2),
          _postOf(1),
          _postOf(2),
        ]).map((p) => p.id).toList(),
        [2, 1],
      );
      expect(
        mergeCommunityPosts([
          _postOf(3),
          _postOf(2),
        ], const []).map((p) => p.id).toList(),
        [3, 2],
      );
      expect(mergeCommunityPosts(const [], const []), isEmpty);
    });

    test('mergeCommunityComments 按 id 去重并升序排列', () {
      final merged = mergeCommunityComments(
        [_commentOf(3, body: '旧'), _commentOf(1)],
        [_commentOf(2), _commentOf(3, body: '新')],
      );
      expect(merged.map((c) => c.id).toList(), [1, 2, 3]);
      // 重复 id 以较新的（incoming）数据为准。
      expect(merged.last.body, '新');
      expect(mergeCommunityComments(const [], const []), isEmpty);
      expect(
        mergeCommunityComments(
          [_commentOf(2)],
          [_commentOf(1), _commentOf(4)],
        ).map((c) => c.id).toList(),
        [1, 2, 4],
      );
    });
  });

  group('CommunityRepository 公开读取', () {
    test('feed 未登录匿名读取公开动态并解析分页', () async {
      final fake = FakeTransport((request) async {
        expect(request.method, 'GET');
        expect(request.path, 'community/posts');
        expect(request.bearer, isNull);
        if (request.query?['page'] == '2') {
          return envelope({
            'total': 21,
            'items': [_postJson(id: 1, image: null)],
          });
        }
        expect(request.query, {'page': '1'});
        return envelope({
          'total': 21,
          'items': [_postJson(id: 2), _postJson(id: 1, image: null)],
        });
      });
      final repo = CommunityRepository(
        AuthRepository(transport: fake, store: MemorySessionStore()),
      );
      final first = await repo.feed();
      expect(first.total, 21);
      expect(first.page, 1);
      expect(first.items.map((p) => p.id).toList(), [2, 1]);
      expect(first.items.last.image, isNull);

      final second = await repo.feed(page: 2);
      expect(second.page, 2);
      expect(second.total, 21);
      expect(second.items.single.id, 1);
      expect(fake.requests.length, 2);
    });

    test('feed 已登录携带 Bearer 并解析 liked_by_me / is_mine', () async {
      final fake = FakeTransport((request) async {
        if (request.path == 'auth/login') return _loginResponse();
        expect(request.method, 'GET');
        expect(request.path, 'community/posts');
        expect(request.query, {'page': '2'});
        expect(request.bearer, 'access-1');
        return envelope({
          'total': 3,
          'items': [
            _postJson(
              id: 5,
              likedByMe: true,
              likeCount: 4,
              commentCount: 2,
              isMine: true,
            ),
          ],
        });
      });
      final repo = CommunityRepository(await _signedInAuth(fake));
      final page = await repo.feed(page: 2);
      expect(page.page, 2);
      expect(page.total, 3);
      final post = page.items.single;
      expect(post.likedByMe, isTrue);
      expect(post.likeCount, 4);
      expect(post.commentCount, 2);
      expect(post.isMine, isTrue);
      expect(fake.requests.map((r) => r.path).toList(), [
        'auth/login',
        'community/posts',
      ]);
    });

    test('feed 对缺失 / 异常数据安全容错', () async {
      final fake = FakeTransport((request) async {
        return envelope({'total': '3', 'items': 'not-a-list'});
      });
      final repo = CommunityRepository(
        AuthRepository(transport: fake, store: MemorySessionStore()),
      );
      final page = await repo.feed();
      expect(page.total, 3);
      expect(page.items, isEmpty);
    });

    test('post 公开读取动态详情', () async {
      final fake = FakeTransport((request) async {
        expect(request.method, 'GET');
        expect(request.path, 'community/posts/5');
        expect(request.query, isNull);
        expect(request.bearer, isNull);
        return envelope(_postJson(id: 5, body: '详情正文'));
      });
      final repo = CommunityRepository(
        AuthRepository(transport: fake, store: MemorySessionStore()),
      );
      final post = await repo.post(5);
      expect(post.id, 5);
      expect(post.body, '详情正文');
      expect(post.author.nickname, '小树');
      expect(fake.requests.single.path, 'community/posts/5');
    });

    test('comments 请求评论分页并解析', () async {
      final fake = FakeTransport((request) async {
        expect(request.method, 'GET');
        expect(request.path, 'community/posts/2/comments');
        expect(request.query, {'page': '2'});
        expect(request.bearer, isNull);
        return envelope({
          'total': 21,
          'items': [_commentJson(id: 11), _commentJson(id: 12, body: '同感')],
        });
      });
      final repo = CommunityRepository(
        AuthRepository(transport: fake, store: MemorySessionStore()),
      );
      final page = await repo.comments(2, page: 2);
      expect(page.total, 21);
      expect(page.page, 2);
      expect(page.items.map((c) => c.id).toList(), [11, 12]);
      expect(page.items.last.body, '同感');
      expect(page.items.first.author.nickname, '阿光');
    });
  });

  group('CommunityRepository 登录写入', () {
    test('mine 未登录抛出 401 且不请求网络', () async {
      final fake = FakeTransport((request) async {
        throw StateError('不应发起请求：${request.path}');
      });
      final repo = CommunityRepository(
        AuthRepository(transport: fake, store: MemorySessionStore()),
      );
      await expectLater(
        repo.mine(),
        throwsA(isA<ApiException>().having((e) => e.status, 'status', 401)),
      );
      expect(fake.requests, isEmpty);
    });

    test('mine 已登录请求 community/mine 并解析 hidden / removed', () async {
      final fake = FakeTransport((request) async {
        if (request.path == 'auth/login') return _loginResponse();
        expect(request.method, 'GET');
        expect(request.path, 'community/mine');
        expect(request.query, {'page': '1'});
        expect(request.bearer, 'access-1');
        return envelope({
          'total': 2,
          'items': [
            _postJson(id: 9, status: 'hidden', isMine: true),
            _postJson(id: 8, status: 'removed', isMine: true),
          ],
        });
      });
      final repo = CommunityRepository(await _signedInAuth(fake));
      final page = await repo.mine();
      expect(page.page, 1);
      expect(page.total, 2);
      expect(page.items.first.isPublished, isFalse);
      expect(page.items.first.isMine, isTrue);
      expect(communityStatusLabel(page.items.first.status), '已隐藏');
      expect(page.items.last.isPublished, isFalse);
      expect(communityStatusLabel(page.items.last.status), '已移除');
    });

    test('create 发送 trim 后的 JSON 正文', () async {
      final fake = FakeTransport((request) async {
        if (request.path == 'auth/login') return _loginResponse();
        expect(request.method, 'POST');
        expect(request.path, 'community/posts');
        expect(request.query, isNull);
        expect(request.body, {'body': '周末去看展'});
        expect(request.bearer, 'access-1');
        return envelope(_postJson(id: 20, body: '周末去看展', isMine: true));
      });
      final repo = CommunityRepository(await _signedInAuth(fake));
      final created = await repo.create('  周末去看展  ');
      expect(created.id, 20);
      expect(created.body, '周末去看展');
      expect(created.isMine, isTrue);
      expect(fake.requests.length, 2);
    });

    test('create 按 2000 码点校验并拒绝空正文 / 超长正文', () async {
      final fake = FakeTransport((request) async {
        if (request.path == 'auth/login') return _loginResponse();
        final body = request.body?['body'] as String? ?? '';
        return envelope(_postJson(id: 21, body: body, isMine: true));
      });
      final repo = CommunityRepository(await _signedInAuth(fake));
      final emojis = '😀' * 2000;
      final created = await repo.create(emojis);
      expect(created.id, 21);
      expect(fake.requests.last.body, {'body': emojis});

      await expectLater(repo.create(''), throwsArgumentError);
      await expectLater(repo.create('   '), throwsArgumentError);
      await expectLater(repo.create('a' * 2001), throwsArgumentError);
      await expectLater(repo.create('😀' * 2001), throwsArgumentError);
      expect(fake.requests.where((r) => r.path == 'community/posts').length, 1);
    });

    test('createWithImage 以 multipart 发送 body 与 image 字段', () async {
      final jpeg = Uint8List.fromList(<int>[0xFF, 0xD8, 0xFF, 0xD9]);
      final fake = FakeTransport((request) async {
        if (request.path == 'auth/login') return _loginResponse();
        expect(request.method, 'POST');
        expect(request.path, 'community/posts');
        expect(request.bearer, 'access-1');
        expect(request.body, isNull);
        final form = request.form;
        expect(form, isNotNull);
        expect(form!.fields, {'body': '带图动态'});
        expect(form.file, isNotNull);
        expect(form.file!.field, 'image');
        expect(form.file!.filename, 'image.jpg');
        expect(form.file!.contentType, 'image/jpeg');
        expect(form.file!.bytes, jpeg);
        return envelope(_postJson(id: 22, body: '带图动态', isMine: true));
      });
      final repo = CommunityRepository(await _signedInAuth(fake));
      final created = await repo.createWithImage('  带图动态  ', jpeg);
      expect(created.id, 22);
      expect(created.body, '带图动态');

      await expectLater(repo.createWithImage('  ', jpeg), throwsArgumentError);
      await expectLater(
        repo.createWithImage('正文', Uint8List(0)),
        throwsArgumentError,
      );
      await expectLater(
        repo.createWithImage('正文', Uint8List(2 * 1024 * 1024 + 1)),
        throwsArgumentError,
      );
      expect(fake.requests.where((r) => r.path == 'community/posts').length, 1);
    });

    test('deletePost 发送 DELETE 并接受 deleted=true', () async {
      final fake = FakeTransport((request) async {
        if (request.path == 'auth/login') return _loginResponse();
        expect(request.method, 'DELETE');
        expect(request.path, 'community/posts/12');
        expect(request.body, isNull);
        expect(request.bearer, 'access-1');
        return envelope({'deleted': true});
      });
      final repo = CommunityRepository(await _signedInAuth(fake));
      await repo.deletePost(12);
      await expectLater(repo.deletePost(0), throwsArgumentError);
      expect(fake.requests.length, 2);
    });

    test('deletePost 在服务端未确认删除时抛出数据异常', () async {
      final fake = FakeTransport((request) async {
        if (request.path == 'auth/login') return _loginResponse();
        return envelope({'deleted': false});
      });
      final repo = CommunityRepository(await _signedInAuth(fake));
      await expectLater(
        repo.deletePost(12),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            '服务返回的数据异常，请稍后重试',
          ),
        ),
      );
    });

    test('like 与 unlike 使用 POST / DELETE 并解析 LikeResult', () async {
      final fake = FakeTransport((request) async {
        if (request.path == 'auth/login') return _loginResponse();
        expect(request.path, 'community/posts/2/like');
        expect(request.bearer, 'access-1');
        if (request.method == 'POST') {
          expect(request.body, <String, dynamic>{});
          return envelope({'liked': true, 'like_count': 4});
        }
        if (request.method == 'DELETE') {
          expect(request.body, isNull);
          return envelope({'liked': false, 'like_count': 3});
        }
        throw StateError('unexpected ${request.method}');
      });
      final repo = CommunityRepository(await _signedInAuth(fake));
      final liked = await repo.like(2);
      expect(liked.liked, isTrue);
      expect(liked.likeCount, 4);
      final unliked = await repo.unlike(2);
      expect(unliked.liked, isFalse);
      expect(unliked.likeCount, 3);
      expect(fake.requests.map((r) => r.method).toList(), [
        'POST',
        'POST',
        'DELETE',
      ]);
      await expectLater(repo.like(0), throwsArgumentError);
      await expectLater(repo.unlike(-1), throwsArgumentError);
    });

    test('comment trim 正文并校验 1..1000 码点', () async {
      final fake = FakeTransport((request) async {
        if (request.path == 'auth/login') return _loginResponse();
        expect(request.method, 'POST');
        expect(request.path, 'community/posts/2/comments');
        expect(request.bearer, 'access-1');
        final body = request.body?['body'] as String? ?? '';
        return envelope(
          _commentJson(id: 31, body: body, isMine: true, canDelete: true),
        );
      });
      final repo = CommunityRepository(await _signedInAuth(fake));
      final created = await repo.comment(2, '  说得好  ');
      expect(created.id, 31);
      expect(created.body, '说得好');
      expect(created.isMine, isTrue);
      expect(created.canDelete, isTrue);
      expect(fake.requests.last.body, {'body': '说得好'});

      final emojis = '😀' * 1000;
      final longComment = await repo.comment(2, emojis);
      expect(longComment.body, emojis);
      expect(fake.requests.last.body, {'body': emojis});

      await expectLater(repo.comment(2, ''), throwsArgumentError);
      await expectLater(repo.comment(2, '   '), throwsArgumentError);
      await expectLater(repo.comment(2, 'a' * 1001), throwsArgumentError);
      await expectLater(repo.comment(2, '😀' * 1001), throwsArgumentError);
      await expectLater(repo.comment(0, 'hi'), throwsArgumentError);
      expect(
        fake.requests
            .where((r) => r.path == 'community/posts/2/comments')
            .length,
        2,
      );
    });

    test('deleteComment 请求 community/comments/{id} 并解析结果', () async {
      final fake = FakeTransport((request) async {
        if (request.path == 'auth/login') return _loginResponse();
        expect(request.method, 'DELETE');
        expect(request.path, 'community/comments/31');
        expect(request.body, isNull);
        expect(request.bearer, 'access-1');
        return envelope({'id': 31, 'comment_count': 2});
      });
      final repo = CommunityRepository(await _signedInAuth(fake));
      final result = await repo.deleteComment(31);
      expect(result.id, 31);
      expect(result.commentCount, 2);
      await expectLater(repo.deleteComment(0), throwsArgumentError);
      expect(fake.requests.length, 2);
    });

    test('report 校验目标与理由并发送 JSON', () async {
      final fake = FakeTransport((request) async {
        if (request.path == 'auth/login') return _loginResponse();
        expect(request.method, 'POST');
        expect(request.path, 'community/reports');
        expect(request.body, {
          'target_type': 'post',
          'target_id': 2,
          'reason': '广告引流',
        });
        expect(request.bearer, 'access-1');
        return envelope({
          'id': 41,
          'target_type': 'post',
          'target_id': 2,
          'post_id': 2,
          'status': 'open',
          'created_at': '2026-12-29T13:00:00Z',
        });
      });
      final repo = CommunityRepository(await _signedInAuth(fake));
      final receipt = await repo.report(
        targetType: 'post',
        targetId: 2,
        reason: '  广告引流  ',
      );
      expect(receipt.id, 41);
      expect(receipt.targetType, 'post');
      expect(receipt.targetId, 2);
      expect(receipt.postId, 2);
      expect(receipt.status, 'open');
      expect(receipt.createdAt, DateTime.parse('2026-12-29T13:00:00Z'));
    });

    test('report 拒绝非法类型 / 目标 / 理由并支持 500 码点边界', () async {
      final emojis = '😀' * maxReportLength;
      final fake = FakeTransport((request) async {
        if (request.path == 'auth/login') return _loginResponse();
        expect(request.method, 'POST');
        expect(request.path, 'community/reports');
        expect(request.body, {
          'target_type': 'comment',
          'target_id': 9,
          'reason': emojis,
        });
        return envelope({
          'id': 42,
          'target_type': 'comment',
          'target_id': 9,
          'post_id': 2,
          'status': 'open',
          'created_at': '2026-12-29T13:00:00Z',
        });
      });
      final repo = CommunityRepository(await _signedInAuth(fake));
      final receipt = await repo.report(
        targetType: 'comment',
        targetId: 9,
        reason: '  $emojis  ',
      );
      expect(receipt.id, 42);
      expect(receipt.targetType, 'comment');
      expect(receipt.targetId, 9);

      await expectLater(
        repo.report(targetType: 'user', targetId: 2, reason: 'x'),
        throwsArgumentError,
      );
      await expectLater(
        repo.report(targetType: 'post', targetId: 0, reason: 'x'),
        throwsArgumentError,
      );
      await expectLater(
        repo.report(targetType: 'post', targetId: 2, reason: '   '),
        throwsArgumentError,
      );
      await expectLater(
        repo.report(targetType: 'post', targetId: 2, reason: 'a' * 501),
        throwsArgumentError,
      );
      await expectLater(
        repo.report(targetType: 'post', targetId: 2, reason: '😀' * 501),
        throwsArgumentError,
      );
      expect(
        fake.requests.where((r) => r.path == 'community/reports').length,
        1,
      );
    });

    test('仓库透传服务端业务错误（409 / 404）', () async {
      final fake = FakeTransport((request) async {
        if (request.path == 'auth/login') return _loginResponse();
        if (request.path == 'community/reports') {
          throw apiFailure(409, '你已举报过该内容，管理员正在处理');
        }
        if (request.path == 'community/posts/2/like') {
          throw apiFailure(404, '动态不存在或不可见');
        }
        throw StateError('unexpected ${request.method} ${request.path}');
      });
      final repo = CommunityRepository(await _signedInAuth(fake));
      await expectLater(
        repo.report(targetType: 'post', targetId: 2, reason: '广告'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.status, 'status', 409)
              .having((e) => e.message, 'message', '你已举报过该内容，管理员正在处理'),
        ),
      );
      await expectLater(
        repo.like(2),
        throwsA(
          isA<ApiException>()
              .having((e) => e.status, 'status', 404)
              .having((e) => e.message, 'message', '动态不存在或不可见'),
        ),
      );
    });

    test('页码与 ID 非法时抛 ArgumentError 且不发请求', () async {
      final fake = FakeTransport((request) async {
        throw StateError('不应发起请求：${request.path}');
      });
      final repo = CommunityRepository(
        AuthRepository(transport: fake, store: MemorySessionStore()),
      );
      await expectLater(repo.feed(page: 0), throwsArgumentError);
      await expectLater(repo.mine(page: 0), throwsArgumentError);
      await expectLater(repo.post(0), throwsArgumentError);
      await expectLater(repo.comments(0), throwsArgumentError);
      await expectLater(repo.comments(2, page: 0), throwsArgumentError);
      await expectLater(repo.like(0), throwsArgumentError);
      await expectLater(repo.unlike(-1), throwsArgumentError);
      await expectLater(repo.deletePost(0), throwsArgumentError);
      await expectLater(repo.comment(0, 'hi'), throwsArgumentError);
      await expectLater(repo.deleteComment(0), throwsArgumentError);
      expect(fake.requests, isEmpty);
    });
  });

  group('社区页面交互', () {
    testWidgets('游客可浏览动态流、进入详情并展开内嵌登录', (tester) async {
      _prepareView(tester);
      final backend = _FakeCommunityBackend(
        posts: [_postJson(id: 2, image: null, likeCount: 1, commentCount: 1)],
        comments: [_commentJson(id: 11, postId: 2)],
      );
      final auth = await _authFor(backend, signedIn: false);
      await tester.pumpWidget(_communityApp(auth));
      await tester.pumpAndSettle();

      expect(find.text('社区'), findsOneWidget);
      expect(find.text('热点'), findsOneWidget);
      expect(find.text('登录后发布动态'), findsOneWidget);
      expect(find.text('关注'), findsNothing);
      expect(find.byKey(const Key('feed-post-2')), findsOneWidget);
      expect(find.text('周末去拍了一组城市夜景'), findsOneWidget);
      expect(find.byKey(const Key('feed-body-2')), findsOneWidget);

      await tester.tap(find.byKey(const Key('feed-body-2')));
      await tester.pumpAndSettle();

      expect(find.text('动态详情'), findsOneWidget);
      expect(find.text('周末去拍了一组城市夜景'), findsOneWidget);
      expect(find.text('赞 1'), findsOneWidget);
      expect(find.text('评论 · 1'), findsOneWidget);
      expect(find.text('拍得真好'), findsOneWidget);
      expect(find.text('登录后即可点赞、评论、举报违规内容。'), findsOneWidget);

      // 游客点赞：不发写请求，提示并展开内嵌登录卡片。
      await tester.tap(find.text('赞 1'));
      await tester.pumpAndSettle();
      expect(find.text('登录后才能点赞，请先登录或注册。'), findsOneWidget);
      expect(find.text('登录后即可点赞、评论、举报，并在下方发表评论。'), findsOneWidget);
      // 内嵌 AuthForm 已展开（邮箱 + 密码输入框）。
      expect(find.byType(TextField), findsAtLeastNWidgets(2));
      expect(
        backend.transport.requests.where(
          (r) => r.method != 'GET' && r.path != 'auth/login',
        ),
        isEmpty,
      );

      // 游客点评论区的举报同样只触发登录提示，不发举报请求。
      await tester.ensureVisible(find.text('举报').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('举报').last);
      await tester.pumpAndSettle();
      expect(find.text('登录后才能举报，请先登录或注册。'), findsOneWidget);
      expect(
        backend.transport.requests.where((r) => r.path == 'community/reports'),
        isEmpty,
      );

      await tester.tap(find.byTooltip('返回'));
      await tester.pumpAndSettle();
      expect(find.text('社区'), findsOneWidget);
      expect(find.byKey(const Key('feed-post-2')), findsOneWidget);
      expect(
        backend.transport.requests
            .where((r) => r.method == 'GET' && r.path == 'community/feed')
            .length,
        2,
      );
    });

    testWidgets('登录用户发布动态后由详情返回，列表刷新可见新动态', (tester) async {
      _prepareView(tester);
      final backend = _FakeCommunityBackend(
        posts: [_postJson(id: 2, image: null, likeCount: 0, commentCount: 0)],
      );
      final auth = await _authFor(backend, signedIn: true);
      await tester.pumpWidget(_communityApp(auth));
      await tester.pumpAndSettle();

      expect(find.text('最新'), findsOneWidget);
      expect(find.text('我的'), findsOneWidget);
      expect(find.byKey(const Key('feed-post-2')), findsOneWidget);
      expect(find.text('发布动态'), findsOneWidget);

      await tester.tap(find.text('发布动态'));
      await tester.pumpAndSettle();

      expect(find.text('发布动态'), findsNWidgets(2));
      expect(find.text('分享创作与日常'), findsOneWidget);
      expect(find.text('动态正文'), findsOneWidget);
      expect(find.text('图片（可选）'), findsOneWidget);
      expect(find.text('选择图片'), findsOneWidget);

      await tester.enterText(find.byType(TextField), '  新动态  ');
      await tester.pump();
      expect(find.text('7 / 2000'), findsOneWidget);

      await tester.ensureVisible(find.widgetWithText(FilledButton, '发布动态'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, '发布动态'));
      await tester.pumpAndSettle();

      expect(find.text('动态详情'), findsOneWidget);
      expect(find.text('新动态'), findsOneWidget);
      expect(find.text('删除动态'), findsOneWidget);
      expect(find.text('评论 · 0'), findsOneWidget);
      expect(find.text('还没有评论，来说两句吧。'), findsOneWidget);
      expect(find.text('写评论'), findsOneWidget);
      expect(find.text('发表评论'), findsOneWidget);

      await tester.tap(find.byTooltip('返回'));
      await tester.pumpAndSettle();
      expect(find.text('社区'), findsOneWidget);
      expect(find.byKey(const Key('feed-post-99')), findsOneWidget);
      expect(find.text('新动态'), findsOneWidget);
      expect(find.text('发布动态'), findsOneWidget);
    });

    testWidgets('作者在详情删除动态后返回列表刷新为空态', (tester) async {
      _prepareView(tester);
      final backend = _FakeCommunityBackend(
        posts: [
          _postJson(
            id: 2,
            image: null,
            isMine: true,
            likeCount: 0,
            commentCount: 0,
          ),
        ],
      );
      final auth = await _authFor(backend, signedIn: true);
      await tester.pumpWidget(_communityApp(auth));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('feed-body-2')));
      await tester.pumpAndSettle();
      expect(find.text('动态详情'), findsOneWidget);
      expect(find.text('删除动态'), findsOneWidget);
      expect(find.text('举报'), findsNothing);

      await tester.tap(find.text('删除动态'));
      await tester.pumpAndSettle();
      expect(find.text('删除这条动态？'), findsOneWidget);
      expect(find.text('删除后动态、评论与点赞将一并移除，且无法恢复。'), findsOneWidget);

      await tester.tap(find.text('确认删除'));
      await tester.pumpAndSettle();

      expect(find.text('社区'), findsOneWidget);
      expect(find.text('还没有动态'), findsOneWidget);
      expect(find.text('成为第一个分享的人，发一条动态试试。'), findsOneWidget);
      expect(
        backend.transport.requests.any(
          (r) => r.method == 'DELETE' && r.path == 'community/posts/2',
        ),
        isTrue,
      );
    });

    testWidgets('登录用户在详情点赞、评论、删除评论与举报', (tester) async {
      _prepareView(tester);
      final backend = _FakeCommunityBackend(
        posts: [_postJson(id: 2, image: null, likeCount: 1, commentCount: 0)],
      );
      final auth = await _authFor(backend, signedIn: true);
      await tester.pumpWidget(_communityApp(auth));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('feed-body-2')));
      await tester.pumpAndSettle();
      expect(find.text('动态详情'), findsOneWidget);
      expect(find.text('赞 1'), findsOneWidget);

      // 点赞 / 取消点赞
      await tester.tap(find.text('赞 1'));
      await tester.pumpAndSettle();
      expect(find.text('已赞 2'), findsOneWidget);
      await tester.tap(find.text('已赞 2'));
      await tester.pumpAndSettle();
      expect(find.text('赞 1'), findsOneWidget);

      // 发表评论
      await tester.enterText(find.byType(TextField), '写得真好');
      await tester.pump();
      expect(find.text('4 / 1000'), findsOneWidget);
      await tester.ensureVisible(find.widgetWithText(FilledButton, '发表评论'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, '发表评论'));
      await tester.pumpAndSettle();
      expect(find.text('写得真好'), findsOneWidget);
      expect(find.text('评论 · 1'), findsOneWidget);
      expect(find.text('评论已发布'), findsOneWidget);
      expect(find.text('0 / 1000'), findsOneWidget);
      expect(find.text('删除'), findsOneWidget);

      // 删除自己的评论
      await tester.ensureVisible(find.text('删除'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('删除'));
      await tester.pumpAndSettle();
      expect(find.text('删除这条评论？'), findsOneWidget);
      expect(find.text('删除后无法恢复，评论数会同步更新。'), findsOneWidget);
      await tester.tap(find.text('确认删除'));
      await tester.pumpAndSettle();
      expect(find.text('写得真好'), findsNothing);
      expect(find.text('评论 · 0'), findsOneWidget);
      expect(find.text('评论已删除'), findsOneWidget);
      expect(find.text('还没有评论，来说两句吧。'), findsOneWidget);

      // 举报动态：填写理由后提交，弹窗关闭并展示成功提示。
      await tester.ensureVisible(find.text('举报'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('举报'));
      await tester.pumpAndSettle();
      expect(find.text('举报动态'), findsOneWidget);
      expect(find.text('请说明举报理由，管理员会在后台「举报处理」中审核。'), findsOneWidget);
      final reportField = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      );
      await tester.enterText(reportField, '广告引流');
      await tester.pump();
      expect(find.text('4 / 500'), findsOneWidget);
      await tester.tap(find.text('提交举报'));
      await tester.pumpAndSettle();
      expect(find.text('举报动态'), findsNothing);
      expect(find.text('已提交举报，管理员会尽快处理。'), findsOneWidget);
      final reportCall = backend.transport.requests.lastWhere(
        (r) => r.path == 'community/reports',
      );
      expect(reportCall.body, {
        'target_type': 'post',
        'target_id': 2,
        'reason': '广告引流',
      });
    });

    testWidgets('举报失败时保留弹窗并在弹窗内展示服务端说明', (tester) async {
      _prepareView(tester);
      final backend = _FakeCommunityBackend(
        posts: [_postJson(id: 2, image: null, likeCount: 0, commentCount: 0)],
      )..reportFailure = '你已举报过该内容，管理员正在处理';
      final auth = await _authFor(backend, signedIn: true);
      await tester.pumpWidget(_communityApp(auth));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('feed-body-2')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('举报'));
      await tester.pumpAndSettle();
      expect(find.text('举报动态'), findsOneWidget);

      final reportField = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      );
      await tester.enterText(reportField, '广告引流');
      await tester.pump();
      await tester.tap(find.text('提交举报'));
      await tester.pumpAndSettle();

      // 409 重复举报：弹窗保留、服务端说明展示在弹窗内，按钮恢复可再次提交。
      expect(find.text('举报动态'), findsOneWidget);
      expect(find.text('你已举报过该内容，管理员正在处理'), findsOneWidget);
      expect(find.widgetWithText(TextButton, '提交举报'), findsOneWidget);

      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
      expect(find.text('举报动态'), findsNothing);
      expect(find.text('你已举报过该内容，管理员正在处理'), findsNothing);
      expect(find.text('动态详情'), findsOneWidget);
    });
  });
}

void _prepareView(WidgetTester tester) {
  tester.view.physicalSize = const Size(1200, 2700);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<AuthController> _authFor(
  _FakeCommunityBackend backend, {
  required bool signedIn,
}) async {
  final store = MemorySessionStore();
  if (signedIn) {
    await store.write(const Tokens('access-1', 'refresh-1'));
  }
  final auth = AuthController(
    repository: AuthRepository(transport: backend.transport, store: store),
  );
  await auth.restore();
  return auth;
}

Widget _communityApp(AuthController auth) {
  return AppScope(
    auth: auth,
    theme: ThemeController(),
    child: MaterialApp(
      theme: CoslinkTheme.light(),
      home: const Scaffold(body: CommunityScreen()),
    ),
  );
}

/// 社区 Widget 测试用的有状态内存后端：与真实 PHP 接口保持相同的路径与数据形状。
class _FakeCommunityBackend {
  _FakeCommunityBackend({
    List<Map<String, dynamic>>? posts,
    List<Map<String, dynamic>>? comments,
  }) : posts = [...?posts],
       comments = [...?comments];

  final List<Map<String, dynamic>> posts;
  final List<Map<String, dynamic>> comments;
  late final FakeTransport transport = FakeTransport(_handle);
  int _nextPostId = 99;
  int _nextCommentId = 60;

  /// 非空时举报接口返回 409（模拟重复举报）。
  String? reportFailure;

  Map<String, dynamic>? _post(int id) {
    for (final post in posts) {
      if (post['id'] == id) return post;
    }
    return null;
  }

  Future<Map<String, dynamic>> _handle(FakeRequest request) async {
    final path = request.path;
    final method = request.method;
    if (path == 'auth/login') return _loginResponse();
    if (path == 'users/profile') return envelope(_userJson());
    if (path == 'community/topics') return envelope({'items': []});
    if (method == 'GET' &&
        (path == 'community/posts' || path == 'community/feed')) {
      return envelope({'total': posts.length, 'items': posts});
    }
    if (method == 'GET' && path == 'community/mine') {
      final mine = posts.where((post) => post['is_mine'] == true).toList();
      return envelope({'total': mine.length, 'items': mine});
    }
    if (method == 'POST' && path == 'community/posts') {
      final body = (request.form?.fields['body'] ?? request.body?['body'] ?? '')
          .toString();
      final created = _postJson(
        id: _nextPostId++,
        body: body,
        isMine: true,
        likedByMe: false,
        likeCount: 0,
        commentCount: 0,
        image: request.form == null ? null : 'data:image/jpeg;base64,aGVsbG8=',
      );
      posts.insert(0, created);
      return envelope(created);
    }
    if (method == 'DELETE' &&
        path.startsWith('community/posts/') &&
        path.split('/').length == 3) {
      final id = int.tryParse(path.split('/').last) ?? 0;
      posts.removeWhere((post) => post['id'] == id);
      return envelope({'deleted': true});
    }
    if (path.startsWith('community/posts/')) {
      final segments = path.split('/');
      final postId = int.tryParse(segments.length > 2 ? segments[2] : '') ?? 0;
      if (method == 'GET' && segments.length == 3) {
        final post = _post(postId);
        if (post == null) throw apiFailure(404, '动态不存在或不可见');
        return envelope(post);
      }
      if (segments.length == 4 && segments.last == 'comments') {
        final post = _post(postId);
        if (method == 'GET') {
          final items = comments.where((c) => c['post_id'] == postId).toList();
          return envelope({'total': items.length, 'items': items});
        }
        if (method == 'POST' && post != null) {
          final body = (request.body?['body'] ?? '').toString();
          final created = _commentJson(
            id: _nextCommentId++,
            postId: postId,
            body: body,
            isMine: true,
            canDelete: true,
          );
          comments.add(created);
          post['comment_count'] = (post['comment_count'] as int) + 1;
          return envelope(created);
        }
        if (post == null) throw apiFailure(404, '动态不存在或不可见');
      }
      if (segments.length == 4 && segments.last == 'like') {
        final post = _post(postId);
        if (post == null) throw apiFailure(404, '动态不存在或不可见');
        final count = post['like_count'] as int;
        if (method == 'POST') {
          final liked = post['liked_by_me'] != true;
          post['liked_by_me'] = liked;
          final next = count + (liked ? 1 : 0);
          post['like_count'] = next;
          return envelope({'liked': liked, 'like_count': next});
        }
        if (method == 'DELETE') {
          post['liked_by_me'] = false;
          final next = count > 0 ? count - 1 : 0;
          post['like_count'] = next;
          return envelope({'liked': false, 'like_count': next});
        }
      }
    }
    if (method == 'DELETE' && path.startsWith('community/comments/')) {
      final id = int.tryParse(path.split('/').last) ?? 0;
      final targets = comments.where((c) => c['id'] == id).toList();
      final postId = targets.isEmpty ? 0 : (targets.first['post_id'] as int);
      comments.removeWhere((c) => c['id'] == id);
      final post = _post(postId);
      var nextCount = 0;
      if (post != null) {
        final count = (post['comment_count'] as int) - 1;
        nextCount = count < 0 ? 0 : count;
        post['comment_count'] = nextCount;
      }
      return envelope({'id': id, 'comment_count': nextCount});
    }
    if (method == 'POST' && path == 'community/reports') {
      final failure = reportFailure;
      if (failure != null) throw apiFailure(409, failure);
      return envelope({
        'id': 77,
        'target_type': request.body?['target_type'],
        'target_id': request.body?['target_id'],
        'post_id': 2,
        'status': 'open',
        'created_at': '2026-12-29T13:00:00Z',
      });
    }
    throw StateError('unhandled $method $path');
  }
}
