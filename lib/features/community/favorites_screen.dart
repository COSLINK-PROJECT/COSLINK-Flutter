import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/models/community_models.dart';
import '../../core/state/app_scope.dart';
import '../../core/theme/coslink_theme.dart';
import '../../shared/widgets/detail_scaffold.dart';
import '../../shared/widgets/state_views.dart';
import '../auth/auth_form.dart';
import 'community_events.dart';
import 'community_repository.dart';
import 'post_detail_screen.dart';
import 'user_profile_screen.dart';
import 'widgets/post_card.dart';

/// 收藏、黑名单与用户作品共用分页；身份变化后丢弃旧账号的数据与在途请求。
mixin CommunityPages<W extends StatefulWidget, T> on State<W> {
  late CommunityRepository repo;
  String? _identity;
  int generation = 0;
  List<T>? items;
  int _page = 0, total = 0;
  bool loading = false, busy = false;
  String? error;
  bool get privatePage => true;
  Future<({List<T> items, int total})> fetchPage(int page);
  int itemId(T item);
  void resetHeader() {}
  bool get signedIn =>
      context.auth.state.signedIn && context.auth.state.user != null;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = context.auth.state;
    final key = '${state.restoring}:$signedIn:${state.user?.id}';
    if (_identity == key) return;
    _identity = key;
    repo = CommunityRepository(context.auth.repository);
    busy = false;
    reload();
  }

  Future<void> reload() async {
    if (!mounted || busy) return;
    generation++;
    setState(() {
      items = null;
      error = null;
      loading = false;
      _page = total = 0;
      resetHeader();
    });
    if (context.auth.state.restoring || privatePage && !signedIn) return;
    await _next();
  }

  Future<void> _next() async {
    if (loading || busy) return;
    final ticket = generation;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final result = await fetchPage(_page + 1);
      if (!mounted || ticket != generation) return;
      final seen = items?.map(itemId).toSet() ?? <int>{};
      items = [...?items, ...result.items.where((e) => seen.add(itemId(e)))];
      total = result.items.isEmpty ? items!.length : result.total;
      _page++;
    } catch (e) {
      if (mounted && ticket == generation) error = failureMessage(e);
    } finally {
      if (mounted && ticket == generation) setState(() => loading = false);
    }
  }

  Future<void> perform(
    Future<void> Function() action, {
    bool refresh = false,
  }) async {
    if (loading || busy) return;
    final ticket = generation;
    setState(() => busy = true);
    try {
      await action();
      if (!mounted || ticket != generation) return;
      notifyCommunityContentChanged();
      if (refresh) {
        busy = false;
        await reload();
      }
    } catch (e) {
      if (mounted && ticket == generation) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failureMessage(e))));
      }
    } finally {
      if (mounted && ticket == generation) setState(() => busy = false);
    }
  }

  Future<void> open(Widget screen) async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => screen));
    if (mounted) await reload();
  }

  List<Widget> pageBody(Widget empty, Widget Function(T) row) {
    if (context.auth.state.restoring) return [const LinearProgressIndicator()];
    if (privatePage && !signedIn) return [const AuthForm()];
    final list = items;
    if (list == null && error != null) {
      return [ErrorStateCard(message: error!, onRetry: reload)];
    }
    return [
      if (list != null && list.isEmpty) empty,
      if (list != null)
        for (final item in list)
          Padding(
            padding: const EdgeInsets.only(bottom: CoslinkSpace.md),
            child: row(item),
          ),
      if (loading)
        const LinearProgressIndicator()
      else if (error != null)
        ErrorStateCard(message: error!, onRetry: _next)
      else if (list != null && total > list.length)
        OutlinedButton(
          onPressed: busy ? null : _next,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
          ),
          child: Text('加载更多（剩余 ${total - list.length} 条）'),
        ),
    ];
  }
}

class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key});
  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen>
    with CommunityPages<FavoritesScreen, CommunityPost> {
  @override
  int itemId(CommunityPost item) => item.id;
  @override
  Future<({List<CommunityPost> items, int total})> fetchPage(int page) async {
    final data = await repo.favorites(page: page);
    return (items: data.items, total: data.total);
  }

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: '我的收藏',
    onRefresh: reload,
    children: pageBody(
      const EmptyStateCard(
        icon: Icons.bookmark_border_rounded,
        title: '还没有收藏',
        message: '在动态详情点收藏，喜欢的作品就会出现在这里。',
      ),
      (post) => PostCard(
        post: post,
        onTap: () => open(PostDetailScreen(postId: post.id, initialPost: post)),
        onAuthorTap: () => open(UserProfileScreen(userId: post.author.id)),
        footer: Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            icon: const Icon(Icons.bookmark_remove_outlined, size: 18),
            label: const Text('取消收藏'),
            onPressed: busy || loading
                ? null
                : () => perform(() async {
                    await repo.unfavorite(post.id);
                  }, refresh: true),
          ),
        ),
      ),
    ),
  );
}
