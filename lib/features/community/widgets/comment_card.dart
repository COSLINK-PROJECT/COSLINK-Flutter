import 'package:material_ui/material_ui.dart';

import '../../../core/models/community_models.dart';
import '../../../core/utils/format.dart';
import '../../../shared/widgets/author_avatar.dart';
import '../../../shared/widgets/state_views.dart';

/// 评论卡片：作者首字头像、作者名、我的标签、时间与正文；按权限显示删除 / 举报。
class CommentCard extends StatelessWidget {
  const CommentCard({
    super.key,
    required this.comment,
    this.enabled = true,
    this.onDelete,
    this.onReport,
  });

  final CommunityComment comment;

  /// 删除等写操作进行中时禁用按钮，避免重复提交。
  final bool enabled;
  final VoidCallback? onDelete;
  final VoidCallback? onReport;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final showDelete = comment.canDelete && onDelete != null;
    final showReport = !comment.isMine && onReport != null;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 10),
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
              AuthorAvatar(name: comment.author.displayName, size: 34),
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
                        const Spacer(),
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
          if (showDelete || showReport) ...[
            const SizedBox(height: 4),
            Row(
              children: [
                if (showDelete)
                  TextButton(
                    onPressed: enabled ? onDelete : null,
                    style: TextButton.styleFrom(
                      foregroundColor: scheme.error,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: const Size(0, 36),
                    ),
                    child: const Text('删除'),
                  ),
                if (showReport)
                  TextButton(
                    onPressed: enabled ? onReport : null,
                    style: TextButton.styleFrom(
                      foregroundColor: scheme.primary,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: const Size(0, 36),
                    ),
                    child: const Text('举报'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
