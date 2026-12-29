import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/models/community_models.dart';
import '../../core/theme/coslink_theme.dart';
import '../../shared/widgets/state_views.dart';
import 'widgets/comment_card.dart';
import 'widgets/post_card.dart';

class PostDetailScreen extends StatefulWidget {
  const PostDetailScreen({
    super.key,
    required this.postId,
    required this.apiClient,
    this.initialPost,
  });

  final int postId;
  final ApiClient apiClient;
  final CommunityPost? initialPost;

  @override
  State<PostDetailScreen> createState() => _PostDetailScreenState();
}

class _PostDetailScreenState extends State<PostDetailScreen> {
  CommunityPost? _post;
  List<CommunityComment> _comments = const [];
  int _commentTotal = 0;
  bool _loading = true;
  bool _commentsLoading = true;
  bool _localLiked = false;
  int _likeDelta = 0;
  String? _error;
  String? _commentsError;

  @override
  void initState() {
    super.initState();
    _post = widget.initialPost;
    _localLiked = _post?.likedByMe ?? false;
    _loading = _post == null;
    _load();
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _loading = _post == null;
        _commentsLoading = true;
        _error = null;
        _commentsError = null;
      });
    }

    final results = await Future.wait<dynamic>([
      _capture<CommunityPost>(widget.apiClient.fetchPost(widget.postId)),
      _capture<CommunityCommentPage>(
        widget.apiClient.fetchComments(widget.postId),
      ),
    ]);
    if (!mounted) return;

    final postResult = results[0] as _Result<CommunityPost>;
    final commentResult = results[1] as _Result<CommunityCommentPage>;

    setState(() {
      if (postResult.value != null) {
        _post = postResult.value;
        _localLiked = postResult.value!.likedByMe;
        _likeDelta = 0;
        _error = null;
      } else if (_post == null) {
        _error = postResult.error;
      }

      _commentsLoading = false;
      if (commentResult.value != null) {
        _comments = commentResult.value!.items;
        _commentTotal = commentResult.value!.total;
        _commentsError = null;
      } else {
        _commentsError = commentResult.error;
      }
      _loading = false;
    });
  }

  Future<_Result<T>> _capture<T>(Future<T> future) async {
    try {
      return _Result<T>.ok(await future);
    } catch (error) {
      return _Result<T>.error(error.toString());
    }
  }

  void _toggleLike() {
    final post = _post;
    if (post == null) return;
    setState(() {
      if (_localLiked) {
        _localLiked = false;
        _likeDelta -= 1;
      } else {
        _localLiked = true;
        _likeDelta += 1;
      }
    });
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          duration: Duration(milliseconds: 1300),
          content: Text('已切换本地点赞状态，写接口将在后续接入'),
        ),
      );
  }

  Future<void> _showReportDialog() {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(
          Icons.flag_outlined,
          color: CoslinkColors.primary,
          size: 32,
        ),
        title: const Text(
          '举报内容',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        content: const Text(
          '举报入口已预留。最小骨架暂未接入登录，因此还没有提交到管理后台。',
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

  void _showCommentPlaceholder() {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('登录与评论写入接口会在下一阶段接入')));
  }

  @override
  Widget build(BuildContext context) {
    final post = _post;
    final canShowPost = post != null;
    final likeCount = (post?.likeCount ?? 0) + _likeDelta;

    return Scaffold(
      backgroundColor: CoslinkColors.background,
      appBar: AppBar(
        backgroundColor: CoslinkColors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        leadingWidth: 62,
        leading: Padding(
          padding: const EdgeInsets.only(left: 12),
          child: IconButton(
            tooltip: '返回',
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.arrow_back_rounded, size: 21),
            style: IconButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: CoslinkColors.ink,
              side: const BorderSide(color: CoslinkColors.line),
            ),
          ),
        ),
        title: const Text(
          '动态详情',
          style: TextStyle(
            color: CoslinkColors.ink,
            fontSize: 17,
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: [
          IconButton(
            tooltip: '更多',
            onPressed: _showReportDialog,
            icon: const Icon(Icons.more_horiz_rounded),
            color: CoslinkColors.ink,
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: RefreshIndicator(
          color: CoslinkColors.primary,
          backgroundColor: Colors.white,
          onRefresh: _load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 28),
            children: [
              if (_loading && !canShowPost)
                const SkeletonList(count: 1)
              else if (_error != null && !canShowPost)
                ErrorStateCard(message: _error!, onRetry: _load)
              else if (canShowPost) ...[
                PostCard(post: post, expandedBody: true, showDetailHint: false),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _PostActionButton(
                        icon: _localLiked
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        label: _localLiked ? '已赞 $likeCount' : '赞 $likeCount',
                        active: _localLiked,
                        onTap: _toggleLike,
                      ),
                    ),
                    const SizedBox(width: 10),
                    _PostActionButton(
                      icon: Icons.flag_outlined,
                      label: '举报',
                      onTap: _showReportDialog,
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    const Text(
                      '评论',
                      style: TextStyle(
                        color: CoslinkColors.ink,
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: CoslinkColors.mint,
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        '${_commentsLoading ? post.commentCount : _commentTotal}',
                        style: const TextStyle(
                          color: CoslinkColors.primary,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const Spacer(),
                    const PillTag(
                      label: '实时读取',
                      icon: Icons.sync_rounded,
                      background: CoslinkColors.mintLight,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (_commentsLoading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 28),
                    child: Center(
                      child: SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.4,
                          color: CoslinkColors.primary,
                        ),
                      ),
                    ),
                  )
                else if (_commentsError != null && _comments.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: CoslinkColors.line),
                    ),
                    child: Column(
                      children: [
                        const Icon(
                          Icons.wifi_off_rounded,
                          color: CoslinkColors.muted,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '评论加载失败：$_commentsError',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: CoslinkColors.muted,
                            fontSize: 12,
                            height: 1.45,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextButton.icon(
                          onPressed: _load,
                          icon: const Icon(Icons.refresh_rounded, size: 17),
                          label: const Text('重新加载'),
                          style: TextButton.styleFrom(
                            foregroundColor: CoslinkColors.primary,
                          ),
                        ),
                      ],
                    ),
                  )
                else if (_comments.isEmpty)
                  const EmptyStateCard(
                    icon: Icons.mode_comment_outlined,
                    title: '还没有评论',
                    message: '登录后可以写下第一条评论。',
                  )
                else ...[
                  ..._comments.map((comment) => CommentCard(comment: comment)),
                  if (_commentTotal > _comments.length)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        '已展示第一页 · 共 $_commentTotal 条评论',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: CoslinkColors.muted,
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                ],
              ],
            ],
          ),
        ),
      ),
      bottomNavigationBar: _CommentComposerBar(onTap: _showCommentPlaceholder),
    );
  }
}

class _PostActionButton extends StatelessWidget {
  const _PostActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: active ? const Color(0xFFFFECE9) : Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          height: 46,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: active ? const Color(0xFFF3C5BF) : CoslinkColors.line,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 18,
                color: active ? const Color(0xFFC45B52) : CoslinkColors.primary,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: active
                      ? const Color(0xFFC45B52)
                      : CoslinkColors.primary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CommentComposerBar extends StatelessWidget {
  const _CommentComposerBar({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFFAFBF8),
        border: const Border(top: BorderSide(color: CoslinkColors.line)),
        boxShadow: [
          BoxShadow(
            color: CoslinkColors.primaryDeep.withAlpha(12),
            blurRadius: 20,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        child: Row(
          children: [
            Expanded(
              child: Material(
                color: Colors.white,
                borderRadius: BorderRadius.circular(15),
                child: InkWell(
                  onTap: onTap,
                  borderRadius: BorderRadius.circular(15),
                  child: Container(
                    height: 45,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(15),
                      border: Border.all(color: CoslinkColors.line),
                    ),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.edit_outlined,
                          size: 18,
                          color: CoslinkColors.muted,
                        ),
                        SizedBox(width: 8),
                        Text(
                          '登录后参与评论',
                          style: TextStyle(
                            color: Color(0xFF8A9992),
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            IconButton.filled(
              tooltip: '发送评论',
              onPressed: onTap,
              icon: const Icon(Icons.arrow_upward_rounded, size: 20),
              style: IconButton.styleFrom(
                backgroundColor: CoslinkColors.primary,
                foregroundColor: Colors.white,
                minimumSize: const Size(45, 45),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Result<T> {
  const _Result._({this.value, this.error});

  factory _Result.ok(T value) => _Result<T>._(value: value);
  factory _Result.error(String error) => _Result<T>._(error: error);

  final T? value;
  final String? error;
}
