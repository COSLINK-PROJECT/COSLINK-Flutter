import 'package:material_ui/material_ui.dart';

import '../../../core/models/community_models.dart';
import '../../../core/theme/coslink_theme.dart';
import '../../../core/utils/format.dart';
import '../../../shared/widgets/author_avatar.dart';
import '../../../shared/widgets/state_views.dart';
import 'post_media.dart';
import 'status_badge.dart';

/// 动态类型图标：与类型徽标文案配合使用。
IconData communityPostTypeIcon(String type) {
  switch (type) {
    case videoPost:
      return Icons.play_circle_outline_rounded;
    case workShowcase:
      return Icons.auto_awesome_outlined;
    case serviceUpdate:
      return Icons.design_services_outlined;
    case eventPost:
      return Icons.event_outlined;
    default:
      return Icons.photo_library_outlined;
  }
}

/// 动态卡片：纸面上唯一需要边界的白底圆角（18）容器，细描边、无投影。
/// 类型徽标、标题、正文、媒体（[PostMedia]）、话题、作者（可点进主页）、
/// 点赞/评论/收藏计数与状态徽标；整卡可点（仅 published）进入详情。
class PostCard extends StatelessWidget {
  const PostCard({
    super.key,
    required this.post,
    this.onTap,
    this.onAuthorTap,
    this.expandedBody = false,
    this.showDetailHint = true,
    this.imageHeight = 210,
    this.footer,
    this.authorAction,
  });

  final CommunityPost post;
  final VoidCallback? onTap;

  /// 点击头像 / 昵称进入用户主页。
  final VoidCallback? onAuthorTap;
  final bool expandedBody;
  final bool showDetailHint;
  final double imageHeight;

  /// 卡片底部附加操作（例如收藏页的「取消收藏」），不触发整卡点击。
  final Widget? footer, authorAction;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bodyColor = scheme.brightness == Brightness.dark
        ? CoslinkColors.darkBody
        : CoslinkColors.body;
    final published = post.isPublished;
    final canOpen = published && onTap != null;
    final title = post.title?.trim() ?? '';
    final hasMedia =
        post.media.isNotEmpty ||
        (post.image != null && post.image!.trim().isNotEmpty);

    return Material(
      color: scheme.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: CoslinkRadius.cardAll,
        side: BorderSide(color: scheme.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: canOpen ? onTap : null,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                CoslinkSpace.base,
                CoslinkSpace.base,
                CoslinkSpace.base,
                CoslinkSpace.md,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: InkWell(
                          key: Key('post-author-${post.id}'),
                          onTap: onAuthorTap,
                          borderRadius: BorderRadius.circular(
                            CoslinkRadius.small,
                          ),
                          child: Row(
                            children: [
                              AuthorAvatar(
                                name: post.author.displayName,
                                size: 44,
                              ),
                              const SizedBox(width: CoslinkSpace.md),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            post.author.displayName,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: scheme.onSurface,
                                              fontSize: 14.5,
                                              fontWeight: FontWeight.w700,
                                              letterSpacing: -0.1,
                                            ),
                                          ),
                                        ),
                                        if (post.isMine) ...[
                                          const SizedBox(width: 6),
                                          PillTag(
                                            label: '我的',
                                            background:
                                                scheme.secondaryContainer,
                                            foreground:
                                                scheme.onSecondaryContainer,
                                          ),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      formatCommunityTime(
                                        post.createdAt?.toIso8601String(),
                                      ),
                                      style: TextStyle(
                                        color: scheme.onSurfaceVariant,
                                        fontSize: 11.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: CoslinkSpace.sm),
                      authorAction ??
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              PillTag(
                                label: communityPostTypeLabel(post.postType),
                                icon: communityPostTypeIcon(post.postType),
                              ),
                              if (!published) ...[
                                const SizedBox(height: CoslinkSpace.xs),
                                CommunityStatusBadge(status: post.status),
                              ],
                            ],
                          ),
                    ],
                  ),
                  const SizedBox(height: CoslinkSpace.md),
                  if (authorAction != null) ...[
                    PillTag(
                      label: communityPostTypeLabel(post.postType),
                      icon: communityPostTypeIcon(post.postType),
                    ),
                    const SizedBox(height: CoslinkSpace.sm),
                  ],
                  if (title.isNotEmpty) ...[
                    Text(
                      title,
                      maxLines: expandedBody ? null : 2,
                      overflow: expandedBody ? null : TextOverflow.ellipsis,
                      style: TextStyle(
                        color: scheme.onSurface,
                        fontSize: 19,
                        height: 1.35,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.35,
                      ),
                    ),
                    const SizedBox(height: CoslinkSpace.sm),
                  ],
                  Text(
                    post.body,
                    maxLines: expandedBody ? null : 8,
                    overflow: expandedBody ? null : TextOverflow.ellipsis,
                    style: TextStyle(
                      color: bodyColor,
                      fontSize: 15,
                      height: 1.68,
                    ),
                  ),
                  if (hasMedia) ...[
                    const SizedBox(height: CoslinkSpace.md),
                    PostMedia(
                      post: post,
                      detail: expandedBody,
                      maxHeight: imageHeight,
                    ),
                  ],
                  if (post.topics.isNotEmpty) ...[
                    const SizedBox(height: CoslinkSpace.md),
                    Wrap(
                      spacing: CoslinkSpace.md,
                      runSpacing: CoslinkSpace.xs,
                      children: [
                        for (final topic in post.topics)
                          Text(
                            '#${topic.name}',
                            style: TextStyle(
                              color: scheme.primary,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              height: 1.3,
                            ),
                          ),
                      ],
                    ),
                  ],
                  if (!expandedBody) ...[
                    const SizedBox(height: CoslinkSpace.md),
                    Wrap(
                      spacing: CoslinkSpace.base,
                      runSpacing: CoslinkSpace.sm,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _Metric(
                          icon: post.likedByMe
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          label: '赞 ${post.likeCount}',
                          active: post.likedByMe,
                        ),
                        _Metric(
                          icon: Icons.mode_comment_outlined,
                          label: '评论 ${post.commentCount}',
                        ),
                        _Metric(
                          icon: post.favoritedByMe
                              ? Icons.bookmark_rounded
                              : Icons.bookmark_border_rounded,
                          label: '收藏 ${post.favoriteCount}',
                          active: post.favoritedByMe,
                        ),
                        if (!published)
                          Text(
                            '仅自己可见',
                            style: TextStyle(
                              color: scheme.onSurfaceVariant,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          )
                        else if (showDetailHint && canOpen)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '查看详情',
                                style: TextStyle(
                                  color: scheme.primary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(width: 2),
                              Icon(
                                Icons.chevron_right_rounded,
                                color: scheme.primary,
                                size: 17,
                              ),
                            ],
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (footer != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                CoslinkSpace.sm,
                0,
                CoslinkSpace.sm,
                CoslinkSpace.sm,
              ),
              child: footer,
            ),
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({
    required this.icon,
    required this.label,
    this.active = false,
  });

  final IconData icon;
  final String label;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = active ? scheme.primary : scheme.onSurfaceVariant;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 17, color: color),
        const SizedBox(width: CoslinkSpace.xs),
        Text(
          label,
          style: TextStyle(
            color: color,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
