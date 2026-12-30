import '../utils/format.dart';
import '../utils/json_utils.dart';

const imagePost = 'IMAGE_POST';
const videoPost = 'VIDEO_POST';
const workShowcase = 'WORK_SHOWCASE';
const serviceUpdate = 'SERVICE_UPDATE';
const eventPost = 'EVENT_POST';
const kCommunityPostTypes = [
  imagePost,
  videoPost,
  workShowcase,
  serviceUpdate,
  eventPost,
];
const maxPostTitleLength = 150;
const maxPostImages = 9;
const maxPostTopics = 5;
const maxTopicNameLength = 20;
const maxPostCreators = 5;
const maxVideoBytes = 20 * 1024 * 1024;
const maxVideoDurationSeconds = 3600;

String communityPostTypeLabel(String type) => switch (type) {
  imagePost => '图文',
  videoPost => '视频',
  workShowcase => '作品展示',
  serviceUpdate => '服务动态',
  eventPost => '活动',
  _ => type,
};

String normalizeCommunityTopic(String input) =>
    input.trim().replaceFirst(RegExp(r'^#+'), '').trim();

List<String> validateCommunityTopics(Iterable<String> input) {
  final names = <String>{};
  for (final value in input) {
    final name = normalizeCommunityTopic(value);
    if (name.isEmpty || communityCodePointLength(name) > maxTopicNameLength) {
      throw ArgumentError('话题名称需为 1–$maxTopicNameLength 个字');
    }
    names.add(name);
    if (names.length > maxPostTopics) {
      throw ArgumentError('最多添加 $maxPostTopics 个话题');
    }
  }
  return names.toList(growable: false);
}

List<String> parseCommunityTopics(String input) => validateCommunityTopics(
  input.split(RegExp(r'[\s,，#]+')).where((s) => s.isNotEmpty),
);

/// 动态正文长度上限（Unicode 码点，与 PHP `mb_strlen` 一致）。
const int maxPostLength = 2000;

/// 评论正文长度上限。
const int maxCommentLength = 1000;

/// 举报理由长度上限。
const int maxReportLength = 500;

/// 按 Unicode 码点计数，对齐服务端 `mb_strlen`；用于输入框与仓库校验。
int communityCodePointLength(String text) => codePointLength(text);

/// 审核状态中文标签；未知状态原样返回。
String communityStatusLabel(String status) {
  switch (status) {
    case 'published':
      return '已发布';
    case 'hidden':
      return '已隐藏';
    case 'removed':
      return '已移除';
    default:
      return status;
  }
}

class CommunityAuthor {
  const CommunityAuthor({
    required this.id,
    required this.nickname,
    this.followedByMe = false,
  });

  final int id;
  final String nickname;
  final bool followedByMe;
  CommunityAuthor copyWith({String? nickname, bool? followedByMe}) =>
      CommunityAuthor(
        id: id,
        nickname: nickname ?? this.nickname,
        followedByMe: followedByMe ?? this.followedByMe,
      );

  /// 昵称为空时回退为「用户 {id}」，对齐 Android `displayName`。
  String get displayName {
    final trimmed = nickname.trim();
    return trimmed.isEmpty ? '用户 $id' : trimmed;
  }

  String get initial => initialOf(displayName);

  factory CommunityAuthor.fromJson(Map<String, dynamic> json) {
    return CommunityAuthor(
      id: asInt(json['id']),
      followedByMe: asBool(json['followed_by_me']),
      nickname: asString(json['nickname'], fallback: 'COSLINK 用户'),
    );
  }
}

class CommunityPost {
  const CommunityPost({
    required this.id,
    required this.body,
    required this.image,
    this.postType = imagePost,
    this.title,
    this.media = const [],
    this.topics = const [],
    this.creators = const [],
    this.favoritedByMe = false,
    this.favoriteCount = 0,
    this.reviewStatus = 'approved',
    required this.author,
    required this.status,
    required this.likedByMe,
    required this.likeCount,
    required this.commentCount,
    required this.isMine,
    required this.createdAt,
    required this.updatedAt,
  });

  final int id;
  final String body;
  final String? image;
  final String postType;
  final String? title;
  final List<CommunityMedia> media;
  final List<CommunityTopic> topics;
  final List<CommunityCreatorRef> creators;
  final bool favoritedByMe;
  final int favoriteCount;
  final String reviewStatus;
  bool get isVideo => postType == videoPost;
  CommunityMedia? get videoMedia => media.where((m) => m.isVideo).firstOrNull;
  final CommunityAuthor author;
  final String status;
  final bool likedByMe;
  final int likeCount;
  final int commentCount;
  final bool isMine;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  /// 只有审核通过的动态对他人公开；hidden / removed 仅作者在「我的动态」可见。
  bool get isPublished => status == 'published';

  factory CommunityPost.fromJson(Map<String, dynamic> json) {
    final image = asNullableString(json['image']);
    final media = asJsonList(json['media'])
        .map(CommunityMedia.fromJson)
        .where((m) => m.url.isNotEmpty)
        .toList();
    if (media.isEmpty && image != null) {
      media.add(CommunityMedia(id: 0, type: 'image', url: image));
    }
    var cover = image;
    if (cover == null) {
      for (final item in media) {
        final candidate = item.isVideo ? item.cover : item.url;
        if (candidate != null && candidate.isNotEmpty) {
          cover = candidate;
          break;
        }
      }
    }
    return CommunityPost(
      postType: asNullableString(json['post_type']) ?? imagePost,
      title: asNullableString(json['title']),
      media: media,
      topics: asJsonList(json['topics'])
          .map(CommunityTopic.fromJson)
          .where((topic) => topic.name.trim().isNotEmpty)
          .toList(growable: false),
      creators: asJsonList(json['creators'])
          .map(CommunityCreatorRef.fromJson)
          .where((creator) => creator.creatorId > 0)
          .toList(growable: false),
      favoritedByMe: asBool(json['favorited_by_me']),
      favoriteCount: _countOf(json['favorite_count']),
      reviewStatus: asNullableString(json['review_status']) ?? 'approved',
      id: asInt(json['id']),
      body: asString(json['body']),
      image: cover,
      author: CommunityAuthor.fromJson(asJsonMap(json['author'])),
      status: _statusOf(json['status']),
      likedByMe: asBool(json['liked_by_me']),
      likeCount: _countOf(json['like_count']),
      commentCount: _countOf(json['comment_count']),
      isMine: asBool(json['is_mine']),
      createdAt: _dateTimeOf(json['created_at']),
      updatedAt: _dateTimeOf(json['updated_at']),
    );
  }

  CommunityPost copyWith({
    String? postType,
    String? title,
    String? body,
    CommunityAuthor? author,
    String? status,
    List<CommunityMedia>? media,
    List<CommunityTopic>? topics,
    List<CommunityCreatorRef>? creators,
    bool? favoritedByMe,
    int? favoriteCount,
    String? reviewStatus,
    bool? likedByMe,
    int? likeCount,
    int? commentCount,
  }) {
    return CommunityPost(
      id: id,
      body: body ?? this.body,
      image: image,
      author: author ?? this.author,
      status: status ?? this.status,
      postType: postType ?? this.postType,
      title: title == null ? this.title : asNullableString(title),
      media: media ?? this.media,
      topics: topics ?? this.topics,
      creators: creators ?? this.creators,
      favoritedByMe: favoritedByMe ?? this.favoritedByMe,
      favoriteCount: favoriteCount ?? this.favoriteCount,
      reviewStatus: reviewStatus ?? this.reviewStatus,
      likedByMe: likedByMe ?? this.likedByMe,
      likeCount: likeCount ?? this.likeCount,
      commentCount: commentCount ?? this.commentCount,
      isMine: isMine,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }
}

class CommunityComment {
  const CommunityComment({
    required this.id,
    required this.postId,
    required this.body,
    required this.author,
    required this.status,
    required this.isMine,
    required this.canDelete,
    this.parentId,
    this.replyTo,
    required this.createdAt,
    required this.updatedAt,
  });

  final int id;
  final int postId;
  final String body;
  final CommunityAuthor author;
  final String status;
  final bool isMine;
  final bool canDelete;
  final int? parentId;
  final CommunityAuthor? replyTo;
  bool get isReply => parentId != null;
  CommunityComment copyWith({
    String? body,
    CommunityAuthor? author,
    int? parentId,
    CommunityAuthor? replyTo,
    bool? canDelete,
    String? status,
  }) => CommunityComment(
    id: id,
    postId: postId,
    body: body ?? this.body,
    author: author ?? this.author,
    parentId: parentId ?? this.parentId,
    replyTo: replyTo ?? this.replyTo,
    canDelete: canDelete ?? this.canDelete,
    status: status ?? this.status,
    isMine: isMine,
    createdAt: createdAt,
    updatedAt: updatedAt,
  );
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory CommunityComment.fromJson(Map<String, dynamic> json) {
    return CommunityComment(
      id: asInt(json['id']),
      postId: asInt(json['post_id']),
      body: asString(json['body']),
      author: CommunityAuthor.fromJson(asJsonMap(json['author'])),
      status: _statusOf(json['status']),
      isMine: asBool(json['is_mine']),
      parentId: asPositiveIntOrNull(json['parent_id']),
      replyTo: json['reply_to'] is Map
          ? CommunityAuthor.fromJson(asJsonMap(json['reply_to']))
          : null,
      canDelete: asBool(json['can_delete']),
      createdAt: _dateTimeOf(json['created_at']),
      updatedAt: _dateTimeOf(json['updated_at']),
    );
  }
}

class CommunityPostPage {
  const CommunityPostPage({
    required this.total,
    required this.items,
    required this.page,
  });

  final int total;
  final List<CommunityPost> items;
  final int page;

  factory CommunityPostPage.fromJson(Map<String, dynamic> json, int page) {
    return CommunityPostPage(
      total: _countOf(json['total']),
      page: page,
      items: asJsonList(json['items'])
          .map(CommunityPost.fromJson)
          .toList(growable: false),
    );
  }
}

class CommunityCommentPage {
  const CommunityCommentPage({
    required this.total,
    required this.items,
    required this.page,
  });

  final int total;
  final List<CommunityComment> items;
  final int page;

  factory CommunityCommentPage.fromJson(Map<String, dynamic> json, int page) {
    return CommunityCommentPage(
      total: _countOf(json['total']),
      page: page,
      items: asJsonList(json['items'])
          .map(CommunityComment.fromJson)
          .toList(growable: false),
    );
  }
}

class LikeResult {
  const LikeResult({required this.liked, required this.likeCount});

  final bool liked;
  final int likeCount;

  factory LikeResult.fromJson(Map<String, dynamic> json) {
    return LikeResult(
      liked: asBool(json['liked']),
      likeCount: _countOf(json['like_count']),
    );
  }
}

class CommentDeletion {
  const CommentDeletion({
    required this.id,
    required this.commentCount,
    this.removedIds = const [],
  });
  final List<int> removedIds;

  final int id;
  final int commentCount;

  factory CommentDeletion.fromJson(Map<String, dynamic> json) {
    final raw = json['removed_ids'];
    final id = asInt(json['id']);
    final removed = <int>{};
    if (raw is List) {
      for (final value in raw) {
        final parsed = asPositiveIntOrNull(value);
        if (parsed != null) removed.add(parsed);
      }
    } else if (id > 0) {
      removed.add(id);
    }
    return CommentDeletion(
      removedIds: removed.toList(growable: false),
      id: asInt(json['id']),
      commentCount: _countOf(json['comment_count']),
    );
  }
}

class CommunityReportReceipt {
  const CommunityReportReceipt({
    required this.id,
    required this.targetType,
    required this.targetId,
    required this.postId,
    required this.status,
    required this.createdAt,
    this.category = 'general',
  });

  final int id;
  final String targetType;
  final int targetId;
  final int postId;
  final String status;
  final String category;
  final DateTime? createdAt;

  factory CommunityReportReceipt.fromJson(Map<String, dynamic> json) {
    return CommunityReportReceipt(
      id: asInt(json['id']),
      targetType: asString(json['target_type']),
      targetId: asInt(json['target_id']),
      postId: asInt(json['post_id']),
      status: asString(json['status']),
      category: asNullableString(json['category']) ?? 'general',
      createdAt: _dateTimeOf(json['created_at']),
    );
  }
}

/// 分页追加动态：按 id 去重并保留服务端顺序。
List<CommunityPost> mergeCommunityPosts(
  Iterable<CommunityPost> existing,
  Iterable<CommunityPost> incoming,
) {
  final seen = <int>{};
  final merged = <CommunityPost>[];
  for (final post in existing.followedBy(incoming)) {
    if (seen.add(post.id)) merged.add(post);
  }
  return merged;
}

/// 分页合并评论：按 id 去重并按 id 升序排列，避免发表评论后出现乱序或重复。
List<CommunityComment> mergeCommunityComments(
  Iterable<CommunityComment> existing,
  Iterable<CommunityComment> incoming,
) {
  final byId = <int, CommunityComment>{};
  for (final comment in existing.followedBy(incoming)) {
    byId[comment.id] = comment;
  }
  final merged = byId.values.toList();
  merged.sort((a, b) => a.id.compareTo(b.id));
  return merged;
}

String _statusOf(Object? value) {
  final text = asNullableString(value);
  return text ?? 'published';
}

int _countOf(Object? value) {
  final parsed = asInt(value);
  return parsed < 0 ? 0 : parsed;
}

DateTime? _dateTimeOf(Object? value) {
  final text = asNullableString(value);
  if (text == null) return null;
  return DateTime.tryParse(text);
}

class CommunityMedia {
  const CommunityMedia({
    required this.id,
    required this.type,
    required this.url,
    this.cover,
    this.durationSeconds,
    this.sortOrder = 0,
  });
  final int id, sortOrder;
  final String type, url;
  final String? cover;
  final int? durationSeconds;
  bool get isVideo => type == 'video';
  factory CommunityMedia.fromJson(Map<String, dynamic> json) => CommunityMedia(
    id: asInt(json['id']),
    type: asNullableString(json['type']) ?? 'image',
    url: asNullableString(json['url']) ?? '',
    cover: asNullableString(json['cover']),
    durationSeconds: asNullableInt(json['duration_seconds']),
    sortOrder: asInt(json['sort_order']),
  );
}

class CommunityTopic {
  const CommunityTopic({required this.id, required this.name});
  final int id;
  final String name;
  factory CommunityTopic.fromJson(Map<String, dynamic> json) =>
      CommunityTopic(id: asInt(json['id']), name: asString(json['name']));
}

class CommunityTopicStat extends CommunityTopic {
  const CommunityTopicStat({
    required super.id,
    required super.name,
    required this.postCount,
  });
  final int postCount;
  factory CommunityTopicStat.fromJson(Map<String, dynamic> json) =>
      CommunityTopicStat(
        id: asInt(json['id']),
        name: asString(json['name']),
        postCount: _countOf(json['post_count']),
      );
}

class CommunityCreatorInput {
  const CommunityCreatorInput({
    required this.creatorId,
    required this.relationType,
  });
  final int creatorId;
  final String relationType;
  Map<String, dynamic> toJson() => {
    'creator_id': creatorId,
    'relation_type': relationType,
  };
  factory CommunityCreatorInput.fromJson(Map<String, dynamic> json) =>
      CommunityCreatorInput(
        creatorId: asInt(json['creator_id']),
        relationType: asString(json['relation_type']),
      );
}

class CommunityCreatorRef extends CommunityCreatorInput {
  const CommunityCreatorRef({
    required super.creatorId,
    required super.relationType,
    required this.displayName,
    required this.creatorType,
    required this.userId,
  });
  final String displayName, creatorType;
  final int userId;
  factory CommunityCreatorRef.fromJson(Map<String, dynamic> json) =>
      CommunityCreatorRef(
        creatorId: asInt(json['creator_id']),
        relationType: asString(json['relation_type']),
        displayName: asString(json['display_name']),
        creatorType: asString(json['creator_type']),
        userId: asInt(json['user_id']),
      );
}

class CommunityCreatorOption {
  const CommunityCreatorOption({
    required this.id,
    required this.displayName,
    required this.creatorType,
    required this.userId,
    required this.serviceCity,
  });
  final String displayName, creatorType, serviceCity;
  final int id, userId;
  CommunityCreatorInput toInput() =>
      CommunityCreatorInput(creatorId: id, relationType: creatorType);
  factory CommunityCreatorOption.fromJson(Map<String, dynamic> json) =>
      CommunityCreatorOption(
        id: asInt(json['id']),
        serviceCity: asString(json['service_city']),
        displayName: asString(json['display_name']),
        creatorType: asString(json['creator_type']),
        userId: asInt(json['user_id']),
      );
}

class CommunityUserStats {
  const CommunityUserStats({
    required this.posts,
    required this.followers,
    required this.following,
    this.likesReceived = 0,
  });
  final int posts, followers, following, likesReceived;
  factory CommunityUserStats.fromJson(Map<String, dynamic> json) =>
      CommunityUserStats(
        posts: _countOf(json['posts']),
        followers: _countOf(json['followers']),
        following: _countOf(json['following']),
        likesReceived: _countOf(json['likes_received']),
      );
}

class CommunityUserProfile extends CommunityAuthor {
  const CommunityUserProfile({
    required super.id,
    required super.nickname,
    super.followedByMe,
    this.avatar,
    required this.city,
    required this.bio,
    required this.stats,
    required this.isMine,
    required this.blockedByMe,
    this.createdAt,
  });
  final String? avatar;
  final String city, bio;
  final CommunityUserStats stats;
  final bool isMine, blockedByMe;
  final DateTime? createdAt;
  @override
  CommunityUserProfile copyWith({
    String? nickname,
    bool? followedByMe,
    bool? blockedByMe,
    int? followersCount,
  }) => CommunityUserProfile(
    id: id,
    nickname: nickname ?? this.nickname,
    followedByMe: followedByMe ?? this.followedByMe,
    blockedByMe: blockedByMe ?? this.blockedByMe,
    avatar: avatar,
    city: city,
    bio: bio,
    isMine: isMine,
    createdAt: createdAt,
    stats: CommunityUserStats(
      posts: stats.posts,
      following: stats.following,
      followers: followersCount ?? stats.followers,
    ),
  );
  factory CommunityUserProfile.fromJson(Map<String, dynamic> json) =>
      CommunityUserProfile(
        id: asInt(json['id']),
        nickname: asString(json['nickname']),
        avatar: asNullableString(json['avatar']),
        city: asString(json['city']),
        bio: asString(json['bio']),
        stats: CommunityUserStats.fromJson(asJsonMap(json['stats'])),
        isMine: asBool(json['is_mine']),
        followedByMe: asBool(json['followed_by_me']),
        blockedByMe: asBool(json['blocked_by_me']),
        createdAt: _dateTimeOf(json['created_at']),
      );
}

class BlockedUser {
  const BlockedUser({
    required this.id,
    required this.nickname,
    this.avatar,
    this.createdAt,
  });
  final int id;
  final String nickname;
  final String? avatar;
  final DateTime? createdAt;
  factory BlockedUser.fromJson(Map<String, dynamic> json) {
    final user = asJsonMap(json['user']);
    final source = user.isEmpty ? json : user;
    return BlockedUser(
      id: asInt(source['id']),
      nickname: asString(source['nickname']),
      avatar: asNullableString(source['avatar']),
      createdAt: _dateTimeOf(json['created_at']),
    );
  }
}

class FollowResult {
  const FollowResult({required this.following, required this.followersCount});
  final bool following;
  final int followersCount;
  factory FollowResult.fromJson(Map<String, dynamic> json) => FollowResult(
    following: asBool(json['following']),
    followersCount: _countOf(json['followers_count']),
  );
}

class FavoriteResult {
  const FavoriteResult({required this.favorited, required this.favoriteCount});
  final bool favorited;
  final int favoriteCount;
  factory FavoriteResult.fromJson(Map<String, dynamic> json) => FavoriteResult(
    favorited: asBool(json['favorited']),
    favoriteCount: _countOf(json['favorite_count']),
  );
}

class BlockResult {
  const BlockResult({required this.blocked});
  final bool blocked;
  factory BlockResult.fromJson(Map<String, dynamic> json) =>
      BlockResult(blocked: asBool(json['blocked']));
}

class BlockedUserPage {
  const BlockedUserPage({
    required this.total,
    required this.items,
    required this.page,
  });
  final int total, page;
  final List<BlockedUser> items;
  factory BlockedUserPage.fromJson(Map<String, dynamic> json, int page) =>
      BlockedUserPage(
        total: _countOf(json['total']),
        page: page,
        items: asJsonList(json['items'])
            .map(BlockedUser.fromJson)
            .toList(growable: false),
      );
}

class CommunityCreatorOptionPage {
  const CommunityCreatorOptionPage({
    required this.total,
    required this.items,
    required this.page,
  });
  final int total, page;
  final List<CommunityCreatorOption> items;
  factory CommunityCreatorOptionPage.fromJson(
    Map<String, dynamic> json,
    int page,
  ) => CommunityCreatorOptionPage(
    total: _countOf(json['total']),
    page: page,
    items: asJsonList(json['items'])
        .map(CommunityCreatorOption.fromJson)
        .toList(growable: false),
  );
}
