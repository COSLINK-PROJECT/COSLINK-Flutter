import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/auth/auth_controller.dart';
import '../../core/models/community_models.dart';
import '../../core/state/app_scope.dart';
import '../../core/theme/coslink_theme.dart';
import '../../core/utils/json_utils.dart';
import '../../shared/widgets/state_views.dart';
import '../auth/auth_form.dart';
import '../home/home_screen.dart';
import 'community_create_screen.dart';
import 'community_events.dart';
import 'community_repository.dart';
import 'post_detail_screen.dart';
import 'user_profile_screen.dart';
import 'widgets/feed_post.dart';

/// 推荐与最新公开浏览，关注和我的需要登录。
class CommunityScreen extends StatefulWidget {
  const CommunityScreen({
    super.key,
    this.controller,
    this.showHomeHeader = false,
    this.homeActive = false,
    this.onCommunity,
    this.onServices,
  }) : assert(
         !showHomeHeader || (onCommunity != null && onServices != null),
       );
  final ScrollController? controller;
  final bool showHomeHeader;
  final bool homeActive;
  final VoidCallback? onCommunity;
  final VoidCallback? onServices;

  @override
  State<CommunityScreen> createState() => _CommunityScreenState();
}

class _CommunityScreenState extends State<CommunityScreen> {
  late CommunityRepository _repo;
  bool _started = false;
  String? _authKey;
  bool _lastRestoring = true;

  static const _tabs = {
    'recommended': '推荐',
    'latest': '最新',
    'hot': '热点',
    'following': '关注',
    'mine': '我的',
  };
  String _tab = 'recommended';
  List<CommunityTopicStat> _topics = [];
  int? _topicId;
  int _topicRequest = 0;
  bool _topicFailed = false;
  Future<void> _loadTopics() async {
    final ticket = ++_topicRequest;
    try {
      final topics = await _repo.topics();
      if (!mounted || ticket != _topicRequest) return;
      setState(() {
        _topics = topics;
        _topicFailed = false;
      });
    } catch (_) {
      if (mounted && ticket == _topicRequest) {
        setState(() => _topicFailed = true);
      }
    }
  }

  String? _announcement;
  int _metaRequest = 0;
  List<CommunityPost> _photos = const [];

  Future<void> _loadAnnouncement() async {
    final ticket = ++_metaRequest;
    try {
      final meta = await context.auth.repository.optional('meta');
      if (!mounted || ticket != _metaRequest) return;
      setState(() => _announcement = asNullableString(meta['announcement']));
    } catch (_) {
      // 公告不可用时仍可浏览社区和上次成功加载的内容。
    }
  }

  Future<void> _refresh() async {
    if (widget.showHomeHeader) _loadAnnouncement();
    await Future.wait([_loadTopics(), _reload()]);
  }

  Future<CommunityPostPage> _fetch(int page) => switch (_tab) {
    'hot' => _repo.todayHot(page: page, topicId: _topicId),
    'mine' => _repo.mine(page: page),
    'latest' => _repo.feed(page: page, topicId: _topicId),
    'following' => _repo.following(page: page, topicId: _topicId),
    _ => _repo.recommended(page: page, topicId: _topicId),
  };

  List<CommunityPost>? _items;
  int _total = 0;
  int _loadedPages = 0;
  bool _loadingMore = false;
  String? _error;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    communityContentRevision.addListener(_onCommunityContentChanged);
  }

  @override
  void dispose() {
    communityContentRevision.removeListener(_onCommunityContentChanged);
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final auth = context.auth;
    if (!_started) {
      _started = true;
      _repo = CommunityRepository(auth.repository);
    }
    final state = auth.state;
    final nextKey = '${state.signedIn}:${state.user?.id}';
    final authChanged = _authKey != nextKey;
    final restoringChanged = _lastRestoring != state.restoring;
    if (!authChanged && !restoringChanged) return;
    _authKey = nextKey;
    _lastRestoring = state.restoring;
    if ((!state.signedIn || state.user == null) &&
        (_tab == 'mine' || _tab == 'following')) {
      _tab = 'recommended';
    }
    _photos = const [];
    _topics = [];
    _topicId = null;
    if (!state.restoring) {
      _refresh();
    }
  }

  void _onCommunityContentChanged() {
    if (!mounted) return;
    // 屏蔽作者或删除帖子后，不沿用旧推荐图。
    _photos = const [];
    _refresh();
  }

  Future<void> _reload() async {
    if (!mounted) return;
    final state = context.auth.state;
    if (state.restoring) return;
    if (_tab == 'mine' && (!state.signedIn || state.user == null)) {
      _tab = 'recommended';
    }
    final generation = ++_generation;
    setState(() {
      _pending.clear();
      _items = null;
      _total = 0;
      _loadedPages = 0;
      _loadingMore = false;
      _error = null;
    });
    try {
      final page = await _fetch(1);
      if (!mounted || generation != _generation) return;
      setState(() {
        _items = page.items;
        if (widget.controller != null &&
            _tab == 'recommended' &&
            _topicId == null) {
          _photos = page.items
              .where(
                (p) =>
                    p.isPublished &&
                    p.reviewStatus == 'approved' &&
                    (p.image?.trim().isNotEmpty ?? false),
              )
              .take(4)
              .toList();
        }
        _total = page.total;
        _loadedPages = 1;
        _error = null;
      });
    } catch (error) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _error = failureMessage(error);
      });
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore) return;
    final state = context.auth.state;
    if (_tab == 'mine' && (!state.signedIn || state.user == null)) return;
    final nextPage = _loadedPages + 1;
    final generation = _generation;
    setState(() {
      _loadingMore = true;
      _error = null;
    });
    try {
      final page = await _fetch(nextPage);
      if (!mounted || generation != _generation) return;
      setState(() {
        _items = mergeCommunityPosts(
          _items ?? const <CommunityPost>[],
          page.items,
        );
        _total = page.items.isEmpty ? _items!.length : page.total;
        _loadedPages = nextPage;
      });
    } catch (error) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _error = failureMessage(error);
      });
    } finally {
      if (mounted && generation == _generation) {
        setState(() {
          _loadingMore = false;
        });
      }
    }
  }

  Future<void> _selectTab(String tab) async {
    if (_tab == tab) return;
    _tab = tab;
    await _reload();
  }

  Future<void> _openPost(CommunityPost post) async {
    if (!post.isPublished) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PostDetailScreen(postId: post.id, initialPost: post),
      ),
    );
    if (!mounted) return;
    await _reload();
  }

  Future<void> _openCreate() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const CommunityCreateScreen()),
    );
    if (!mounted) return;
    await _reload();
  }

  final _pending = <(int, bool)>{};

  Future<void> _react(CommunityPost post, {required bool favorite}) async {
    if (!post.isPublished) return;
    final account = context.auth.state;
    if (!account.signedIn || account.user == null) {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        builder: (sheet) {
          if (sheet.auth.state.signedIn) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (sheet.mounted && ModalRoute.of(sheet)?.isCurrent == true) {
                Navigator.of(sheet).pop();
              }
            });
            return const SizedBox.shrink();
          }
          return SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              16,
              0,
              16,
              MediaQuery.viewInsetsOf(sheet).bottom + 24,
            ),
            child: const AuthForm(),
          );
        },
      );
      return;
    }
    final key = (post.id, favorite);
    if (!_pending.add(key)) return;
    final ticket = _generation;
    // 两种操作可同时进行，回执或回滚只改自己的字段。
    void patch(bool active, int count) {
      if (!mounted || ticket != _generation) return;
      final items = _items!;
      final index = items.indexWhere((item) => item.id == post.id);
      if (index < 0) return;
      setState(() {
        items[index] = favorite
            ? items[index].copyWith(favoritedByMe: active, favoriteCount: count)
            : items[index].copyWith(likedByMe: active, likeCount: count);
      });
    }

    final active = favorite ? post.favoritedByMe : post.likedByMe;
    final count = favorite ? post.favoriteCount : post.likeCount;
    patch(!active, active ? (count > 0 ? count - 1 : 0) : count + 1);
    try {
      if (favorite) {
        final result = await (active
            ? _repo.unfavorite(post.id)
            : _repo.favorite(post.id));
        patch(result.favorited, result.favoriteCount);
      } else {
        final result = await (active
            ? _repo.unlike(post.id)
            : _repo.like(post.id));
        patch(result.liked, result.likeCount);
      }
    } catch (e) {
      if (!mounted || ticket != _generation) return;
      patch(active, count);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(failureMessage(e)),
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 112),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted && ticket == _generation) {
        setState(() => _pending.remove(key));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.auth.state;
    final scheme = Theme.of(context).colorScheme;
    final paper = Theme.of(context).scaffoldBackgroundColor;
    final showHome = widget.showHomeHeader;
    final hasShell = widget.controller != null;
    final tabs = _tabs.entries
        .where(
          (tab) =>
              state.signedIn || !const {'mine', 'following'}.contains(tab.key),
        )
        .toList();
    final selectedIndex = tabs.indexWhere((tab) => tab.key == _tab);
    // 编辑式页头：纸底、深青小标 + 大标题、留白分隔操作区；
    // tab 只保留一枚 20×2 的深青下划线，底部一条全宽细线收口。
    final header = Material(
      color: paper,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              CoslinkSpace.lg,
              CoslinkSpace.sm,
              CoslinkSpace.md,
              CoslinkSpace.xs,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'COSLINK',
                      style: TextStyle(
                        color: scheme.primary,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.8,
                        height: 1.1,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '社区',
                      style: TextStyle(
                        color: scheme.onSurface,
                        fontSize: 30,
                        fontWeight: FontWeight.w700,
                        height: 1.1,
                        letterSpacing: -0.8,
                      ),
                    ),
                  ],
                ),
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      IconButton(
                        tooltip: '刷新',
                        onPressed: state.restoring ? null : _refresh,
                        style: IconButton.styleFrom(
                          foregroundColor: scheme.onSurfaceVariant,
                          minimumSize: const Size.square(48),
                        ),
                        icon: const Icon(Icons.refresh_rounded, size: 20),
                      ),
                      const SizedBox(width: CoslinkSpace.xs),
                      // 窄屏 + 大字号时按钮文字等比缩小而不是截断或挤压标题。
                      Flexible(
                        child: FilledButton.icon(
                          onPressed: state.restoring ? null : _openCreate,
                          icon: const Icon(Icons.edit_outlined, size: 14),
                          label: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              state.signedIn ? '发布动态' : '登录后发布动态',
                              maxLines: 1,
                              softWrap: false,
                            ),
                          ),
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 44),
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 44,
            child: Stack(
              children: [
                Row(
                  children: [
                    for (final tab in tabs)
                      Expanded(
                        child: Semantics(
                          selected: tab.key == _tab,
                          child: TextButton(
                            onPressed: state.restoring
                                ? null
                                : () => _selectTab(tab.key),
                            style: TextButton.styleFrom(
                              minimumSize: const Size(48, 44),
                              padding: EdgeInsets.zero,
                              foregroundColor: tab.key == _tab
                                  ? scheme.onSurface
                                  : scheme.onSurfaceVariant,
                            ),
                            child: Text(
                              tab.value,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: tab.key == _tab
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                letterSpacing: 0.1,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                Positioned.fill(
                  child: IgnorePointer(
                    child: AnimatedAlign(
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : CoslinkMotion.state,
                      curve: CoslinkMotion.settle,
                      alignment: AlignmentDirectional(
                        2 * selectedIndex / (tabs.length - 1) - 1,
                        1,
                      ),
                      child: FractionallySizedBox(
                        widthFactor: 1 / tabs.length,
                        child: Center(
                          heightFactor: 1,
                          child: Container(
                            width: 20,
                            height: 2,
                            decoration: BoxDecoration(
                              color: scheme.primary,
                              borderRadius: BorderRadius.circular(
                                CoslinkRadius.pill,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, thickness: 1),
        ],
      ),
    );
    final content = <Widget>[
      if (state.restoring) ...[
        const SizedBox(height: 14),
        LinearProgressIndicator(color: scheme.primary),
        const SizedBox(height: 8),
        Text(
          '正在恢复登录状态…',
          style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12.5),
        ),
      ],
      if (_tab != 'mine' &&
          (_topics.isNotEmpty || _topicFailed || _topicId != null))
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(
            CoslinkSpace.base,
            CoslinkSpace.md,
            CoslinkSpace.base,
            CoslinkSpace.xs,
          ),
          child: Row(
            children: [
              for (final topic in <CommunityTopicStat?>[null, ..._topics])
                Padding(
                  padding: const EdgeInsets.only(right: CoslinkSpace.sm),
                  child: ChoiceChip(
                    shape: const StadiumBorder(),
                    showCheckmark: false,
                    selectedColor: scheme.secondaryContainer,
                    backgroundColor: scheme.surface,
                    side: BorderSide(
                      color: _topicId == topic?.id
                          ? Colors.transparent
                          : scheme.outline,
                    ),
                    label: Text(topic == null ? '全部' : '#${topic.name}'),
                    selected: _topicId == topic?.id,
                    onSelected: (_) {
                      if (_topicId == topic?.id) return;
                      _topicId = topic?.id;
                      _reload();
                    },
                  ),
                ),
              if (_topicFailed)
                TextButton(onPressed: _loadTopics, child: const Text('重试加载话题')),
            ],
          ),
        ),
      ..._buildFeed(context, state, scheme),
    ];
    final headerExtent = showHome ? HomeHeader.extent : 0.0;
    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        onRefresh: _refresh,
        child: CustomScrollView(
          controller: widget.controller,
          physics: const AlwaysScrollableScrollPhysics(
            parent: ClampingScrollPhysics(),
          ),
          slivers: [
            if (showHome)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: SizedBox(
                    height: headerExtent,
                    child: HomeHeader(
                      active: widget.homeActive,
                      announcement: _announcement,
                      photos: _photos,
                      onPost: _openPost,
                      onServices: widget.onServices!,
                      onCommunity: widget.onCommunity!,
                      onHot: () {
                        _topicId = null;
                        _tab = 'hot';
                        _reload();
                        widget.onCommunity!();
                      },
                    ),
                  ),
                ),
              ),
            PinnedHeaderSliver(
              child: hasShell
                  ? _CollapsibleCommunityHeader(
                      visible: !showHome,
                      animate: !showHome && !MediaQuery.disableAnimationsOf(context),
                      child: header,
                    )
                  : header,
            ),
            SliverList.list(
              children: [
                const SizedBox(height: CoslinkSpace.xs + CoslinkSpace.xxs),
                for (final item in content)
                  item is FeedPost || item is SingleChildScrollView
                      ? item
                      : Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          child: item,
                        ),
              ],
            ),
            // 即使动态为空、加载中或请求失败，也能把整个首页头部滚出视口。
            SliverLayoutBuilder(
              builder: (_, constraints) {
                final gap =
                    constraints.viewportMainAxisExtent +
                    headerExtent -
                    constraints.precedingScrollExtent;
                return SliverToBoxAdapter(
                  child: SizedBox(height: gap > 126 ? gap : 126),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildFeed(
    BuildContext context,
    AccountState state,
    ColorScheme scheme,
  ) {
    final items = _items;
    if (_error != null && items == null) {
      return [ErrorStateCard(message: _error!, onRetry: _reload)];
    }
    if (items == null) {
      if (state.restoring) return const <Widget>[];
      return [
        const SizedBox(height: 10),
        Center(
          child: SizedBox(
            width: 26,
            height: 26,
            child: CircularProgressIndicator(
              strokeWidth: 2.4,
              color: scheme.primary,
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          '正在加载动态…',
          textAlign: TextAlign.center,
          style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12.5),
        ),
      ];
    }
    if (items.isEmpty) {
      return [
        EmptyStateCard(
          icon: Icons.forum_outlined,
          title: switch (_tab) {
            'mine' => '你还没有发布动态',
            _ when _topicId != null => '该话题暂无动态',
            'following' => '暂无关注动态',
            'latest' => '暂无最新动态',
            'hot' => '今天还没有热门动态',
            _ => '还没有动态',
          },
          message: switch (_tab) {
            'mine' => '发布后会显示在这里，也可以随时了解审核状态。',
            _ when _topicId != null => '选择全部，看看其他话题。',
            'following' => '关注喜欢的作者，在这里查看他们的动态。',
            _ => '成为第一个分享的人，发一条动态试试。',
          },
        ),
      ];
    }
    final remaining = _total - items.length;
    return [
      for (final post in items)
        FeedPost(
          key: ValueKey(post.id),
          signedIn: state.signedIn && state.user != null,
          onLike: _pending.contains((post.id, false))
              ? null
              : () => _react(post, favorite: false),
          onFavorite: _pending.contains((post.id, true))
              ? null
              : () => _react(post, favorite: true),
          post: post,
          onAuthorTap: () async {
            await Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => UserProfileScreen(userId: post.author.id),
              ),
            );
            if (mounted) await _reload();
          },
          footer: !post.isPublished && post.isMine
              ? Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () async {
                      final updated = await Navigator.of(context).push(
                        MaterialPageRoute<CommunityPost>(
                          builder: (_) =>
                              CommunityCreateScreen(initialPost: post),
                        ),
                      );
                      if (mounted && updated != null) {
                        notifyCommunityContentChanged();
                      }
                    },
                    child: const Text('编辑动态'),
                  ),
                )
              : null,
          onTap: post.isPublished ? () => _openPost(post) : null,
        ),
      if (_error != null) ...[
        Text(
          _error!,
          style: TextStyle(color: scheme.error, fontSize: 12.5, height: 1.45),
        ),
        const SizedBox(height: CoslinkSpace.sm),
        OutlinedButton(
          onPressed: _loadingMore ? null : _loadMore,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
          ),
          child: const Text('重试加载更多'),
        ),
        const SizedBox(height: CoslinkSpace.sm),
      ],
      if (_loadingMore) ...[
        Padding(
          padding: const EdgeInsets.symmetric(vertical: CoslinkSpace.xs),
          child: LinearProgressIndicator(color: scheme.primary),
        ),
        const SizedBox(height: CoslinkSpace.sm),
      ],
      if (remaining > 0)
        OutlinedButton(
          onPressed: _loadingMore ? null : _loadMore,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
          ),
          child: Text(_loadingMore ? '加载中…' : '加载更多（剩余 $remaining 条）'),
        ),
    ];
  }
}

/// 首页状态下隐藏社区页头，仅在首页上半部分完全滚出视口切入社区后顺滑展开。
class _CollapsibleCommunityHeader extends StatelessWidget {
  const _CollapsibleCommunityHeader({
    required this.visible,
    required this.animate,
    required this.child,
  });

  final bool visible;
  final bool animate;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: visible ? 1.0 : 0.0),
      duration: animate ? CoslinkMotion.panel : Duration.zero,
      curve: CoslinkMotion.settle,
      builder: (context, factor, inner) {
        if (factor <= 0.001) return const SizedBox.shrink();
        return ClipRect(
          child: Align(
            alignment: Alignment.bottomCenter,
            heightFactor: factor,
            child: Opacity(
              opacity: factor.clamp(0.0, 1.0),
              child: IgnorePointer(
                ignoring: !visible,
                child: ExcludeSemantics(excluding: !visible, child: inner),
              ),
            ),
          ),
        );
      },
      child: child,
    );
  }
}
