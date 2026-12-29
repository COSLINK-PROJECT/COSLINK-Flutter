import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/models/service_models.dart';
import '../../core/state/app_scope.dart';
import '../../core/utils/format.dart';
import '../../shared/widgets/detail_scaffold.dart';
import '../../shared/widgets/state_views.dart';
import 'market_repository.dart';
import 'rating.dart';

/// 单项服务评价条目：作者、套餐、日期、星级与正文。
class ServiceReviewTile extends StatelessWidget {
  const ServiceReviewTile({super.key, required this.review});

  final ServiceReview review;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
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
                  review.authorNickname.isEmpty
                      ? '匿名用户'
                      : review.authorNickname,
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (review.isMine)
                Text(
                  '我的评价',
                  style: TextStyle(
                    color: scheme.primary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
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
        ],
      ),
    );
  }
}

/// 全部服务评价：评分汇总、分布与分页列表。
class ServiceReviewsScreen extends StatefulWidget {
  const ServiceReviewsScreen({
    super.key,
    required this.serviceId,
    required this.serviceTitle,
  });

  final int serviceId;
  final String serviceTitle;

  @override
  State<ServiceReviewsScreen> createState() => _ServiceReviewsScreenState();
}

class _ServiceReviewsScreenState extends State<ServiceReviewsScreen> {
  ServiceReviewPage? _page;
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
    final repo = MarketRepository(context.auth.repository);
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await repo.serviceReviews(widget.serviceId, page: _current);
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
      title: '服务评价',
      onRefresh: _load,
      children: [
        Text(
          widget.serviceTitle,
          style: TextStyle(
            color: scheme.onSurface,
            fontSize: 17,
            fontWeight: FontWeight.w800,
            height: 1.35,
          ),
        ),
        const SizedBox(height: 12),
        if (_error != null)
          ErrorStateCard(message: _error!, onRetry: _load)
        else if (data == null)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: LinearProgressIndicator(),
          )
        else if (data.count == 0)
          const EmptyStateCard(
            icon: Icons.rate_review_outlined,
            title: '暂无评价',
            message: '完成服务后，客户可以在预约详情里留下评价。',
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
                        '共 ${data.count} 条评价',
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
              child: ServiceReviewTile(review: review),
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

// Keep the formatter import available for date helpers used by future review filters.
String reviewDateLabel(String iso) => formatDateTime(iso).split(' ').first;
