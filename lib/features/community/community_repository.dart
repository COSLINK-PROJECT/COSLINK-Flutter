import 'dart:typed_data';

import '../../core/api/api_client.dart';
import '../../core/auth/auth_repository.dart';
import '../../core/models/community_models.dart';

/// 社区仓库，对应 PHP `CommunityController`；公开读取，登录写入。
class CommunityRepository {
  CommunityRepository(this._auth);

  final AuthRepository _auth;

  static const int _maxImageBytes = 2 * 1024 * 1024;

  /// GET /community/posts?page=；游客可看，登录时附带令牌补充点赞与本人状态。
  Future<CommunityPostPage> feed({int page = 1}) async {
    _requirePage(page);
    final data = await _auth.optional(
      'community/posts',
      query: {'page': '$page'},
    );
    return CommunityPostPage.fromJson(data, page);
  }

  /// GET /community/mine?page=；包含 hidden/removed，便于作者了解内容状态。
  Future<CommunityPostPage> mine({int page = 1}) async {
    _requirePage(page);
    final data = await _auth.authorized(
      'community/mine',
      query: {'page': '$page'},
    );
    return CommunityPostPage.fromJson(data, page);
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

  /// POST /community/posts/{id}/like；幂等，返回最新计数。
  Future<LikeResult> like(int id) async {
    _requirePositiveId(id, 'post id');
    final data = await _auth.authorized(
      'community/posts/$id/like',
      method: 'POST',
      body: const <String, dynamic>{},
    );
    return LikeResult.fromJson(data);
  }

  /// DELETE /community/posts/{id}/like；幂等，返回最新计数。
  Future<LikeResult> unlike(int id) async {
    _requirePositiveId(id, 'post id');
    final data = await _auth.authorized(
      'community/posts/$id/like',
      method: 'DELETE',
    );
    return LikeResult.fromJson(data);
  }

  /// POST /community/posts/{id}/comments {body}；评论他人动态时服务端通知作者。
  Future<CommunityComment> comment(int postId, String body) async {
    _requirePositiveId(postId, 'post id');
    final text = _validText(body, maxCommentLength);
    final data = await _auth.authorized(
      'community/posts/$postId/comments',
      method: 'POST',
      body: {'body': text},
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
    final data = await _auth.authorized(
      'community/reports',
      method: 'POST',
      body: {'target_type': targetType, 'target_id': targetId, 'reason': text},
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
