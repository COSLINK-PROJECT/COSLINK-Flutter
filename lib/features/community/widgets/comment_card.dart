import 'package:material_ui/material_ui.dart';

import '../../../core/models/community_models.dart';
import '../../../core/theme/coslink_theme.dart';
import '../../../core/utils/format.dart';
import '../../../shared/widgets/author_avatar.dart';

/// 评论条目：平铺在纸面上，用一条细线与下一条分隔，不再套白底卡片。
///
/// 作者首字头像、作者名、我的标签、时间与正文；按权限显示回复 / 删除 / 举报。
/// 回复（`parentId != null`）会缩进 24，并在正文上方展示「回复 @xxx」。
class CommentCard extends StatelessWidget {
  const CommentCard({
    super.key,
    required this.comment,
    this.enabled = true,
    this.onDelete,
    this.onReport,
    this.onReply,
    this.indentReplies = true,
  });

  final CommunityComment comment;

  /// 删除等写操作进行中时禁用按钮，避免重复提交。
  final bool enabled;
  final VoidCallback? onDelete;
  final VoidCallback? onReport;

  /// 点击「回复」；由详情页决定是否要求登录。
  final VoidCallback? onReply;

  /// 回复是否缩进展示（详情页为 true）。
  final bool indentReplies;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bodyColor = scheme.brightness == Brightness.dark
        ? CoslinkColors.darkBody
        : CoslinkColors.body;
    final showDelete = comment.canDelete && onDelete != null;
    final showReport = !comment.isMine && onReport != null;
    final replyTo = comment.replyTo;
    final showReply = onReply != null;
    final replyIndent = comment.isReply && indentReplies;

    ButtonStyle actionStyle(Color foreground) => TextButton.styleFrom(
      minimumSize: const Size(44, 40),
      padding: const EdgeInsets.only(right: CoslinkSpace.md),
      tapTargetSize: MaterialTapTargetSize.padded,
      foregroundColor: foreground,
    );
    const actionTextStyle = TextStyle(fontSize: 13, fontWeight: FontWeight.w600);

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.only(
            left: replyIndent ? CoslinkSpace.xl : 0,
            bottom: CoslinkSpace.md,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AuthorAvatar(
                name: comment.author.displayName,
                size: comment.isReply ? 28 : 32,
              ),
              const SizedBox(width: CoslinkSpace.sm + CoslinkSpace.xs),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            comment.author.displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: scheme.onSurface,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.1,
                            ),
                          ),
                        ),
                        if (comment.isMine) ...[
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
                        const SizedBox(width: CoslinkSpace.sm),
                        Text(
                          formatCommunityTime(
                            comment.createdAt?.toIso8601String(),
                          ),
                          style: TextStyle(
                            color: scheme.onSurfaceVariant,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                    if (replyTo != null) ...[
                      const SizedBox(height: CoslinkSpace.xs),
                      Text(
                        '回复 @${replyTo.displayName}',
                        style: TextStyle(
                          color: scheme.primary,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    const SizedBox(height: CoslinkSpace.xs + 2),
                    Text(
                      comment.body,
                      style: TextStyle(
                        color: bodyColor,
                        fontSize: 14.5,
                        height: 1.62,
                      ),
                    ),
                    if (showReply || showDelete || showReport) ...[
                      const SizedBox(height: CoslinkSpace.xs),
                      Row(
                        children: [
                          if (showReply)
                            TextButton(
                              onPressed: enabled ? onReply : null,
                              style: actionStyle(scheme.primary),
                              child: const Text('回复', style: actionTextStyle),
                            ),
                          if (showDelete)
                            TextButton(
                              onPressed: enabled ? onDelete : null,
                              style: actionStyle(scheme.error),
                              child: const Text('删除', style: actionTextStyle),
                            ),
                          if (showReport)
                            TextButton(
                              onPressed: enabled ? onReport : null,
                              style: actionStyle(scheme.primary),
                              child: const Text('举报', style: actionTextStyle),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1, thickness: 1),
      ],
    );

    return content;
  }
}
