import '../../core/utils/format.dart';
import '../../core/utils/json_utils.dart';

/// 单条私信正文上限，与 PHP 端 `mb_strlen` 校验一致。
const int maxMessageLength = 2000;

/// 按 Unicode 码点计数，等价 PHP `mb_strlen`（emoji 记 1 个字符）。
int messageCodePointLength(String text) => codePointLength(text);

/// 会话对方资料。
class ConversationPeer {
  const ConversationPeer({required this.id, this.nickname = ''});

  final int id;
  final String nickname;

  String get displayName {
    final trimmed = nickname.trim();
    return trimmed.isEmpty ? '用户 $id' : trimmed;
  }

  String get initial {
    final name = displayName.trim();
    if (name.isEmpty) return '聊';
    return String.fromCharCode(name.runes.first);
  }

  factory ConversationPeer.fromJson(Map<String, dynamic> json) {
    return ConversationPeer(
      id: asInt(json['id']),
      nickname: asString(json['nickname']),
    );
  }
}

/// 会话最后一条消息摘要。
class LastMessage {
  const LastMessage({
    required this.body,
    this.isImage = false,
    this.readAt,
    required this.senderId,
    required this.createdAt,
  });

  final String body;
  final bool isImage;
  final String? readAt;
  final int senderId;
  final String createdAt;

  factory LastMessage.fromJson(Map<String, dynamic> json) {
    return LastMessage(
      body: asString(json['body']),
      isImage: json['type'] == 'image',
      readAt: asNullableString(json['read_at']),
      senderId: asInt(json['sender_id']),
      createdAt: asString(json['created_at']),
    );
  }
}

/// 私信会话列表项。
class ConversationItem {
  const ConversationItem({
    required this.id,
    required this.peer,
    this.lastMessage,
    required this.unreadCount,
    required this.updatedAt,
  });

  final int id;
  final ConversationPeer peer;
  final LastMessage? lastMessage;
  final int unreadCount;
  final String updatedAt;

  bool get hasUnread => unreadCount > 0;

  String preview(int? myUserId) {
    final last = lastMessage;
    if (last == null) return '还没有消息，打个招呼吧';
    final prefix = myUserId != null && last.senderId == myUserId ? '我：' : '';
    final image = last.isImage ? '[图片] ' : '';
    return '$prefix$image${last.body.replaceAll('\n', ' ').trim()}'.trimRight();
  }

  factory ConversationItem.fromJson(Map<String, dynamic> json) {
    final lastRaw = json['last_message'];
    final unread = asInt(json['unread_count']);
    return ConversationItem(
      id: asInt(json['id']),
      peer: ConversationPeer.fromJson(asJsonMap(json['peer'])),
      lastMessage: lastRaw is Map
          ? LastMessage.fromJson(asJsonMap(lastRaw))
          : null,
      unreadCount: unread < 0 ? 0 : unread,
      updatedAt: asString(json['updated_at']),
    );
  }
}

/// 会话分页结果。
class ConversationPage {
  const ConversationPage({required this.total, required this.items});

  final int total;
  final List<ConversationItem> items;

  factory ConversationPage.fromJson(Map<String, dynamic> json) {
    return ConversationPage(
      total: asInt(json['total']),
      items: asJsonList(json['items'])
          .map(ConversationItem.fromJson)
          .toList(growable: false),
    );
  }
}

/// 聊天消息。
class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.senderId,
    required this.body,
    this.isImage = false,
    this.readAt,
    required this.createdAt,
  });

  final int id;
  final int senderId;
  final String body;
  final bool isImage;
  final String? readAt;
  final String createdAt;

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    return ChatMessage(
      id: asInt(json['id']),
      senderId: asInt(json['sender_id']),
      body: asString(json['body']),
      isImage: json['type'] == 'image',
      readAt: asNullableString(json['read_at']),
      createdAt: asString(json['created_at']),
    );
  }
}

/// 聊天页一页历史（升序）与会话对方信息。
class ChatThread {
  const ChatThread({
    required this.conversationId,
    required this.peer,
    required this.items,
    required this.hasMore,
  });

  final int conversationId;
  final ConversationPeer peer;
  final List<ChatMessage> items;
  final bool hasMore;

  factory ChatThread.fromJson(Map<String, dynamic> json) {
    final conversation = asJsonMap(json['conversation']);
    return ChatThread(
      conversationId: asInt(conversation['id']),
      peer: ConversationPeer.fromJson(asJsonMap(conversation['peer'])),
      items: asJsonList(json['items'])
          .map(ChatMessage.fromJson)
          .toList(growable: false),
      hasMore: asBool(json['has_more']),
    );
  }
}

/// 合并已加载消息与新拉取的一页：按 id 去重（同 id 以 [incoming] 为准）并升序，
/// 保证“加载更早”和 6 秒短轮询互不覆盖。
List<ChatMessage> mergeMessages(
  List<ChatMessage> existing,
  List<ChatMessage> incoming,
) {
  if (incoming.isEmpty) return existing;
  final byId = <int, ChatMessage>{};
  for (final message in existing) {
    byId[message.id] = message;
  }
  for (final message in incoming) {
    byId[message.id] = message;
  }
  final merged = byId.values.toList()..sort((a, b) => a.id.compareTo(b.id));
  return merged;
}
