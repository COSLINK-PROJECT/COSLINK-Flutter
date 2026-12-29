class CommunityAuthor {
  const CommunityAuthor({required this.id, required this.nickname});

  final int id;
  final String nickname;

  factory CommunityAuthor.fromJson(Map<String, dynamic> json) {
    return CommunityAuthor(
      id: _asInt(json['id']),
      nickname: (json['nickname'] ?? 'COSLINK 用户').toString(),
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

  factory CommunityPost.fromJson(Map<String, dynamic> json) {
    return CommunityPost(
      id: _asInt(json['id']),
      body: (json['body'] ?? '').toString(),
      image: _asNullableString(json['image']),
      author: CommunityAuthor.fromJson(_asMap(json['author'])),
      status: (json['status'] ?? '').toString(),
      likedByMe: _asBool(json['liked_by_me']),
      likeCount: _asInt(json['like_count']),
      commentCount: _asInt(json['comment_count']),
      isMine: _asBool(json['is_mine']),
      createdAt: _asDateTime(json['created_at']),
      updatedAt: _asDateTime(json['updated_at']),
    );
  }

  CommunityPost copyWith({bool? likedByMe, int? likeCount}) {
    return CommunityPost(
      id: id,
      body: body,
      image: image,
      author: author,
      status: status,
      likedByMe: likedByMe ?? this.likedByMe,
      likeCount: likeCount ?? this.likeCount,
      commentCount: commentCount,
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
      id: _asInt(json['id']),
      postId: _asInt(json['post_id']),
      body: (json['body'] ?? '').toString(),
      author: CommunityAuthor.fromJson(_asMap(json['author'])),
      status: (json['status'] ?? '').toString(),
      isMine: _asBool(json['is_mine']),
      canDelete: _asBool(json['can_delete']),
      createdAt: _asDateTime(json['created_at']),
      updatedAt: _asDateTime(json['updated_at']),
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
    final rawItems = json['items'];
    return CommunityPostPage(
      total: _asInt(json['total']),
      page: page,
      items: rawItems is List
          ? rawItems
                .whereType<Map>()
                .map(
                  (item) =>
                      CommunityPost.fromJson(Map<String, dynamic>.from(item)),
                )
                .toList(growable: false)
          : const <CommunityPost>[],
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
    final rawItems = json['items'];
    return CommunityCommentPage(
      total: _asInt(json['total']),
      page: page,
      items: rawItems is List
          ? rawItems
                .whereType<Map>()
                .map(
                  (item) => CommunityComment.fromJson(
                    Map<String, dynamic>.from(item),
                  ),
                )
                .toList(growable: false)
          : const <CommunityComment>[],
    );
  }
}

Map<String, dynamic> _asMap(Object? value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) return Map<String, dynamic>.from(value);
  return const <String, dynamic>{};
}

int _asInt(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? 0;
}

bool _asBool(Object? value) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  final normalized = value?.toString().toLowerCase();
  return normalized == 'true' || normalized == '1';
}

String? _asNullableString(Object? value) {
  final text = value?.toString().trim();
  if (text == null || text.isEmpty || text == 'null') return null;
  return text;
}

DateTime? _asDateTime(Object? value) {
  final text = _asNullableString(value);
  if (text == null) return null;
  return DateTime.tryParse(text);
}
