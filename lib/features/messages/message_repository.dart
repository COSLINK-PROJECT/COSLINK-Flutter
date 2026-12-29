import 'dart:convert';
import 'dart:typed_data';

import '../../core/api/api_client.dart';
import '../../core/auth/auth_repository.dart';
import '../../core/utils/json_utils.dart';
import 'message_models.dart';

/// 站内私信仓库，与 PHP `ConversationController` 一一对应。
class MessageRepository {
  MessageRepository(this._auth);

  final AuthRepository _auth;

  /// GET /conversations?page=；服务端按最近更新倒序，每页 20 条。
  Future<ConversationPage> list({int page = 1}) async {
    if (page < 1) {
      throw ArgumentError.value(page, 'page', 'page must be positive');
    }
    final data = await _auth.authorized(
      'conversations',
      query: {'page': '$page'},
    );
    return ConversationPage.fromJson(data);
  }

  /// POST /conversations {peer_id}；服务端复用双方已有会话，返回会话项。
  Future<ConversationItem> create(int peerId) async {
    if (peerId <= 0) {
      throw ArgumentError.value(peerId, 'peerId', 'peer_id must be positive');
    }
    final data = await _auth.authorized(
      'conversations',
      method: 'POST',
      body: {'peer_id': peerId},
    );
    return ConversationItem.fromJson(data);
  }

  /// GET /conversations/{id}/messages?limit=&before_id=；返回升序的一页历史。
  /// 不传 [beforeId] 取最新一页；传入某条消息 id 时只取比它更早的消息。
  Future<ChatThread> messages(
    int conversationId, {
    int? beforeId,
    int limit = 30,
  }) async {
    if (conversationId <= 0) {
      throw ArgumentError.value(
        conversationId,
        'conversationId',
        'conversation id must be positive',
      );
    }
    if (limit < 1 || limit > 50) {
      throw ArgumentError.value(limit, 'limit', 'limit must be 1-50');
    }
    if (beforeId != null && beforeId <= 0) {
      throw ArgumentError.value(
        beforeId,
        'beforeId',
        'before_id must be positive',
      );
    }
    final query = <String, String>{'limit': '$limit'};
    if (beforeId != null) query['before_id'] = '$beforeId';
    final data = await _auth.authorized(
      'conversations/$conversationId/messages',
      query: query,
    );
    return ChatThread.fromJson(data);
  }

  /// POST /conversations/{id}/messages {body}；正文去除首尾空白后 1–2000 码点。
  Future<ChatMessage> send(int conversationId, String body) async {
    if (conversationId <= 0) {
      throw ArgumentError.value(
        conversationId,
        'conversationId',
        'conversation id must be positive',
      );
    }
    final text = body.trim();
    final length = messageCodePointLength(text);
    if (length < 1 || length > maxMessageLength) {
      throw ArgumentError.value(
        body,
        'body',
        'body must contain 1-$maxMessageLength characters',
      );
    }
    final data = await _auth.authorized(
      'conversations/$conversationId/messages',
      method: 'POST',
      body: {'body': text},
    );
    return ChatMessage.fromJson(data);
  }

  Future<ChatMessage> sendImage(
    int conversationId,
    Uint8List jpeg, {
    String body = '',
  }) async {
    final text = body.trim();
    if (conversationId < 1 ||
        jpeg.isEmpty ||
        jpeg.length > 2 * 1024 * 1024 ||
        messageCodePointLength(text) > maxMessageLength) {
      throw ArgumentError('请检查会话、图片大小和说明文字');
    }
    return ChatMessage.fromJson(
      await _auth.upload(
        'conversations/$conversationId/messages',
        fields: {'body': text},
        file: MultipartFile(field: 'image', bytes: jpeg),
      ),
    );
  }

  Future<Uint8List> image(int conversationId, int messageId) async {
    if (conversationId < 1 || messageId < 1) throw ArgumentError('无效的图片消息');
    final data = await _auth.authorized(
      'conversations/$conversationId/messages/$messageId/image',
    );
    const prefix = 'data:image/jpeg;base64,';
    final payload = asString(data['image']);
    if (!payload.startsWith(prefix) || payload.length == prefix.length) {
      throw const ApiException('图片不可用');
    }
    return base64Decode(payload.substring(prefix.length));
  }

  /// POST /conversations/{id}/read；把对方发给自己的未读消息标为已读，返回剩余未读数。
  Future<int> read(int conversationId, {int? throughId}) async {
    if (throughId != null && throughId < 1) {
      throw ArgumentError.value(throughId);
    }
    if (conversationId <= 0) {
      throw ArgumentError.value(
        conversationId,
        'conversationId',
        'conversation id must be positive',
      );
    }
    final data = await _auth.authorized(
      'conversations/$conversationId/read',
      method: 'POST',
      body: {'through_id': ?throughId},
    );
    return asInt(data['unread']);
  }
}
