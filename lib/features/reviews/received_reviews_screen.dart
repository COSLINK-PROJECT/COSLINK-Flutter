import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/state/app_scope.dart';
import '../../core/utils/format.dart';
import '../../shared/widgets/author_avatar.dart';
import '../../shared/widgets/detail_scaffold.dart';
import '../../shared/widgets/state_views.dart';
import '../services/rating.dart';
import 'review_models.dart';
import 'review_repository.dart';

/// 创作者收到的评价：汇总公开评分，同时保留已隐藏评价及其原因，便于本人核对状态。
class ReceivedReviewsScreen extends StatelessWidget {
  const ReceivedReviewsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.auth;
    final userId = auth.state.user?.id;
    if (!auth.state.signedIn || userId == null) {
      return const DetailScaffold(
        title: '收到的评价',
        children: <Widget>[Text('登录后即可查看客户对你的服务评价。')],
      );
    }
    return _ReceivedReviewsBody(
      key: ValueKey<int>(userId),
      repository: ReviewRepository(auth.repository),
    );
  }
}

class _ReceivedReviewsBody extends StatefulWidget {
  const _ReceivedReviewsBody({super.key, required this.repository});

  final ReviewRepository repository;

  @override
  State<_ReceivedReviewsBody> createState() => _ReceivedReviewsBodyState();
}

class _ReceivedReviewsBodyState extends State<_ReceivedReviewsBody> {
  ReceivedReviewPage? _page;
  String? _error;
  bool _loadingMore = false;
  int _pageNo = 1;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _generation++;
    super.dispose();
  }

  Future<void> _load() async {
    final generation = ++_generation;
    setState(() => _error = null);
    try {
      final page = await widget.repository.receivedReviews();
      if (!mounted || generation != _generation) return;
      setState(() {
        _page = page;
        _pageNo = 1;
      });
    } catch (error) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _error = failureMessage(error);
      });
    }
  }

  Future<void> _loadMore() async {
    final current = _page;
    if (current == null || _loadingMore || !current.hasMore) return;
    final generation = _generation;
    final target = _pageNo + 1;
    setState(() {
      _loadingMore = true;
      _error = null;
    });
    try {
      final next = await widget.repository.receivedReviews(page: target);
      if (!mounted || generation != _generation) return;
      setState(() {
        _page = current.appended(next);
        _pageNo = target;
        _loadingMore = false;
      });
    } catch (error) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _error = failureMessage(error);
        _loadingMore = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final page = _page;
    final children = <Widget>[];

    if (page == null && _error != null) {
      children.add(
        ErrorStateCard(title: '暂时无法查看评价', message: _error!, onRetry: _load),
      );
    } else if (page == null) {
      children.add(
        const Padding(
          padding: EdgeInsets.all(24),
          child: LinearProgressIndicator(),
        ),
      );
    } else {
      children.add(_buildSummary(context, scheme, textTheme, page));
      if (_error != null && !_loadingMore) {
        children.addAll(<Widget>[
          const SizedBox(height: 10),
          Text(_error!, style: TextStyle(color: scheme.error, fontSize: 13)),
        ]);
      }
      if (page.items.isEmpty) {
        children.add(const SizedBox(height: 14));
        children.add(
          const EmptyStateCard(
            icon: Icons.rate_review_outlined,
            title: '还没有收到评价',
            message: '客户完成预约并提交评价后，会显示在这里；被平台隐藏的评价也会保留记录与原因。',
          ),
        );
        return DetailScaffold(
          title: '收到的评价',
          onRefresh: _load,
          children: children,
        );
      }
      for (final review in page.items) {
        children.add(const SizedBox(height: 10));
        children.add(_ReceivedReviewCard(review: review));
      }
      if (_loadingMore) {
        children.addAll(const <Widget>[
          SizedBox(height: 12),
          LinearProgressIndicator(),
        ]);
      }
      if (page.hasMore) {
        children.addAll(<Widget>[
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: _loadingMore ? null : _loadMore,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Text(_loadingMore ? '加载中…' : '加载更多（剩余 ${page.remaining} 条）'),
          ),
        ]);
      }
      if (_error != null && _loadingMore) {
        children.add(const SizedBox(height: 8));
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(onPressed: _loadMore, child: const Text('重试加载')),
        );
      }
    }

    return DetailScaffold(title: '收到的评价', onRefresh: _load, children: children);
  }

  Widget _buildSummary(
    BuildContext context,
    ColorScheme scheme,
    TextTheme textTheme,
    ReceivedReviewPage page,
  ) {
    final hasPublic = page.count > 0 && page.average != null;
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
        children: <Widget>[
          Text(
            '客户评价',
            style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Text(
                hasPublic ? ratingLabel(page.average) : '—',
                style: TextStyle(
                  color: scheme.onSurface,
                  fontSize: 34,
                  fontWeight: FontWeight.w900,
                  height: 1.05,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    RatingStars(rating: page.average ?? 0, size: 17),
                    const SizedBox(height: 4),
                    Text(
                      hasPublic ? '公开评分 · ${page.count} 条计入评分' : '暂无公开评分',
                      style: textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(color: scheme.outline, height: 1),
          const SizedBox(height: 10),
          Text(
            '共收到 ${page.total} 条评价'
            '${page.total > page.count ? '，其中 ${page.total - page.count} 条未公开展示（详见列表状态）' : ''}。',
            style: textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _ReceivedReviewCard extends StatelessWidget {
  const _ReceivedReviewCard({required this.review});

  final ReceivedReview review;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final name = review.author.displayName;
    final service = review.serviceTitle.trim().isEmpty
        ? '服务 #${review.serviceId}'
        : review.serviceTitle.trim();
    final packageName = review.packageName.trim();
    final reason = review.hiddenReason?.trim() ?? '';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: scheme.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              AuthorAvatar(name: name, size: 36),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Flexible(
                          child: Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: scheme.onSurface,
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        RatingStars(rating: review.rating.toDouble(), size: 14),
                        const SizedBox(width: 4),
                        Text(
                          '${review.rating} 星',
                          style: TextStyle(
                            color: scheme.onSurfaceVariant,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      formatDateTime(review.createdAt),
                      style: textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _StatusPill(hidden: review.hidden),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            review.content,
            style: textTheme.bodyMedium?.copyWith(height: 1.6),
          ),
          if (review.hidden && reason.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              '隐藏原因：$reason',
              style: textTheme.bodySmall?.copyWith(
                color: scheme.error,
                height: 1.5,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Divider(color: scheme.outline, height: 1),
          const SizedBox(height: 8),
          Text(
            '服务：$service${packageName.isEmpty ? '' : '  ·  套餐：$packageName'}',
            style: textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.hidden});

  final bool hidden;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: hidden
            ? scheme.errorContainer.withAlpha(120)
            : scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        hidden ? '已被隐藏' : '公开展示',
        style: TextStyle(
          color: hidden ? scheme.error : scheme.onSecondaryContainer,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
