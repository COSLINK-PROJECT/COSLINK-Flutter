import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:coslink_flutter/core/api/api_client.dart';
import 'package:coslink_flutter/core/auth/auth_repository.dart';
import 'package:coslink_flutter/core/auth/session_store.dart';
import 'package:coslink_flutter/features/messages/message_models.dart';
import 'package:coslink_flutter/features/messages/message_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_transport.dart';

/// 用 FakeTransport 完成一次假登录，返回带会话令牌的 AuthRepository 与传输替身。
Future<({AuthRepository auth, FakeTransport transport})> _signedInAuth(
  FutureOr<Map<String, dynamic>> Function(FakeRequest request) handler,
) async {
  final transport = FakeTransport((request) {
    if (request.method == 'POST' && request.path == 'auth/login') {
      return envelope({
        'user': {
          'id': 7,
          'nickname': '小树',
          'email': 'tree@example.com',
          'roles': ['user'],
        },
        'access_token': 'access-1',
        'refresh_token': 'refresh-1',
      });
    }
    return handler(request);
  });
  final auth = AuthRepository(
    transport: transport,
    store: MemorySessionStore(),
  );
  await auth.login('tree@example.com', 'password1234');
  return (auth: auth, transport: transport);
}

Map<String, dynamic> _conversationJson({
  int id = 5,
  Map<String, dynamic>? peer,
  Object? lastMessage,
  int unreadCount = 2,
  String updatedAt = '2026-12-29T10:00:00Z',
}) {
  return {
    'id': id,
    'peer': peer ?? {'id': 9, 'nickname': '阿青'},
    'last_message': lastMessage,
    'unread_count': unreadCount,
    'updated_at': updatedAt,
  };
}

Map<String, dynamic> _messageJson({
  int id = 1,
  int senderId = 9,
  String body = '你好',
  String createdAt = '2026-12-29T10:00:00Z',
}) {
  return {
    'id': id,
    'sender_id': senderId,
    'body': body,
    'created_at': createdAt,
  };
}

void main() {
  group('messageCodePointLength', () {
    test('按码点计数：emoji 记 1 个字符', () {
      expect(maxMessageLength, 2000);
      expect(messageCodePointLength(''), 0);
      expect(messageCodePointLength('你好'), 2);
      expect(messageCodePointLength('hello'), 5);
      expect(messageCodePointLength('😀'), 1);
      expect(messageCodePointLength('你好😀'), 3);
      expect(messageCodePointLength('😀' * 2000), 2000);
    });
  });

  group('ConversationPeer', () {
    test('昵称为空时回退为“用户 id”，首字取昵称首个码点', () {
      const peer = ConversationPeer(id: 5, nickname: '小树');
      expect(peer.displayName, '小树');
      expect(peer.initial, '小');

      const blank = ConversationPeer(id: 5, nickname: '   ');
      expect(blank.displayName, '用户 5');
      expect(blank.initial, '用');

      const emoji = ConversationPeer(id: 6, nickname: '🌸花花');
      expect(emoji.initial, '🌸');

      final parsed = ConversationPeer.fromJson({'id': '12', 'nickname': '阿青'});
      expect(parsed.id, 12);
      expect(parsed.nickname, '阿青');
    });
  });

  group('ConversationItem.fromJson', () {
    test('解析完整字段并按发送者生成预览', () {
      final item = ConversationItem.fromJson(
        _conversationJson(
          lastMessage: {
            'body': '  第一行\n第二行  ',
            'sender_id': 7,
            'created_at': '2026-12-29T10:00:00Z',
          },
          unreadCount: 3,
        ),
      );
      expect(item.id, 5);
      expect(item.peer.id, 9);
      expect(item.peer.displayName, '阿青');
      expect(item.lastMessage, isNotNull);
      expect(item.lastMessage!.body, '  第一行\n第二行  ');
      expect(item.lastMessage!.senderId, 7);
      expect(item.lastMessage!.createdAt, '2026-12-29T10:00:00Z');
      expect(item.unreadCount, 3);
      expect(item.hasUnread, isTrue);
      expect(item.updatedAt, '2026-12-29T10:00:00Z');
      expect(item.preview(7), '我：第一行 第二行');
      expect(item.preview(9), '第一行 第二行');
      expect(item.preview(null), '第一行 第二行');
    });

    test('last_message 为 null 时显示默认招呼语，未读数安全处理', () {
      final item = ConversationItem.fromJson(
        _conversationJson(lastMessage: null, unreadCount: 0),
      );
      expect(item.lastMessage, isNull);
      expect(item.hasUnread, isFalse);
      expect(item.preview(7), '还没有消息，打个招呼吧');

      final negative = ConversationItem.fromJson(
        _conversationJson(unreadCount: -2),
      );
      expect(negative.unreadCount, 0);
      expect(negative.hasUnread, isFalse);
    });

    test('缺失或异常字段安全解析', () {
      final item = ConversationItem.fromJson({
        'id': '8',
        'peer': {'id': '10'},
        'unread_count': '4',
        'last_message': 'oops',
      });
      expect(item.id, 8);
      expect(item.peer.id, 10);
      expect(item.peer.displayName, '用户 10');
      expect(item.unreadCount, 4);
      expect(item.updatedAt, '');
      expect(item.lastMessage, isNull);
    });
  });

  group('ConversationPage.fromJson', () {
    test('解析 total 与 items，缺失 items 为空列表', () {
      final page = ConversationPage.fromJson({
        'total': 2,
        'items': [_conversationJson(id: 5), _conversationJson(id: 6)],
      });
      expect(page.total, 2);
      expect(page.items.map((item) => item.id).toList(), [5, 6]);

      final empty = ConversationPage.fromJson({'total': 0});
      expect(empty.total, 0);
      expect(empty.items, isEmpty);
    });
  });

  group('ChatThread.fromJson', () {
    test('解析会话、消息与 has_more', () {
      final thread = ChatThread.fromJson({
        'conversation': {
          'id': 5,
          'peer': {'id': 9, 'nickname': '阿青'},
        },
        'items': [
          _messageJson(id: 11, senderId: 7, body: '在吗'),
          _messageJson(id: 12, senderId: 9, body: '在的'),
        ],
        'has_more': true,
      });
      expect(thread.conversationId, 5);
      expect(thread.peer.id, 9);
      expect(thread.peer.displayName, '阿青');
      expect(thread.items.map((item) => item.id).toList(), [11, 12]);
      expect(thread.items.first.senderId, 7);
      expect(thread.items.last.body, '在的');
      expect(thread.items.last.createdAt, '2026-12-29T10:00:00Z');
      expect(thread.hasMore, isTrue);

      final fallback = ChatThread.fromJson({
        'conversation': {'id': 3},
      });
      expect(fallback.conversationId, 3);
      expect(fallback.peer.id, 0);
      expect(fallback.items, isEmpty);
      expect(fallback.hasMore, isFalse);
    });
  });

  group('mergeMessages', () {
    ChatMessage message(int id, {String body = ''}) => ChatMessage(
      id: id,
      senderId: 9,
      body: body,
      createdAt: '2026-12-29T10:00:00Z',
    );

    test('按 id 去重、同 id 以 incoming 为准并升序', () {
      final merged = mergeMessages(
        [message(3, body: '旧'), message(1, body: '一')],
        [message(2, body: '二'), message(3, body: '新')],
      );
      expect(merged.map((item) => item.id).toList(), [1, 2, 3]);
      expect(merged[2].body, '新');
    });

    test('existing 为空时仍去重排序，incoming 为空时保留 existing', () {
      final fromEmpty = mergeMessages(const <ChatMessage>[], [
        message(2),
        message(1),
        message(2),
      ]);
      expect(fromEmpty.map((item) => item.id).toList(), [1, 2]);

      final existing = [message(1), message(2)];
      final kept = mergeMessages(existing, const <ChatMessage>[]);
      expect(identical(kept, existing), isTrue);
      expect(kept.length, 2);
    });
  });

  group('MessageRepository', () {
    test('list 走 GET conversations?page= 并解析分页', () async {
      final result = await _signedInAuth((request) {
        return envelope({
          'total': 1,
          'items': [_conversationJson(id: 5)],
        });
      });
      final repo = MessageRepository(result.auth);

      final first = await repo.list();
      expect(first.total, 1);
      expect(first.items.single.id, 5);
      var call = result.transport.requests.last;
      expect(call.method, 'GET');
      expect(call.path, 'conversations');
      expect(call.query, {'page': '1'});
      expect(call.bearer, 'access-1');
      expect(call.body, isNull);

      await repo.list(page: 2);
      call = result.transport.requests.last;
      expect(call.method, 'GET');
      expect(call.path, 'conversations');
      expect(call.query, {'page': '2'});
    });

    test('list 校验 page 必须为正', () async {
      final result = await _signedInAuth(
        (request) => envelope({'total': 0, 'items': []}),
      );
      final repo = MessageRepository(result.auth);
      final before = result.transport.requests.length;
      await expectLater(repo.list(page: 0), throwsArgumentError);
      await expectLater(repo.list(page: -1), throwsArgumentError);
      expect(result.transport.requests.length, before);
    });

    test('create 走 POST conversations，body 为 peer_id', () async {
      final result = await _signedInAuth(
        (request) => envelope(_conversationJson(id: 12)),
      );
      final repo = MessageRepository(result.auth);
      final item = await repo.create(9);
      expect(item.id, 12);
      expect(item.peer.id, 9);
      final call = result.transport.requests.last;
      expect(call.method, 'POST');
      expect(call.path, 'conversations');
      expect(call.body, {'peer_id': 9});
      expect(call.bearer, 'access-1');
    });

    test('create 校验 peerId 必须为正', () async {
      final result = await _signedInAuth(
        (request) => envelope(_conversationJson()),
      );
      final repo = MessageRepository(result.auth);
      final before = result.transport.requests.length;
      await expectLater(repo.create(0), throwsArgumentError);
      await expectLater(repo.create(-3), throwsArgumentError);
      expect(result.transport.requests.length, before);
    });

    test(
      'messages 走 GET conversations/{id}/messages 并支持 limit / before_id',
      () async {
        final result = await _signedInAuth((request) {
          return envelope({
            'conversation': {
              'id': 5,
              'peer': {'id': 9, 'nickname': '阿青'},
            },
            'items': [_messageJson(id: 11)],
            'has_more': true,
          });
        });
        final repo = MessageRepository(result.auth);

        final latest = await repo.messages(5);
        expect(latest.conversationId, 5);
        expect(latest.peer.displayName, '阿青');
        expect(latest.items.single.id, 11);
        expect(latest.hasMore, isTrue);
        var call = result.transport.requests.last;
        expect(call.method, 'GET');
        expect(call.path, 'conversations/5/messages');
        expect(call.query, {'limit': '30'});
        expect(call.bearer, 'access-1');

        await repo.messages(5, beforeId: 11, limit: 20);
        call = result.transport.requests.last;
        expect(call.method, 'GET');
        expect(call.path, 'conversations/5/messages');
        expect(call.query, {'limit': '20', 'before_id': '11'});
      },
    );

    test('messages 校验会话 id、limit 与 before_id', () async {
      final result = await _signedInAuth(
        (request) => envelope({
          'conversation': {'id': 5},
        }),
      );
      final repo = MessageRepository(result.auth);
      final before = result.transport.requests.length;
      await expectLater(repo.messages(0), throwsArgumentError);
      await expectLater(repo.messages(-1), throwsArgumentError);
      await expectLater(repo.messages(5, limit: 0), throwsArgumentError);
      await expectLater(repo.messages(5, limit: 51), throwsArgumentError);
      await expectLater(repo.messages(5, beforeId: 0), throwsArgumentError);
      await expectLater(repo.messages(5, beforeId: -2), throwsArgumentError);
      expect(result.transport.requests.length, before);

      await repo.messages(5, limit: 1);
      expect(result.transport.requests.last.query, {'limit': '1'});
      await repo.messages(5, limit: 50);
      expect(result.transport.requests.last.query, {'limit': '50'});
    });

    test('send 走 POST conversations/{id}/messages，trim 后提交 body', () async {
      final result = await _signedInAuth((request) {
        return envelope(_messageJson(id: 21, senderId: 7, body: '你好'));
      });
      final repo = MessageRepository(result.auth);
      final sent = await repo.send(5, '  你好\n');
      expect(sent.id, 21);
      expect(sent.senderId, 7);
      expect(sent.body, '你好');
      final call = result.transport.requests.last;
      expect(call.method, 'POST');
      expect(call.path, 'conversations/5/messages');
      expect(call.body, {'body': '你好'});
      expect(call.bearer, 'access-1');
    });

    test('send 校验非空与 2000 码点上限', () async {
      final result = await _signedInAuth((request) => envelope(_messageJson()));
      final repo = MessageRepository(result.auth);
      final before = result.transport.requests.length;
      await expectLater(repo.send(0, '你好'), throwsArgumentError);
      await expectLater(repo.send(5, '   '), throwsArgumentError);
      await expectLater(repo.send(5, '\n\t'), throwsArgumentError);
      await expectLater(repo.send(5, 'a' * 2001), throwsArgumentError);
      await expectLater(repo.send(5, '😀' * 2001), throwsArgumentError);
      expect(result.transport.requests.length, before);

      // 2000 个 emoji 在 UTF-16 下是 4000 长度，但按码点仍是 2000，应放行。
      await repo.send(5, '😀' * 2000);
      final call = result.transport.requests.last;
      expect(call.method, 'POST');
      expect(call.path, 'conversations/5/messages');
      expect(messageCodePointLength(call.body!['body'] as String), 2000);
    });

    test('read 走 POST conversations/{id}/read 并返回剩余未读数', () async {
      final result = await _signedInAuth((request) => envelope({'unread': 3}));
      final repo = MessageRepository(result.auth);
      final unread = await repo.read(5);
      expect(unread, 3);
      final call = result.transport.requests.last;
      expect(call.method, 'POST');
      expect(call.path, 'conversations/5/read');
      expect(call.body, isEmpty);
      expect(call.bearer, 'access-1');
    });

    test('read 校验会话 id，缺失 unread 时返回 0', () async {
      final result = await _signedInAuth(
        (request) => envelope(<String, dynamic>{}),
      );
      final repo = MessageRepository(result.auth);
      final before = result.transport.requests.length;
      await expectLater(repo.read(0), throwsArgumentError);
      expect(result.transport.requests.length, before);
      expect(await repo.read(5), 0);
    });

    test('错误透传：ApiException 原样抛出', () async {
      final result = await _signedInAuth((request) {
        if (request.path == 'conversations') {
          throw apiFailure(403, '无权访问该会话');
        }
        throw apiFailure(404, '会话不存在');
      });
      final repo = MessageRepository(result.auth);
      await expectLater(
        repo.list(),
        throwsA(
          isA<ApiException>()
              .having((error) => error.status, 'status', 403)
              .having((error) => error.message, 'message', '无权访问该会话'),
        ),
      );
      await expectLater(
        repo.messages(5),
        throwsA(
          isA<ApiException>().having(
            (error) => error.message,
            'message',
            '会话不存在',
          ),
        ),
      );
    });
  });

  group('图片消息与已读回执', () {
    test('LastMessage 识别图片类型并在预览中加 [图片] 前缀', () {
      final imageOnly = LastMessage.fromJson({
        'body': '',
        'type': 'image',
        'sender_id': 7,
        'read_at': null,
        'created_at': '2026-12-29T10:00:00Z',
      });
      expect(imageOnly.isImage, isTrue);
      expect(imageOnly.body, '');
      expect(imageOnly.readAt, isNull);

      final item = ConversationItem.fromJson(
        _conversationJson(
          lastMessage: {
            'body': '夜景',
            'type': 'image',
            'sender_id': 7,
            'created_at': '2026-12-29T10:00:00Z',
          },
        ),
      );
      expect(item.preview(7), '我：[图片] 夜景');
      expect(item.preview(9), '[图片] 夜景');

      final plain = ConversationItem.fromJson(
        _conversationJson(
          lastMessage: {
            'body': '你好',
            'sender_id': 9,
            'created_at': '2026-12-29T10:00:00Z',
          },
        ),
      );
      expect(plain.lastMessage!.isImage, isFalse);
      expect(plain.preview(7), '你好');
    });

    test('ChatMessage 解析 type/read_at 并保留旧字段兼容', () {
      final image = ChatMessage.fromJson({
        'id': 31,
        'sender_id': 7,
        'type': 'image',
        'body': '夜景',
        'read_at': '2026-12-29T10:06:00Z',
        'created_at': '2026-12-29T10:05:00Z',
      });
      expect(image.isImage, isTrue);
      expect(image.body, '夜景');
      expect(image.readAt, '2026-12-29T10:06:00Z');

      final legacy = ChatMessage.fromJson({
        'id': 32,
        'sender_id': 9,
        'body': '好的',
        'created_at': '2026-12-29T10:07:00Z',
      });
      expect(legacy.isImage, isFalse);
      expect(legacy.readAt, isNull);
      expect(legacy.body, '好的');
    });

    test('sendImage 上传 multipart image 与可选说明文字', () async {
      final result = await _signedInAuth((request) {
        return envelope({
          'id': 31,
          'sender_id': 7,
          'type': 'image',
          'body': '夜景',
          'read_at': null,
          'created_at': '2026-12-29T10:05:00Z',
        });
      });
      final repo = MessageRepository(result.auth);
      final bytes = Uint8List.fromList([1, 2, 3, 4]);
      final sent = await repo.sendImage(5, bytes, body: '  夜景\n');
      expect(sent.id, 31);
      expect(sent.isImage, isTrue);
      expect(sent.body, '夜景');
      final call = result.transport.requests.last;
      expect(call.method, 'POST');
      expect(call.path, 'conversations/5/messages');
      expect(call.bearer, 'access-1');
      expect(call.body, isNull);
      expect(call.form?.fields, {'body': '夜景'});
      expect(call.form?.file?.field, 'image');
      expect(call.form?.file?.bytes, [1, 2, 3, 4]);

      // 纯图片：说明文字可省略为空串。
      await repo.sendImage(5, bytes);
      expect(result.transport.requests.last.form?.fields, {'body': ''});
    });

    test('sendImage 校验会话、图片大小与说明字数，不发请求', () async {
      final result = await _signedInAuth((request) => envelope(_messageJson()));
      final repo = MessageRepository(result.auth);
      final before = result.transport.requests.length;
      final bytes = Uint8List.fromList([1, 2, 3]);
      await expectLater(repo.sendImage(0, bytes), throwsArgumentError);
      await expectLater(repo.sendImage(5, Uint8List(0)), throwsArgumentError);
      await expectLater(
        repo.sendImage(5, Uint8List(2 * 1024 * 1024 + 1)),
        throwsArgumentError,
      );
      await expectLater(
        repo.sendImage(5, bytes, body: 'a' * 2001),
        throwsArgumentError,
      );
      expect(result.transport.requests.length, before);
    });

    test('image 通过成员接口读取私有图片并解码 Data URL', () async {
      final payload = base64Encode([9, 8, 7]);
      final result = await _signedInAuth((request) async {
        expect(request.method, 'GET');
        expect(request.path, 'conversations/5/messages/31/image');
        expect(request.bearer, 'access-1');
        return envelope({'image': 'data:image/jpeg;base64,$payload'});
      });
      final repo = MessageRepository(result.auth);
      final bytes = await repo.image(5, 31);
      expect(bytes, [9, 8, 7]);

      await expectLater(repo.image(0, 31), throwsArgumentError);
      await expectLater(repo.image(5, 0), throwsArgumentError);

      final bad = await _signedInAuth(
        (request) async => envelope({'image': 'https://evil.test/x.jpg'}),
      );
      await expectLater(
        MessageRepository(bad.auth).image(5, 31),
        throwsA(isA<ApiException>()),
      );
    });

    test('read 支持 through_id 只回执到指定消息，省略时全部已读', () async {
      final result = await _signedInAuth((request) => envelope({'unread': 1}));
      final repo = MessageRepository(result.auth);
      await repo.read(5, throughId: 9);
      var call = result.transport.requests.last;
      expect(call.method, 'POST');
      expect(call.path, 'conversations/5/read');
      expect(call.body, {'through_id': 9});

      await repo.read(5);
      call = result.transport.requests.last;
      expect(call.body, isEmpty);

      final before = result.transport.requests.length;
      await expectLater(repo.read(5, throughId: 0), throwsArgumentError);
      expect(result.transport.requests.length, before);
    });
  });
}
