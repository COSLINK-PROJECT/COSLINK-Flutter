import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/state/app_scope.dart';
import '../../shared/widgets/detail_scaffold.dart';
import '../auth/auth_form.dart';
import '../bookings/booking_detail_screen.dart';
import '../community/post_detail_screen.dart';
import '../notifications/notification_models.dart';
import '../notifications/notifications_panel.dart';
import 'chat_screen.dart';
import 'conversations_panel.dart';
import 'message_repository.dart';

/// 消息 Tab：通知 / 私信切换；通知面板由通知功能提供，私信面板含会话列表与全屏聊天入口。
class MessagesScreen extends StatefulWidget {
  const MessagesScreen({super.key});

  @override
  State<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends State<MessagesScreen> {
  static const String _tabNotifications = 'notifications';
  static const String _tabConversations = 'conversations';

  String _tab = _tabNotifications;

  /// 通知点击后的跳转：预约详情 / 社区动态详情 / 关注者私信会话。
  Future<void> _openTarget(NotificationItem item) async {
    final type = item.targetType;
    final targetId = item.targetId;
    if (type == null || targetId == null || targetId <= 0) return;
    switch (type) {
      case 'booking':
        if (!mounted) return;
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => BookingDetailScreen(bookingId: targetId),
          ),
        );
        break;
      case 'post':
        if (!mounted) return;
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => PostDetailScreen(postId: targetId),
          ),
        );
        break;
      case 'user':
        await _openConversationWith(targetId);
        break;
      default:
        break;
    }
  }

  /// 关注通知：与关注者打开（或复用）会话；对方关闭「允许私信」时提示服务端原因。
  Future<void> _openConversationWith(int peerId) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final repo = MessageRepository(context.auth.repository);
      final conversation = await repo.create(peerId);
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ChatScreen(conversationId: conversation.id),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text(failureMessage(error))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.auth.state;
    final scheme = Theme.of(context).colorScheme;
    return CoslinkPage(
      title: '消息',
      subtitle: '会话与通知都会汇总在这里',
      children: [
        const _MessageHero(),
        const SizedBox(height: 16),
        if (state.restoring) ...[
          const LinearProgressIndicator(),
          const SizedBox(height: 10),
          Text(
            '正在恢复登录状态…',
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13.5),
          ),
        ] else if (!state.signedIn) ...[
          Text(
            '登录后即可查看预约通知与站内私信。',
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13.5),
          ),
          const SizedBox(height: 12),
          const AuthForm(),
        ] else ...[
          Row(
            children: [
              FilterChip(
                label: const Text('通知'),
                selected: _tab == _tabNotifications,
                onSelected: (_) {
                  if (_tab == _tabNotifications) return;
                  setState(() => _tab = _tabNotifications);
                },
              ),
              const SizedBox(width: 10),
              FilterChip(
                label: const Text('私信'),
                selected: _tab == _tabConversations,
                onSelected: (_) {
                  if (_tab == _tabConversations) return;
                  setState(() => _tab = _tabConversations);
                },
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_tab == _tabNotifications)
            NotificationsPanel(onOpenTarget: _openTarget)
          else
            ConversationsPanel(
              myUserId: state.user?.id,
              onOpenConversation: (conversationId) async {
                await Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => ChatScreen(conversationId: conversationId),
                  ),
                );
              },
            ),
        ],
      ],
    );
  }
}

class _MessageHero extends StatelessWidget {
  const _MessageHero();

  @override
  Widget build(BuildContext context) {
    return const BrandHeroCard(
      padding: EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '消息中心',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: Color(0xFFF1F8ED),
            ),
          ),
          SizedBox(height: 7),
          Text(
            '预约与服务通知集中查看，和对方沟通细节的私信也都保留在这里。',
            style: TextStyle(
              fontSize: 12.5,
              height: 1.5,
              color: Color(0xB8F1F8ED),
            ),
          ),
        ],
      ),
    );
  }
}
