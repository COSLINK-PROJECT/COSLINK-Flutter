import 'package:material_ui/material_ui.dart';

import '../../core/theme/coslink_theme.dart';
import '../../shared/widgets/state_views.dart';

class MessagesScreen extends StatelessWidget {
  const MessagesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 126),
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        children: const [
          PageHeading(
            title: '消息',
            subtitle: '会话与通知都会汇总在这里',
            trailing: PillTag(
              label: '待接入',
              background: Color(0xFFFFF2DE),
              foreground: Color(0xFF9A6423),
              icon: Icons.schedule_rounded,
            ),
          ),
          SizedBox(height: 16),
          _MessageHero(),
          SizedBox(height: 18),
          EmptyStateCard(
            icon: Icons.chat_bubble_outline_rounded,
            title: '还没有新消息',
            message: '登录并接入会话接口后，与妆娘、毛娘和摄影师的沟通会出现在这里。',
          ),
          SizedBox(height: 18),
          _NoticeTile(
            icon: Icons.favorite_border_rounded,
            title: '互动通知',
            caption: '点赞、评论与关注提醒',
            tint: Color(0xFFFBEBEF),
            accent: Color(0xFFB15E73),
          ),
          SizedBox(height: 10),
          _NoticeTile(
            icon: Icons.campaign_outlined,
            title: '系统通知',
            caption: '订单状态与平台公告',
            tint: Color(0xFFEAF3F8),
            accent: Color(0xFF4F7E95),
          ),
        ],
      ),
    );
  }
}

class _MessageHero extends StatelessWidget {
  const _MessageHero();

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      padding: const EdgeInsets.all(19),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF2D5C54), Color(0xFF173F37)],
        ),
        boxShadow: [
          BoxShadow(
            color: CoslinkColors.primaryDeep.withAlpha(34),
            blurRadius: 22,
            spreadRadius: -6,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: Colors.white.withAlpha(22),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white.withAlpha(36)),
            ),
            child: const Icon(
              Icons.mark_email_unread_rounded,
              color: Color(0xFFDFF3EA),
              size: 27,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '保持连接',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '会话、互动提醒和服务进度，后续都会在这里即时同步。',
                  style: TextStyle(
                    color: Colors.white.withAlpha(184),
                    fontSize: 12.5,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NoticeTile extends StatelessWidget {
  const _NoticeTile({
    required this.icon,
    required this.title,
    required this.caption,
    required this.tint,
    required this.accent,
  });

  final IconData icon;
  final String title;
  final String caption;
  final Color tint;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: CoslinkColors.line),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: tint,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: accent, size: 21),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: CoslinkColors.ink,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  caption,
                  style: const TextStyle(
                    color: CoslinkColors.muted,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          const PillTag(label: '待接入', background: CoslinkColors.mintLight),
        ],
      ),
    );
  }
}
