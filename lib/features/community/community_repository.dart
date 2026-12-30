import 'dart:convert';
import 'dart:typed_data';

import '../../core/api/api_client.dart';
import '../../core/auth/auth_repository.dart';
import '../../core/models/community_models.dart';

import '../../core/models/creator_models.dart' show creatorIdentities;
import '../../core/utils/json_utils.dart';

/// 社区仓库，对应 PHP `CommunityController`；公开读取，登录写入。
class CommunityRepository {
  CommunityRepository(this._auth);

  final AuthRepository _auth;

  static const int _maxImageBytes = 2 * 1024 * 1024;

  Future<CommunityPostPage> feed({
    int page = 1,
    int? topicId,
    String? postType,
  }) => _posts('posts', page, topicId: topicId, postType: postType);
  Future<CommunityPostPage> recommended({
    int page = 1,
    int? topicId,
    String? postType,
  }) => _posts('feed', page, topicId: topicId, postType: postType);

  /// 今日热点：走后端 feed 的当天筛选与互动热度排序，支持完整分页。
  Future<CommunityPostPage> todayHot({int page = 1, int? topicId}) =>
      _posts('feed', page, topicId: topicId, today: true);

  Future<CommunityPostPage> following({
    int page = 1,
    int? topicId,
    String? postType,
  }) => _posts(
    'following',
    page,
    topicId: topicId,
    postType: postType,
    private: true,
  );
  Future<CommunityPostPage> mine({int page = 1}) =>
      _posts('mine', page, private: true);
  Future<CommunityPostPage> favorites({int page = 1}) =>
      _posts('favorites', page, private: true);
  Future<CommunityPostPage> userPosts(
    int userId, {
    int page = 1,
    String? postType,
  }) async {
    _requirePositiveId(userId, 'user id');
    return _posts('users/$userId/posts', page, postType: postType);
  }

  Future<CommunityPostPage> _posts(
    String path,
    int page, {
    int? topicId,
    String? postType,
    bool today = false,
    bool private = false,
  }) async {
    _requirePage(page);
    if (topicId != null) _requirePositiveId(topicId, 'topic id');
    if (postType != null) _requireType(postType);
    final query = {
      'page': '$page',
      'topic_id': ?topicId?.toString(),
      'post_type': ?postType,
      if (today) 'today': '1',
    };
    final data = private
        ? await _auth.authorized('community/$path', query: query)
        : await _auth.optional('community/$path', query: query);
    return CommunityPostPage.fromJson(data, page);
  }

  Future<CommunityUserProfile> userProfile(int userId) async {
    _requirePositiveId(userId, 'user id');
    return CommunityUserProfile.fromJson(
      await _auth.optional('community/users/$userId'),
    );
  }

  Future<List<CommunityTopicStat>> topics({int limit = 20}) async {
    if (limit < 1 || limit > 50) throw ArgumentError.value(limit, 'limit');
    final data = await _auth.optional(
      'community/topics',
      query: {'limit': '$limit'},
    );
    return asJsonList(data['items'])
        .map(CommunityTopicStat.fromJson)
        .toList(growable: false);
  }

  Future<CommunityCreatorOptionPage> creators({
    String? q,
    String? type,
    int page = 1,
  }) async {
    _requirePage(page);
    if (type != null && !creatorIdentities.containsKey(type)) {
      throw ArgumentError.value(type, 'type');
    }
    final search = q?.trim() ?? '';
    final data = await _auth.optional(
      'community/creators',
      query: {
        if (search.isNotEmpty) 'q': search,
        'type': ?type,
        'page': '$page',
      },
    );
    return CommunityCreatorOptionPage.fromJson(data, page);
  }

  Future<BlockedUserPage> blocks({int page = 1}) async {
    _requirePage(page);
    return BlockedUserPage.fromJson(
      await _auth.authorized('community/blocks', query: {'page': '$page'}),
      page,
    );
  }

  /// GET /community/posts/{id}；仅公开可见动态可访问。
  Future<CommunityPost> post(int id) async {
    _requirePositiveId(id, 'post id');
    final data = await _auth.optional('community/posts/$id');
    return CommunityPost.fromJson(data);
  }

  /// GET /community/posts/{id}/comments?page=；按 id 升序，每页 20 条。
  Future<CommunityCommentPage> comments(int postId, {int page = 1}) async {
    _requirePositiveId(postId, 'post id');
    _requirePage(page);
    final data = await _auth.optional(
      'community/posts/$postId/comments',
      query: {'page': '$page'},
    );
    return CommunityCommentPage.fromJson(data, page);
  }

  /// POST /community/posts {body}；纯文字动态。
  Future<CommunityPost> create(String body) async {
    final text = _validText(body, maxPostLength);
    final data = await _auth.authorized(
      'community/posts',
      method: 'POST',
      body: {'body': text},
    );
    return CommunityPost.fromJson(data);
  }

  /// POST /community/posts multipart body + image；图片是本地压缩后的 JPEG。
  Future<CommunityPost> createWithImage(String body, Uint8List jpeg) async {
    final text = _validText(body, maxPostLength);
    if (jpeg.isEmpty || jpeg.length > _maxImageBytes) {
      throw ArgumentError.value(
        jpeg.length,
        'jpeg',
        'image must be a jpeg no larger than 2 MB',
      );
    }
    final data = await _auth.upload(
      'community/posts',
      fields: {'body': text},
      file: MultipartFile(field: 'image', bytes: jpeg),
    );
    return CommunityPost.fromJson(data);
  }

  Future<CommunityPost> createPost({
    String postType = imagePost,
    String? title,
    required String body,
    List<String> topics = const [],
    List<CommunityCreatorInput> creators = const [],
    List<Uint8List> images = const [],
    Uint8List? video,
    String? videoFilename,
    int? videoDurationSeconds,
    Uint8List? cover,
  }) async {
    _requireType(postType);
    final heading = _title(title ?? '', postType);
    final text = _validText(body, maxPostLength);
    final names = validateCommunityTopics(topics);
    final relations = _relations(creators);
    if (images.length > maxPostImages) {
      throw ArgumentError('最多上传 $maxPostImages 张图片');
    }
    if ((postType == videoPost) != (video != null) ||
        video != null && images.isNotEmpty) {
      throw ArgumentError('视频动态请上传视频与封面，不能混合图文');
    }
    if (videoDurationSeconds != null &&
        (videoDurationSeconds < 0 ||
            videoDurationSeconds > maxVideoDurationSeconds)) {
      throw ArgumentError.value(videoDurationSeconds, 'videoDurationSeconds');
    }
    if (images.isEmpty && video == null) {
      return CommunityPost.fromJson(
        await _auth.authorized(
          'community/posts',
          body: {
            'post_type': postType,
            if (heading.isNotEmpty) 'title': heading,
            'body': text,
            'topics': names,
            'creators': relations,
          },
        ),
      );
    }
    // PHP 只会保留最后一个同名文件；数组字段保留全部图片和选择顺序。
    final files = [
      for (final (i, image) in images.indexed)
        _image('images[]', 'image_${i + 1}', image),
    ];
    if (video != null) {
      if (video.isEmpty || video.length > maxVideoBytes) {
        throw ArgumentError.value(video.length, 'video');
      }
      final name =
          asNullableString(videoFilename)?.split(RegExp(r'[/\\]')).last ??
          'video.mp4';
      final mime = switch (name.split('.').last.toLowerCase()) {
        'mov' || 'qt' => 'video/quicktime',
        'webm' => 'video/webm',
        'mp4' || 'm4v' => 'video/mp4',
        _ => throw ArgumentError.value(name, 'videoFilename'),
      };
      files.add(
        MultipartFile(
          field: 'video',
          bytes: video,
          filename: name,
          contentType: mime,
        ),
      );
      if (cover != null) files.add(_image('cover', 'cover', cover));
    }
    final data = await _auth.upload(
      'community/posts',
      fields: {
        'post_type': postType,
        'title': heading,
        'body': text,
        'topics': jsonEncode(names),
        'creators': jsonEncode(relations),
        if (video != null && videoDurationSeconds != null)
          'duration_seconds': '$videoDurationSeconds',
      },
      files: files,
    );
    return CommunityPost.fromJson(data);
  }

  /// 未传的可选字段保持不变；空标题和空列表表示清除。
  Future<CommunityPost> updatePost(
    int id, {
    String? postType,
    String? title,
    required String body,
    List<String>? topics,
    List<CommunityCreatorInput>? creators,
  }) async {
    _requirePositiveId(id, 'post id');
    if (postType != null) _requireType(postType);
    final heading = title == null ? null : _title(title, postType);
    final data = await _auth.authorized(
      'community/posts/$id',
      method: 'PUT',
      body: {
        'post_type': ?postType,
        'title': ?heading,
        'body': _validText(body, maxPostLength),
        if (topics != null) 'topics': validateCommunityTopics(topics),
        if (creators != null) 'creators': _relations(creators),
      },
    );
    return CommunityPost.fromJson(data);
  }

  Future<List<CommunityCreatorRef>> setCreators(
    int postId,
    List<CommunityCreatorInput> creators,
  ) async {
    _requirePositiveId(postId, 'post id');
    final data = await _auth.authorized(
      'community/posts/$postId/creators',
      body: {'relations': _relations(creators)},
    );
    return asJsonList(data['creators'])
        .map(CommunityCreatorRef.fromJson)
        .toList(growable: false);
  }

  MultipartFile _image(String field, String name, Uint8List bytes) {
    if (bytes.isEmpty || bytes.length > _maxImageBytes) {
      throw ArgumentError.value(bytes.length, field);
    }
    final png =
        bytes.length >= 4 &&
        bytes[0] == 137 &&
        bytes[1] == 80 &&
        bytes[2] == 78 &&
        bytes[3] == 71;
    return MultipartFile(
      field: field,
      bytes: bytes,
      filename: png ? '$name.png' : '$name.jpg',
      contentType: png ? 'image/png' : 'image/jpeg',
    );
  }

  void _requireType(String type) {
    if (!kCommunityPostTypes.contains(type)) {
      throw ArgumentError.value(type, 'postType');
    }
  }

  String _title(String input, String? type) {
    final text = input.trim();
    if (communityCodePointLength(text) > maxPostTitleLength ||
        type == workShowcase && text.isEmpty) {
      throw ArgumentError.value(input, 'title');
    }
    return text;
  }

  List<Map<String, dynamic>> _relations(List<CommunityCreatorInput> input) {
    final seen = <int>{};
    final relations = <Map<String, dynamic>>[];
    for (final item in input) {
      _requirePositiveId(item.creatorId, 'creator id');
      if (!creatorIdentities.containsKey(item.relationType)) {
        throw ArgumentError.value(item.relationType, 'relationType');
      }
      if (seen.add(item.creatorId)) relations.add(item.toJson());
    }
    if (relations.length > maxPostCreators) {
      throw ArgumentError('最多关联 $maxPostCreators 位创作者');
    }
    return relations;
  }

  /// DELETE /community/posts/{id}；仅作者可删除，服务端会连同评论与点赞一并清理。
  Future<void> deletePost(int id) async {
    _requirePositiveId(id, 'post id');
    final data = await _auth.authorized(
      'community/posts/$id',
      method: 'DELETE',
    );
    if (data['deleted'] != true) {
      throw const ApiException('服务返回的数据异常，请稍后重试');
    }
  }

  Future<Map<String, dynamic>> _toggle(int id, String path, bool enable) async {
    _requirePositiveId(id, 'id');
    return _auth.authorized(
      path,
      method: enable ? 'POST' : 'DELETE',
      body: enable ? const <String, dynamic>{} : null,
    );
  }

  Future<LikeResult> like(int id) async =>
      LikeResult.fromJson(await _toggle(id, 'community/posts/$id/like', true));
  Future<LikeResult> unlike(int id) async =>
      LikeResult.fromJson(await _toggle(id, 'community/posts/$id/like', false));
  Future<FavoriteResult> favorite(int id) async => FavoriteResult.fromJson(
    await _toggle(id, 'community/posts/$id/favorite', true),
  );
  Future<FavoriteResult> unfavorite(int id) async => FavoriteResult.fromJson(
    await _toggle(id, 'community/posts/$id/favorite', false),
  );
  Future<FollowResult> follow(int id) async =>
      FollowResult.fromJson(await _toggle(id, 'users/$id/follow', true));
  Future<FollowResult> unfollow(int id) async =>
      FollowResult.fromJson(await _toggle(id, 'users/$id/follow', false));
  Future<BlockResult> block(int id) async => BlockResult.fromJson(
    await _toggle(id, 'community/users/$id/block', true),
  );
  Future<BlockResult> unblock(int id) async => BlockResult.fromJson(
    await _toggle(id, 'community/users/$id/block', false),
  );

  /// POST /community/posts/{id}/comments {body}；评论他人动态时服务端通知作者。
  Future<CommunityComment> comment(
    int postId,
    String body, {
    int? parentId,
  }) async {
    if (parentId != null) _requirePositiveId(parentId, 'parent id');
    _requirePositiveId(postId, 'post id');
    final text = _validText(body, maxCommentLength);
    final data = await _auth.authorized(
      'community/posts/$postId/comments',
      method: 'POST',
      body: {'body': text, 'parent_id': ?parentId},
    );
    return CommunityComment.fromJson(data);
  }

  /// DELETE /community/comments/{id}；评论作者或动态作者可删。
  Future<CommentDeletion> deleteComment(int id) async {
    _requirePositiveId(id, 'comment id');
    final data = await _auth.authorized(
      'community/comments/$id',
      method: 'DELETE',
    );
    return CommentDeletion.fromJson(data);
  }

  /// POST /community/reports {target_type,target_id,reason}；服务端拒绝举报自己与重复未处理举报。
  Future<CommunityReportReceipt> report({
    required String targetType,
    required int targetId,
    required String reason,
    String? category,
  }) async {
    if (targetType != 'post' && targetType != 'comment') {
      throw ArgumentError.value(
        targetType,
        'targetType',
        'target type must be post or comment',
      );
    }
    _requirePositiveId(targetId, 'target id');
    final text = _validText(reason, maxReportLength);
    final kind = asNullableString(category);
    final data = await _auth.authorized(
      'community/reports',
      method: 'POST',
      body: {
        'target_type': targetType,
        'target_id': targetId,
        'reason': text,
        'category': ?kind,
      },
    );
    return CommunityReportReceipt.fromJson(data);
  }

  void _requirePage(int page) {
    if (page < 1) {
      throw ArgumentError.value(page, 'page', 'page must be positive');
    }
  }

  void _requirePositiveId(int id, String name) {
    if (id <= 0) {
      throw ArgumentError.value(id, name, '$name must be positive');
    }
  }

  String _validText(String input, int max) {
    final text = input.trim();
    final length = communityCodePointLength(text);
    if (length < 1 || length > max) {
      throw ArgumentError('body must contain 1-$max characters');
    }
    return text;
  }
}
