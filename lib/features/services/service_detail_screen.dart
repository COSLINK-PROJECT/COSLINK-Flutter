import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/models/creator_models.dart';
import '../../core/models/service_models.dart';
import '../../core/state/app_scope.dart';
import '../../shared/widgets/data_image.dart';
import '../../shared/widgets/detail_scaffold.dart';
import '../../shared/widgets/state_views.dart';
import '../bookings/booking_create_screen.dart';
import '../creators/public_creator_screen.dart';
import 'favorites.dart';
import 'market_repository.dart';
import 'rating.dart';
import 'service_reviews_screen.dart';

class ServiceDetailScreen extends StatefulWidget {
  const ServiceDetailScreen({super.key, required this.serviceId});

  final int serviceId;

  @override
  State<ServiceDetailScreen> createState() => _ServiceDetailScreenState();
}

class _ServiceDetailScreenState extends State<ServiceDetailScreen> {
  ServiceDetail? _item;
  ServiceReviewPage? _reviews;
  String? _reviewError;
  String? _error;
  int _generation = 0;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _started) return;
      _started = true;
      _load();
    });
  }

  @override
  void didUpdateWidget(covariant ServiceDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.serviceId != widget.serviceId) {
      _item = null;
      _error = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _load();
      });
    }
  }

  Future<void> _load() async {
    final generation = ++_generation;
    final repo = MarketRepository(context.auth.repository);
    setState(() => _error = null);
    try {
      final item = await repo.serviceDetail(widget.serviceId);
      if (!mounted || generation != _generation) return;
      setState(() {
        _item = item;
        _reviews = null;
        _reviewError = null;
      });
      ServiceReviewPage? reviews;
      String? reviewError;
      try {
        reviews = await repo.serviceReviews(widget.serviceId);
      } catch (error) {
        reviewError = failureMessage(error);
      }
      if (!mounted || generation != _generation) return;
      setState(() {
        _reviews = reviews;
        _reviewError = reviewError;
      });
    } catch (error) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _error = failureMessage(error);
      });
    }
  }

  void _openCreator(int creatorId) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PublicCreatorScreen(creatorId: creatorId),
      ),
    );
  }

  void _openBooking(int serviceId) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BookingCreateScreen(serviceId: serviceId),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final item = _item;
    return DetailScaffold(
      title: '服务详情',
      onRefresh: _load,
      children: [
        if (_error != null)
          ErrorStateCard(title: '暂时无法查看服务', message: _error!, onRetry: _load)
        else if (item == null)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: LinearProgressIndicator(),
          )
        else
          ..._buildContent(context, scheme, item),
      ],
    );
  }

  Widget _buildReviews(ColorScheme scheme, ServiceDetail item) {
    if (_reviewError != null) {
      return _InfoCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '评价暂时无法加载：$_reviewError',
              style: TextStyle(color: scheme.error, fontSize: 13, height: 1.5),
            ),
            const SizedBox(height: 6),
            TextButton(onPressed: _load, child: const Text('重试')),
          ],
        ),
      );
    }
    final data = _reviews;
    if (data == null) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: LinearProgressIndicator(),
      );
    }
    if (data.count == 0 || data.items.isEmpty) {
      return _InfoCard(
        child: Text(
          '暂无评价。完成服务后，客户可以在预约详情里留下评价。',
          style: TextStyle(
            color: scheme.onSurfaceVariant,
            fontSize: 13,
            height: 1.55,
          ),
        ),
      );
    }
    final leading = data.items.take(2).toList(growable: false);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _InfoCard(
          child: Row(
            children: [
              Text(
                data.average?.toStringAsFixed(1) ?? '—',
                style: TextStyle(
                  color: scheme.onSurface,
                  fontSize: 30,
                  fontWeight: FontWeight.w900,
                  height: 1,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    RatingStars(rating: data.average, size: 18),
                    const SizedBox(height: 5),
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
        const SizedBox(height: 10),
        for (final review in leading) ...[
          ServiceReviewTile(review: review),
          const SizedBox(height: 10),
        ],
        if (data.count > leading.length)
          OutlinedButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => ServiceReviewsScreen(
                  serviceId: item.id,
                  serviceTitle: item.title,
                ),
              ),
            ),
            child: Text('查看全部 ${data.count} 条评价'),
          ),
      ],
    );
  }

  List<Widget> _buildContent(
    BuildContext context,
    ColorScheme scheme,
    ServiceDetail item,
  ) {
    final cover = item.cover?.trim();
    final hasCover = cover != null && cover.isNotEmpty;
    final creatorCity = item.creatorCity.trim().isEmpty
        ? '未填写'
        : item.creatorCity.trim();
    final role = creatorRoleLabel(item.creatorType);
    final hasPackages = item.packages.isNotEmpty;
    return [
      if (hasCover) ...[
        RemoteOrDataImage(
          source: item.cover,
          height: 190,
          borderRadius: BorderRadius.circular(24),
        ),
        const SizedBox(height: 14),
      ],
      BrandHeroCard(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${item.categoryName}  ·  ${serviceModeLabel(item.serviceMode)}',
              style: const TextStyle(
                color: Color(0xFFD4E8DD),
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              item.title,
              style: const TextStyle(
                color: Color(0xFFF1F8ED),
                fontSize: 22,
                fontWeight: FontWeight.w900,
                height: 1.3,
                letterSpacing: -0.4,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              item.quote,
              style: const TextStyle(
                color: Color(0xFFF1F8ED),
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      if (context.auth.state.signedIn)
        Align(
          alignment: Alignment.centerRight,
          child: FavoriteButton(
            item.id,
            key: ValueKey((item.id, context.auth.state.user?.id)),
          ),
        ),
      _InfoCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('服务说明', style: _sectionTitleStyle(scheme)),
            const SizedBox(height: 10),
            Text(
              item.description.trim().isEmpty
                  ? '创作者暂未填写服务说明'
                  : item.description,
              style: TextStyle(
                color: scheme.onSurfaceVariant,
                fontSize: 13.5,
                height: 1.6,
              ),
            ),
            const SizedBox(height: 14),
            Divider(color: scheme.outline, height: 1),
            const SizedBox(height: 12),
            Text(
              '服务城市：${item.city}',
              style: TextStyle(
                color: scheme.onSurface,
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 18),
      if (item.area.isNotEmpty) ...[
        Text('服务范围：${item.area}'),
        const SizedBox(height: 16),
      ],
      if (item.images.isNotEmpty) ...[
        Text('作品案例', style: _sectionTitleStyle(scheme)),
        const SizedBox(height: 10),
        SizedBox(
          height: 220,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: item.images.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, i) => SizedBox(
              width: MediaQuery.sizeOf(context).width * .78,
              child: RemoteOrDataImage(
                source: item.images[i].image,
                height: 220,
                fit: BoxFit.contain,
              ),
            ),
          ),
        ),
        const SizedBox(height: 18),
      ],
      Text('服务套餐', style: _sectionTitleStyle(scheme)),
      const SizedBox(height: 10),
      for (final pkg in item.packages) ...[
        _PackageCard(pkg: pkg),
        const SizedBox(height: 10),
      ],
      const SizedBox(height: 18),
      Text('服务评价', style: _sectionTitleStyle(scheme)),
      const SizedBox(height: 10),
      _buildReviews(scheme, item),
      const SizedBox(height: 18),
      _InfoCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('服务提供者', style: _sectionTitleStyle(scheme)),
            const SizedBox(height: 8),
            Text(
              item.displayName,
              style: TextStyle(
                color: scheme.onSurface,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '$role  ·  常驻 $creatorCity',
              style: TextStyle(
                color: scheme.onSurfaceVariant,
                fontSize: 13,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                RatingStars(rating: item.ratingAverage, size: 15),
                const SizedBox(width: 6),
                Text(
                  ratingText(item.ratingAverage, item.reviewCount),
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            FilledButton.tonal(
              onPressed: () => _openCreator(item.creatorProfileId),
              child: const Text('查看创作者主页'),
            ),
          ],
        ),
      ),
      const SizedBox(height: 18),
      SizedBox(
        width: double.infinity,
        child: FilledButton(
          onPressed: hasPackages ? () => _openBooking(widget.serviceId) : null,
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          child: Text(
            hasPackages ? '立即预约' : '暂无可预约套餐',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
          ),
        ),
      ),
      const SizedBox(height: 10),
      Text(
        '选择套餐与创作者公布的档期后提交预约；当前版本不含在线支付，双方可在预约单内确认服务进度。',
        style: TextStyle(
          color: scheme.onSurfaceVariant,
          fontSize: 12,
          height: 1.55,
        ),
      ),
    ];
  }
}

TextStyle _sectionTitleStyle(ColorScheme scheme) => TextStyle(
  color: scheme.onSurface,
  fontSize: 16,
  fontWeight: FontWeight.w800,
);

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: scheme.outline),
      ),
      child: child,
    );
  }
}

class _PackageCard extends StatelessWidget {
  const _PackageCard({required this.pkg});

  final ServicePackage pkg;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final description = pkg.description.trim();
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
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  pkg.name,
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                pkg.quote,
                style: TextStyle(
                  color: scheme.primary,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '时长 ${pkg.duration}',
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (description.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              description,
              style: TextStyle(
                color: scheme.onSurfaceVariant,
                fontSize: 13,
                height: 1.5,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
