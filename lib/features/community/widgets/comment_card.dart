import 'package:material_ui/material_ui.dart';

import '../../../core/models/community_models.dart';
import '../../../core/theme/coslink_theme.dart';
import '../../../core/utils/format.dart';
import '../../../shared/widgets/author_avatar.dart';
import '../../../shared/widgets/state_views.dart';

class CommentCard extends StatelessWidget {
  const CommentCard({super.key, required this.comment});

  final CommunityComment comment;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: CoslinkColors.line),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AuthorAvatar(name: comment.author.nickname, size: 34),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        comment.author.nickname,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: CoslinkColors.ink,
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (comment.isMine) ...[
                      const SizedBox(width: 6),
                      const PillTag(
                        label: '我的',
                        background: CoslinkColors.mintLight,
                      ),
                    ],
                    const Spacer(),
                    Text(
                      relativeTime(comment.createdAt),
                      style: const TextStyle(
                        color: CoslinkColors.muted,
                        fontSize: 10.5,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  comment.body,
                  style: const TextStyle(
                    color: CoslinkColors.ink,
                    fontSize: 13.5,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
