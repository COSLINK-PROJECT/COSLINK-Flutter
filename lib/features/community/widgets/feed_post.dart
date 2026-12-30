import 'package:material_ui/material_ui.dart';

import '../../../core/models/community_models.dart';
import '../../../core/theme/coslink_theme.dart';
import '../../../core/utils/format.dart';
import '../../../shared/widgets/author_avatar.dart';
import '../../../shared/widgets/editorial.dart';
import 'post_media.dart';
import 'reaction_button.dart';
import 'status_badge.dart';

/// 装裱像框式时间线条目：外框 + 5px 衬边卡纸 + 同心内框，明确划定每条动态的边界。
///
/// 外层铺在暖纸底（`scaffoldBackgroundColor`）上，左右留 16、上下间距 12；
/// 外框圆角 18 配克制的深青墨调描边与极浅卡纸衬边，内框同心圆角 13 承托白色画布。
/// 顶部为作者头像 / 昵称 / 时间 / 类型行，主体（标题、正文、深青话题、居中媒体）
/// 占满画框宽度，底部分隔线下方为评论 / 点赞 / 收藏三等分操作栏与可选 [footer]。
///
/// 未发布动态（[CommunityPost.isPublished] 为 `false`）不可互动：正文与评论不响应点击，
/// 点赞 / 收藏禁用（[ReactionButton] 收到 `onPressed: null` 且 `signedIn: false`）；
/// 作者主页入口与 [footer]（例如「编辑动态」）仍保留。
class FeedPost extends StatelessWidget {
  const FeedPost({
    super.key,
    required this.post,
    required this.onTap,
    required this.onAuthorTap,
    required this.onLike,
    required this.onFavorite,
    required this.signedIn,
    this.footer,
  });

  final CommunityPost post;

  /// 点击正文 / 话题 / 媒体 / 评论进入详情；未发布动态不会触发。
  final VoidCallback? onTap;

  /// 点击头像或作者行进入作者主页（未发布动态仍保留）。
  final VoidCallback onAuthorTap;

  /// 点赞 / 收藏；未发布动态不会触发。
  final VoidCallback? onLike;
  final VoidCallback? onFavorite;

  /// 当前登录状态，透传给 [ReactionButton]。
  final bool signedIn;

  /// 条目底部附加内容（例如未发布动态的「编辑动态」），不触发正文点击。
  final Widget? footer;

  bool get _hasMedia =>
      post.media.isNotEmpty ||
      (post.image != null && post.image!.trim().isNotEmpty);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = scheme.brightness == Brightness.dark;
    final bodyColor = isDark ? CoslinkColors.darkBody : CoslinkColors.body;
    final published = post.isPublished;
    final canOpen = published && onTap != null;
    final title = post.title?.trim() ?? '';
    final body = post.body;
    final hasText = title.isNotEmpty || body.trim().isNotEmpty;
    final hasTopics = post.topics.isNotEmpty;
    final hasMedia = _hasMedia;
    final time = formatCommunityTime(post.createdAt?.toIso8601String());

    final bodyContent = <Widget>[
      if (title.isNotEmpty)
        Text(
          title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: scheme.onSurface,
            fontSize: 17,
            height: 1.34,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
          ),
        ),
      if (title.isNotEmpty && body.isNotEmpty)
        const SizedBox(height: CoslinkSpace.xs),
      if (body.isNotEmpty)
        Text(
          body,
          maxLines: 8,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: bodyColor, fontSize: 15, height: 1.65),
        ),
      if (hasTopics) ...[
        if (hasText) const SizedBox(height: CoslinkSpace.sm),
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
      if (hasMedia) ...[
        if (hasText || hasTopics) const SizedBox(height: CoslinkSpace.md),
        PostMedia(post: post, maxHeight: 220),
      ],
    ];

    return Padding(
      key: Key('feed-post-${post.id}'),
      padding: const EdgeInsets.symmetric(
        horizontal: CoslinkSpace.base,
        vertical: 6,
      ),
      child: GalleryFrame(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          InkWell(
                            key: Key('feed-avatar-${post.id}'),
                            onTap: onAuthorTap,
                            customBorder: const CircleBorder(),
                            child: AuthorAvatar(
                              name: post.author.displayName,
                              size: 36,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: InkWell(
                              key: Key('feed-author-${post.id}'),
                              onTap: onAuthorTap,
                              borderRadius: BorderRadius.circular(8),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 2,
                                ),
                                child: Row(
                                  children: [
                                    Flexible(
                                      flex: 2,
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
                                      Text(
                                        '我的',
                                        style: TextStyle(
                                          color: scheme.primary,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                    if (time.isNotEmpty) ...[
                                      const SizedBox(width: 6),
                                      Flexible(
                                        flex: 3,
                                        child: Text(
                                          '· $time',
                                          maxLines: 1,
                                          softWrap: false,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: scheme.onSurfaceVariant,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: CoslinkSpace.sm),
                          Text(
                            communityPostTypeLabel(post.postType),
                            maxLines: 1,
                            softWrap: false,
                            style: TextStyle(
                              color: scheme.onSurfaceVariant,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.1,
                            ),
                          ),
                        ],
                      ),
                      if (!published) ...[
                        const SizedBox(height: CoslinkSpace.sm),
                        Row(
                          children: [
                            CommunityStatusBadge(status: post.status),
                            const SizedBox(width: CoslinkSpace.sm),
                            Text(
                              '仅自己可见',
                              style: TextStyle(
                                color: scheme.onSurfaceVariant,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 10),
                      InkWell(
                        key: Key('feed-body-${post.id}'),
                        onTap: canOpen ? onTap : null,
                        borderRadius: BorderRadius.circular(
                          CoslinkRadius.small,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: bodyContent,
                        ),
                      ),
                    ],
                  ),
                ),
                Divider(
                  height: 1,
                  thickness: 1,
                  color: scheme.outline.withValues(alpha: 0.7),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: _FeedCommentAction(
                          key: Key('feed-comment-${post.id}'),
                          count: post.commentCount,
                          onTap: canOpen ? onTap : null,
                        ),
                      ),
                      Expanded(
                        child: ReactionButton(
                          key: Key('feed-like-${post.id}'),
                          favorite: false,
                          active: post.likedByMe,
                          count: post.likeCount,
                          onPressed: published ? onLike : null,
                          signedIn: published && signedIn,
                          compact: true,
                        ),
                      ),
                      Expanded(
                        child: ReactionButton(
                          key: Key('feed-favorite-${post.id}'),
                          favorite: true,
                          active: post.favoritedByMe,
                          count: post.favoriteCount,
                          onPressed: published ? onFavorite : null,
                          signedIn: published && signedIn,
                          compact: true,
                        ),
                      ),
                    ],
                  ),
                ),
                if (footer != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
                    child: footer!,
                  ),
              ],
            ),
      ),
    );
  }
}

/// 评论操作：与同排的点赞 / 收藏等分宽度（[TextButton] 撑满所在列）；
/// 已发布动态点击进入详情，未发布时 `onTap == null` 禁用且自动降透明度。
class _FeedCommentAction extends StatelessWidget {
  const _FeedCommentAction({
    super.key,
    required this.count,
    required this.onTap,
  });

  final int count;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        padding: EdgeInsets.zero,
        minimumSize: const Size(48, 48),
        foregroundColor: scheme.onSurfaceVariant,
      ),
      child: Semantics(
        label: '评论 $count',
        excludeSemantics: true,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.mode_comment_outlined, size: 20),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                '$count',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
