import 'package:material_ui/material_ui.dart';

import '../../../core/models/community_models.dart';
import '../../../core/theme/coslink_theme.dart';
import '../../../core/utils/format.dart';
import '../../../shared/widgets/author_avatar.dart';
import '../../../shared/widgets/data_image.dart';
import '../../../shared/widgets/state_views.dart';

class PostCard extends StatelessWidget {
  const PostCard({
    super.key,
    required this.post,
    this.onTap,
    this.expandedBody = false,
    this.showDetailHint = true,
  });

  final CommunityPost post;
  final VoidCallback? onTap;
  final bool expandedBody;
  final bool showDetailHint;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: CoslinkColors.primaryDeep.withAlpha(10),
            blurRadius: 22,
            offset: const Offset(0, 9),
          ),
        ],
      ),
      child: Material(
        color: Colors.white,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: CoslinkColors.line),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 15, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    AuthorAvatar(name: post.author.nickname),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  post.author.nickname,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: CoslinkColors.ink,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              if (post.isMine) ...[
                                const SizedBox(width: 6),
                                const PillTag(
                                  label: '我的',
                                  background: CoslinkColors.mintLight,
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            relativeTime(post.createdAt),
                            style: const TextStyle(
                              color: CoslinkColors.muted,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (onTap != null)
                      const Icon(
                        Icons.more_horiz_rounded,
                        color: Color(0xFF97A59F),
                        size: 21,
                      ),
                  ],
                ),
                const SizedBox(height: 13),
                Text(
                  post.body,
                  maxLines: expandedBody ? null : 6,
                  overflow: expandedBody ? null : TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: CoslinkColors.ink,
                    fontSize: 14.5,
                    height: 1.58,
                  ),
                ),
                if (post.image != null) ...[
                  const SizedBox(height: 13),
                  RemoteOrDataImage(
                    source: post.image,
                    height: 198,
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
                    if (showDetailHint && onTap != null)
                      const Row(
                        children: [
                          Text(
                            '查看详情',
                            style: TextStyle(
                              color: CoslinkColors.primary,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          SizedBox(width: 2),
                          Icon(
                            Icons.chevron_right_rounded,
                            color: CoslinkColors.primary,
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
    final color = active ? const Color(0xFFC55A55) : CoslinkColors.muted;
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
