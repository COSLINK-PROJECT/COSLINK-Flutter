import 'package:material_ui/material_ui.dart';

import '../../../core/models/community_models.dart';
import '../../../core/utils/format.dart';
import '../../../shared/widgets/author_avatar.dart';
import '../../../shared/widgets/state_views.dart';

/// 评论卡片：作者首字头像、作者名、我的标签、时间与正文；按权限显示回复 / 删除 / 举报。
///
/// 回复（`parentId != null`）会自动缩进，并在正文上方展示「回复 @xxx」。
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
    final showDelete = comment.canDelete && onDelete != null;
    final showReport = !comment.isMine && onReport != null;
    final replyTo = comment.replyTo;
    final showReply = onReply != null;
    final replyIndent = comment.isReply && indentReplies;

    final card = Container(
      margin: EdgeInsets.only(bottom: replyIndent ? 0 : 10),
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 8),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: scheme.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AuthorAvatar(
                name: comment.author.displayName,
                size: comment.isReply ? 30 : 34,
              ),
              const SizedBox(width: 10),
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
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        if (comment.isMine) ...[
                          const SizedBox(width: 6),
                          PillTag(
                            label: '我的',
                            background: scheme.secondaryContainer,
                            foreground: scheme.onSecondaryContainer,
                          ),
                        ],
                        const SizedBox(width: 8),
                        Text(
                          formatCommunityTime(
                            comment.createdAt?.toIso8601String(),
                          ),
                          style: TextStyle(
                            color: scheme.onSurfaceVariant,
                            fontSize: 10.5,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    if (replyTo != null)
                      Text(
                        '回复 @${replyTo.displayName}',
                        style: TextStyle(
                          color: scheme.primary,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    Text(
                      comment.body,
                      style: TextStyle(
                        color: scheme.onSurface,
                        fontSize: 13.5,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (showReply || showDelete || showReport) ...[
            const SizedBox(height: 2),
            Row(
              children: [
                if (showReply)
                  TextButton(
                    onPressed: enabled ? onReply : null,
                    style: TextButton.styleFrom(
                      foregroundColor: scheme.primary,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: const Size(48, 48),
                    ),
                    child: const Text('回复'),
                  ),
                if (showDelete)
                  TextButton(
                    onPressed: enabled ? onDelete : null,
                    style: TextButton.styleFrom(
                      foregroundColor: scheme.error,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: const Size(48, 48),
                    ),
                    child: const Text('删除'),
                  ),
                if (showReport)
                  TextButton(
                    onPressed: enabled ? onReport : null,
                    style: TextButton.styleFrom(
                      foregroundColor: scheme.primary,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: const Size(48, 48),
                    ),
                    child: const Text('举报'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );

    if (!replyIndent) return card;
    return Padding(
      padding: const EdgeInsets.only(left: 22, bottom: 10),
      child: card,
    );
  }
}
