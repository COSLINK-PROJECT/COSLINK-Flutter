import 'package:material_ui/material_ui.dart';

import '../../../core/models/community_models.dart';
import '../../../core/theme/coslink_theme.dart';
import '../../../core/utils/format.dart';
import '../../../shared/widgets/author_avatar.dart';
import '../../../shared/widgets/data_image.dart';
import '../../../shared/widgets/state_views.dart';
import 'status_badge.dart';

/// 动态卡片：列表里整卡可点（仅 published），非公开状态展示审核徽标与「仅自己可见」。
class PostCard extends StatelessWidget {
  const PostCard({
    super.key,
    required this.post,
    this.onTap,
    this.expandedBody = false,
    this.showDetailHint = true,
    this.imageHeight = 210,
  });

  final CommunityPost post;
  final VoidCallback? onTap;
  final bool expandedBody;
  final bool showDetailHint;
  final double imageHeight;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final published = post.isPublished;
    final canOpen = published && onTap != null;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: CoslinkColors.primaryDeep.withAlpha(12),
            blurRadius: 22,
            offset: const Offset(0, 9),
          ),
        ],
      ),
      child: Material(
        color: scheme.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: scheme.outline),
        ),
        child: InkWell(
          onTap: canOpen ? onTap : null,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 15, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    AuthorAvatar(name: post.author.displayName),
                    const SizedBox(width: 10),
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
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              if (post.isMine) ...[
                                const SizedBox(width: 6),
                                PillTag(
                                  label: '我的',
                                  background: scheme.secondaryContainer,
                                  foreground: scheme.onSecondaryContainer,
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            formatCommunityTime(
                              post.createdAt?.toIso8601String(),
                            ),
                            style: TextStyle(
                              color: scheme.onSurfaceVariant,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (!published) ...[
                      const SizedBox(width: 8),
                      CommunityStatusBadge(status: post.status),
                    ],
                  ],
                ),
                const SizedBox(height: 13),
                Text(
                  post.body,
                  maxLines: expandedBody ? null : 8,
                  overflow: expandedBody ? null : TextOverflow.ellipsis,
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontSize: 14.5,
                    height: 1.58,
                  ),
                ),
                if (post.image != null) ...[
                  const SizedBox(height: 13),
                  RemoteOrDataImage(
                    source: post.image,
                    height: imageHeight,
                    borderRadius: BorderRadius.circular(18),
                  ),
                ],
                const SizedBox(height: 13),
                Row(
                  children: [
                    _Metric(
                      icon: post.likedByMe
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      label: '赞 ${post.likeCount}',
                      active: post.likedByMe,
                    ),
                    const SizedBox(width: 16),
                    _Metric(
                      icon: Icons.mode_comment_outlined,
                      label: '评论 ${post.commentCount}',
                    ),
                    const Spacer(),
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
                        children: [
                          Text(
                            '查看详情',
                            style: TextStyle(
                              color: scheme.primary,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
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
            ),
          ),
        ),
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.icon, required this.label, this.active = false});

  final IconData icon;
  final String label;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = active ? scheme.error : scheme.onSurfaceVariant;
    return Row(
      children: [
        Icon(icon, size: 17, color: color),
        const SizedBox(width: 4),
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
