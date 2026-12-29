import 'package:material_ui/material_ui.dart';

import '../../core/auth/auth_controller.dart';
import '../../core/models/user.dart';
import '../../core/state/app_scope.dart';
import '../../shared/widgets/author_avatar.dart';
import '../../shared/widgets/data_image.dart';
import '../../shared/widgets/detail_scaffold.dart';
import '../../shared/widgets/photo_picker.dart';
import '../../shared/widgets/state_views.dart';
import '../auth/auth_form.dart';
import '../bookings/bookings_screen.dart';
import '../community/blocked_users_screen.dart';
import '../community/favorites_screen.dart';
import '../community/user_profile_screen.dart';
import '../creators/creator_screen.dart';
import '../exhibitions/my_exhibitions_screen.dart';
import '../products/favorite_products_screen.dart';
import '../products/my_products_screen.dart';
import '../settings/settings_screen.dart';
import 'edit_profile_screen.dart';

/// 「我的」Tab：恢复登录 / 内嵌登录注册 / 账号资料与常用入口。
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  void _open(BuildContext context, Widget page) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    final state = context.auth.state;
    final scheme = Theme.of(context).colorScheme;

    final List<Widget> body;
    if (state.restoring) {
      body = const [SizedBox(height: 16), _RestoringCard()];
    } else if (!state.signedIn) {
      body = const [
        SizedBox(height: 16),
        EmptyStateCard(
          icon: Icons.person_outline_rounded,
          title: '欢迎来到 COSLINK',
          message: '登录或注册后即可管理个人资料、预约与创作内容。',
        ),
        SizedBox(height: 14),
        AuthForm(),
      ];
    } else {
      body = _signedInBody(context, state);
    }

    return CoslinkPage(
      title: '我的',
      subtitle: '账号与创作足迹',
      trailing: IconButton(
        tooltip: '设置',
        onPressed: () => _open(context, const SettingsScreen()),
        icon: const Icon(Icons.settings_outlined, size: 21),
        style: IconButton.styleFrom(
          backgroundColor: scheme.surface,
          foregroundColor: scheme.onSurface,
          side: BorderSide(color: scheme.outline),
        ),
      ),
      children: [
        ...body,
        const SizedBox(height: 16),
        OutlinedButton(
          onPressed: () =>
              _open(context, const BookingsScreen(initialRole: 'customer')),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          child: const Text('我的预约'),
        ),
      ],
    );
  }

  List<Widget> _signedInBody(BuildContext context, AccountState state) {
    final auth = context.auth;
    final scheme = Theme.of(context).colorScheme;
    final user = state.user;
    final busy = state.busy;

    return [
      const SizedBox(height: 16),
      if (user != null) ...[
        _IdentityCard(user: user),
        const SizedBox(height: 14),
        _MenuCard(
          enabled: !busy,
          items: [
            _MenuItem(
              icon: Icons.edit_outlined,
              label: '编辑资料',
              onTap: () => _open(context, const EditProfileScreen()),
            ),
            _MenuItem(
              icon: Icons.star_outline_rounded,
              label: '创作者中心',
              onTap: () => _open(context, const CreatorScreen()),
            ),
            _MenuItem(
              icon: Icons.confirmation_number_outlined,
              label: '我的漫展',
              onTap: () => _open(context, const MyExhibitionsScreen()),
            ),
            _MenuItem(
              icon: Icons.inventory_2_outlined,
              label: '我的商品',
              onTap: () => _open(context, const MyProductsScreen()),
            ),
            _MenuItem(
              icon: Icons.favorite_border_rounded,
              label: '我的收藏',
              onTap: () => _open(context, const FavoriteProductsScreen()),
            ),
            _MenuItem(
              icon: Icons.account_circle_outlined,
              label: '我的社区主页',
              onTap: () => _open(context, UserProfileScreen(userId: user.id)),
            ),
            _MenuItem(
              icon: Icons.bookmark_outline_rounded,
              label: '社区收藏',
              onTap: () => _open(context, const FavoritesScreen()),
            ),
            _MenuItem(
              icon: Icons.block_rounded,
              label: '黑名单',
              onTap: () => _open(context, const BlockedUsersScreen()),
            ),
            _MenuItem(
              icon: Icons.settings_outlined,
              label: '设置与账号安全',
              onTap: () => _open(context, const SettingsScreen()),
            ),
          ],
        ),
      ] else ...[
        _LoadingProfileCard(busy: busy),
      ],
      if (state.temporary) ...[
        const SizedBox(height: 12),
        Text(
          '设备无法安全保存登录信息，本次登录仅在应用运行期间有效。',
          style: TextStyle(
            color: scheme.onSurfaceVariant,
            fontSize: 12.5,
            height: 1.45,
          ),
        ),
      ],
      if (state.error != null) ...[
        const SizedBox(height: 12),
        Text(
          state.error!,
          style: TextStyle(color: scheme.error, fontSize: 13, height: 1.4),
        ),
      ],
      const SizedBox(height: 16),
      Row(
        children: [
          FilledButton.tonal(
            onPressed: busy ? null : () => auth.refreshProfile(),
            child: Text(busy ? '处理中…' : '刷新资料'),
          ),
          const SizedBox(width: 12),
          TextButton(
            onPressed: busy ? null : () => auth.logout(),
            child: const Text('退出登录'),
          ),
        ],
      ),
    ];
  }
}

class _RestoringCard extends StatelessWidget {
  const _RestoringCard();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: scheme.outline),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              color: scheme.primary,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              '正在恢复登录状态…',
              style: TextStyle(
                color: scheme.onSurface,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LoadingProfileCard extends StatelessWidget {
  const _LoadingProfileCard({required this.busy});

  final bool busy;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: scheme.outline),
      ),
      child: Row(
        children: [
          if (busy)
            SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2.2,
                color: scheme.primary,
              ),
            )
          else
            Icon(Icons.person_outline_rounded, color: scheme.primary, size: 22),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              '正在获取资料…',
              style: TextStyle(
                color: scheme.onSurface,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _IdentityCard extends StatelessWidget {
  const _IdentityCard({required this.user});

  final User user;

  @override
  Widget build(BuildContext context) {
    final avatar = decodeAvatar(user.avatar);
    final summary = [
      user.city,
      user.bio,
    ].where((part) => part.trim().isNotEmpty).join('  ·  ');
    const foreground = Color(0xFFF1F8ED);

    return BrandHeroCard(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (avatar != null)
                PhotoPreview(
                  avatar,
                  height: 56,
                  width: 56,
                  borderRadius: BorderRadius.circular(28),
                )
              else
                AuthorAvatar(name: user.nickname, size: 56),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user.nickname,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: foreground,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      user.accountLabel.trim().isEmpty
                          ? '未绑定邮箱或手机号'
                          : user.accountLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: foreground.withAlpha(190),
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (summary.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              summary,
              style: TextStyle(
                color: foreground.withAlpha(215),
                fontSize: 13,
                height: 1.45,
              ),
            ),
          ],
          const SizedBox(height: 16),
          Container(height: 1, color: Colors.white.withAlpha(46)),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                user.creator ? '已认证创作者' : '创作者未认证',
                style: TextStyle(
                  color: foreground.withAlpha(225),
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                'ID ${user.id}',
                style: TextStyle(
                  color: foreground.withAlpha(225),
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MenuItem {
  const _MenuItem({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
}

class _MenuCard extends StatelessWidget {
  const _MenuCard({required this.enabled, required this.items});

  final bool enabled;
  final List<_MenuItem> items;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: scheme.outline),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const Divider(indent: 52, endIndent: 14),
            _MenuTile(item: items[i], enabled: enabled),
          ],
        ],
      ),
    );
  }
}

class _MenuTile extends StatelessWidget {
  const _MenuTile({required this.item, required this.enabled});

  final _MenuItem item;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: enabled ? item.onTap : null,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 12, 16),
        child: Row(
          children: [
            Icon(
              item.icon,
              size: 21,
              color: enabled
                  ? scheme.primary
                  : scheme.onSurfaceVariant.withAlpha(130),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                item.label,
                style: TextStyle(
                  color: enabled ? scheme.onSurface : scheme.onSurfaceVariant,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 22,
              color: scheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}
