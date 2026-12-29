import 'dart:convert';
import 'dart:io';

import 'package:coslink_flutter/core/api/api_client.dart';
import 'package:coslink_flutter/core/auth/auth_repository.dart';
import 'package:coslink_flutter/core/auth/session_store.dart';
import 'package:coslink_flutter/core/models/community_models.dart';
import 'package:coslink_flutter/core/platform/native_bridge.dart';
import 'package:coslink_flutter/features/community/community_repository.dart';
import 'package:coslink_flutter/features/notifications/notification_models.dart';
import 'package:flutter/services.dart';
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

CommunityRepository _repo(FakeTransport fake) => CommunityRepository(
  AuthRepository(transport: fake, store: MemorySessionStore()),
);

Future<CommunityRepository> _signedInRepo(FakeTransport fake) async =>
    CommunityRepository(await _signedInAuth(fake));

/// 旧版 Post JSON（只有 0.6.0 的字段），用于验证向后兼容。
Map<String, dynamic> _legacyPostJson({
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
}) => {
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

/// 完整 2.5 Post JSON（与契约示例一致）。
Map<String, dynamic> _richPostJson() => {
  'id': 12,
  'post_type': 'WORK_SHOWCASE',
  'title': '夜色里的少女',
  'body': '正文……',
  'image': 'data:image/jpeg;base64,COVER',
  'media': [
    {
      'id': 31,
      'type': 'image',
      'url': 'data:image/jpeg;base64,A',
      'cover': null,
      'sort_order': 0,
      'duration_seconds': null,
    },
    {
      'id': 32,
      'type': 'video',
      'url': 'http://127.0.0.1:8000/api/v1/community/media/32',
      'cover': 'data:image/jpeg;base64,COVER',
      'sort_order': 0,
      'duration_seconds': 12,
    },
  ],
  'author': {'id': 2, 'nickname': '小树', 'followed_by_me': true},
  'status': 'published',
  'review_status': 'approved',
  'topics': [
    {'id': 1, 'name': '夜景'},
  ],
  'creators': [
    {
      'creator_id': 1,
      'relation_type': 'photographer',
      'display_name': '夏日胶片',
      'creator_type': 'photographer',
      'user_id': 1,
    },
  ],
  'liked_by_me': true,
  'like_count': 3,
  'comment_count': 2,
  'favorited_by_me': true,
  'favorite_count': 1,
  'is_mine': false,
  'created_at': '2026-12-29T12:00:00Z',
  'updated_at': '2026-12-29T12:00:00Z',
};

Map<String, dynamic> _commentJson({
  int id = 9,
  int postId = 2,
  String body = '拍得真好',
  Map<String, dynamic>? author,
  Object? parentId,
  Object? replyTo,
  String status = 'published',
  bool isMine = false,
  bool canDelete = false,
  Object? createdAt = '2026-12-29T12:30:00Z',
  Object? updatedAt = '2026-12-29T12:30:00Z',
}) => {
  'id': id,
  'post_id': postId,
  'parent_id': parentId,
  'reply_to': replyTo,
  'body': body,
  'author': author ?? {'id': 3, 'nickname': '阿光'},
  'status': status,
  'is_mine': isMine,
  'can_delete': canDelete,
  'created_at': createdAt,
  'updated_at': updatedAt,
};

Map<String, dynamic> _profileJson() => {
  'id': 9,
  'nickname': '阿光',
  'avatar': 'data:image/jpeg;base64,AA',
  'city': '合肥',
  'bio': '爱拍照的人',
  'stats': {'posts': 3, 'followers': 12, 'following': 4},
  'is_mine': false,
  'followed_by_me': true,
  'blocked_by_me': false,
  'created_at': '2026-12-01T00:00:00Z',
};

final Uint8List _jpeg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xD9]);
final Uint8List _png = Uint8List.fromList([
  0x89,
  0x50,
  0x4E,
  0x47,
  0x0D,
  0x0A,
  0x1A,
  0x0A,
  1,
  2,
]);
final Uint8List _video = Uint8List.fromList([0, 0, 0, 24, 102, 116, 121, 112]);

String _formText(MultipartForm form) =>
    utf8.decode(form.build().bytes, allowMalformed: true);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('社区 2.5 模型：常量与标签', () {
    test('类型常量、上限与中文标签', () {
      expect(imagePost, 'IMAGE_POST');
      expect(videoPost, 'VIDEO_POST');
      expect(workShowcase, 'WORK_SHOWCASE');
      expect(serviceUpdate, 'SERVICE_UPDATE');
      expect(eventPost, 'EVENT_POST');
      expect(kCommunityPostTypes, [
        imagePost,
        videoPost,
        workShowcase,
        serviceUpdate,
        eventPost,
      ]);
      expect(communityPostTypeLabel(imagePost), '图文');
      expect(communityPostTypeLabel(videoPost), '视频');
      expect(communityPostTypeLabel(workShowcase), '作品展示');
      expect(communityPostTypeLabel(serviceUpdate), '服务动态');
      expect(communityPostTypeLabel(eventPost), '活动');
      expect(communityPostTypeLabel('UNKNOWN'), 'UNKNOWN');
      expect(communityPostTypeLabel(''), '');

      expect(maxPostTitleLength, 150);
      expect(maxPostImages, 9);
      expect(maxPostTopics, 5);
      expect(maxTopicNameLength, 20);
      expect(maxPostCreators, 5);
      expect(maxVideoBytes, 20 * 1024 * 1024);
      expect(maxVideoDurationSeconds, 3600);
      // 旧常量保持原值。
      expect(maxPostLength, 2000);
      expect(maxCommentLength, 1000);
      expect(maxReportLength, 500);
    });

    test('normalizeCommunityTopic 去空白与前导 #', () {
      expect(normalizeCommunityTopic(' #夜景 '), '夜景');
      expect(normalizeCommunityTopic('##夜色'), '夜色');
      expect(normalizeCommunityTopic('  #  人像  '), '人像');
      expect(normalizeCommunityTopic('a#b'), 'a#b');
      expect(normalizeCommunityTopic(''), '');
      expect(normalizeCommunityTopic('  #  '), '');
    });

    test('parseCommunityTopics 按空白/逗号/# 切分、去重并校验', () {
      expect(parseCommunityTopics('夜景 人像,#街拍，夜景'), ['夜景', '人像', '街拍']);
      expect(parseCommunityTopics('   '), isEmpty);
      expect(parseCommunityTopics('# #,'), isEmpty);
      expect(parseCommunityTopics('#夜景#人像'), ['夜景', '人像']);
      final emoji = '😀' * maxTopicNameLength;
      expect(parseCommunityTopics('$emoji,夜景'), [emoji, '夜景']);
      // 5 个话题（含重复）合法。
      expect(parseCommunityTopics('a,b,c,d,e,a'), ['a', 'b', 'c', 'd', 'e']);
      expect(() => parseCommunityTopics('a,b,c,d,e,f'), throwsArgumentError);
      expect(() => parseCommunityTopics('a' * 21), throwsArgumentError);
      expect(() => parseCommunityTopics('😀' * 21), throwsArgumentError);
    });

    test('validateCommunityTopics 规范化、去重并拒绝空/超限', () {
      expect(validateCommunityTopics([' #夜景 ', '夜景', '人像']), ['夜景', '人像']);
      expect(validateCommunityTopics(const []), isEmpty);
      expect(() => validateCommunityTopics(['']), throwsArgumentError);
      expect(() => validateCommunityTopics([' # ']), throwsArgumentError);
      expect(
        () => validateCommunityTopics(['a' * (maxTopicNameLength + 1)]),
        throwsArgumentError,
      );
      expect(
        () => validateCommunityTopics(['t0', 't1', 't2', 't3', 't4', 't5']),
        throwsArgumentError,
      );
    });
  });

  group('社区 2.5 模型：CommunityPost', () {
    test('旧版 JSON 向后兼容：默认字段与 image 合成 media', () {
      final post = CommunityPost.fromJson(
        _legacyPostJson(id: 8, body: '旧动态', likeCount: 4, commentCount: 3),
      );
      expect(post.id, 8);
      expect(post.body, '旧动态');
      expect(post.image, 'data:image/jpeg;base64,aGVsbG8=');
      expect(post.postType, imagePost);
      expect(post.title, isNull);
      expect(post.isVideo, isFalse);
      expect(post.videoMedia, isNull);
      expect(post.topics, isEmpty);
      expect(post.creators, isEmpty);
      expect(post.favoritedByMe, isFalse);
      expect(post.favoriteCount, 0);
      expect(post.reviewStatus, 'approved');
      expect(post.author.followedByMe, isFalse);
      expect(post.author.nickname, '小树');
      expect(post.likedByMe, isFalse);
      expect(post.likeCount, 4);
      expect(post.commentCount, 3);
      expect(post.isMine, isFalse);
      expect(post.createdAt, DateTime.parse('2026-12-29T12:00:00Z'));

      // image 不存在：media 为空且不合成。
      final textOnly = CommunityPost.fromJson(_legacyPostJson(image: null));
      expect(textOnly.image, isNull);
      expect(textOnly.media, isEmpty);
      final empty = CommunityPost.fromJson(const {'id': 1});
      expect(empty.postType, imagePost);
      expect(empty.image, isNull);
      expect(empty.media, isEmpty);
      expect(empty.reviewStatus, 'approved');
      expect(empty.author.followedByMe, isFalse);
    });

    test('完整 Post JSON：媒体、话题、创作者、收藏与关注状态', () {
      final post = CommunityPost.fromJson(_richPostJson());
      expect(post.id, 12);
      expect(post.postType, workShowcase);
      expect(post.title, '夜色里的少女');
      expect(post.body, '正文……');
      expect(post.image, 'data:image/jpeg;base64,COVER');
      expect(post.status, 'published');
      expect(post.reviewStatus, 'approved');
      expect(post.media.length, 2);

      final image = post.media.first;
      expect(image.id, 31);
      expect(image.type, 'image');
      expect(image.url, 'data:image/jpeg;base64,A');
      expect(image.cover, isNull);
      expect(image.sortOrder, 0);
      expect(image.durationSeconds, isNull);
      expect(image.isVideo, isFalse);

      final video = post.media.last;
      expect(video.id, 32);
      expect(video.isVideo, isTrue);
      expect(video.url, 'http://127.0.0.1:8000/api/v1/community/media/32');
      expect(video.cover, 'data:image/jpeg;base64,COVER');
      expect(video.durationSeconds, 12);
      expect(post.isVideo, isFalse);
      expect(post.videoMedia!.id, 32);

      expect(post.author.id, 2);
      expect(post.author.followedByMe, isTrue);
      expect(post.topics.single.id, 1);
      expect(post.topics.single.name, '夜景');
      final creator = post.creators.single;
      expect(creator.creatorId, 1);
      expect(creator.relationType, 'photographer');
      expect(creator.displayName, '夏日胶片');
      expect(creator.creatorType, 'photographer');
      expect(creator.userId, 1);
      expect(post.likedByMe, isTrue);
      expect(post.likeCount, 3);
      expect(post.commentCount, 2);
      expect(post.favoritedByMe, isTrue);
      expect(post.favoriteCount, 1);
      expect(post.isMine, isFalse);
    });

    test('视频动态：image 由封面/媒体回退，isVideo 为真', () {
      final post = CommunityPost.fromJson({
        'id': 20,
        'post_type': 'VIDEO_POST',
        'body': '视频正文',
        'image': null,
        'media': [
          {
            'id': 32,
            'type': 'video',
            'url': 'http://127.0.0.1:8000/api/v1/community/media/32',
            'cover': 'data:image/jpeg;base64,COVER',
            'sort_order': 0,
            'duration_seconds': '12',
          },
        ],
        'review_status': 'pending',
      });
      expect(post.postType, videoPost);
      expect(post.isVideo, isTrue);
      expect(post.image, 'data:image/jpeg;base64,COVER');
      expect(post.reviewStatus, 'pending');
      expect(post.media.single.durationSeconds, 12);
      expect(post.videoMedia!.cover, 'data:image/jpeg;base64,COVER');

      // 无封面：image 保持 null。
      final noCover = CommunityPost.fromJson({
        'id': 21,
        'post_type': 'VIDEO_POST',
        'body': '视频',
        'image': null,
        'media': [
          {
            'id': 33,
            'type': 'video',
            'url': 'http://127.0.0.1:8000/api/v1/community/media/33',
          },
        ],
      });
      expect(noCover.image, isNull);
      expect(noCover.media.single.cover, isNull);
      expect(noCover.media.single.durationSeconds, isNull);
      expect(noCover.media.single.sortOrder, 0);
    });

    test('media 合成规则：空/异常 media 用旧 image 合成，非法项丢弃', () {
      final imageUrl = 'data:image/jpeg;base64,aGVsbG8=';
      for (final media in <Object?>[
        null,
        <Object?>[],
        'bad',
        <Object?>[
          'bad',
          null,
          {'id': 5, 'type': 'image'},
        ],
      ]) {
        final post = CommunityPost.fromJson({
          'id': 1,
          'image': imageUrl,
          'media': media,
        });
        expect(post.media.length, 1, reason: 'media=$media');
        final only = post.media.single;
        expect(only.id, 0);
        expect(only.type, 'image');
        expect(only.url, imageUrl);
        expect(only.cover, isNull);
        expect(only.sortOrder, 0);
        expect(only.durationSeconds, isNull);
        expect(only.isVideo, isFalse);
        expect(post.image, imageUrl);
      }

      // 已有 media 时不再合成；image 缺失时从首图回退。
      final derived = CommunityPost.fromJson({
        'id': 2,
        'image': null,
        'media': [
          {'id': 9, 'type': 'image', 'url': 'data:image/png;base64,AAA'},
          {'id': 10, 'type': 'image', 'url': 'data:image/png;base64,BBB'},
        ],
      });
      expect(derived.media.length, 2);
      expect(derived.image, 'data:image/png;base64,AAA');
    });

    test('异常字段类型容错：未知类型、空值、字符串数字', () {
      final post = CommunityPost.fromJson({
        'id': '13',
        'post_type': '  ',
        'title': '   ',
        'image': 'null',
        'media': [
          {
            'id': '7',
            'type': 'video',
            'url': ' http://x/v ',
            'cover': '',
            'duration_seconds': '0',
            'sort_order': '2',
          },
          'bad',
          null,
          {'id': 8, 'type': 'image', 'url': ''},
        ],
        'topics': [
          {'id': '2', 'name': '夜景'},
          'bad',
          {'name': '  '},
        ],
        'creators': [
          {
            'creator_id': '3',
            'relation_type': 'photographer',
            'display_name': '影',
            'creator_type': 'photographer',
            'user_id': '9',
          },
          'bad',
          {'creator_id': 0, 'relation_type': 'photographer'},
        ],
        'favorited_by_me': 'true',
        'favorite_count': '-2',
        'review_status': '',
        'author': {'id': '5', 'nickname': '  ', 'followed_by_me': 1},
      });
      expect(post.id, 13);
      expect(post.postType, imagePost);
      expect(post.title, isNull);
      expect(post.image, isNull);
      expect(post.media.length, 1);
      expect(post.media.single.id, 7);
      expect(post.media.single.url, 'http://x/v');
      expect(post.media.single.cover, isNull);
      expect(post.media.single.durationSeconds, 0);
      expect(post.media.single.sortOrder, 2);
      expect(post.media.single.isVideo, isTrue);
      expect(post.topics.single.id, 2);
      expect(post.topics.single.name, '夜景');
      expect(post.creators.single.creatorId, 3);
      expect(post.creators.single.userId, 9);
      expect(post.favoritedByMe, isTrue);
      expect(post.favoriteCount, 0);
      expect(post.reviewStatus, 'approved');
      expect(post.author.id, 5);
      expect(post.author.followedByMe, isTrue);
      expect(post.author.displayName, '用户 5');

      // 未知类型原样保留，不视为视频。
      final unknown = CommunityPost.fromJson(const {
        'id': 1,
        'post_type': 'FOO_BAR',
      });
      expect(unknown.postType, 'FOO_BAR');
      expect(unknown.isVideo, isFalse);
      expect(communityPostTypeLabel(unknown.postType), 'FOO_BAR');
    });

    test('copyWith 扩展字段：保留未指定项，空标题可清空', () {
      final original = CommunityPost.fromJson(_richPostJson());
      final copied = original.copyWith(
        postType: eventPost,
        title: ' 新标题 ',
        body: '新正文',
        author: CommunityAuthor.fromJson(const {
          'id': 2,
          'nickname': '小树',
          'followed_by_me': false,
        }),
        status: 'hidden',
        media: const [
          CommunityMedia(
            id: 40,
            type: 'image',
            url: 'data:image/jpeg;base64,NEW',
          ),
        ],
        topics: const [CommunityTopic(id: 2, name: '人像')],
        creators: const [
          CommunityCreatorRef(
            creatorId: 4,
            relationType: 'makeup_artist',
            displayName: '阿妆',
            creatorType: 'makeup_artist',
            userId: 8,
          ),
        ],
        favoritedByMe: false,
        favoriteCount: 5,
        reviewStatus: 'pending',
        likedByMe: false,
        likeCount: 9,
        commentCount: 7,
      );
      expect(copied.id, original.id);
      expect(copied.image, original.image);
      expect(copied.isMine, original.isMine);
      expect(copied.createdAt, original.createdAt);
      expect(copied.updatedAt, original.updatedAt);
      expect(copied.postType, eventPost);
      expect(copied.title, '新标题');
      expect(copied.body, '新正文');
      expect(copied.author.followedByMe, isFalse);
      expect(copied.status, 'hidden');
      expect(copied.isPublished, isFalse);
      expect(copied.media.single.id, 40);
      expect(copied.topics.single.name, '人像');
      expect(copied.creators.single.creatorId, 4);
      expect(copied.favoritedByMe, isFalse);
      expect(copied.favoriteCount, 5);
      expect(copied.reviewStatus, 'pending');
      expect(copied.likedByMe, isFalse);
      expect(copied.likeCount, 9);
      expect(copied.commentCount, 7);

      // 未指定的字段保持原值。
      final partial = original.copyWith(favoritedByMe: false);
      expect(partial.favoritedByMe, isFalse);
      expect(partial.favoriteCount, original.favoriteCount);
      expect(partial.title, '夜色里的少女');
      expect(partial.topics, original.topics);
      expect(partial.creators, original.creators);
      expect(partial.media, original.media);
      expect(partial.postType, workShowcase);
      expect(original.favoritedByMe, isTrue);

      // 空白标题表示清空。
      expect(original.copyWith(title: '   ').title, isNull);
      expect(original.copyWith(title: '').title, isNull);
      expect(original.copyWith(title: '新').title, '新');
    });
  });

  group('社区 2.5 模型：评论、资料与结果', () {
    test('CommunityComment 回复字段：parent_id / reply_to 与容错', () {
      final reply = CommunityComment.fromJson(
        _commentJson(
          id: 32,
          body: '同感',
          parentId: 9,
          replyTo: {'id': 3, 'nickname': '阿光'},
        ),
      );
      expect(reply.id, 32);
      expect(reply.parentId, 9);
      expect(reply.isReply, isTrue);
      expect(reply.replyTo!.id, 3);
      expect(reply.replyTo!.nickname, '阿光');
      expect(reply.replyTo!.displayName, '阿光');

      final root = CommunityComment.fromJson(_commentJson(id: 9));
      expect(root.parentId, isNull);
      expect(root.replyTo, isNull);
      expect(root.isReply, isFalse);

      // 0 / 负数 / 非数字 parent_id 视为根评论；异常 reply_to 视为 null。
      for (final raw in <Object?>[null, 0, '0', -3, 'abc', '']) {
        final comment = CommunityComment.fromJson({
          'id': 1,
          'parent_id': raw,
          'reply_to': 'bad',
        });
        expect(comment.parentId, isNull, reason: 'parent_id=$raw');
        expect(comment.replyTo, isNull, reason: 'parent_id=$raw');
        expect(comment.isReply, isFalse);
      }
      final stringParent = CommunityComment.fromJson({
        'id': 2,
        'parent_id': '9',
        'reply_to': {'id': '3', 'nickname': '阿光'},
      });
      expect(stringParent.parentId, 9);
      expect(stringParent.replyTo!.id, 3);

      final copied = reply.copyWith(body: '改一下', canDelete: true);
      expect(copied.id, reply.id);
      expect(copied.postId, reply.postId);
      expect(copied.body, '改一下');
      expect(copied.canDelete, isTrue);
      expect(copied.parentId, 9);
      expect(copied.replyTo!.nickname, '阿光');
      expect(copied.author.nickname, '阿光');
      expect(copied.createdAt, reply.createdAt);
      expect(reply.body, '同感');
      expect(reply.canDelete, isFalse);
    });

    test('CommunityUserProfile 解析个人主页资料与统计', () {
      final profile = CommunityUserProfile.fromJson(_profileJson());
      expect(profile.id, 9);
      expect(profile.nickname, '阿光');
      expect(profile.displayName, '阿光');
      expect(profile.initial, '阿');
      expect(profile.avatar, 'data:image/jpeg;base64,AA');
      expect(profile.city, '合肥');
      expect(profile.bio, '爱拍照的人');
      expect(profile.stats.posts, 3);
      expect(profile.stats.followers, 12);
      expect(profile.stats.following, 4);
      expect(profile.isMine, isFalse);
      expect(profile.followedByMe, isTrue);
      expect(profile.blockedByMe, isFalse);
      expect(profile.createdAt, DateTime.parse('2026-12-01T00:00:00Z'));

      final updated = profile.copyWith(
        followedByMe: false,
        blockedByMe: true,
        followersCount: 13,
      );
      expect(updated.followedByMe, isFalse);
      expect(updated.blockedByMe, isTrue);
      expect(updated.stats.followers, 13);
      expect(updated.stats.posts, 3);
      expect(updated.stats.following, 4);
      expect(updated.avatar, profile.avatar);
      expect(updated.nickname, '阿光');
      expect(profile.followedByMe, isTrue);
      expect(profile.stats.followers, 12);

      final empty = CommunityUserProfile.fromJson(const {});
      expect(empty.id, 0);
      expect(empty.nickname, '');
      expect(empty.displayName, '用户 0');
      expect(empty.avatar, isNull);
      expect(empty.city, '');
      expect(empty.bio, '');
      expect(empty.stats.posts, 0);
      expect(empty.stats.followers, 0);
      expect(empty.stats.following, 0);
      expect(empty.isMine, isFalse);
      expect(empty.followedByMe, isFalse);
      expect(empty.blockedByMe, isFalse);
      expect(empty.createdAt, isNull);

      final tolerant = CommunityUserProfile.fromJson(const {
        'id': '9',
        'nickname': '阿光',
        'avatar': 'null',
        'stats': 'bad',
        'is_mine': 'true',
        'followed_by_me': 0,
        'blocked_by_me': 'true',
        'created_at': 'bad',
      });
      expect(tolerant.avatar, isNull);
      expect(tolerant.stats.followers, 0);
      expect(tolerant.isMine, isTrue);
      expect(tolerant.followedByMe, isFalse);
      expect(tolerant.blockedByMe, isTrue);
      expect(tolerant.createdAt, isNull);
    });

    test('关注/收藏/拉黑结果解析与缺省容错', () {
      final follow = FollowResult.fromJson(const {
        'following': true,
        'followers_count': '8',
      });
      expect(follow.following, isTrue);
      expect(follow.followersCount, 8);
      expect(
        FollowResult.fromJson(const {'following': false}).followersCount,
        0,
      );
      expect(FollowResult.fromJson(const {}).following, isFalse);
      expect(
        FollowResult.fromJson(const {'followers_count': -2}).followersCount,
        0,
      );

      final favorite = FavoriteResult.fromJson(const {
        'favorited': true,
        'favorite_count': 4,
      });
      expect(favorite.favorited, isTrue);
      expect(favorite.favoriteCount, 4);
      final unfavorited = FavoriteResult.fromJson(const {
        'favorited': 'false',
        'favorite_count': '-1',
      });
      expect(unfavorited.favorited, isFalse);
      expect(unfavorited.favoriteCount, 0);
      expect(FavoriteResult.fromJson(const {}).favorited, isFalse);

      expect(BlockResult.fromJson(const {'blocked': true}).blocked, isTrue);
      expect(BlockResult.fromJson(const {'blocked': 'false'}).blocked, isFalse);
      expect(BlockResult.fromJson(const {}).blocked, isFalse);
    });

    test('黑名单条目与分页解析（嵌套 user / 平铺 / 异常值）', () {
      final blocked = BlockedUser.fromJson(const {
        'user': {
          'id': 5,
          'nickname': '阿光',
          'avatar': 'data:image/png;base64,AA',
        },
        'created_at': '2026-12-29T12:00:00Z',
      });
      expect(blocked.id, 5);
      expect(blocked.nickname, '阿光');
      expect(blocked.avatar, 'data:image/png;base64,AA');
      expect(blocked.createdAt, DateTime.parse('2026-12-29T12:00:00Z'));

      final flat = BlockedUser.fromJson(const {
        'id': '6',
        'nickname': '小树',
        'avatar': '',
        'created_at': 'bad',
      });
      expect(flat.id, 6);
      expect(flat.nickname, '小树');
      expect(flat.avatar, isNull);
      expect(flat.createdAt, isNull);

      final empty = BlockedUser.fromJson(const {});
      expect(empty.id, 0);
      expect(empty.nickname, '');
      expect(empty.avatar, isNull);

      final page = BlockedUserPage.fromJson({
        'total': '3',
        'items': [
          {
            'user': {'id': 5, 'nickname': '阿光', 'avatar': null},
            'created_at': '2026-12-29T12:00:00Z',
          },
          'bad',
        ],
      }, 2);
      expect(page.total, 3);
      expect(page.page, 2);
      expect(page.items.single.id, 5);
      expect(page.items.single.avatar, isNull);

      final emptyPage = BlockedUserPage.fromJson(const {}, 1);
      expect(emptyPage.total, 0);
      expect(emptyPage.page, 1);
      expect(emptyPage.items, isEmpty);
    });

    test('CommentDeletion 的 removed_ids 解析与旧响应回退', () {
      final deletion = CommentDeletion.fromJson(const {
        'id': '31',
        'deleted': true,
        'comment_count': 4,
        'removed_ids': [31, '32', 32, 'bad', 0, -1, null],
      });
      expect(deletion.id, 31);
      expect(deletion.commentCount, 4);
      expect(deletion.removedIds, [31, 32]);

      // 旧服务端未返回 removed_ids：回退为被删评论本身。
      final legacy = CommentDeletion.fromJson(const {
        'id': 31,
        'comment_count': 2,
      });
      expect(legacy.removedIds, [31]);
      expect(legacy.id, 31);
      expect(legacy.commentCount, 2);

      final empty = CommentDeletion.fromJson(const {});
      expect(empty.id, 0);
      expect(empty.commentCount, 0);
      expect(empty.removedIds, isEmpty);
      expect(const CommentDeletion(id: 1, commentCount: 0).removedIds, isEmpty);
    });

    test('话题/创作者选择器模型与分页解析', () {
      final topic = CommunityTopicStat.fromJson(const {
        'id': '2',
        'name': '夜景',
        'post_count': '5',
      });
      expect(topic, isA<CommunityTopic>());
      expect(topic.id, 2);
      expect(topic.name, '夜景');
      expect(topic.postCount, 5);
      expect(CommunityTopicStat.fromJson(const {}).postCount, 0);
      expect(CommunityTopic.fromJson(const {'id': 1, 'name': '人像'}).name, '人像');

      final input = const CommunityCreatorInput(
        creatorId: 3,
        relationType: 'wig_stylist',
      );
      expect(input.toJson(), {'creator_id': 3, 'relation_type': 'wig_stylist'});
      final fromJson = CommunityCreatorInput.fromJson(const {
        'creator_id': '3',
        'relation_type': 'wig_stylist',
      });
      expect(fromJson.creatorId, 3);
      expect(fromJson.relationType, 'wig_stylist');

      final ref = CommunityCreatorRef.fromJson(const {
        'creator_id': '1',
        'relation_type': 'photographer',
        'display_name': '夏日胶片',
        'creator_type': 'photographer',
        'user_id': '6',
      });
      expect(ref.creatorId, 1);
      expect(ref.relationType, 'photographer');
      expect(ref.displayName, '夏日胶片');
      expect(ref.creatorType, 'photographer');
      expect(ref.userId, 6);
      expect(ref.toJson(), {'creator_id': 1, 'relation_type': 'photographer'});

      final option = CommunityCreatorOption.fromJson(const {
        'id': '4',
        'user_id': '8',
        'creator_type': 'makeup_artist',
        'display_name': '阿妆',
        'service_city': '合肥',
      });
      expect(option.id, 4);
      expect(option.userId, 8);
      expect(option.creatorType, 'makeup_artist');
      expect(option.displayName, '阿妆');
      expect(option.serviceCity, '合肥');
      final asInput = option.toInput();
      expect(asInput.creatorId, 4);
      expect(asInput.relationType, 'makeup_artist');

      final page = CommunityCreatorOptionPage.fromJson({
        'total': '2',
        'items': [
          {
            'id': 4,
            'user_id': 8,
            'creator_type': 'makeup_artist',
            'display_name': '阿妆',
            'service_city': '合肥',
          },
          'bad',
        ],
      }, 3);
      expect(page.total, 2);
      expect(page.page, 3);
      expect(page.items.single.displayName, '阿妆');

      final empty = CommunityCreatorOptionPage.fromJson(const {}, 1);
      expect(empty.total, 0);
      expect(empty.page, 1);
      expect(empty.items, isEmpty);
      final emptyOption = CommunityCreatorOption.fromJson(const {});
      expect(emptyOption.id, 0);
      expect(emptyOption.serviceCity, '');
    });
  });

  group('通知标签与模型兼容', () {
    test('follow / community_like / community_comment 标签', () {
      expect(notificationKindLabel('follow'), '新增关注');
      expect(notificationKindLabel('community_like'), '社区点赞');
      expect(notificationKindLabel('community_comment'), '社区评论');
      // 旧标签保持不变。
      expect(notificationKindLabel('booking_created'), '新预约');
      expect(notificationKindLabel('booking_accepted'), '已接单');
      expect(notificationKindLabel('service_approved'), '服务审核');
      expect(notificationKindLabel('unknown_kind'), '通知');
      expect(notificationKindLabel(''), '通知');
    });

    test('NotificationItem 兼容新增 category/actor/target 字段与旧响应', () {
      final item = NotificationItem.fromJson({
        'id': 12,
        'kind': 'community_like',
        'title': '收到新的点赞',
        'body': '小树 赞了你的动态',
        'booking_id': null,
        'category': 'community',
        'actor_id': '2',
        'target_type': 'post',
        'target_id': 12,
        'read': false,
        'read_at': '',
        'created_at': '2026-12-30T00:00:00Z',
      });
      expect(item.id, 12);
      expect(item.kind, 'community_like');
      expect(item.kindLabel, '社区点赞');
      expect(item.title, '收到新的点赞');
      expect(item.body, '小树 赞了你的动态');
      expect(item.bookingId, isNull);
      expect(item.category, 'community');
      expect(item.actorId, 2);
      expect(item.targetType, 'post');
      expect(item.targetId, 12);
      expect(item.read, isFalse);
      expect(item.readAt, isNull);
      expect(item.createdAt, '2026-12-30T00:00:00Z');

      final copied = item.copyWith(read: true, readAt: '2026-12-30T01:00:00Z');
      expect(copied.read, isTrue);
      expect(copied.readAt, '2026-12-30T01:00:00Z');
      expect(copied.category, 'community');
      expect(copied.actorId, 2);
      expect(copied.targetType, 'post');
      expect(copied.targetId, 12);
      expect(copied.kindLabel, '社区点赞');
      expect(item.read, isFalse);

      // 旧通知响应没有新增字段也能解析。
      final old = NotificationItem.fromJson({
        'id': 8,
        'kind': 'community_comment',
        'title': '收到新评论',
        'body': '阿光 评论了你的动态',
        'booking_id': null,
        'read': true,
        'read_at': null,
        'created_at': '2026-12-29T11:00:00Z',
      });
      expect(old.kindLabel, '社区评论');
      expect(old.category, isNull);
      expect(old.actorId, isNull);
      expect(old.targetType, isNull);
      expect(old.targetId, isNull);
      expect(old.bookingId, isNull);
      expect(old.read, isTrue);

      // 关注通知：booking_id 为 null，未知字段忽略。
      final follow = NotificationItem.fromJson({
        'id': 9,
        'kind': 'follow',
        'title': '新增关注',
        'body': '阿光 关注了你',
        'booking_id': null,
        'actor_id': 5,
        'target_type': 'user',
        'target_id': 7,
        'read': false,
        'read_at': null,
        'created_at': '2026-12-29T12:00:00Z',
        'extra_field': {'ignored': true},
      });
      expect(follow.kindLabel, '新增关注');
      expect(follow.bookingId, isNull);
      expect(follow.actorId, 5);
      expect(follow.targetType, 'user');
      expect(follow.targetId, 7);

      final page = NotificationPage.fromJson({
        'unread': '2',
        'total': 3,
        'items': [item.toJsonForTest(), 'bad'],
      });
      expect(page.unread, 2);
      expect(page.total, 3);
      expect(page.items.single.kindLabel, '社区点赞');
    });
  });

  group('MultipartForm 多文件编码', () {
    test('fields → file → files 顺序、多个文件与 boundary 收尾', () {
      final file = MultipartFile(
        field: 'avatar',
        bytes: Uint8List.fromList([1, 2]),
        filename: 'avatar.png',
        contentType: 'image/png',
      );
      final first = MultipartFile(
        field: 'images[]',
        bytes: Uint8List.fromList([3, 4]),
        filename: 'image_1.jpg',
      );
      final second = MultipartFile(
        field: 'images[]',
        bytes: Uint8List.fromList([5, 6]),
        filename: 'image_2.png',
        contentType: 'image/png',
      );
      final form = MultipartForm(
        fields: const {'body': '正文', 'topics': '["夜景"]'},
        file: file,
        files: [first, second],
      );
      final built = form.build();
      final boundary = built.contentType.split('boundary=').last;
      expect(
        built.contentType,
        startsWith('multipart/form-data; boundary=coslink-'),
      );
      final text = utf8.decode(built.bytes, allowMalformed: true);

      final bodyAt = text.indexOf('name="body"');
      final topicsAt = text.indexOf('name="topics"');
      final fileAt = text.indexOf('name="avatar"; filename="avatar.png"');
      final firstAt = text.indexOf('name="images[]"; filename="image_1.jpg"');
      final secondAt = text.indexOf('name="images[]"; filename="image_2.png"');
      expect(bodyAt, greaterThanOrEqualTo(0));
      expect(topicsAt, greaterThan(bodyAt));
      expect(fileAt, greaterThan(topicsAt));
      expect(firstAt, greaterThan(fileAt));
      expect(secondAt, greaterThan(firstAt));
      expect(text, contains('Content-Type: image/png'));
      expect(text, contains('Content-Type: image/jpeg'));
      expect(
        text.endsWith('--$boundary--\r\n'),
        isTrue,
        reason: '最后一个 boundary 必须是结束标记',
      );
      expect(text.split('name="images[]"').length - 1, 2, reason: '两个图片文件都要写入');
      expect(text, contains('正文'));
      expect(text, contains('["夜景"]'));

      // 只给旧 file 字段时行为不变。
      final legacy = MultipartForm(
        fields: const {'body': '旧'},
        file: MultipartFile(field: 'image', bytes: Uint8List.fromList([9])),
      );
      final legacyText = _formText(legacy);
      expect(legacyText, contains('name="image"; filename="image.jpg"'));
      expect(legacyText, isNot(contains('images[]')));
      expect(legacyText, contains('Content-Type: image/jpeg'));

      // 只给 files 时不再写入 file。
      final onlyFiles = MultipartForm(files: [first]);
      final onlyText = _formText(onlyFiles);
      expect(onlyText, contains('name="images[]"; filename="image_1.jpg"'));
      expect(onlyText, isNot(contains('name="image";')));
    });

    test('文件名中的引号与换行被替换，避免破坏 header', () {
      final form = MultipartForm(
        fields: const {'body': 'x'},
        files: [
          MultipartFile(
            field: 'video',
            bytes: Uint8List.fromList([1]),
            filename: 'a"b\r\nc.mp4',
            contentType: 'video/mp4',
          ),
        ],
      );
      final text = _formText(form);
      expect(text, contains('name="video"; filename="a_b__c.mp4"'));
      expect(text, isNot(contains('filename="a"b')));
    });
  });

  group('CommunityRepository 读取', () {
    test('feed 默认无筛选：匿名 GET community/posts?page=1', () async {
      final fake = FakeTransport((request) async {
        expect(request.method, 'GET');
        expect(request.path, 'community/posts');
        expect(request.query, {'page': '1'});
        expect(request.bearer, isNull);
        return envelope({
          'total': 1,
          'items': [_legacyPostJson(id: 2)],
        });
      });
      final page = await _repo(fake).feed();
      expect(page.total, 1);
      expect(page.page, 1);
      expect(page.items.single.id, 2);
      expect(fake.requests.length, 1);
    });

    test('feed 支持 topic_id/post_type 筛选并校验参数', () async {
      final fake = FakeTransport((request) async {
        expect(request.path, 'community/posts');
        expect(request.query, {
          'page': '2',
          'topic_id': '3',
          'post_type': 'VIDEO_POST',
        });
        expect(request.bearer, isNull);
        return envelope({'total': 0, 'items': []});
      });
      final page = await _repo(fake)
          .feed(page: 2, topicId: 3, postType: videoPost);
      expect(page.page, 2);
      expect(page.items, isEmpty);
      expect(fake.requests.length, 1);

      final invalid = FakeTransport((request) async {
        throw StateError('不应发起请求：${request.path}');
      });
      final repo = _repo(invalid);
      await expectLater(repo.feed(page: 0), throwsArgumentError);
      await expectLater(repo.feed(topicId: 0), throwsArgumentError);
      await expectLater(repo.feed(topicId: -1), throwsArgumentError);
      await expectLater(repo.feed(postType: 'video_post'), throwsArgumentError);
      await expectLater(repo.feed(postType: ''), throwsArgumentError);
      expect(invalid.requests, isEmpty);
    });

    test('recommended 走 community/feed（公开读，登录带 Bearer）', () async {
      final anonymous = FakeTransport((request) async {
        expect(request.method, 'GET');
        expect(request.path, 'community/feed');
        expect(request.query, {'page': '1', 'topic_id': '7'});
        expect(request.bearer, isNull);
        return envelope({
          'total': 1,
          'items': [
            {
              ..._legacyPostJson(id: 5, isMine: false),
              'favorited_by_me': true,
              'favorite_count': 2,
            },
          ],
        });
      });
      final page = await _repo(anonymous).recommended(topicId: 7);
      expect(page.total, 1);
      expect(page.items.single.favoritedByMe, isTrue);
      expect(page.items.single.favoriteCount, 2);
      expect(anonymous.requests.single.bearer, isNull);

      final signedIn = FakeTransport((request) async {
        if (request.path == 'auth/login') return _loginResponse();
        expect(request.path, 'community/feed');
        expect(request.query, {'page': '3', 'post_type': 'WORK_SHOWCASE'});
        expect(request.bearer, 'access-1');
        return envelope({'total': 0, 'items': []});
      });
      final repo = await _signedInRepo(signedIn);
      final second = await repo.recommended(page: 3, postType: workShowcase);
      expect(second.page, 3);
      expect(
        signedIn.requests
            .where((r) => r.path == 'community/feed')
            .single
            .bearer,
        'access-1',
      );
    });

    test('following 需要登录：未登录 401 不发请求；登录后带筛选参数', () async {
      final anonymous = FakeTransport((request) async {
        throw StateError('不应发起请求：${request.path}');
      });
      await expectLater(
        _repo(anonymous).following(),
        throwsA(isA<ApiException>().having((e) => e.status, 'status', 401)),
      );
      expect(anonymous.requests, isEmpty);

      final fake = FakeTransport((request) async {
        if (request.path == 'auth/login') return _loginResponse();
        expect(request.method, 'GET');
        expect(request.path, 'community/following');
        expect(request.query, {
          'page': '2',
          'topic_id': '4',
          'post_type': 'EVENT_POST',
        });
        expect(request.bearer, 'access-1');
        return envelope({
          'total': 1,
          'items': [_legacyPostJson(id: 6)],
        });
      });
      final repo = await _signedInRepo(fake);
      final page = await repo.following(
        page: 2,
        topicId: 4,
        postType: eventPost,
      );
      expect(page.page, 2);
      expect(page.items.single.id, 6);
    });

    test('favorites 需要登录，按收藏分页解析', () async {
      final anonymous = FakeTransport((request) async {
        throw StateError('不应发起请求：${request.path}');
      });
      await expectLater(
        _repo(anonymous).favorites(),
        throwsA(isA<ApiException>().having((e) => e.status, 'status', 401)),
      );
      expect(anonymous.requests, isEmpty);

      final fake = FakeTransport((request) async {
        if (request.path == 'auth/login') return _loginResponse();
        expect(request.method, 'GET');
        expect(request.path, 'community/favorites');
        expect(request.query, {'page': '2'});
        expect(request.bearer, 'access-1');
        return envelope({
          'total': 2,
          'items': [
            {
              ..._legacyPostJson(id: 8),
              'favorited_by_me': true,
              'favorite_count': 3,
            },
          ],
        });
      });
      final repo = await _signedInRepo(fake);
      final page = await repo.favorites(page: 2);
      expect(page.page, 2);
      expect(page.total, 2);
      expect(page.items.single.favoritedByMe, isTrue);
      expect(page.items.single.favoriteCount, 3);
    });

    test('userPosts 公开读取用户作品并支持 post_type 筛选', () async {
      final fake = FakeTransport((request) async {
        expect(request.method, 'GET');
        expect(request.path, 'community/users/5/posts');
        expect(request.query, {'page': '2', 'post_type': 'VIDEO_POST'});
        expect(request.bearer, isNull);
        return envelope({
          'total': 1,
          'items': [_legacyPostJson(id: 11, isMine: false)],
        });
      });
      final page = await _repo(fake).userPosts(5, page: 2, postType: videoPost);
      expect(page.page, 2);
      expect(page.total, 1);
      expect(page.items.single.id, 11);

      final invalid = FakeTransport((request) async {
        throw StateError('不应发起请求：${request.path}');
      });
      final repo = _repo(invalid);
      await expectLater(repo.userPosts(0), throwsArgumentError);
      await expectLater(repo.userPosts(5, page: 0), throwsArgumentError);
      await expectLater(
        repo.userPosts(5, postType: 'bad'),
        throwsArgumentError,
      );
      expect(invalid.requests, isEmpty);
    });

    test('userProfile 公开读取用户主页资料，登录时补充关注/拉黑状态', () async {
      final fake = FakeTransport((request) async {
        expect(request.method, 'GET');
        expect(request.path, 'community/users/9');
        expect(request.query, isNull);
        expect(request.bearer, isNull);
        return envelope(_profileJson());
      });
      final profile = await _repo(fake).userProfile(9);
      expect(profile.id, 9);
      expect(profile.nickname, '阿光');
      expect(profile.city, '合肥');
      expect(profile.stats.posts, 3);
      expect(profile.stats.followers, 12);
      expect(profile.stats.following, 4);
      expect(profile.followedByMe, isTrue);
      expect(profile.blockedByMe, isFalse);

      final signedIn = FakeTransport((request) async {
        if (request.path == 'auth/login') return _loginResponse();
        expect(request.path, 'community/users/9');
        expect(request.bearer, 'access-1');
        return envelope({..._profileJson(), 'blocked_by_me': true});
      });
      final repo = await _signedInRepo(signedIn);
      final blocked = await repo.userProfile(9);
      expect(blocked.blockedByMe, isTrue);

      final invalid = FakeTransport((request) async {
        throw StateError('不应发起请求：${request.path}');
      });
      await expectLater(_repo(invalid).userProfile(0), throwsArgumentError);
      await expectLater(_repo(invalid).userProfile(-2), throwsArgumentError);
      expect(invalid.requests, isEmpty);
    });

    test('topics 拉取热门话题并校验 limit', () async {
      final fake = FakeTransport((request) async {
        expect(request.method, 'GET');
        expect(request.path, 'community/topics');
        expect(request.query, {'limit': '10'});
        expect(request.bearer, isNull);
        return envelope({
          'items': [
            {'id': 1, 'name': '夜景', 'post_count': 4},
            {'id': 2, 'name': '人像', 'post_count': '2'},
            'bad',
          ],
        });
      });
      final topics = await _repo(fake).topics(limit: 10);
      expect(topics.length, 2);
      expect(topics.first.id, 1);
      expect(topics.first.name, '夜景');
      expect(topics.first.postCount, 4);
      expect(topics.last.postCount, 2);

      final defaultLimit = FakeTransport((request) async {
        expect(request.query, {'limit': '20'});
        return envelope({'items': []});
      });
      expect(await _repo(defaultLimit).topics(), isEmpty);
      expect(defaultLimit.requests.single.query, {'limit': '20'});

      final invalid = FakeTransport((request) async {
        throw StateError('不应发起请求：${request.path}');
      });
      await expectLater(_repo(invalid).topics(limit: 0), throwsArgumentError);
      await expectLater(_repo(invalid).topics(limit: 51), throwsArgumentError);
      expect(invalid.requests, isEmpty);
    });

    test('creators 搜索创作者：q 去空白、type 校验、分页解析', () async {
      final fake = FakeTransport((request) async {
        expect(request.method, 'GET');
        expect(request.path, 'community/creators');
        expect(request.query, {'q': '夏日', 'type': 'photographer', 'page': '2'});
        expect(request.bearer, isNull);
        return envelope({
          'total': '2',
          'items': [
            {
              'id': 1,
              'user_id': 6,
              'creator_type': 'photographer',
              'display_name': '夏日胶片',
              'service_city': '合肥',
            },
            'bad',
          ],
        });
      });
      final page = await _repo(fake)
          .creators(q: '  夏日  ', type: 'photographer', page: 2);
      expect(page.total, 2);
      expect(page.page, 2);
      expect(page.items.single.id, 1);
      expect(page.items.single.displayName, '夏日胶片');
      expect(page.items.single.userId, 6);
      expect(page.items.single.serviceCity, '合肥');

      final minimal = FakeTransport((request) async {
        expect(request.query, {'page': '1'});
        return envelope({'total': 0, 'items': []});
      });
      final empty = await _repo(minimal).creators(q: '   ');
      expect(empty.items, isEmpty);
      expect(minimal.requests.single.query, {'page': '1'});

      final invalid = FakeTransport((request) async {
        throw StateError('不应发起请求：${request.path}');
      });
      final repo = _repo(invalid);
      await expectLater(repo.creators(type: 'model'), throwsArgumentError);
      await expectLater(repo.creators(page: 0), throwsArgumentError);
      expect(invalid.requests, isEmpty);
    });

    test('blocks 需要登录并解析黑名单分页', () async {
      final anonymous = FakeTransport((request) async {
        throw StateError('不应发起请求：${request.path}');
      });
      await expectLater(
        _repo(anonymous).blocks(),
        throwsA(isA<ApiException>().having((e) => e.status, 'status', 401)),
      );
      expect(anonymous.requests, isEmpty);

      final fake = FakeTransport((request) async {
        if (request.path == 'auth/login') return _loginResponse();
        expect(request.method, 'GET');
        expect(request.path, 'community/blocks');
        expect(request.query, {'page': '2'});
        expect(request.bearer, 'access-1');
        return envelope({
          'total': 2,
          'items': [
            {
              'user': {
                'id': 5,
                'nickname': '阿光',
                'avatar': 'data:image/png;base64,AA',
              },
              'created_at': '2026-12-29T12:00:00Z',
            },
            'bad',
          ],
        });
      });
      final repo = await _signedInRepo(fake);
      final page = await repo.blocks(page: 2);
      expect(page.total, 2);
      expect(page.page, 2);
      expect(page.items.single.id, 5);
      expect(page.items.single.nickname, '阿光');
      expect(page.items.single.avatar, 'data:image/png;base64,AA');
      expect(
        page.items.single.createdAt,
        DateTime.parse('2026-12-29T12:00:00Z'),
      );

      final invalid = FakeTransport((request) async {
        if (request.path == 'auth/login') return _loginResponse();
        throw StateError('不应发起请求：${request.path}');
      });
      final signedIn = await _signedInRepo(invalid);
      await expectLater(signedIn.blocks(page: 0), throwsArgumentError);
      expect(
        invalid.requests.where((r) => r.path.startsWith('community/')),
        isEmpty,
      );
    });
  });

  group('CommunityRepository 写操作', () {
    test('favorite/unfavorite 幂等切换：POST 带空体、DELETE 无体', () async {
      final fake = FakeTransport((request) async {
        if (request.path == 'auth/login') return _loginResponse();
        expect(request.path, 'community/posts/2/favorite');
        expect(request.bearer, 'access-1');
        if (request.method == 'POST') {
          expect(request.body, <String, dynamic>{});
          return envelope({'favorited': true, 'favorite_count': 4});
        }
        if (request.method == 'DELETE') {
          expect(request.body, isNull);
          return envelope({'favorited': false, 'favorite_count': 3});
        }
        throw StateError('unexpected ${request.method}');
      });
      final repo = await _signedInRepo(fake);
      final favorited = await repo.favorite(2);
      expect(favorited.favorited, isTrue);
      expect(favorited.favoriteCount, 4);
      final unfavorited = await repo.unfavorite(2);
      expect(unfavorited.favorited, isFalse);
      expect(unfavorited.favoriteCount, 3);
      expect(fake.requests.map((r) => r.method).toList(), [
        'POST',
        'POST',
        'DELETE',
      ]);

      final invalid = FakeTransport((request) async {
        if (request.path == 'auth/login') return _loginResponse();
        throw StateError('不应发起请求：${request.path}');
      });
      final signedIn = await _signedInRepo(invalid);
      await expectLater(signedIn.favorite(0), throwsArgumentError);
      await expectLater(signedIn.unfavorite(-1), throwsArgumentError);
      expect(
        invalid.requests.where((r) => r.path.startsWith('community/')),
        isEmpty,
      );
    });

    test('follow/unfollow 调用 users/{id}/follow 并解析 followers_count', () async {
      final fake = FakeTransport((request) async {
        if (request.path == 'auth/login') return _loginResponse();
        // 必须复用既有关注接口，而不是 /community/users/{id}/follow。
        expect(request.path, 'users/5/follow');
        expect(request.bearer, 'access-1');
        if (request.method == 'POST') {
          expect(request.body, <String, dynamic>{});
          return envelope({'following': true, 'followers_count': 8});
        }
        if (request.method == 'DELETE') {
          expect(request.body, isNull);
          return envelope({'following': false, 'followers_count': 7});
        }
        throw StateError('unexpected ${request.method}');
      });
      final repo = await _signedInRepo(fake);
      final followed = await repo.follow(5);
      expect(followed.following, isTrue);
      expect(followed.followersCount, 8);
      final unfollowed = await repo.unfollow(5);
      expect(unfollowed.following, isFalse);
      expect(unfollowed.followersCount, 7);
      expect(fake.requests.map((r) => r.path).toList(), [
        'auth/login',
        'users/5/follow',
        'users/5/follow',
      ]);
      expect(fake.requests.map((r) => r.method).toList(), [
        'POST',
        'POST',
        'DELETE',
      ]);

      final invalid = FakeTransport((request) async {
        if (request.path == 'auth/login') return _loginResponse();
        throw StateError('不应发起请求：${request.path}');
      });
      final signedIn = await _signedInRepo(invalid);
      await expectLater(signedIn.follow(0), throwsArgumentError);
      await expectLater(signedIn.unfollow(-3), throwsArgumentError);
      expect(invalid.requests.length, 1);
    });

    test('block/unblock 调用 community/users/{id}/block 并解析 blocked', () async {
      final fake = FakeTransport((request) async {
        if (request.path == 'auth/login') return _loginResponse();
        expect(request.path, 'community/users/5/block');
        expect(request.bearer, 'access-1');
        if (request.method == 'POST') {
          expect(request.body, <String, dynamic>{});
          return envelope({'blocked': true});
        }
        if (request.method == 'DELETE') {
          expect(request.body, isNull);
          return envelope({'blocked': false});
        }
        throw StateError('unexpected ${request.method}');
      });
      final repo = await _signedInRepo(fake);
      expect((await repo.block(5)).blocked, isTrue);
      expect((await repo.unblock(5)).blocked, isFalse);

      final invalid = FakeTransport((request) async {
        if (request.path == 'auth/login') return _loginResponse();
        throw StateError('不应发起请求：${request.path}');
      });
      final signedIn = await _signedInRepo(invalid);
      await expectLater(signedIn.block(0), throwsArgumentError);
      await expectLater(signedIn.unblock(-1), throwsArgumentError);
      expect(invalid.requests.length, 1);
    });

    test('服务端业务错误原样透传（403 / 422 / 404）', () async {
      final fake = FakeTransport((request) async {
        if (request.path == 'auth/login') return _loginResponse();
        if (request.path == 'users/9/follow') {
          throw apiFailure(403, '无法与对方互动');
        }
        if (request.path == 'community/users/9/block') {
          throw apiFailure(422, '不能拉黑自己');
        }
        if (request.path == 'community/posts/2/favorite') {
          throw apiFailure(404, '帖子不存在');
        }
        if (request.path == 'community/posts/2/comments') {
          throw apiFailure(404, '评论不存在');
        }
        throw StateError('unexpected ${request.path}');
      });
      final repo = await _signedInRepo(fake);
      await expectLater(
        repo.follow(9),
        throwsA(
          isA<ApiException>()
              .having((e) => e.status, 'status', 403)
              .having((e) => e.message, 'message', '无法与对方互动'),
        ),
      );
      await expectLater(
        repo.block(9),
        throwsA(
          isA<ApiException>()
              .having((e) => e.status, 'status', 422)
              .having((e) => e.message, 'message', '不能拉黑自己'),
        ),
      );
      await expectLater(
        repo.favorite(2),
        throwsA(
          isA<ApiException>()
              .having((e) => e.status, 'status', 404)
              .having((e) => e.message, 'message', '帖子不存在'),
        ),
      );
      await expectLater(
        repo.comment(2, '回复', parentId: 99),
        throwsA(
          isA<ApiException>()
              .having((e) => e.status, 'status', 404)
              .having((e) => e.message, 'message', '评论不存在'),
        ),
      );
    });
  });

  group('CommunityRepository createPost', () {
    test('无文件走 JSON：默认图文、正文 trim、无标题不传 title 键', () async {
      final fake = FakeTransport((request) async {
        if (request.path == 'auth/login') return _loginResponse();
        expect(request.method, 'POST');
        expect(request.path, 'community/posts');
        expect(request.form, isNull);
        expect(request.body, {
          'post_type': 'IMAGE_POST',
          'body': '纯文字动态',
          'topics': <String>[],
          'creators': <Map<String, dynamic>>[],
        });
        expect(request.bearer, 'access-1');
        return envelope(_legacyPostJson(id: 30, body: '纯文字动态', isMine: true));
      });
      final repo = await _signedInRepo(fake);
      final created = await repo.createPost(body: '  纯文字动态  ');
      expect(created.id, 30);
      expect(created.body, '纯文字动态');
      expect(created.isMine, isTrue);
      expect(fake.requests.where((r) => r.path == 'community/posts').length, 1);
    });

    test('无文件 JSON：作品展示标题必填，话题去重、创作者去重并按契约字段发送', () async {
      final fake = FakeTransport((request) async {
        if (request.path == 'auth/login') return _loginResponse();
        expect(request.method, 'POST');
        expect(request.path, 'community/posts');
        expect(request.form, isNull);
        expect(request.body, {
          'post_type': 'WORK_SHOWCASE',
          'title': '夜色里的少女',
          'body': '正文',
          'topics': ['夜景', '人像'],
          'creators': [
            {'creator_id': 1, 'relation_type': 'photographer'},
            {'creator_id': 2, 'relation_type': 'makeup_artist'},
          ],
        });
        expect(request.bearer, 'access-1');
        return envelope({
          ..._legacyPostJson(id: 31, body: '正文', isMine: true),
          'post_type': 'WORK_SHOWCASE',
          'title': '夜色里的少女',
        });
      });
      final repo = await _signedInRepo(fake);
      final created = await repo.createPost(
        postType: workShowcase,
        title: '  夜色里的少女  ',
        body: '  正文  ',
        topics: const [' #夜景 ', '人像', '夜景'],
        creators: const [
          CommunityCreatorInput(creatorId: 1, relationType: 'photographer'),
          CommunityCreatorInput(creatorId: 1, relationType: 'photographer'),
          CommunityCreatorInput(creatorId: 2, relationType: 'makeup_artist'),
        ],
      );
      expect(created.id, 31);
      expect(created.postType, workShowcase);
      expect(created.title, '夜色里的少女');
    });

    test('多图走 multipart：字段顺序、images[] 可重复、图片类型与文件名', () async {
      final fake = FakeTransport((request) async {
        if (request.path == 'auth/login') return _loginResponse();
        expect(request.method, 'POST');
        expect(request.path, 'community/posts');
        expect(request.body, isNull);
        expect(request.bearer, 'access-1');
        final form = request.form;
        expect(form, isNotNull);
        expect(form!.file, isNull);
        expect(form.fields, {
          'post_type': 'IMAGE_POST',
          'title': '夜色',
          'body': '正文',
          'topics': '["夜景"]',
          'creators': '[{"creator_id":1,"relation_type":"photographer"}]',
        });
        expect(form.fields.keys.toList(), [
          'post_type',
          'title',
          'body',
          'topics',
          'creators',
        ]);
        expect(form.files.length, 2);
        final first = form.files[0];
        expect(first.field, 'images[]');
        expect(first.filename, 'image_1.jpg');
        expect(first.contentType, 'image/jpeg');
        expect(first.bytes, _jpeg);
        final second = form.files[1];
        expect(second.field, 'images[]');
        expect(second.filename, 'image_2.png');
        expect(second.contentType, 'image/png');
        expect(second.bytes, _png);
        return envelope(_legacyPostJson(id: 40, body: '正文', isMine: true));
      });
      final repo = await _signedInRepo(fake);
      final created = await repo.createPost(
        title: ' 夜色 ',
        body: ' 正文 ',
        topics: const ['#夜景'],
        creators: const [
          CommunityCreatorInput(creatorId: 1, relationType: 'photographer'),
        ],
        images: [_jpeg, _png],
      );
      expect(created.id, 40);

      final form = fake.requests
          .firstWhere((r) => r.path == 'community/posts')
          .form!;
      final built = form.build();
      final boundary = built.contentType.split('boundary=').last;
      final text = utf8.decode(built.bytes, allowMalformed: true);
      // 字段按契约顺序出现在文件之前。
      final positions = [
        'name="post_type"',
        'name="title"',
        'name="body"',
        'name="topics"',
        'name="creators"',
        'name="images[]"; filename="image_1.jpg"',
        'name="images[]"; filename="image_2.png"',
      ].map(text.indexOf).toList();
      expect(positions.every((p) => p >= 0), isTrue, reason: '缺少 multipart 片段');
      for (var i = 0; i < positions.length - 1; i++) {
        expect(
          positions[i],
          lessThan(positions[i + 1]),
          reason: '${i + 1} 段顺序错误',
        );
      }
      expect(text.split('name="images[]"').length - 1, 2);
      expect(text, contains('Content-Type: image/png'));
      expect(text, contains('Content-Type: image/jpeg'));
      expect(text.endsWith('--$boundary--\r\n'), isTrue);
      expect(text, isNot(contains('name="video"')));
      expect(text, isNot(contains('name="cover"')));
    });

    test('9 张图达到上限时按顺序发送 image_1..image_9', () async {
      final fake = FakeTransport((request) async {
        if (request.path == 'auth/login') return _loginResponse();
        final form = request.form!;
        expect(form.files.length, maxPostImages);
        expect(form.files.map((f) => f.filename).toList(), [
          for (var i = 1; i <= 9; i++) 'image_$i.jpg',
        ]);
        expect(form.files.every((f) => f.field == 'images[]'), isTrue);
        expect(form.files.every((f) => f.contentType == 'image/jpeg'), isTrue);
        return envelope(_legacyPostJson(id: 41, body: '九图', isMine: true));
      });
      final repo = await _signedInRepo(fake);
      final created = await repo.createPost(
        body: '九图',
        images: List.filled(maxPostImages, _jpeg),
      );
      expect(created.id, 41);
    });

    test('视频走 multipart：video + cover 文件、duration_seconds 与字段', () async {
      final fake = FakeTransport((request) async {
        if (request.path == 'auth/login') return _loginResponse();
        expect(request.method, 'POST');
        expect(request.path, 'community/posts');
        expect(request.bearer, 'access-1');
        final form = request.form!;
        expect(form.file, isNull);
        expect(form.fields, {
          'post_type': 'VIDEO_POST',
          'title': '',
          'body': '视频正文',
          'topics': '["夜景"]',
          'creators': '[]',
          'duration_seconds': '12',
        });
        expect(form.fields.keys.toList(), [
          'post_type',
          'title',
          'body',
          'topics',
          'creators',
          'duration_seconds',
        ]);
        expect(form.files.length, 2);
        final video = form.files[0];
        expect(video.field, 'video');
        expect(video.filename, 'clip.mov');
        expect(video.contentType, 'video/quicktime');
        expect(video.bytes, _video);
        final cover = form.files[1];
        expect(cover.field, 'cover');
        expect(cover.filename, 'cover.jpg');
        expect(cover.contentType, 'image/jpeg');
        expect(cover.bytes, _jpeg);
        return envelope({
          ..._legacyPostJson(id: 42, body: '视频正文', isMine: true, image: null),
          'post_type': 'VIDEO_POST',
        });
      });
      final repo = await _signedInRepo(fake);
      final created = await repo.createPost(
        postType: videoPost,
        body: ' 视频正文 ',
        topics: const ['夜景'],
        video: _video,
        videoFilename: 'clip.mov',
        videoDurationSeconds: 12,
        cover: _jpeg,
      );
      expect(created.id, 42);
      expect(created.postType, videoPost);
      expect(created.isVideo, isTrue);

      final form = fake.requests
          .firstWhere((r) => r.path == 'community/posts')
          .form!;
      final text = _formText(form);
      final videoAt = text.indexOf('name="video"; filename="clip.mov"');
      final coverAt = text.indexOf('name="cover"; filename="cover.jpg"');
      expect(videoAt, greaterThan(text.indexOf('name="duration_seconds"')));
      expect(coverAt, greaterThan(videoAt));
      expect(text, contains('Content-Type: video/quicktime'));
      expect(text, contains('Content-Type: image/jpeg'));
      expect(text, isNot(contains('name="images[]"')));
    });

    test('视频缺省参数：默认 video.mp4 / 不传 duration_seconds / PNG 封面', () async {
      final fake = FakeTransport((request) async {
        if (request.path == 'auth/login') return _loginResponse();
        final form = request.form!;
        expect(form.fields.keys.toList(), [
          'post_type',
          'title',
          'body',
          'topics',
          'creators',
        ]);
        expect(form.fields['post_type'], 'VIDEO_POST');
        expect(form.fields['title'], '');
        expect(form.files.length, 1);
        expect(form.files.single.field, 'video');
        expect(form.files.single.filename, 'video.mp4');
        expect(form.files.single.contentType, 'video/mp4');
        return envelope(_legacyPostJson(id: 43, body: '视频', isMine: true));
      });
      final repo = await _signedInRepo(fake);
      await repo.createPost(
        postType: videoPost,
        body: '视频',
        video: _video,
        videoFilename: '   ',
      );
      expect(fake.requests.where((r) => r.path == 'community/posts').length, 1);

      final withPngCover = FakeTransport((request) async {
        if (request.path == 'auth/login') return _loginResponse();
        final form = request.form!;
        expect(form.fields['duration_seconds'], '0');
        expect(form.files.length, 2);
        expect(form.files[0].filename, '片段 1.MP4');
        expect(form.files[0].contentType, 'video/mp4');
        expect(form.files[1].field, 'cover');
        expect(form.files[1].filename, 'cover.png');
        expect(form.files[1].contentType, 'image/png');
        return envelope(_legacyPostJson(id: 44, isMine: true));
      });
      final repo2 = await _signedInRepo(withPngCover);
      await repo2.createPost(
        postType: videoPost,
        body: '视频',
        video: _video,
        videoFilename: '/tmp/片段 1.MP4',
        videoDurationSeconds: 0,
        cover: _png,
      );
    });

    test('非视频帖忽略 cover、忽略 duration_seconds 字段；图文与视频不得混传', () async {
      final fake = FakeTransport((request) async {
        if (request.path == 'auth/login') return _loginResponse();
        final form = request.form!;
        expect(form.fields, {
          'post_type': 'IMAGE_POST',
          'title': '',
          'body': '图文',
          'topics': '[]',
          'creators': '[]',
        });
        expect(form.files.length, 1);
        expect(form.files.single.field, 'images[]');
        expect(form.files.single.filename, 'image_1.jpg');
        return envelope(_legacyPostJson(id: 45, body: '图文', isMine: true));
      });
      final repo = await _signedInRepo(fake);
      await repo.createPost(
        body: '图文',
        images: [_jpeg],
        cover: _jpeg,
        videoDurationSeconds: 10,
      );
      final form = fake.requests
          .firstWhere((r) => r.path == 'community/posts')
          .form!;
      expect(form.files.any((f) => f.field == 'cover'), isFalse);
      expect(form.fields.containsKey('duration_seconds'), isFalse);

      final invalid = FakeTransport((request) async {
        if (request.path == 'auth/login') return _loginResponse();
        throw StateError('不应发起请求：${request.path}');
      });
      final signedIn = await _signedInRepo(invalid);
      // 图文带 video：422 语义，客户端前置拒绝。
      await expectLater(
        signedIn.createPost(
          body: '正文',
          video: _video,
          videoFilename: 'clip.mp4',
        ),
        throwsArgumentError,
      );
      // 视频帖带 images。
      await expectLater(
        signedIn.createPost(
          postType: videoPost,
          body: '视频',
          images: [_jpeg],
          video: _video,
          videoFilename: 'clip.mp4',
        ),
        throwsArgumentError,
      );
      expect(
        invalid.requests.where((r) => r.path.startsWith('community/')),
        isEmpty,
      );
    });

    test('createPost 参数校验：类型/正文/标题/话题/创作者/图片/视频/封面/时长', () async {
      final fake = FakeTransport((request) async {
        if (request.path == 'auth/login') return _loginResponse();
        throw StateError('不应发起请求：${request.path}');
      });
      final repo = await _signedInRepo(fake);
      final bigVideo = Uint8List(maxVideoBytes + 1);
      final bigImage = Uint8List(2 * 1024 * 1024 + 1);

      Future<void> rejects(Future<Object?> Function() call, String reason) =>
          expectLater(call(), throwsArgumentError, reason: reason);

      await rejects(
        () => repo.createPost(postType: 'video_post', body: '正文'),
        '非法 post_type',
      );
      await rejects(() => repo.createPost(body: ''), '空正文');
      await rejects(() => repo.createPost(body: '   '), '空白正文');
      await rejects(() => repo.createPost(body: 'a' * 2001), '正文超 2000');
      await rejects(() => repo.createPost(body: '😀' * 2001), '正文按码点超限');
      await rejects(
        () => repo.createPost(body: '正文', title: 'a' * 151),
        '标题超 150',
      );
      await rejects(
        () => repo.createPost(body: '正文', title: '😀' * 151),
        '标题按码点超限',
      );
      await rejects(
        () => repo.createPost(postType: workShowcase, body: '正文'),
        '作品展示缺标题',
      );
      await rejects(
        () => repo.createPost(postType: workShowcase, body: '正文', title: '   '),
        '作品展示空白标题',
      );
      await rejects(
        () => repo.createPost(
          body: '正文',
          topics: const ['a', 'b', 'c', 'd', 'e', 'f'],
        ),
        '话题超 5 个',
      );
      await rejects(
        () => repo.createPost(body: '正文', topics: ['a' * 21]),
        '话题名超 20',
      );
      await rejects(
        () => repo.createPost(body: '正文', topics: const ['']),
        '空话题',
      );
      await rejects(
        () => repo.createPost(
          body: '正文',
          creators: [
            for (var i = 1; i <= 6; i++)
              CommunityCreatorInput(creatorId: i, relationType: 'photographer'),
          ],
        ),
        '创作者超 5 个',
      );
      await rejects(
        () => repo.createPost(
          body: '正文',
          creators: const [
            CommunityCreatorInput(creatorId: 0, relationType: 'photographer'),
          ],
        ),
        '创作者 id 非正',
      );
      await rejects(
        () => repo.createPost(
          body: '正文',
          creators: const [
            CommunityCreatorInput(creatorId: 1, relationType: 'model'),
          ],
        ),
        '非法关联类型',
      );
      await rejects(
        () => repo.createPost(
          body: '正文',
          creators: const [
            CommunityCreatorInput(creatorId: 1, relationType: ''),
          ],
        ),
        '空关联类型',
      );
      await rejects(
        () => repo.createPost(
          body: '正文',
          images: List.filled(maxPostImages + 1, _jpeg),
        ),
        '图片超 9 张',
      );
      await rejects(
        () => repo.createPost(body: '正文', images: [bigImage]),
        '单图超 2MB',
      );
      await rejects(
        () => repo.createPost(body: '正文', images: [Uint8List(0)]),
        '空图片',
      );
      await rejects(
        () => repo.createPost(postType: videoPost, body: '视频'),
        '视频帖缺视频',
      );
      await rejects(
        () => repo.createPost(
          postType: videoPost,
          body: '视频',
          video: Uint8List(0),
        ),
        '空视频',
      );
      await rejects(
        () => repo.createPost(postType: videoPost, body: '视频', video: bigVideo),
        '视频超 20MB',
      );
      await rejects(
        () => repo.createPost(
          postType: videoPost,
          body: '视频',
          video: _video,
          videoFilename: 'clip.avi',
        ),
        '不支持的视频扩展名',
      );
      await rejects(
        () => repo.createPost(
          postType: videoPost,
          body: '视频',
          video: _video,
          videoDurationSeconds: -1,
        ),
        '负时长',
      );
      await rejects(
        () => repo.createPost(
          postType: videoPost,
          body: '视频',
          video: _video,
          videoDurationSeconds: maxVideoDurationSeconds + 1,
        ),
        '时长超 3600',
      );
      await rejects(
        () => repo.createPost(
          postType: videoPost,
          body: '视频',
          video: _video,
          cover: bigImage,
        ),
        '封面超 2MB',
      );
      await rejects(
        () => repo.createPost(
          postType: videoPost,
          body: '视频',
          video: _video,
          cover: Uint8List(0),
        ),
        '空封面',
      );
      expect(
        fake.requests.where((r) => r.path.startsWith('community/')),
        isEmpty,
        reason: '校验失败时不应发起发布请求',
      );
    });
  });

  group('CommunityRepository updatePost 与 setCreators', () {
    test('updatePost 只传 body：PUT JSON 不发送其他键', () async {
      final fake = FakeTransport((request) async {
        if (request.path == 'auth/login') return _loginResponse();
        expect(request.method, 'PUT');
        expect(request.path, 'community/posts/12');
        expect(request.query, isNull);
        expect(request.form, isNull);
        expect(request.bearer, 'access-1');
        expect(request.body, {'body': '新正文'});
        return envelope(_legacyPostJson(id: 12, body: '新正文', isMine: true));
      });
      final repo = await _signedInRepo(fake);
      final updated = await repo.updatePost(12, body: ' 新正文 ');
      expect(updated.id, 12);
      expect(updated.body, '新正文');
      expect(
        fake.requests.where((r) => r.path == 'community/posts/12').length,
        1,
      );
    });

    test('updatePost 完整字段：类型/标题/话题/创作者，空数组表示清空', () async {
      final fake = FakeTransport((request) async {
        if (request.path == 'auth/login') return _loginResponse();
        expect(request.method, 'PUT');
        expect(request.path, 'community/posts/12');
        expect(request.bearer, 'access-1');
        if (request.body!['body'] == '新正文') {
          expect(request.body, {
            'post_type': 'SERVICE_UPDATE',
            'title': '新标题',
            'body': '新正文',
            'topics': ['夜景'],
            'creators': [
              {'creator_id': 3, 'relation_type': 'wig_stylist'},
            ],
          });
          return envelope({
            ..._legacyPostJson(id: 12, body: '新正文', isMine: true),
            'post_type': 'SERVICE_UPDATE',
            'title': '新标题',
          });
        }
        expect(request.body, {
          'body': '清空',
          'topics': <String>[],
          'creators': <Map<String, dynamic>>[],
        });
        return envelope({
          ..._legacyPostJson(id: 12, body: '清空', isMine: true),
          'title': null,
        });
      });
      final repo = await _signedInRepo(fake);
      final updated = await repo.updatePost(
        12,
        postType: serviceUpdate,
        title: ' 新标题 ',
        body: ' 新正文 ',
        topics: const ['#夜景'],
        creators: const [
          CommunityCreatorInput(creatorId: 3, relationType: 'wig_stylist'),
          CommunityCreatorInput(creatorId: 3, relationType: 'wig_stylist'),
        ],
      );
      expect(updated.postType, serviceUpdate);
      expect(updated.title, '新标题');

      final cleared = await repo.updatePost(
        12,
        body: '清空',
        topics: const [],
        creators: const [],
      );
      expect(cleared.title, isNull);
      expect(cleared.body, '清空');
      expect(
        fake.requests.where((r) => r.path == 'community/posts/12').length,
        2,
      );
    });

    test('updatePost 允许传空标题清除（非作品类型），校验非法参数', () async {
      final fake = FakeTransport((request) async {
        if (request.path == 'auth/login') return _loginResponse();
        expect(request.method, 'PUT');
        expect(request.body, {'title': '', 'body': '正文'});
        return envelope(_legacyPostJson(id: 12, body: '正文', isMine: true));
      });
      final repo = await _signedInRepo(fake);
      final updated = await repo.updatePost(12, title: '   ', body: '正文');
      expect(updated.title, isNull);

      Future<void> rejects(Future<Object?> Function() call, String reason) =>
          expectLater(call(), throwsArgumentError, reason: reason);
      await rejects(() => repo.updatePost(0, body: '正文'), 'post id 非正');
      await rejects(
        () => repo.updatePost(12, postType: 'bad', body: '正文'),
        '非法 post_type',
      );
      await rejects(() => repo.updatePost(12, body: ''), '空正文');
      await rejects(() => repo.updatePost(12, body: 'a' * 2001), '正文超长');
      await rejects(
        () => repo.updatePost(12, body: '正文', title: 'a' * 151),
        '标题超长',
      );
      await rejects(
        () => repo.updatePost(
          12,
          postType: workShowcase,
          title: '   ',
          body: '正文',
        ),
        '作品展示清空标题',
      );
      await rejects(
        () => repo.updatePost(
          12,
          body: '正文',
          topics: const ['a', 'b', 'c', 'd', 'e', 'f'],
        ),
        '话题超 5',
      );
      await rejects(
        () => repo.updatePost(12, body: '正文', topics: ['a' * 21]),
        '话题名超限',
      );
      await rejects(
        () => repo.updatePost(12, body: '正文', topics: const ['']),
        '空话题',
      );
      await rejects(
        () => repo.updatePost(
          12,
          body: '正文',
          creators: const [
            CommunityCreatorInput(creatorId: 0, relationType: 'photographer'),
          ],
        ),
        '创作者 id 非正',
      );
      await rejects(
        () => repo.updatePost(
          12,
          body: '正文',
          creators: const [
            CommunityCreatorInput(creatorId: 1, relationType: 'bad'),
          ],
        ),
        '非法关联类型',
      );
      await rejects(
        () => repo.updatePost(
          12,
          body: '正文',
          creators: [
            for (var i = 1; i <= 6; i++)
              CommunityCreatorInput(creatorId: i, relationType: 'photographer'),
          ],
        ),
        '创作者超 5',
      );
      expect(
        fake.requests.where((r) => r.path == 'community/posts/12').length,
        1,
      );
    });

    test('setCreators 走 POST creators 并解析返回的 creators', () async {
      final fake = FakeTransport((request) async {
        if (request.path == 'auth/login') return _loginResponse();
        expect(request.method, 'POST');
        expect(request.path, 'community/posts/2/creators');
        expect(request.query, isNull);
        expect(request.bearer, 'access-1');
        expect(request.body, {
          'relations': [
            {'creator_id': 3, 'relation_type': 'wig_stylist'},
            {'creator_id': 4, 'relation_type': 'photographer'},
          ],
        });
        return envelope({
          'creators': [
            {
              'creator_id': 3,
              'relation_type': 'wig_stylist',
              'display_name': '毛娘小A',
              'creator_type': 'wig_stylist',
              'user_id': 6,
            },
            {
              'creator_id': 4,
              'relation_type': 'photographer',
              'display_name': '影',
              'creator_type': 'photographer',
              'user_id': 5,
            },
          ],
        });
      });
      final repo = await _signedInRepo(fake);
      final creators = await repo.setCreators(2, const [
        CommunityCreatorInput(creatorId: 3, relationType: 'wig_stylist'),
        CommunityCreatorInput(creatorId: 3, relationType: 'wig_stylist'),
        CommunityCreatorInput(creatorId: 4, relationType: 'photographer'),
      ]);
      expect(creators.length, 2);
      expect(creators.first.creatorId, 3);
      expect(creators.first.displayName, '毛娘小A');
      expect(creators.first.userId, 6);
      expect(creators.last.relationType, 'photographer');

      final emptyFake = FakeTransport((request) async {
        if (request.path == 'auth/login') return _loginResponse();
        expect(request.body, {'relations': <Map<String, dynamic>>[]});
        return envelope({'creators': <Object?>[]});
      });
      final emptyRepo = await _signedInRepo(emptyFake);
      expect(await emptyRepo.setCreators(2, const []), isEmpty);

      final invalid = FakeTransport((request) async {
        if (request.path == 'auth/login') return _loginResponse();
        throw StateError('不应发起请求：${request.path}');
      });
      final signedIn = await _signedInRepo(invalid);
      await expectLater(signedIn.setCreators(0, const []), throwsArgumentError);
      await expectLater(
        signedIn.setCreators(2, [
          for (var i = 1; i <= 6; i++)
            CommunityCreatorInput(creatorId: i, relationType: 'photographer'),
        ]),
        throwsArgumentError,
      );
      await expectLater(
        signedIn.setCreators(2, const [
          CommunityCreatorInput(creatorId: 1, relationType: 'bad'),
        ]),
        throwsArgumentError,
      );
      expect(
        invalid.requests.where((r) => r.path.startsWith('community/')),
        isEmpty,
      );
    });
  });

  group('CommunityRepository 评论与举报', () {
    test('comment 带 parentId 发送 parent_id 并解析回复字段', () async {
      final fake = FakeTransport((request) async {
        if (request.path == 'auth/login') return _loginResponse();
        expect(request.method, 'POST');
        expect(request.path, 'community/posts/2/comments');
        expect(request.bearer, 'access-1');
        if (request.body!['body'] == '同感') {
          expect(request.body, {'body': '同感', 'parent_id': 9});
          return envelope(
            _commentJson(
              id: 32,
              body: '同感',
              parentId: 9,
              replyTo: {'id': 3, 'nickname': '阿光'},
              isMine: true,
              canDelete: true,
            ),
          );
        }
        // 旧调用方式（无 parentId）不发送 parent_id 键。
        expect(request.body, {'body': '根评论'});
        return envelope(_commentJson(id: 33, body: '根评论', isMine: true));
      });
      final repo = await _signedInRepo(fake);
      final reply = await repo.comment(2, ' 同感 ', parentId: 9);
      expect(reply.id, 32);
      expect(reply.body, '同感');
      expect(reply.parentId, 9);
      expect(reply.isReply, isTrue);
      expect(reply.replyTo!.id, 3);
      expect(reply.replyTo!.nickname, '阿光');
      expect(reply.isMine, isTrue);
      expect(reply.canDelete, isTrue);

      final root = await repo.comment(2, '根评论');
      expect(root.id, 33);
      expect(root.parentId, isNull);
      expect(root.replyTo, isNull);
      expect(root.isReply, isFalse);
    });

    test('comment 校验 parentId / postId / 正文，非法时不发请求', () async {
      final fake = FakeTransport((request) async {
        if (request.path == 'auth/login') return _loginResponse();
        throw StateError('不应发起请求：${request.path}');
      });
      final repo = await _signedInRepo(fake);
      await expectLater(
        repo.comment(2, '回复', parentId: 0),
        throwsArgumentError,
      );
      await expectLater(
        repo.comment(2, '回复', parentId: -5),
        throwsArgumentError,
      );
      await expectLater(
        repo.comment(0, '回复', parentId: 9),
        throwsArgumentError,
      );
      await expectLater(
        repo.comment(2, '  ', parentId: 9),
        throwsArgumentError,
      );
      await expectLater(
        repo.comment(2, 'a' * 1001, parentId: 9),
        throwsArgumentError,
      );
      expect(
        fake.requests.where((r) => r.path.startsWith('community/')),
        isEmpty,
      );
    });

    test('deleteComment 解析 removed_ids 并容错', () async {
      final fake = FakeTransport((request) async {
        if (request.path == 'auth/login') return _loginResponse();
        expect(request.method, 'DELETE');
        expect(request.path, 'community/comments/31');
        expect(request.body, isNull);
        expect(request.bearer, 'access-1');
        return envelope({
          'id': 31,
          'deleted': true,
          'comment_count': 0,
          'removed_ids': [31, '32', 32, 'bad', 0, -1],
        });
      });
      final repo = await _signedInRepo(fake);
      final deletion = await repo.deleteComment(31);
      expect(deletion.id, 31);
      expect(deletion.commentCount, 0);
      expect(deletion.removedIds, [31, 32]);
    });

    test('deleteComment 旧响应缺 removed_ids 时回退为被删评论 id', () async {
      final fake = FakeTransport((request) async {
        if (request.path == 'auth/login') return _loginResponse();
        expect(request.method, 'DELETE');
        expect(request.path, 'community/comments/31');
        return envelope({'id': 31, 'comment_count': 2});
      });
      final repo = await _signedInRepo(fake);
      final deletion = await repo.deleteComment(31);
      expect(deletion.id, 31);
      expect(deletion.commentCount, 2);
      expect(deletion.removedIds, [31]);

      final invalid = FakeTransport((request) async {
        if (request.path == 'auth/login') return _loginResponse();
        throw StateError('不应发起请求：${request.path}');
      });
      final signedIn = await _signedInRepo(invalid);
      await expectLater(signedIn.deleteComment(0), throwsArgumentError);
      expect(
        invalid.requests.where((r) => r.path.startsWith('community/')),
        isEmpty,
      );
    });

    test('report 可选 category：默认不传、copyright 原样发送、空白忽略', () async {
      final fake = FakeTransport((request) async {
        if (request.path == 'auth/login') return _loginResponse();
        expect(request.method, 'POST');
        expect(request.path, 'community/reports');
        expect(request.bearer, 'access-1');
        return envelope({
          'id': 77,
          'target_type': 'post',
          'target_id': 2,
          'post_id': 2,
          'status': 'open',
          'created_at': '2026-12-29T13:00:00Z',
        });
      });
      final repo = await _signedInRepo(fake);
      await repo.report(targetType: 'post', targetId: 2, reason: '广告引流');
      await repo.report(
        targetType: 'post',
        targetId: 2,
        reason: '  侵权内容  ',
        category: ' copyright ',
      );
      await repo.report(
        targetType: 'post',
        targetId: 2,
        reason: '重复举报',
        category: '   ',
      );
      final reports = fake.requests
          .where((r) => r.path == 'community/reports')
          .toList();
      expect(reports.length, 3);
      expect(reports[0].body, {
        'target_type': 'post',
        'target_id': 2,
        'reason': '广告引流',
      });
      expect(reports[1].body, {
        'target_type': 'post',
        'target_id': 2,
        'reason': '侵权内容',
        'category': 'copyright',
      });
      expect(reports[2].body, {
        'target_type': 'post',
        'target_id': 2,
        'reason': '重复举报',
      });
    });

    test('CommunityReportReceipt 解析举报类别（缺省 general，兼容旧响应）', () {
      final copyright = CommunityReportReceipt.fromJson(const {
        'id': 78,
        'target_type': 'post',
        'target_id': 2,
        'post_id': 2,
        'status': 'open',
        'category': 'copyright',
        'created_at': '2026-12-29T13:00:00Z',
      });
      expect(copyright.category, 'copyright');
      expect(CommunityReportReceipt.fromJson(const {'id': 1}).category, 'general');
    });
  });

  group('AuthRepository 多文件上传与 401 重放', () {
    test('createPost 视频上传遇 401：刷新后复用同一份 multipart 表单与文件字节', () async {
      final cover = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xD9, 1, 2]);
      var refreshCalls = 0;
      final fake = FakeTransport((request) async {
        if (request.path == 'auth/login') return _loginResponse();
        if (request.path == 'auth/refresh') {
          refreshCalls++;
          expect(request.bearer, isNull);
          expect(request.body, {'refresh_token': 'refresh-1'});
          return envelope({
            'user': _userJson(),
            'access_token': 'access-2',
            'refresh_token': 'refresh-2',
          });
        }
        if (request.path == 'community/posts') {
          if (request.bearer == 'access-1') {
            throw apiFailure(401, 'token expired');
          }
          expect(request.bearer, 'access-2');
          final form = request.form!;
          expect(form.fields['post_type'], 'VIDEO_POST');
          expect(form.fields['body'], '视频正文');
          expect(form.fields['topics'], '["夜景"]');
          expect(form.fields['creators'], '[]');
          expect(form.fields['duration_seconds'], '5');
          expect(form.files.length, 2);
          expect(form.files[0].field, 'video');
          expect(form.files[0].filename, 'clip.mp4');
          expect(form.files[0].contentType, 'video/mp4');
          expect(form.files[0].bytes, _video);
          expect(form.files[1].field, 'cover');
          expect(form.files[1].bytes, cover);
          return envelope(_legacyPostJson(id: 60, body: '视频正文', isMine: true));
        }
        throw StateError('unexpected ${request.path}');
      });
      final repo = await _signedInRepo(fake);
      final created = await repo.createPost(
        postType: videoPost,
        body: '视频正文',
        topics: const ['夜景'],
        video: _video,
        videoFilename: 'clip.mp4',
        videoDurationSeconds: 5,
        cover: cover,
      );
      expect(created.id, 60);
      expect(refreshCalls, 1);
      final uploads = fake.requests
          .where((r) => r.path == 'community/posts')
          .toList();
      expect(uploads.length, 2);
      expect(uploads[0].bearer, 'access-1');
      expect(uploads[1].bearer, 'access-2');
      // 重放复用同一份表单实例与不可变文件字节，不重新读取来源。
      expect(identical(uploads[0].form, uploads[1].form), isTrue);
      expect(uploads[0].form!.fields, uploads[1].form!.fields);
      expect(uploads[0].form!.files[0].bytes, _video);
      expect(uploads[1].form!.files[0].bytes, _video);
      expect(uploads[1].form!.files[1].bytes, cover);
      expect(uploads[0].form!.files[0].bytes, same(_video));
    });

    test('AuthRepository.upload 直接支持 files 并保留旧 file 字段', () async {
      final fake = FakeTransport((request) async {
        if (request.path == 'auth/login') return _loginResponse();
        expect(request.path, 'community/posts');
        expect(request.bearer, 'access-1');
        final form = request.form!;
        expect(form.fields, {'body': '带图'});
        expect(form.file, isNotNull);
        expect(form.file!.field, 'image');
        expect(form.files.length, 1);
        expect(form.files.single.field, 'images[]');
        return envelope(_legacyPostJson(id: 61, body: '带图', isMine: true));
      });
      final auth = await _signedInAuth(fake);
      final data = await auth.upload(
        'community/posts',
        fields: const {'body': '带图'},
        file: MultipartFile(field: 'image', bytes: _jpeg),
        files: [
          MultipartFile(
            field: 'images[]',
            bytes: _png,
            filename: 'b.png',
            contentType: 'image/png',
          ),
        ],
      );
      expect(data['id'], 61);
      final form = fake.requests.last.form!;
      expect(form.file!.bytes, _jpeg);
      expect(form.files.single.bytes, _png);
      final text = _formText(form);
      expect(
        text.indexOf('name="image"; filename="image.jpg"'),
        lessThan(text.indexOf('name="images[]"; filename="b.png"')),
      );
    });
  });

  group('NativeBridge.pickVideo 与 PickedVideo', () {
    const channel = MethodChannel('coslink/native');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    tearDown(() => messenger.setMockMethodCallHandler(channel, null));

    test('解析原生返回的 path / filename / size_bytes / duration_seconds', () async {
      MethodCall? received;
      messenger.setMockMethodCallHandler(channel, (call) async {
        received = call;
        return <Object?, Object?>{
          'path': '/cache/picked_video_1.mp4',
          'filename': 'clip.mp4',
          'size_bytes': 1234,
          'duration_seconds': 12,
        };
      });
      final picked = await const NativeBridge().pickVideo();
      expect(received!.method, 'pickVideo');
      expect(picked, isNotNull);
      expect(picked!.path, '/cache/picked_video_1.mp4');
      expect(picked.filename, 'clip.mp4');
      expect(picked.sizeBytes, 1234);
      expect(picked.durationSeconds, 12);
    });

    test('取消选择返回 null；duration 可空或为数值', () async {
      messenger.setMockMethodCallHandler(channel, (call) async => null);
      expect(await const NativeBridge().pickVideo(), isNull);

      messenger.setMockMethodCallHandler(channel, (call) async {
        return <Object?, Object?>{
          'path': '/cache/v.mov',
          'filename': 'v.mov',
          'size_bytes': 10,
          'duration_seconds': 3.6,
        };
      });
      final picked = await const NativeBridge().pickVideo();
      expect(picked!.durationSeconds, 3);

      messenger.setMockMethodCallHandler(channel, (call) async {
        return <Object?, Object?>{
          'path': '/cache/v.mp4',
          'size_bytes': 10,
          'duration_seconds': null,
        };
      });
      final noMeta = await const NativeBridge().pickVideo();
      expect(noMeta!.filename, 'v.mp4');
      expect(noMeta.durationSeconds, isNull);
    });

    test('原生错误转为可读 NativeBridgeException（超限/失败/无宿主）', () async {
      messenger.setMockMethodCallHandler(channel, (call) async {
        throw PlatformException(code: 'E_PICK_VIDEO', message: '视频不能超过 20MB');
      });
      await expectLater(
        const NativeBridge().pickVideo(),
        throwsA(
          isA<NativeBridgeException>().having(
            (e) => e.message,
            'message',
            '视频不能超过 20MB',
          ),
        ),
      );

      messenger.setMockMethodCallHandler(channel, (call) async {
        throw PlatformException(code: 'E_PICK_VIDEO');
      });
      await expectLater(
        const NativeBridge().pickVideo(),
        throwsA(
          isA<NativeBridgeException>().having(
            (e) => e.message,
            'message',
            '无法读取视频，请重试',
          ),
        ),
      );

      // 非法返回体（缺少 path）按读取失败处理。
      messenger.setMockMethodCallHandler(channel, (call) async {
        return <Object?, Object?>{'size_bytes': 10};
      });
      await expectLater(
        const NativeBridge().pickVideo(),
        throwsA(isA<NativeBridgeException>()),
      );

      // 无原生宿主（未注册 handler）→ MissingPluginException 被转换。
      messenger.setMockMethodCallHandler(channel, null);
      await expectLater(
        const NativeBridge().pickVideo(),
        throwsA(
          isA<NativeBridgeException>().having(
            (e) => e.message,
            'message',
            '设备没有可用的视频选择器',
          ),
        ),
      );
    });

    test('PickedVideo.fromMap 容错与 readBytes 读取缓存副本', () async {
      final fromMap = PickedVideo.fromMap(const {
        'path': '/cache/a/picked.MP4',
        'size_bytes': 8,
        'duration_seconds': 0,
      });
      expect(fromMap.filename, 'picked.MP4');
      expect(fromMap.durationSeconds, 0);

      final missingName = PickedVideo.fromMap(const {
        'path': '/cache/a/picked.mov',
        'size_bytes': 8,
        'duration_seconds': '7',
      });
      expect(missingName.filename, 'picked.mov');
      expect(missingName.durationSeconds, isNull);

      expect(
        () => PickedVideo.fromMap(const {'path': '', 'size_bytes': 8}),
        throwsA(isA<NativeBridgeException>()),
      );
      expect(
        () => PickedVideo.fromMap(const {
          'path': '/cache/a.mp4',
          'size_bytes': 0,
        }),
        throwsA(isA<NativeBridgeException>()),
      );
      expect(
        () => PickedVideo.fromMap(const {'path': '/cache/a.mp4'}),
        throwsA(isA<NativeBridgeException>()),
      );

      final dir = await Directory.systemTemp.createTemp('coslink_video_test');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/picked_video_test.mp4');
      await file.writeAsBytes([1, 2, 3, 4]);
      final picked = PickedVideo(
        path: file.path,
        filename: 'picked_video_test.mp4',
        sizeBytes: 4,
      );
      expect(await picked.readBytes(), [1, 2, 3, 4]);
    });
  });
}

extension on NotificationItem {
  /// 测试用：把解析后的条目还原为 JSON，验证分页解析路径。
  Map<String, dynamic> toJsonForTest() => {
    'id': id,
    'kind': kind,
    'title': title,
    'body': body,
    'booking_id': bookingId,
    'category': category,
    'actor_id': actorId,
    'target_type': targetType,
    'target_id': targetId,
    'read': read,
    'read_at': readAt,
    'created_at': createdAt,
  };
}
