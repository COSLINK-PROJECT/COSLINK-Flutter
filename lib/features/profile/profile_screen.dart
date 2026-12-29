import 'package:material_ui/material_ui.dart';

import '../../core/theme/coslink_theme.dart';
import '../../shared/widgets/state_views.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 126),
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        children: [
          PageHeading(
            title: '我的',
            subtitle: '账号与创作足迹',
            trailing: IconButton(
              tooltip: '设置',
              onPressed: () => _showPlaceholder(context, '设置'),
              icon: const Icon(Icons.settings_outlined, size: 21),
              style: IconButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: CoslinkColors.ink,
                side: const BorderSide(color: CoslinkColors.line),
              ),
            ),
          ),
          const SizedBox(height: 16),
          _GuestProfileCard(
            onLogin: () => _showAuthPlaceholder(context, '登录'),
            onRegister: () => _showAuthPlaceholder(context, '注册'),
          ),
          const SizedBox(height: 13),
          const Row(
            children: [
              Expanded(
                child: _StatCard(icon: Icons.article_outlined, label: '动态'),
              ),
              SizedBox(width: 9),
              Expanded(
                child: _StatCard(
                  icon: Icons.bookmark_border_rounded,
                  label: '收藏',
                ),
              ),
              SizedBox(width: 9),
              Expanded(
                child: _StatCard(
                  icon: Icons.receipt_long_outlined,
                  label: '订单',
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          const Text(
            '常用功能',
            style: TextStyle(
              color: CoslinkColors.ink,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: CoslinkColors.line),
            ),
            child: Column(
              children: [
                _MenuTile(
                  icon: Icons.dynamic_feed_outlined,
                  title: '我的动态',
                  caption: '查看发布过的内容',
                  onTap: () => _showPlaceholder(context, '我的动态'),
                ),
                const Divider(indent: 60, endIndent: 16),
                _MenuTile(
                  icon: Icons.bookmark_border_rounded,
                  title: '我的收藏',
                  caption: '收藏的灵感与服务',
                  onTap: () => _showPlaceholder(context, '我的收藏'),
                ),
                const Divider(indent: 60, endIndent: 16),
                _MenuTile(
                  icon: Icons.receipt_long_outlined,
                  title: '服务订单',
                  caption: '预约与交付进度',
                  onTap: () => _showPlaceholder(context, '服务订单'),
                ),
                const Divider(indent: 60, endIndent: 16),
                _MenuTile(
                  icon: Icons.settings_outlined,
                  title: '设置',
                  caption: '通知、隐私与账号安全',
                  onTap: () => _showPlaceholder(context, '设置'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const Center(
            child: Text(
              'COSLINK Flutter Skeleton · v0.1.0',
              style: TextStyle(
                color: Color(0xFF8A9992),
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.2,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showAuthPlaceholder(BuildContext context, String action) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: Icon(
          action == '登录' ? Icons.login_rounded : Icons.person_add_alt_1_rounded,
          color: CoslinkColors.primary,
          size: 34,
        ),
        title: Text(
          '$action账号',
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        content: const Text(
          '当前是游客演示模式。登录、注册与 Token 管理会在下一阶段接入 PHP 鉴权接口。',
          style: TextStyle(height: 1.55),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            style: FilledButton.styleFrom(
              backgroundColor: CoslinkColors.primary,
            ),
            child: const Text('知道了'),
          ),
        ],
      ),
    );
  }

  Future<void> _showPlaceholder(BuildContext context, String name) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(
          Icons.construction_rounded,
          color: CoslinkColors.primary,
          size: 34,
        ),
        title: Text(name, style: const TextStyle(fontWeight: FontWeight.w800)),
        content: const Text(
          '这个入口已经预留，后续会和对应的 PHP 接口一起补齐。',
          style: TextStyle(height: 1.55),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            style: FilledButton.styleFrom(
              backgroundColor: CoslinkColors.primary,
            ),
            child: const Text('知道了'),
          ),
        ],
      ),
    );
  }
}

class _GuestProfileCard extends StatelessWidget {
  const _GuestProfileCard({required this.onLogin, required this.onRegister});

  final VoidCallback onLogin;
  final VoidCallback onRegister;

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 17),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF2D5C54), Color(0xFF173F37)],
        ),
        boxShadow: [
          BoxShadow(
            color: CoslinkColors.primaryDeep.withAlpha(36),
            blurRadius: 24,
            spreadRadius: -6,
            offset: const Offset(0, 11),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  color: Colors.white.withAlpha(22),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withAlpha(42),
                    width: 1.4,
                  ),
                ),
                child: const Icon(
                  Icons.person_rounded,
                  color: Color(0xFFE4F4EC),
                  size: 30,
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Text(
                          '游客模式',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        SizedBox(width: 7),
                        PillTag(
                          label: '未登录',
                          background: Color(0x33FFFFFF),
                          foreground: Color(0xFFE2F2EA),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      '登录后管理动态、收藏与服务订单',
                      style: TextStyle(
                        color: Colors.white.withAlpha(180),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: onLogin,
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFE4F2E1),
                    foregroundColor: CoslinkColors.primaryDeep,
                    minimumSize: const Size.fromHeight(42),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text(
                    '登录',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: OutlinedButton(
                  onPressed: onRegister,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Color(0x55FFFFFF)),
                    minimumSize: const Size.fromHeight(42),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text(
                    '注册',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: CoslinkColors.line),
      ),
      child: Column(
        children: [
          Icon(icon, color: CoslinkColors.primary, size: 20),
          const SizedBox(height: 6),
          const Text(
            '0',
            style: TextStyle(
              color: CoslinkColors.ink,
              fontSize: 17,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 1),
          Text(
            label,
            style: const TextStyle(color: CoslinkColors.muted, fontSize: 11),
          ),
        ],
      ),
    );
  }
}

class _MenuTile extends StatelessWidget {
  const _MenuTile({
    required this.icon,
    required this.title,
    required this.caption,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String caption;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(22),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 11, 12),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: CoslinkColors.mintLight,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: CoslinkColors.primary, size: 19),
            ),
            const SizedBox(width: 10),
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
            const Icon(
              Icons.chevron_right_rounded,
              color: Color(0xFF98A69F),
              size: 21,
            ),
          ],
        ),
      ),
    );
  }
}
