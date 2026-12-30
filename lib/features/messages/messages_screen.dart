import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/state/app_scope.dart';
import '../../core/theme/coslink_theme.dart';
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

  void _selectTab(String tab) {
    if (_tab == tab) return;
    setState(() => _tab = tab);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.auth.state;
    final scheme = Theme.of(context).colorScheme;
    return CoslinkPage(
      title: '消息中心',
      subtitle: '会话与通知都会汇总在这里',
      children: [
        if (state.restoring) ...[
          const LinearProgressIndicator(),
          const SizedBox(height: CoslinkSpace.sm + 2),
          Text(
            '正在恢复登录状态…',
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13.5),
          ),
        ] else if (!state.signedIn) ...[
          Text(
            '登录后即可查看预约通知与站内私信。',
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13.5),
          ),
          const SizedBox(height: CoslinkSpace.md),
          const AuthForm(),
        ] else ...[
          _MessageTabs(
            notificationsSelected: _tab == _tabNotifications,
            onSelectNotifications: () => _selectTab(_tabNotifications),
            onSelectConversations: () => _selectTab(_tabConversations),
          ),
          const SizedBox(height: CoslinkSpace.lg),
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

/// 通知 / 私信分段切换：深青选中块 + 纸面浅底轨道，替代两枚独立 FilterChip。
class _MessageTabs extends StatelessWidget {
  const _MessageTabs({
    required this.notificationsSelected,
    required this.onSelectNotifications,
    required this.onSelectConversations,
  });

  final bool notificationsSelected;
  final VoidCallback onSelectNotifications;
  final VoidCallback onSelectConversations;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 3),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(CoslinkRadius.control),
        border: Border.all(color: scheme.outline),
      ),
      child: Row(
        children: [
          Expanded(
            child: _MessageTab(
              label: '通知',
              selected: notificationsSelected,
              onTap: onSelectNotifications,
            ),
          ),
          Expanded(
            child: _MessageTab(
              label: '私信',
              selected: !notificationsSelected,
              onTap: onSelectConversations,
            ),
          ),
        ],
      ),
    );
  }
}

class _MessageTab extends StatelessWidget {
  const _MessageTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : CoslinkMotion.state;
    return Semantics(
      button: true,
      selected: selected,
      child: SizedBox(
        height: 48,
        child: AnimatedContainer(
          duration: duration,
          curve: CoslinkMotion.settle,
          decoration: BoxDecoration(
            color: selected ? scheme.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(CoslinkRadius.small),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: BorderRadius.circular(CoslinkRadius.small),
              onTap: onTap,
              child: Center(
                child: Text(
                  label,
                  style: TextStyle(
                    color: selected
                        ? scheme.onPrimary
                        : scheme.onSurfaceVariant,
                    fontSize: 14.5,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
