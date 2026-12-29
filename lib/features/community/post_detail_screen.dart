import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/models/community_models.dart';
import '../../core/state/app_scope.dart';
import '../../core/theme/coslink_theme.dart';
import '../../core/utils/format.dart';
import '../../shared/widgets/author_avatar.dart';
import '../../shared/widgets/data_image.dart';
import '../../shared/widgets/detail_scaffold.dart';
import '../../shared/widgets/state_views.dart';
import '../auth/auth_form.dart';
import 'community_events.dart';
import 'community_repository.dart';
import 'widgets/comment_card.dart';
import 'widgets/status_badge.dart';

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
  bool _likeBusy = false;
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
      return _LoadResult<T>.failure(failureMessage(error));
    }
  }

  /// 首次进入 / 重试 / 登录态变化时重新加载帖子与评论首页；generation 防止竞态。
  Future<void> _load() async {
    if (!mounted) return;
    final state = context.auth.state;
    if (state.restoring) return;
    final generation = ++_generation;
    setState(() {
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
    return false;
  }

  Future<void> _toggleLike() async {
    final current = _post;
    if (current == null) return;
    if (!_requireAuth('登录后才能点赞，请先登录或注册。')) return;
    if (_likeBusy) return;
    setState(() {
      _likeBusy = true;
      _actionError = null;
      _notice = null;
    });
    try {
      final result = current.likedByMe
          ? await _repo.unlike(current.id)
          : await _repo.like(current.id);
      if (!mounted) return;
      setState(() {
        final latest = _post;
        if (latest != null && latest.id == current.id) {
          _post = latest.copyWith(
            likedByMe: result.liked,
            likeCount: result.likeCount,
          );
        }
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _actionError = failureMessage(error);
      });
      if (error is ApiException && error.status == 404) {
        await _load();
      }
    } finally {
      if (mounted) {
        setState(() {
          _likeBusy = false;
        });
      }
    }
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
      final created = await _repo.comment(widget.postId, text);
      if (!mounted) return;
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
      setState(() {
        _comments = (_comments ?? const <CommunityComment>[])
            .where((item) => item.id != result.id && item.id != comment.id)
            .toList(growable: false);
        _commentTotal = result.commentCount;
        final latest = _post;
        if (latest != null) {
          _post = latest.copyWith(commentCount: result.commentCount);
        }
        _actionError = null;
        _notice = '评论已删除';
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
      onRefresh: _load,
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
          const SizedBox(height: 12),
          _buildActionRow(post, scheme),
          if (_notice != null) ...[
            const SizedBox(height: 8),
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
            const SizedBox(height: 8),
            Text(
              _actionError!,
              style: TextStyle(
                color: scheme.error,
                fontSize: 12.5,
                height: 1.45,
              ),
            ),
          ],
          const SizedBox(height: 16),
          if (!signedIn && !state.restoring) ...[
            _buildAuthCard(scheme),
            const SizedBox(height: 18),
          ],
          Text(
            '评论 · $_commentTotal',
            style: TextStyle(
              color: scheme.onSurface,
              fontSize: 17,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(height: 10),
          ..._buildComments(scheme, comments),
          if (signedIn) ...[const SizedBox(height: 14), _buildComposer(scheme)],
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
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(22),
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
              fontWeight: FontWeight.w800,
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

  Widget _buildPostBody(CommunityPost post, ColorScheme scheme) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: scheme.outline),
        boxShadow: [
          BoxShadow(
            color: CoslinkColors.primaryDeep.withAlpha(12),
            blurRadius: 22,
            offset: const Offset(0, 9),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AuthorAvatar(name: post.author.displayName, size: 46),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            post.author.displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: scheme.onSurface,
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        if (post.isMine) ...[
                          const SizedBox(width: 6),
                          PillTag(
                            label: '我的',
                            background: scheme.secondaryContainer,
                            foreground: scheme.onSecondaryContainer,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      formatCommunityTime(post.createdAt?.toIso8601String()),
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              if (!post.isPublished) ...[
                const SizedBox(width: 8),
                CommunityStatusBadge(status: post.status),
              ],
            ],
          ),
          const SizedBox(height: 14),
          Text(
            post.body,
            style: TextStyle(
              color: scheme.onSurface,
              fontSize: 15,
              height: 1.62,
            ),
          ),
          if (post.image != null) ...[
            const SizedBox(height: 14),
            RemoteOrDataImage(
              source: post.image,
              height: 260,
              borderRadius: BorderRadius.circular(18),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildActionRow(CommunityPost post, ColorScheme scheme) {
    return Row(
      children: [
        FilledButton.tonal(
          onPressed: _likeBusy ? null : _toggleLike,
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, 44),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          child: Text(
            post.likedByMe ? '已赞 ${post.likeCount}' : '赞 ${post.likeCount}',
          ),
        ),
        if (_likeBusy) ...[
          const SizedBox(width: 8),
          SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: scheme.primary,
            ),
          ),
        ],
        const Spacer(),
        if (!post.isMine)
          TextButton(
            onPressed: () => _openReport('post', post.id, '动态'),
            child: const Text('举报'),
          )
        else
          TextButton(
            onPressed: _deletingPost ? null : _openDeletePostDialog,
            style: TextButton.styleFrom(foregroundColor: scheme.error),
            child: Text(_deletingPost ? '删除中…' : '删除动态'),
          ),
      ],
    );
  }

  Widget _buildAuthCard(ColorScheme scheme) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(22),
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
                    minimumSize: const Size(0, 42),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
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
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: scheme.surface,
              borderRadius: BorderRadius.circular(18),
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
    if (comments.isEmpty) {
      return [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: scheme.surface,
            borderRadius: BorderRadius.circular(18),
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
    final remaining = _commentTotal - comments.length;
    return [
      ...comments.map(
        (comment) => CommentCard(
          comment: comment,
          enabled: !_deletingComment,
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
          onPressed: _loadingMore ? null : _loadMoreComments,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(46),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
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
        !_commentBusy && draftLength >= 1 && draftLength <= maxCommentLength;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: scheme.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _commentController,
            enabled: !_commentBusy,
            minLines: 2,
            maxLines: 5,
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
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(_commentBusy ? '发送中…' : '发表评论'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LoadResult<T> {
  const _LoadResult.ok(T this.value) : error = null;
  const _LoadResult.failure(this.error) : value = null;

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
                  '请说明举报理由，管理员会在后台「举报处理」中审核。',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 12.5,
                    height: 1.5,
                  ),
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
