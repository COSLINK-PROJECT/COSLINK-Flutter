import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/models/community_models.dart';
import '../../core/models/creator_models.dart' show creatorRoleLabel;
import '../../core/state/app_scope.dart';
import '../../core/theme/coslink_theme.dart';
import '../../shared/widgets/detail_scaffold.dart';
import '../auth/auth_form.dart';
import '../creators/public_creator_screen.dart';
import 'blocked_users_screen.dart';
import 'community_create_screen.dart';
import 'community_events.dart';
import 'community_repository.dart';
import 'user_profile_screen.dart';
import 'widgets/comment_card.dart';
import 'widgets/post_card.dart';
import 'widgets/reaction_button.dart';

/// 动态详情：游客可匿名读取帖子与评论；登录后可点赞、发表评论、删除自己的动态/评论，
/// 并举报他人内容（内嵌登录卡片，登录成功后自动重载帖子与评论）。
class PostDetailScreen extends StatefulWidget {
  const PostDetailScreen({super.key, required this.postId, this.initialPost});

  final int postId;
  final CommunityPost? initialPost;

  @override
  State<PostDetailScreen> createState() => _PostDetailScreenState();
}

class _PostDetailScreenState extends State<PostDetailScreen> {
  late CommunityRepository _repo;
  bool _started = false;
  String? _authKey;
  bool _lastRestoring = true;

  CommunityPost? _post;
  List<CommunityComment>? _comments;
  int _commentTotal = 0;
  int _commentPages = 0;
  String? _loadError;
  String? _actionError;
  String? _notice;
  int _generation = 0;
  bool _loadingMore = false;
  bool _actionBusy = false;
  bool _loading = false;
  CommunityComment? _reply;
  final _focus = FocusNode();
  final _authAnchor = GlobalKey();
  bool _deletingPost = false;
  bool _deletingComment = false;
  bool _authPrompt = false;
  bool _commentBusy = false;

  final TextEditingController _commentController = TextEditingController();
  String _lastValidComment = '';

  @override
  void initState() {
    super.initState();
    _post = widget.initialPost;
  }

  @override
  void dispose() {
    _focus.dispose();
    _commentController.dispose();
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
    if (_authKey != null && authChanged) {
      _post = null;
      _comments = null;
      _reply = null;
      _lastValidComment = '';
      _commentController.clear();
      _actionError = null;
    }
    _authKey = nextKey;
    _lastRestoring = state.restoring;
    if (state.signedIn && state.user != null) {
      // 登录成功后收起登录提示与提示文案（对齐 Android LaunchedEffect(state.signedIn)）。
      _authPrompt = false;
      _notice = null;
    }
    if (!state.restoring) {
      _load();
    }
  }

  Future<_LoadResult<T>> _capture<T>(Future<T> future) async {
    try {
      return _LoadResult<T>.ok(await future);
    } catch (error) {
      return _LoadResult<T>.failure(
        failureMessage(error),
        error is ApiException && error.status == 404,
      );
    }
  }

  /// 首次进入 / 重试 / 登录态变化时重新加载帖子与评论首页；generation 防止竞态。
  Future<void> _load() async {
    if (!mounted) return;
    final state = context.auth.state;
    if (state.restoring) return;
    final generation = ++_generation;
    setState(() {
      _loading = true;
      _loadingMore = false;
      _loadError = null;
    });
    final postFuture = _capture<CommunityPost>(_repo.post(widget.postId));
    final commentsFuture = _capture<CommunityCommentPage>(
      _repo.comments(widget.postId, page: 1),
    );
    final postResult = await postFuture;
    final commentsResult = await commentsFuture;
    if (!mounted || generation != _generation) return;
    setState(() {
      _loading = false;
      if (postResult.missing || commentsResult.missing) {
        _post = null;
        _comments = null;
        _loadError = postResult.error ?? commentsResult.error;
        return;
      }
      if (postResult.value != null) {
        _post = postResult.value;
      } else {
        // 帖子刷新失败：保留已有 post（可能来自 initialPost），仅展示错误提示。
        _loadError = postResult.error;
      }
      if (commentsResult.value != null) {
        _comments = commentsResult.value!.items;
        _commentTotal = commentsResult.value!.total;
        _commentPages = 1;
      } else {
        _loadError ??= commentsResult.error;
      }
    });
  }

  bool _requireAuth(String prompt) {
    final state = context.auth.state;
    if (state.signedIn && state.user != null) return true;
    setState(() {
      _actionError = null;
      _notice = prompt;
      _authPrompt = true;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _authAnchor.currentContext;
      if (ctx != null) Scrollable.ensureVisible(ctx);
    });
    return false;
  }

  bool get _locked =>
      _loading ||
      _actionBusy ||
      _commentBusy ||
      _loadingMore ||
      _deletingPost ||
      _deletingComment;

  Future<void> _action(
    String label,
    Future<CommunityPost?> Function(CommunityPost) change,
  ) async {
    final post = _post;
    if (post == null || _locked || !_requireAuth('登录后才能$label，请先登录或注册。')) {
      return;
    }
    final ticket = _generation;
    setState(() {
      _actionBusy = true;
      _actionError = _notice = null;
    });
    try {
      final updated = await change(post);
      if (!mounted || ticket != _generation || updated == null) return;
      setState(() => _post = updated);
      notifyCommunityContentChanged();
    } catch (e) {
      if (!mounted || ticket != _generation) return;
      setState(() => _actionError = failureMessage(e));
      if (e is ApiException && e.status == 404) await _load();
    } finally {
      if (mounted) setState(() => _actionBusy = false);
    }
  }

  Future<void> _toggleLike() => _action('点赞', (p) async {
    final r = await (p.likedByMe ? _repo.unlike(p.id) : _repo.like(p.id));
    return p.copyWith(likedByMe: r.liked, likeCount: r.likeCount);
  });
  Future<void> _favorite() => _action('收藏', (p) async {
    final r = await (p.favoritedByMe
        ? _repo.unfavorite(p.id)
        : _repo.favorite(p.id));
    return p.copyWith(
      favoritedByMe: r.favorited,
      favoriteCount: r.favoriteCount,
    );
  });
  Future<void> _follow() => _action('关注', (p) async {
    final r = await (p.author.followedByMe
        ? _repo.unfollow(p.author.id)
        : _repo.follow(p.author.id));
    return p.copyWith(author: p.author.copyWith(followedByMe: r.following));
  });
  Future<void> _block() => _action('拉黑', (p) async {
    if (!await confirmCommunityBlock(context, p.author.displayName) ||
        !mounted) {
      return null;
    }
    final result = await _repo.block(p.author.id);
    if (mounted && result.blocked) {
      notifyCommunityContentChanged();
      setState(() {
        _post = null;
        _comments = null;
        _loadError = '已拉黑该用户';
      });
      Navigator.of(context).maybePop();
    }
    return null;
  });
  Future<void> _edit() => _action(
    '编辑',
    (p) => Navigator.of(context).push(
      MaterialPageRoute<CommunityPost>(
        builder: (_) => CommunityCreateScreen(initialPost: p),
      ),
    ),
  );
  Future<void> _profile(int id) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => UserProfileScreen(userId: id)),
    );
    if (mounted) {
      setState(() {
        _post = null;
        _comments = null;
        _reply = null;
      });
      await _load();
    }
  }

  void _startReply(CommunityComment comment) {
    if (!_requireAuth('登录后才能回复，请先登录或注册。')) return;
    setState(() {
      _reply = comment;
      _notice = _actionError = null;
    });
    _focus.requestFocus();
  }

  Future<void> _loadMoreComments() async {
    if (_loadingMore) return;
    final nextPage = _commentPages + 1;
    final generation = _generation;
    setState(() {
      _loadingMore = true;
      _actionError = null;
    });
    try {
      final page = await _repo.comments(widget.postId, page: nextPage);
      if (!mounted || generation != _generation) return;
      setState(() {
        _comments = mergeCommunityComments(
          _comments ?? const <CommunityComment>[],
          page.items,
        );
        _commentTotal = page.total;
        _commentPages = nextPage;
      });
    } catch (error) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _actionError = failureMessage(error);
      });
    } finally {
      if (mounted && generation == _generation) {
        setState(() {
          _loadingMore = false;
        });
      }
    }
  }

  void _onCommentChanged(String value) {
    if (communityCodePointLength(value) <= maxCommentLength) {
      _lastValidComment = value;
      setState(() {
        _actionError = null;
      });
      return;
    }
    // 超限不更新：恢复为上一个合法输入。
    _commentController.value = TextEditingValue(
      text: _lastValidComment,
      selection: TextSelection.collapsed(offset: _lastValidComment.length),
    );
  }

  Future<void> _submitComment() async {
    if (_commentBusy) return;
    if (!_requireAuth('登录后才能发表评论，请先登录或注册。')) return;
    final text = _commentController.text.trim();
    final length = communityCodePointLength(text);
    if (length < 1 || length > maxCommentLength) {
      setState(() {
        _actionError = '评论内容需为 1–$maxCommentLength 个字符';
      });
      return;
    }
    setState(() {
      _commentBusy = true;
      _actionError = null;
      _notice = null;
    });
    try {
      final ticket = _generation;
      final created = await _repo.comment(
        widget.postId,
        text,
        parentId: _reply?.id,
      );
      if (!mounted || ticket != _generation) return;
      _reply = null;
      _focus.unfocus();
      final merged = mergeCommunityComments(
        _comments ?? const <CommunityComment>[],
        <CommunityComment>[created],
      );
      final nextTotal = _commentTotal + 1;
      _commentController.clear();
      _lastValidComment = '';
      setState(() {
        _comments = merged;
        _commentTotal = nextTotal > merged.length ? nextTotal : merged.length;
        final latest = _post;
        if (latest != null) {
          _post = latest.copyWith(commentCount: latest.commentCount + 1);
        }
        _actionError = null;
        _notice = '评论已发布';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _notice = null;
        _actionError = failureMessage(error);
      });
      if (error is ApiException && error.status == 404) {
        await _load();
      }
    } finally {
      if (mounted) {
        setState(() {
          _commentBusy = false;
        });
      }
    }
  }

  Future<void> _openDeletePostDialog() async {
    if (_deletingPost) return;
    setState(() {
      _deletingPost = true;
      _actionError = null;
      _notice = null;
    });
    try {
      final outcome = await showDialog<_DeletionOutcome>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _DeletePostDialog(repo: _repo, postId: widget.postId),
      );
      if (!mounted || outcome == null) return;
      if (outcome.error != null) {
        final error = outcome.error!;
        setState(() {
          _actionError = failureMessage(error);
        });
        if (error is ApiException && error.status == 404) {
          await _load();
        }
        return;
      }
      if (!mounted) return;
      notifyCommunityContentChanged();
      Navigator.of(context).pop();
    } finally {
      if (mounted) {
        setState(() {
          _deletingPost = false;
        });
      }
    }
  }

  Future<void> _openDeleteCommentDialog(CommunityComment comment) async {
    if (_deletingComment) return;
    setState(() {
      _deletingComment = true;
      _actionError = null;
      _notice = null;
    });
    try {
      final outcome = await showDialog<_DeletionOutcome>(
        context: context,
        barrierDismissible: false,
        builder: (_) =>
            _DeleteCommentDialog(repo: _repo, commentId: comment.id),
      );
      if (!mounted || outcome == null) return;
      if (outcome.error != null) {
        final error = outcome.error!;
        setState(() {
          _actionError = failureMessage(error);
        });
        if (error is ApiException && error.status == 404) {
          await _load();
        }
        return;
      }
      final result = outcome.result! as CommentDeletion;
      final removed = {comment.id, result.id, ...result.removedIds};
      setState(() {
        if (removed.contains(_reply?.id) ||
            removed.contains(_reply?.parentId)) {
          _reply = null;
        }
        _comments = (_comments ?? const <CommunityComment>[])
            .where(
              (item) =>
                  !removed.contains(item.id) &&
                  !removed.contains(item.parentId),
            )
            .toList(growable: false);
        _commentTotal = result.commentCount;
        final latest = _post;
        if (latest != null) {
          _post = latest.copyWith(commentCount: result.commentCount);
        }
        _actionError = null;
        _notice = '评论已删除';
        // 删除会改变后续页偏移；从当前页重叠补齐缺口，由 mergeCommunityComments 去重。
        if (_commentTotal > _comments!.length) {
          _commentPages = _comments!.length ~/ 20;
        }
      });
    } finally {
      if (mounted) {
        setState(() {
          _deletingComment = false;
        });
      }
    }
  }

  Future<void> _openReport(
    String targetType,
    int targetId,
    String label,
  ) async {
    if (!_requireAuth('登录后才能举报，请先登录或注册。')) return;
    final submitted = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _ReportDialog(
        repo: _repo,
        targetType: targetType,
        targetId: targetId,
        label: label,
      ),
    );
    if (!mounted) return;
    if (submitted == true) {
      setState(() {
        _actionError = null;
        _notice = '已提交举报，管理员会尽快处理。';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.auth.state;
    final scheme = Theme.of(context).colorScheme;
    final post = _post;
    final comments = _comments;
    final signedIn = state.signedIn && state.user != null;
    return DetailScaffold(
      title: '动态详情',
      onRefresh: () async {
        if (!_locked) await _load();
      },
      bottomBar: post != null && signedIn
          ? SafeArea(
              top: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  16,
                  4,
                  16,
                  MediaQuery.viewInsetsOf(context).bottom + 6,
                ),
                child: SingleChildScrollView(child: _buildComposer(scheme)),
              ),
            )
          : null,
      children: [
        if (post == null && _loadError != null)
          _buildLoadFailure(context, scheme)
        else if (post == null)
          _buildLoading(scheme, restoring: state.restoring)
        else ...[
          if (_loadError != null) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                '刷新失败：$_loadError',
                style: TextStyle(
                  color: scheme.error,
                  fontSize: 12.5,
                  height: 1.45,
                ),
              ),
            ),
          ],
          _buildPostBody(post, scheme),
          const SizedBox(height: CoslinkSpace.md),
          _buildActionRow(post, scheme, signedIn),
          if (_notice != null) ...[
            const SizedBox(height: CoslinkSpace.sm),
            Text(
              _notice!,
              style: TextStyle(
                color: scheme.primary,
                fontSize: 12.5,
                height: 1.45,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          if (_actionError != null) ...[
            const SizedBox(height: CoslinkSpace.sm),
            Text(
              _actionError!,
              style: TextStyle(
                color: scheme.error,
                fontSize: 12.5,
                height: 1.45,
              ),
            ),
          ],
          const SizedBox(height: CoslinkSpace.base),
          if (!signedIn && !state.restoring) ...[
            KeyedSubtree(key: _authAnchor, child: _buildAuthCard(scheme)),
            const SizedBox(height: CoslinkSpace.lg),
          ],
          const Divider(height: 1, thickness: 1),
          const SizedBox(height: CoslinkSpace.base),
          Text(
            '评论 · $_commentTotal',
            style: TextStyle(
              color: scheme.onSurface,
              fontSize: 17,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(height: CoslinkSpace.sm),
          ..._buildComments(scheme, comments),
        ],
      ],
    );
  }

  Widget _buildLoading(ColorScheme scheme, {required bool restoring}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 28),
      child: Column(
        children: [
          SizedBox(
            width: 26,
            height: 26,
            child: CircularProgressIndicator(
              strokeWidth: 2.4,
              color: scheme.primary,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            restoring ? '正在恢复登录状态…' : '正在加载动态…',
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12.5),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadFailure(BuildContext context, ColorScheme scheme) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(CoslinkSpace.lg),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: CoslinkRadius.cardAll,
        border: Border.all(color: scheme.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _loadError ?? '动态加载失败',
            style: TextStyle(
              color: scheme.error,
              fontSize: 15,
              fontWeight: FontWeight.w700,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '动态可能已被作者删除或被管理员移除。',
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontSize: 12.5,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton(onPressed: _load, child: const Text('重试')),
              OutlinedButton(
                onPressed: () => Navigator.of(context).maybePop(),
                child: const Text('返回社区'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPostBody(CommunityPost post, ColorScheme scheme) => PostCard(
    post: post,
    expandedBody: true,
    imageHeight: 360,
    onAuthorTap: _locked ? null : () => _profile(post.author.id),
    authorAction: post.isMine
        ? null
        : FilledButton.tonal(
            onPressed: _locked ? null : _follow,
            child: Text(post.author.followedByMe ? '取消关注' : '关注'),
          ),
    footer: post.creators.isEmpty
        ? null
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Divider(),
              for (final creator in post.creators)
                ListTile(
                  leading: const Icon(Icons.person_outline),
                  title: Text(creator.displayName),
                  subtitle: Text(creatorRoleLabel(creator.relationType)),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          PublicCreatorScreen(creatorId: creator.creatorId),
                    ),
                  ),
                ),
            ],
          ),
  );

  Widget _buildActionRow(
    CommunityPost post,
    ColorScheme scheme,
    bool signedIn,
  ) => Wrap(
    spacing: CoslinkSpace.xs,
    runSpacing: CoslinkSpace.xs,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      ReactionButton(
        favorite: false,
        active: post.likedByMe,
        count: post.likeCount,
        signedIn: signedIn,
        onPressed: _locked ? null : _toggleLike,
      ),
      ReactionButton(
        favorite: true,
        active: post.favoritedByMe,
        count: post.favoriteCount,
        signedIn: signedIn,
        onPressed: _locked ? null : _favorite,
      ),
      if (!post.isMine) ...[
        TextButton(
          onPressed: _locked ? null : () => _openReport('post', post.id, '动态'),
          child: const Text('举报'),
        ),
        TextButton(onPressed: _locked ? null : _block, child: const Text('拉黑')),
      ] else ...[
        TextButton(
          onPressed: _locked ? null : _edit,
          child: const Text('编辑动态'),
        ),
        TextButton(
          onPressed: _locked ? null : _openDeletePostDialog,
          style: TextButton.styleFrom(foregroundColor: scheme.error),
          child: const Text('删除动态'),
        ),
      ],
    ],
  );

  Widget _buildAuthCard(ColorScheme scheme) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(CoslinkSpace.base),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: CoslinkRadius.cardAll,
        border: Border.all(color: scheme.outline),
      ),
      child: _authPrompt
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '登录后即可点赞、评论、举报，并在下方发表评论。',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 12.5,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 12),
                const AuthForm(),
              ],
            )
          : Row(
              children: [
                Expanded(
                  child: Text(
                    '登录后即可点赞、评论、举报违规内容。',
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 12.5,
                      height: 1.5,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                FilledButton(
                  onPressed: () {
                    setState(() {
                      _authPrompt = true;
                      _actionError = null;
                    });
                  },
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                  ),
                  child: const Text('登录 / 注册'),
                ),
              ],
            ),
    );
  }

  List<Widget> _buildComments(
    ColorScheme scheme,
    List<CommunityComment>? comments,
  ) {
    if (comments == null) {
      if (_loadError != null) {
        return [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(CoslinkSpace.base),
            decoration: BoxDecoration(
              color: scheme.surface,
              borderRadius: CoslinkRadius.cardAll,
              border: Border.all(color: scheme.outline),
            ),
            child: Column(
              children: [
                Text(
                  '评论加载失败：$_loadError',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 12.5,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: _load,
                  icon: const Icon(Icons.refresh_rounded, size: 17),
                  label: const Text('重新加载'),
                ),
              ],
            ),
          ),
        ];
      }
      return [
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 18),
          child: Center(
            child: SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2.4),
            ),
          ),
        ),
        Text(
          '正在加载评论…',
          textAlign: TextAlign.center,
          style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12.5),
        ),
      ];
    }
    if (comments.isEmpty && _commentTotal == 0) {
      return [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(CoslinkSpace.lg),
          decoration: BoxDecoration(
            color: scheme.surface,
            borderRadius: CoslinkRadius.cardAll,
            border: Border.all(color: scheme.outline),
          ),
          child: Text(
            '还没有评论，来说两句吧。',
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontSize: 13.5,
              height: 1.5,
            ),
          ),
        ),
      ];
    }
    final threads = <int, List<CommunityComment>>{};
    for (final c in comments) {
      (threads[c.parentId ?? c.id] ??= []).add(c);
    }
    final remaining = _commentTotal - comments.length;
    return [
      ...threads.values
          .expand((items) => items)
          .map(
            (comment) => CommentCard(
              comment: comment,
              enabled: !_locked,
              onReply: () => _startReply(comment),
              onDelete: comment.canDelete
                  ? () => _openDeleteCommentDialog(comment)
                  : null,
              onReport: !comment.isMine
                  ? () => _openReport('comment', comment.id, '评论')
                  : null,
            ),
          ),
      if (_loadingMore) ...[
        const SizedBox(height: 4),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: LinearProgressIndicator(color: scheme.primary),
        ),
        const SizedBox(height: 8),
      ],
      if (remaining > 0) ...[
        const SizedBox(height: 4),
        OutlinedButton(
          onPressed: _locked ? null : _loadMoreComments,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
          ),
          child: Text(_loadingMore ? '加载中…' : '加载更多评论（剩余 $remaining 条）'),
        ),
      ],
    ];
  }

  Widget _buildComposer(ColorScheme scheme) {
    final draftLength = communityCodePointLength(
      _commentController.text.trim(),
    );
    final canSubmit =
        !_locked && draftLength >= 1 && draftLength <= maxCommentLength;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(CoslinkSpace.base),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: CoslinkRadius.cardAll,
        border: Border.all(color: scheme.outline),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_reply != null)
            Row(
              children: [
                Expanded(
                  child: Text(
                    '回复 @${_reply!.author.displayName}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                TextButton(
                  onPressed: _locked
                      ? null
                      : () => setState(() => _reply = null),
                  child: const Text('取消回复'),
                ),
              ],
            ),
          TextField(
            focusNode: _focus,
            controller: _commentController,
            enabled: !_commentBusy,
            minLines: 1,
            maxLines: 3,
            keyboardType: TextInputType.multiline,
            onChanged: _onCommentChanged,
            decoration: const InputDecoration(
              labelText: '写评论',
              hintText: '友善交流，分享你的看法…',
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  '$draftLength / $maxCommentLength',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 11.5,
                  ),
                ),
              ),
              FilledButton(
                onPressed: canSubmit ? _submitComment : null,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 44),
                ),
                child: Text(
                  _commentBusy
                      ? '发送中…'
                      : _reply == null
                      ? '发表评论'
                      : '发送回复',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LoadResult<T> {
  const _LoadResult.ok(T this.value) : error = null, missing = false;
  const _LoadResult.failure(this.error, this.missing) : value = null;
  final bool missing;

  final T? value;
  final String? error;
}

class _DeletionOutcome {
  const _DeletionOutcome.success(Object value) : result = value, error = null;
  const _DeletionOutcome.failure(Object failure)
    : result = null,
      error = failure;

  final Object? result;
  final Object? error;
}

class _ReportDialog extends StatefulWidget {
  const _ReportDialog({
    required this.repo,
    required this.targetType,
    required this.targetId,
    required this.label,
  });

  final CommunityRepository repo;
  final String targetType;
  final int targetId;
  final String label;

  @override
  State<_ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends State<_ReportDialog> {
  final TextEditingController _controller = TextEditingController();
  String _lastValid = '';
  String? _error;
  bool _submitting = false;
  bool _copyright = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    if (communityCodePointLength(value) <= maxReportLength) {
      _lastValid = value;
      setState(() {
        _error = null;
      });
      return;
    }
    _controller.value = TextEditingValue(
      text: _lastValid,
      selection: TextSelection.collapsed(offset: _lastValid.length),
    );
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final reason = _controller.text.trim();
    final length = communityCodePointLength(reason);
    if (length < 1 || length > maxReportLength) {
      setState(() {
        _error = '请填写 1–$maxReportLength 个字符的举报理由';
      });
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await widget.repo.report(
        targetType: widget.targetType,
        targetId: widget.targetId,
        reason: reason,
        category: _copyright ? 'copyright' : null,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = failureMessage(error);
      });
    }
  }

  void _cancel() {
    if (_submitting) return;
    Navigator.of(context).pop(false);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final length = communityCodePointLength(_controller.text.trim());
    final canSubmit = !_submitting && length >= 1 && length <= maxReportLength;
    return PopScope(
      canPop: !_submitting,
      child: AlertDialog(
        title: Text('举报${widget.label}'),
        content: SizedBox(
          width: 300,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _copyright
                      ? '请提供原作链接、权属说明和侵权位置，便于核实。'
                      : '请说明举报理由，管理员会在后台「举报处理」中审核。',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 12.5,
                    height: 1.5,
                  ),
                ),
                if (widget.targetType == 'post')
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('版权投诉'),
                    value: _copyright,
                    onChanged: _submitting
                        ? null
                        : (v) => setState(() => _copyright = v == true),
                  ),
                const SizedBox(height: 10),
                TextField(
                  controller: _controller,
                  enabled: !_submitting,
                  minLines: 3,
                  maxLines: 5,
                  keyboardType: TextInputType.multiline,
                  onChanged: _onChanged,
                  decoration: const InputDecoration(
                    labelText: '举报理由',
                    hintText: '例如：广告引流、不友善言论、虚假信息…',
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '$length / $maxReportLength',
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 11.5,
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _error!,
                    style: TextStyle(
                      color: scheme.error,
                      fontSize: 12.5,
                      height: 1.45,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _submitting ? null : _cancel,
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: canSubmit ? _submit : null,
            child: Text(_submitting ? '提交中…' : '提交举报'),
          ),
        ],
      ),
    );
  }
}

class _DeletePostDialog extends StatefulWidget {
  const _DeletePostDialog({required this.repo, required this.postId});

  final CommunityRepository repo;
  final int postId;

  @override
  State<_DeletePostDialog> createState() => _DeletePostDialogState();
}

class _DeletePostDialogState extends State<_DeletePostDialog> {
  bool _deleting = false;

  Future<void> _confirm() async {
    if (_deleting) return;
    setState(() {
      _deleting = true;
    });
    try {
      await widget.repo.deletePost(widget.postId);
      if (!mounted) return;
      Navigator.of(context).pop(const _DeletionOutcome.success(true));
    } catch (error) {
      if (!mounted) return;
      Navigator.of(context).pop(_DeletionOutcome.failure(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return PopScope(
      canPop: !_deleting,
      child: AlertDialog(
        title: const Text('删除这条动态？'),
        content: const Text('删除后动态、评论与点赞将一并移除，且无法恢复。'),
        actions: [
          TextButton(
            onPressed: _deleting ? null : () => Navigator.of(context).pop(),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: _deleting ? null : _confirm,
            style: TextButton.styleFrom(foregroundColor: scheme.error),
            child: Text(_deleting ? '删除中…' : '确认删除'),
          ),
        ],
      ),
    );
  }
}

class _DeleteCommentDialog extends StatefulWidget {
  const _DeleteCommentDialog({required this.repo, required this.commentId});

  final CommunityRepository repo;
  final int commentId;

  @override
  State<_DeleteCommentDialog> createState() => _DeleteCommentDialogState();
}

class _DeleteCommentDialogState extends State<_DeleteCommentDialog> {
  bool _deleting = false;

  Future<void> _confirm() async {
    if (_deleting) return;
    setState(() {
      _deleting = true;
    });
    try {
      final result = await widget.repo.deleteComment(widget.commentId);
      if (!mounted) return;
      Navigator.of(context).pop(_DeletionOutcome.success(result));
    } catch (error) {
      if (!mounted) return;
      Navigator.of(context).pop(_DeletionOutcome.failure(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return PopScope(
      canPop: !_deleting,
      child: AlertDialog(
        title: const Text('删除这条评论？'),
        content: const Text('删除后无法恢复，评论数会同步更新。'),
        actions: [
          TextButton(
            onPressed: _deleting ? null : () => Navigator.of(context).pop(),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: _deleting ? null : _confirm,
            style: TextButton.styleFrom(foregroundColor: scheme.error),
            child: Text(_deleting ? '删除中…' : '确认删除'),
          ),
        ],
      ),
    );
  }
}
