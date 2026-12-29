import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/models/creator_models.dart';
import '../../core/repositories/creator_repository.dart';
import '../../core/state/app_scope.dart';
import '../../shared/widgets/detail_scaffold.dart';
import '../../shared/widgets/state_views.dart';
import '../services/rating.dart';

/// 创作者收到的评价：公开评价参与均分，已隐藏评价保留在列表并标注原因。
class CreatorReviewsScreen extends StatefulWidget {
  const CreatorReviewsScreen({super.key});

  @override
  State<CreatorReviewsScreen> createState() => _CreatorReviewsScreenState();
}

class _CreatorReviewsScreenState extends State<CreatorReviewsScreen> {
  CreatorReviewPage? _page;
  String? _error;
  int _current = 1;
  bool _loading = true;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  Future<void> _load() async {
    final generation = ++_generation;
    final repo = CreatorRepository(context.auth.repository);
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await repo.receivedReviews(page: _current);
      if (!mounted || generation != _generation) return;
      setState(() {
        _page = page;
        _loading = false;
      });
    } catch (error) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _error = failureMessage(error);
        _loading = false;
      });
    }
  }

  void _goPage(int page) {
    if (page < 1 || page == _current) return;
    setState(() => _current = page);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final data = _page;
    final showPager = data != null && (data.total > 20 || _current > 1);
    return DetailScaffold(
      title: '收到的评价',
      onRefresh: _load,
      children: [
        if (_error != null)
          ErrorStateCard(message: _error!, onRetry: _load)
        else if (data == null)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: LinearProgressIndicator(),
          )
        else if (data.total == 0)
          const EmptyStateCard(
            icon: Icons.rate_review_outlined,
            title: '还没有收到评价',
            message: '客户在预约完成后可以评价你的服务，公开评价会计入评分。',
          )
        else ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: scheme.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: scheme.outline),
            ),
            child: Row(
              children: [
                Text(
                  data.average?.toStringAsFixed(1) ?? '—',
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontSize: 34,
                    fontWeight: FontWeight.w900,
                    height: 1,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      RatingStars(rating: data.average, size: 19),
                      const SizedBox(height: 6),
                      Text(
                        '公开评价 ${data.count} 条  ·  全部 ${data.total} 条',
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          for (final review in data.items)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _CreatorReviewTile(review: review),
            ),
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: LinearProgressIndicator(),
            ),
          if (showPager)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton(
                  onPressed: _current > 1 && !_loading
                      ? () => _goPage(_current - 1)
                      : null,
                  child: const Text('上一页'),
                ),
                Text(
                  '第 $_current 页',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                TextButton(
                  onPressed: _current * 20 < data.total && !_loading
                      ? () => _goPage(_current + 1)
                      : null,
                  child: const Text('下一页'),
                ),
              ],
            ),
        ],
      ],
    );
  }
}

class _CreatorReviewTile extends StatelessWidget {
  const _CreatorReviewTile({required this.review});

  final CreatorReview review;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hidden = review.hidden;
    final date = review.createdAt.length >= 10
        ? review.createdAt.substring(0, 10)
        : review.createdAt;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: scheme.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  review.serviceTitle.trim().isEmpty
                      ? '服务评价'
                      : review.serviceTitle,
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    height: 1.35,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                hidden ? '已隐藏' : '公开',
                style: TextStyle(
                  color: hidden ? scheme.error : scheme.primary,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              RatingStars(rating: review.rating.toDouble(), size: 15),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  [
                    review.authorNickname.isEmpty
                        ? '匿名用户'
                        : review.authorNickname,
                    if (review.packageName.trim().isNotEmpty)
                      review.packageName,
                    if (date.isNotEmpty) date,
                  ].join('  ·  '),
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
          if (review.content.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              review.content,
              style: TextStyle(
                color: scheme.onSurface,
                fontSize: 13.5,
                height: 1.6,
              ),
            ),
          ],
          if (hidden) ...[
            const SizedBox(height: 8),
            Text(
              review.hiddenReason.trim().isEmpty
                  ? '该评价已被平台隐藏，不计入评分。'
                  : '隐藏原因：${review.hiddenReason}',
              style: TextStyle(
                color: scheme.onSurfaceVariant,
                fontSize: 12.5,
                height: 1.5,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
