import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/models/community_models.dart';
import '../../core/theme/coslink_theme.dart';
import '../../shared/widgets/state_views.dart';
import 'post_detail_screen.dart';
import 'widgets/post_card.dart';

class CommunityScreen extends StatefulWidget {
  const CommunityScreen({super.key});

  @override
  State<CommunityScreen> createState() => _CommunityScreenState();
}

class _CommunityScreenState extends State<CommunityScreen> {
  final ApiClient _api = ApiClient();
  final TextEditingController _searchController = TextEditingController();

  List<CommunityPost> _posts = const [];
  int _total = 0;
  String _query = '';
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load({bool fromRefresh = false}) async {
    if (!fromRefresh) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    try {
      final page = await _api.fetchPosts();
      if (!mounted) return;
      setState(() {
        _posts = page.items;
        _total = page.total;
        _error = null;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      if (fromRefresh && _posts.isNotEmpty) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('刷新失败：$error')));
        return;
      }
      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  List<CommunityPost> get _filteredPosts {
    final query = _query.trim().toLowerCase();
    if (query.isEmpty) return _posts;
    return _posts
        .where((post) {
          return post.body.toLowerCase().contains(query) ||
              post.author.nickname.toLowerCase().contains(query);
        })
        .toList(growable: false);
  }

  Future<void> _openPost(CommunityPost post) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PostDetailScreen(
          postId: post.id,
          initialPost: post,
          apiClient: _api,
        ),
      ),
    );
    if (mounted) {
      await _load(fromRefresh: true);
    }
  }

  Future<void> _showPublishPlaceholder() {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(
          Icons.edit_note_rounded,
          color: CoslinkColors.primary,
          size: 34,
        ),
        title: const Text(
          '发布动态',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        content: const Text(
          'Flutter 最小骨架先接通动态浏览与评论展示。登录和发帖写入接口会在下一阶段补齐。',
          style: TextStyle(height: 1.55),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            style: FilledButton.styleFrom(
              backgroundColor: CoslinkColors.primary,
            ),
            child: const Text('知道了'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredPosts;
    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        color: CoslinkColors.primary,
        backgroundColor: Colors.white,
        onRefresh: () => _load(fromRefresh: true),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 126),
          children: [
            const PageHeading(
              title: '社区',
              subtitle: '分享、发现与交流创作日常',
              trailing: PillTag(label: '真实接口', icon: Icons.cloud_done_rounded),
            ),
            const SizedBox(height: 16),
            _CommunityIntroCard(onPublish: _showPublishPlaceholder),
            const SizedBox(height: 14),
            TextField(
              controller: _searchController,
              onChanged: (value) => setState(() => _query = value),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: '搜索动态或作者',
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  color: CoslinkColors.muted,
                  size: 21,
                ),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: '清空搜索',
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _query = '');
                        },
                        icon: const Icon(Icons.close_rounded, size: 19),
                      ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: Text(
                    _loading && _posts.isEmpty ? '最新动态' : '最新动态 · 共 $_total 条',
                    style: const TextStyle(
                      color: CoslinkColors.ink,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: '刷新动态',
                  onPressed: _loading ? null : () => _load(),
                  icon: const Icon(Icons.refresh_rounded, size: 21),
                  color: CoslinkColors.primary,
                ),
              ],
            ),
            const SizedBox(height: 4),
            if (_loading && _posts.isEmpty)
              const SkeletonList(count: 2)
            else if (_error != null && _posts.isEmpty)
              ErrorStateCard(message: _error!, onRetry: _load)
            else if (filtered.isEmpty)
              EmptyStateCard(
                icon: _query.isEmpty
                    ? Icons.forum_outlined
                    : Icons.search_off_rounded,
                title: _query.isEmpty ? '还没有动态' : '没有找到相关动态',
                message: _query.isEmpty
                    ? '成为第一个分享创作日常的人吧。'
                    : '换一个关键词，或者清空搜索后再看看。',
              )
            else ...[
              if (_query.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    '找到 ${filtered.length} 条与“$_query”相关的动态',
                    style: const TextStyle(
                      color: CoslinkColors.muted,
                      fontSize: 12,
                    ),
                  ),
                ),
              ...filtered.map(
                (post) => Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: PostCard(post: post, onTap: () => _openPost(post)),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CommunityIntroCard extends StatelessWidget {
  const _CommunityIntroCard({required this.onPublish});

  final VoidCallback onPublish;

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF2D5C54), Color(0xFF173F37)],
        ),
        boxShadow: [
          BoxShadow(
            color: CoslinkColors.primaryDeep.withAlpha(34),
            blurRadius: 22,
            spreadRadius: -6,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -36,
            top: -42,
            child: Container(
              width: 138,
              height: 138,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF8EE0BE).withAlpha(18),
                border: Border.all(
                  color: Colors.white.withAlpha(22),
                  width: 12,
                ),
              ),
            ),
          ),
          Positioned(
            right: 40,
            bottom: -54,
            child: Container(
              width: 108,
              height: 108,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withAlpha(10),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(19, 18, 17, 17),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        '分享此刻的光影',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.3,
                        ),
                      ),
                    ),
                    Material(
                      color: const Color(0xFFE4F2E1),
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        onTap: onPublish,
                        borderRadius: BorderRadius.circular(14),
                        child: const Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.add_rounded,
                                size: 16,
                                color: CoslinkColors.primaryDeep,
                              ),
                              SizedBox(width: 3),
                              Text(
                                '发布',
                                style: TextStyle(
                                  color: CoslinkColors.primaryDeep,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 9),
                Text(
                  '发布摄影日常与创作灵感，点赞、评论，也可以把不合适的内容交给管理员审核。',
                  style: TextStyle(
                    color: Colors.white.withAlpha(188),
                    fontSize: 12.5,
                    height: 1.55,
                  ),
                ),
                const SizedBox(height: 13),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withAlpha(16),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white.withAlpha(24)),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.info_outline_rounded,
                        size: 15,
                        color: Colors.white.withAlpha(190),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          '游客模式 · 当前动态来自本地 PHP API',
                          style: TextStyle(
                            color: Colors.white.withAlpha(190),
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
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
