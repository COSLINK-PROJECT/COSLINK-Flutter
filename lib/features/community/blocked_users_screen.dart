import 'package:material_ui/material_ui.dart';

import '../../core/models/community_models.dart';
import '../../core/theme/coslink_theme.dart';
import '../../core/utils/format.dart';
import '../../shared/widgets/author_avatar.dart';
import '../../shared/widgets/data_image.dart';
import '../../shared/widgets/detail_scaffold.dart';
import '../../shared/widgets/state_views.dart';
import 'favorites_screen.dart';

Future<bool> confirmCommunityBlock(
  BuildContext context,
  String name, {
  bool unblock = false,
}) async {
  final label = unblock ? '解除拉黑' : '拉黑';
  return await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          scrollable: true,
          title: Text('$label「$name」？'),
          content: Text(
            unblock
                ? '解除后可以重新查看对方的作品，之前的关注关系不会恢复。'
                : '双方将取消关注，彼此不能再查看动态或互动。你可以在黑名单里解除拉黑。',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('取消'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text('确认$label'),
            ),
          ],
        ),
      ) ??
      false;
}

Widget communityAvatar(String name, String? avatar, {double size = 48}) {
  final bytes = decodeAvatar(avatar);
  Widget initial() => AuthorAvatar(name: name, size: size);
  if (bytes == null) return initial();
  return ClipOval(
    child: Image.memory(
      bytes,
      width: size,
      height: size,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => initial(),
    ),
  );
}

class BlockedUsersScreen extends StatefulWidget {
  const BlockedUsersScreen({super.key});
  @override
  State<BlockedUsersScreen> createState() => _BlockedUsersScreenState();
}

class _BlockedUsersScreenState extends State<BlockedUsersScreen>
    with CommunityPages<BlockedUsersScreen, BlockedUser> {
  @override
  int itemId(BlockedUser item) => item.id;
  @override
  Future<({List<BlockedUser> items, int total})> fetchPage(int page) async {
    final data = await repo.blocks(page: page);
    return (items: data.items, total: data.total);
  }

  Future<void> _unblock(BlockedUser user) async {
    final ticket = generation;
    if (!await confirmCommunityBlock(context, user.nickname, unblock: true) ||
        !mounted ||
        ticket != generation) {
      return;
    }
    await perform(() async {
      await repo.unblock(user.id);
    }, refresh: true);
  }

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: '黑名单',
    onRefresh: reload,
    children: pageBody(
      const EmptyStateCard(
        icon: Icons.block_rounded,
        title: '黑名单为空',
        message: '你拉黑的用户会显示在这里。',
      ),
      (user) => Material(
        color: Theme.of(context).colorScheme.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: CoslinkRadius.cardAll,
          side: BorderSide(color: Theme.of(context).colorScheme.outline),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            CoslinkSpace.base,
            CoslinkSpace.md,
            CoslinkSpace.sm,
            CoslinkSpace.md,
          ),
          child: Row(
            children: [
              communityAvatar(user.nickname, user.avatar, size: 44),
              const SizedBox(width: CoslinkSpace.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user.nickname,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurface,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (user.createdAt != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        '拉黑于 ${formatCommunityTime(user.createdAt?.toIso8601String())}',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              TextButton(
                onPressed: busy || loading ? null : () => _unblock(user),
                child: const Text('解除拉黑'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
