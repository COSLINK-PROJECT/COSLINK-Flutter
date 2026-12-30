import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/models/community_models.dart';
import '../../core/theme/coslink_theme.dart';
import '../../shared/widgets/detail_scaffold.dart';
import '../../shared/widgets/state_views.dart';
import '../auth/auth_form.dart';
import 'blocked_users_screen.dart';
import 'favorites_screen.dart';
import 'post_detail_screen.dart';
import 'widgets/post_card.dart';

class UserProfileScreen extends StatefulWidget {
  const UserProfileScreen({super.key, required this.userId});
  final int userId;
  @override
  State<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen>
    with CommunityPages<UserProfileScreen, CommunityPost> {
  CommunityUserProfile? _profile;
  bool _login = false, _missing = false;
  @override
  bool get privatePage => false;
  @override
  int itemId(CommunityPost item) => item.id;
  @override
  void resetHeader() {
    _profile = null;
    _login = _missing = false;
  }

  @override
  Future<({List<CommunityPost> items, int total})> fetchPage(int page) async {
    if (page == 1) {
      final ticket = generation;
      try {
        final profile = await repo.userProfile(widget.userId);
        if (!mounted || ticket != generation) {
          return (items: <CommunityPost>[], total: 0);
        }
        setState(() => _profile = profile);
        if (profile.blockedByMe) return (items: <CommunityPost>[], total: 0);
      } on ApiException catch (e) {
        if (ticket == generation) _missing = e.status == 404;
        rethrow;
      }
    }
    final data = await repo.userPosts(widget.userId, page: page);
    return (items: data.items, total: data.total);
  }

  Future<void> _change(
    CommunityUserProfile profile, {
    bool block = false,
  }) async {
    if (!signedIn) {
      setState(() => _login = true);
      return;
    }
    final ticket = generation;
    if (block) {
      if (!await confirmCommunityBlock(
            context,
            profile.displayName,
            unblock: profile.blockedByMe,
          ) ||
          !mounted ||
          ticket != generation) {
        return;
      }
      await perform(() async {
        await (profile.blockedByMe
            ? repo.unblock(profile.id)
            : repo.block(profile.id));
      }, refresh: true);
    } else {
      await perform(() async {
        final result = await (profile.followedByMe
            ? repo.unfollow(profile.id)
            : repo.follow(profile.id));
        if (mounted && ticket == generation) {
          _profile = profile.copyWith(
            followedByMe: result.following,
            followersCount: result.followersCount,
          );
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = _profile;
    final disabled = busy || loading;
    final scheme = Theme.of(context).colorScheme;
    final bodyColor = scheme.brightness == Brightness.dark
        ? CoslinkColors.darkBody
        : CoslinkColors.body;
    return DetailScaffold(
      title: '用户主页',
      onRefresh: reload,
      actions: [
        if (signedIn)
          IconButton(
            tooltip: '黑名单',
            onPressed: disabled ? null : () => open(const BlockedUsersScreen()),
            icon: const Icon(Icons.block_rounded, size: 21),
          ),
      ],
      children: [
        if (_missing)
          ErrorStateCard(
            title: '无法查看主页',
            message: error ?? '用户不存在',
            onRetry: reload,
          )
        else ...[
          if (p != null) ...[
            // 编辑式个人页头：纸面头像 + 大标题，不再使用整块深绿 Hero 卡片。
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                communityAvatar(p.displayName, p.avatar, size: 64),
                const SizedBox(width: CoslinkSpace.base),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        p.displayName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: scheme.onSurface,
                          fontSize: 26,
                          fontWeight: FontWeight.w700,
                          height: 1.18,
                          letterSpacing: -0.6,
                        ),
                      ),
                      if (p.city.isNotEmpty) ...[
                        const SizedBox(height: CoslinkSpace.xs),
                        Text(
                          p.city,
                          style: TextStyle(
                            color: scheme.onSurfaceVariant,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            if (p.bio.isNotEmpty) ...[
              const SizedBox(height: CoslinkSpace.base),
              Text(
                p.bio,
                style: TextStyle(
                  color: bodyColor,
                  fontSize: 14.5,
                  height: 1.65,
                ),
              ),
            ],
            const SizedBox(height: CoslinkSpace.lg),
            DecoratedBox(
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(color: scheme.outline),
                  bottom: BorderSide(color: scheme.outline),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: CoslinkSpace.md),
                child: Row(
                  children: [
                    for (final (label, count) in [
                      ('作品', p.stats.posts),
                      ('粉丝', p.stats.followers),
                      ('关注', p.stats.following),
                    ])
                      Expanded(
                        child: Column(
                          children: [
                            Text(
                              '$count',
                              style: TextStyle(
                                color: scheme.onSurface,
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                                height: 1.2,
                                letterSpacing: -0.3,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              label,
                              style: TextStyle(
                                color: scheme.onSurfaceVariant,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (!p.isMine) ...[
              const SizedBox(height: CoslinkSpace.base),
              Wrap(
                spacing: CoslinkSpace.sm,
                runSpacing: CoslinkSpace.sm,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (!p.blockedByMe)
                    FilledButton(
                      onPressed: disabled ? null : () => _change(p),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 44),
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                      ),
                      child: Text(p.followedByMe ? '取消关注' : '关注用户'),
                    ),
                  TextButton(
                    onPressed: disabled ? null : () => _change(p, block: true),
                    child: Text(p.blockedByMe ? '解除拉黑' : '拉黑'),
                  ),
                ],
              ),
            ],
            if (_login && !signedIn) ...[
              const SizedBox(height: CoslinkSpace.md),
              Text(
                '请先登录或注册，再与对方互动。',
                style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
              ),
              const SizedBox(height: CoslinkSpace.sm),
              const AuthForm(),
            ],
            const SizedBox(height: CoslinkSpace.xl),
            if (!p.blockedByMe) ...[
              Text(
                p.isMine ? '我的作品' : 'TA 的作品',
                style: TextStyle(
                  color: scheme.onSurface,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(height: CoslinkSpace.md),
            ],
          ],
          ...pageBody(
            p?.blockedByMe == true
                ? const EmptyStateCard(
                    icon: Icons.block_rounded,
                    title: '你已拉黑该用户',
                    message: '解除拉黑后可以重新查看作品。',
                  )
                : const EmptyStateCard(
                    icon: Icons.photo_library_outlined,
                    title: '暂无公开作品',
                    message: '公开发布的动态会显示在这里。',
                  ),
            (post) => PostCard(
              post: post,
              onTap: () =>
                  open(PostDetailScreen(postId: post.id, initialPost: post)),
            ),
          ),
        ],
      ],
    );
  }
}
