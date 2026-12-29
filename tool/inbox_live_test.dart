// Opt-in test. Only use a disposable local PHP database seeded by tests/messaging.php.
import 'dart:async';
import 'dart:io';

import 'package:coslink_flutter/core/api/api_client.dart';
import 'package:coslink_flutter/core/auth/auth_repository.dart';
import 'package:coslink_flutter/features/messages/message_repository.dart';
import 'package:coslink_flutter/features/notifications/notification_repository.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'two clients: image, read receipt, notification and live delivery',
    () async {
      WidgetsFlutterBinding.ensureInitialized();
      final env = Platform.environment;
      final port = int.parse(env['TEST_PORT']!);
      final login = env['INBOX_TEST_PASSWORD']!;
      AuthRepository client() => AuthRepository(
        transport: HttpApi(baseUrls: ['http://127.0.0.1:$port/api/v1']),
      );
      final a = client(), b = client();
      final first = await a.login(env['INBOX_USER_A']!, login);
      final second = await b.login(env['INBOX_USER_B']!, login);
      final sender = MessageRepository(a), receiver = MessageRepository(b);
      final id = (await sender.create(second.id)).id;
      final sockets = [a.inbox!, b.inbox!];
      final subscriptions = <StreamSubscription<String>>[];
      final received = Completer<void>(),
          read = Completer<void>(),
          notified = Completer<void>();
      try {
        for (final socket in sockets) {
          final connected = Completer<void>();
          subscriptions.add(
            socket.stream.listen((event) {
              final signal = switch (event) {
                'connected' => connected,
                'message.received' when socket == b.inbox => received,
                'message.read' when socket == a.inbox => read,
                'notification.created' when socket == b.inbox => notified,
                _ => null,
              };
              if (signal != null && !signal.isCompleted) signal.complete();
            }),
          );
          await connected.future.timeout(const Duration(seconds: 8));
        }
        final photo = await sender.sendImage(
          id,
          await File('assets/sample.jpg').readAsBytes(),
          body: '现场照片',
        );
        await received.future.timeout(const Duration(seconds: 8));
        final msg = (await receiver.messages(id)).items.last;
        expect(msg.id, photo.id);
        expect(msg.senderId, first.id);
        expect(msg.isImage, isTrue);
        expect((await receiver.image(id, msg.id)).take(2), [255, 216]);
        expect(await receiver.read(id, throughId: msg.id), 0);
        await read.future.timeout(const Duration(seconds: 8));
        expect((await sender.messages(id)).items.last.readAt, isNotNull);
        final post = await b.authorized(
          'community/posts',
          body: {'body': '联调'},
        );
        await a.authorized('community/posts/${post['id']}/like', body: {});
        await notified.future.timeout(const Duration(seconds: 8));
        final inbox = NotificationRepository(b);
        final item = (await inbox.list(category: 'interaction')).items.first;
        expect(item.targetId, post['id']);
        expect(item.actorId, first.id);
        expect((await inbox.readIds([item.id])).updated, 1);
      } finally {
        for (final s in subscriptions) {
          await s.cancel();
        }
        await a.logout();
        await b.logout();
      }
    },
  );
}
