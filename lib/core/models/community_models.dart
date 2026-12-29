import '../utils/format.dart';
import '../utils/json_utils.dart';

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
  const CommunityAuthor({required this.id, required this.nickname});

  final int id;
  final String nickname;

  /// 昵称为空时回退为「用户 {id}」，对齐 Android `displayName`。
  String get displayName {
    final trimmed = nickname.trim();
    return trimmed.isEmpty ? '用户 $id' : trimmed;
  }

  String get initial => initialOf(displayName);

  factory CommunityAuthor.fromJson(Map<String, dynamic> json) {
    return CommunityAuthor(
      id: asInt(json['id']),
      nickname: asString(json['nickname'], fallback: 'COSLINK 用户'),
    );
  }
}

class CommunityPost {
  const CommunityPost({
    required this.id,
    required this.body,
    required this.image,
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
    return CommunityPost(
      id: asInt(json['id']),
      body: asString(json['body']),
      image: asNullableString(json['image']),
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

  CommunityPost copyWith({bool? likedByMe, int? likeCount, int? commentCount}) {
    return CommunityPost(
      id: id,
      body: body,
      image: image,
      author: author,
      status: status,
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
  const CommentDeletion({required this.id, required this.commentCount});

  final int id;
  final int commentCount;

  factory CommentDeletion.fromJson(Map<String, dynamic> json) {
    return CommentDeletion(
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
  });

  final int id;
  final String targetType;
  final int targetId;
  final int postId;
  final String status;
  final DateTime? createdAt;

  factory CommunityReportReceipt.fromJson(Map<String, dynamic> json) {
    return CommunityReportReceipt(
      id: asInt(json['id']),
      targetType: asString(json['target_type']),
      targetId: asInt(json['target_id']),
      postId: asInt(json['post_id']),
      status: asString(json['status']),
      createdAt: _dateTimeOf(json['created_at']),
    );
  }
}

/// 分页追加动态：按 id 去重并保留服务端顺序（id 倒序）。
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
