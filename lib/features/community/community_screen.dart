import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/auth/auth_controller.dart';
import '../../core/models/community_models.dart';
import '../../core/state/app_scope.dart';
import '../../shared/widgets/detail_scaffold.dart';
import '../../shared/widgets/state_views.dart';
import 'community_create_screen.dart';
import 'community_events.dart';
import 'community_repository.dart';
import 'post_detail_screen.dart';
import 'user_profile_screen.dart';
import 'widgets/post_card.dart';

/// 推荐与最新公开浏览，关注和我的需要登录。
class CommunityScreen extends StatefulWidget {
  const CommunityScreen({super.key});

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

  Future<void> _refresh() async {
    await Future.wait([_loadTopics(), _reload()]);
  }

  Future<CommunityPostPage> _fetch(int page) => switch (_tab) {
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
    _topics = [];
    _topicId = null;
    if (!state.restoring) {
      _refresh();
    }
  }

  void _onCommunityContentChanged() {
    if (!mounted) return;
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

  @override
  Widget build(BuildContext context) {
    final state = context.auth.state;
    final scheme = Theme.of(context).colorScheme;
    return CoslinkPage(
      title: '社区',
      subtitle: '分享、发现与交流创作日常',
      onRefresh: _refresh,
      children: [
        const SizedBox(height: 16),
        _CommunityHeroCard(signedIn: state.signedIn, onPublish: _openCreate),
        if (state.restoring) ...[
          const SizedBox(height: 14),
          LinearProgressIndicator(color: scheme.primary),
          const SizedBox(height: 8),
          Text(
            '正在恢复登录状态…',
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12.5),
          ),
        ],
        const SizedBox(height: 14),
        if (!state.signedIn && !state.restoring)
          Text('游客可匿名浏览公开动态', style: Theme.of(context).textTheme.bodySmall),
        Row(
          children: [
            for (final tab in _tabs.entries)
              if (state.signedIn ||
                  tab.key == 'latest' ||
                  tab.key == 'recommended')
                Expanded(
                  child: Semantics(
                    selected: _tab == tab.key,
                    child: TextButton(
                      onPressed: state.restoring
                          ? null
                          : () => _selectTab(tab.key),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(48, 48),
                        padding: EdgeInsets.zero,
                        backgroundColor: tab.key == _tab
                            ? scheme.secondaryContainer
                            : null,
                      ),
                      child: Text(
                        tab.value,
                        style: TextStyle(
                          fontWeight: tab.key == _tab
                              ? FontWeight.w800
                              : FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                ),
            IconButton(
              tooltip: '刷新',
              onPressed: state.restoring ? null : _refresh,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        if (_tab != 'mine' &&
            (_topics.isNotEmpty || _topicFailed || _topicId != null))
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final topic in <CommunityTopicStat?>[null, ..._topics])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      showCheckmark: false,
                      label: Text(topic == null ? '全部' : '#${topic.name}'),
                      selected: _topicId == topic?.id,
                      onSelected: (_) {
                        _topicId = topic?.id;
                        _reload();
                      },
                    ),
                  ),
                if (_topicFailed)
                  TextButton(
                    onPressed: _loadTopics,
                    child: const Text('重试加载话题'),
                  ),
              ],
            ),
          ),
        const SizedBox(height: 12),
        ..._buildFeed(context, state, scheme),
      ],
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
            _ => '还没有动态',
          },
          message: switch (_tab) {
            'mine' => '发布后会显示在这里，也可以随时了解审核状态。',
            _ when _topicId != null => '选择全部，看看其他话题。',
            'following' => '关注喜欢的作者，在这里查看他们的动态。',
            _ => '成为第一个分享的人，发一条动态试试。',
          },
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: state.restoring ? null : _openCreate,
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          child: const Text('发布动态'),
        ),
      ];
    }
    final tabLabel = '${_tabs[_tab]}动态';
    final remaining = _total - items.length;
    return [
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(
          '$tabLabel · 共 $_total 条',
          style: TextStyle(
            color: scheme.onSurfaceVariant,
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      ...items.map(
        (post) => Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: PostCard(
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
        ),
      ),
      if (_error != null) ...[
        Text(
          _error!,
          style: TextStyle(color: scheme.error, fontSize: 12.5, height: 1.45),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: _loadingMore ? null : _loadMore,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(46),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          child: const Text('重试加载更多'),
        ),
        const SizedBox(height: 8),
      ],
      if (_loadingMore) ...[
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: LinearProgressIndicator(color: scheme.primary),
        ),
        const SizedBox(height: 8),
      ],
      if (remaining > 0)
        OutlinedButton(
          onPressed: _loadingMore ? null : _loadMore,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          child: Text(_loadingMore ? '加载中…' : '加载更多（剩余 $remaining 条）'),
        ),
    ];
  }
}

/// 深绿品牌卡：标题、说明与发布入口（游客为「登录后发布动态」，进入发帖页内嵌登录）。
class _CommunityHeroCard extends StatelessWidget {
  const _CommunityHeroCard({required this.signedIn, required this.onPublish});

  final bool signedIn;
  final VoidCallback onPublish;

  @override
  Widget build(BuildContext context) {
    return BrandHeroCard(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '分享此刻的光影',
            style: TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 9),
          Text(
            '发布摄影日常与创作灵感，点赞、评论，也可以把不合适的内容交给管理员审核。',
            style: TextStyle(
              color: Colors.white.withAlpha(190),
              fontSize: 12.5,
              height: 1.55,
            ),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: onPublish,
            icon: const Icon(Icons.add_rounded, size: 18),
            label: Text(signedIn ? '发布动态' : '登录后发布动态'),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFE4F2E1),
              foregroundColor: const Color(0xFF173C34),
              minimumSize: const Size(0, 44),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
