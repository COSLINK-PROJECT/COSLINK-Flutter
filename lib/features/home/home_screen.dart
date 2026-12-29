import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/theme/coslink_theme.dart';
import '../../shared/widgets/state_views.dart';
import '../exhibitions/exhibitions_screen.dart';
import '../products/products_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.onExploreServices});

  final VoidCallback onExploreServices;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final HttpApi _api = HttpApi();
  HealthStatus? _health;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _checkHealth();
  }

  Future<void> _checkHealth({bool showLoading = true}) async {
    if (showLoading && mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final health = await _api.fetchHealth();
      if (!mounted) return;
      setState(() {
        _health = health;
        _error = null;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _health = null;
        _error = failureMessage(error);
        _loading = false;
      });
    }
  }

  void _openExhibitions() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const ExhibitionsScreen()));
  }

  Future<void> _openProducts() async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const ProductsScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        color: scheme.primary,
        backgroundColor: scheme.surface,
        onRefresh: () => _checkHealth(showLoading: false),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 126),
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          children: [
            _BrandHeader(online: _health?.isHealthy ?? false),
            const SizedBox(height: 18),
            _HeroCard(
              onExploreServices: widget.onExploreServices,
              onExploreProducts: _openProducts,
            ),
            const SizedBox(height: 12),
            _ExhibitionEntryCard(onTap: _openExhibitions),
            const SizedBox(height: 14),
            const _CapabilityRow(),
            const SizedBox(height: 24),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '接口联调',
                        style: TextStyle(
                          color: scheme.onSurface,
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '实时读取本地 PHP API 的健康状态',
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                PillTag(
                  label: _loading
                      ? '检测中'
                      : _error == null
                      ? 'LIVE'
                      : 'OFFLINE',
                  background: _loading
                      ? scheme.surfaceContainerHighest
                      : _error == null
                      ? scheme.secondaryContainer
                      : scheme.error.withAlpha(26),
                  foreground: _loading
                      ? scheme.onSurfaceVariant
                      : _error == null
                      ? scheme.onSecondaryContainer
                      : scheme.error,
                  icon: _loading
                      ? Icons.sync_rounded
                      : _error == null
                      ? Icons.check_circle_rounded
                      : Icons.error_outline_rounded,
                ),
              ],
            ),
            const SizedBox(height: 10),
            _HealthCard(
              loading: _loading,
              health: _health,
              error: _error,
              apiBaseUrl: _api.baseUrl,
              onRetry: () => _checkHealth(),
            ),
          ],
        ),
      ),
    );
  }
}

/// 首页漫展入口：不打乱五栏导航，直接进入漫展列表（城市 / 时间筛选、收藏与提交）。
class _ExhibitionEntryCard extends StatelessWidget {
  const _ExhibitionEntryCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: scheme.outline),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: const ValueKey('home-exhibitions-entry'),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 13, 12, 13),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF2D5C54), Color(0xFF1B463E)],
                    ),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: const Icon(
                    Icons.celebration_rounded,
                    color: Color(0xFFE4F2E1),
                    size: 23,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            '漫展日历',
                            style: TextStyle(
                              color: scheme.onSurface,
                              fontSize: 15.5,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -0.2,
                            ),
                          ),
                          const SizedBox(width: 7),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2.5,
                            ),
                            decoration: BoxDecoration(
                              color: scheme.secondaryContainer,
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Text(
                              '新上线',
                              style: TextStyle(
                                color: scheme.onSecondaryContainer,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                                height: 1.1,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '找同城展会、收藏下一场见面，也可以提交你发现的活动',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontSize: 11.5,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: scheme.secondaryContainer,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.arrow_forward_rounded,
                    size: 18,
                    color: scheme.onSecondaryContainer,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BrandHeader extends StatelessWidget {
  const _BrandHeader({required this.online});

  final bool online;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: CoslinkColors.primary,
            borderRadius: BorderRadius.circular(13),
            boxShadow: [
              BoxShadow(
                color: CoslinkColors.primary.withAlpha(42),
                blurRadius: 14,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: const Stack(
            alignment: Alignment.center,
            children: [
              Icon(Icons.link_rounded, color: Colors.white, size: 23),
              Positioned(
                right: 7,
                top: 7,
                child: CircleAvatar(
                  radius: 2.4,
                  backgroundColor: Color(0xFFB7F0D3),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'COSLINK',
              style: TextStyle(
                color: scheme.onSurface,
                fontSize: 20,
                height: 1,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'CREATIVE COMMUNITY',
              style: TextStyle(
                color: scheme.onSurfaceVariant,
                fontSize: 9,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.25,
              ),
            ),
          ],
        ),
        const Spacer(),
        PillTag(
          label: online ? 'FLUTTER · LIVE' : 'FLUTTER',
          icon: Icons.bolt_rounded,
          background: scheme.secondaryContainer,
          foreground: scheme.onSecondaryContainer,
        ),
      ],
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({
    required this.onExploreServices,
    required this.onExploreProducts,
  });

  final VoidCallback onExploreServices;
  final VoidCallback onExploreProducts;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 230),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF2D5C54), Color(0xFF1E4B43), Color(0xFF143A33)],
        ),
        boxShadow: [
          BoxShadow(
            color: CoslinkColors.primaryDeep.withAlpha(52),
            blurRadius: 26,
            spreadRadius: -4,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Stack(
        children: [
          const Positioned.fill(
            child: IgnorePointer(child: CustomPaint(painter: _HeroPainter())),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 20, 18, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withAlpha(24),
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(color: Colors.white.withAlpha(36)),
                  ),
                  child: const Text(
                    '从灵感到同好',
                    style: TextStyle(
                      color: Color(0xFFD9EDE6),
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                    ),
                  ),
                ),
                const SizedBox(height: 13),
                const Text(
                  '从角色灵感\n到下一场创作',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 27,
                    height: 1.18,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.4,
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  '在这里认识妆娘、毛娘和摄影师。',
                  style: TextStyle(
                    color: Colors.white.withAlpha(190),
                    fontSize: 12.5,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    Material(
                      color: const Color(0xFFE4F2E1),
                      borderRadius: BorderRadius.circular(15),
                      child: InkWell(
                        onTap: onExploreServices,
                        borderRadius: BorderRadius.circular(15),
                        child: const Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '逛逛服务市场',
                                style: TextStyle(
                                  color: CoslinkColors.primaryDeep,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              SizedBox(width: 5),
                              Icon(
                                Icons.arrow_forward_rounded,
                                color: CoslinkColors.primaryDeep,
                                size: 16,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Material(
                      color: Colors.white.withAlpha(30),
                      borderRadius: BorderRadius.circular(15),
                      child: InkWell(
                        onTap: onExploreProducts,
                        borderRadius: BorderRadius.circular(15),
                        child: const Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '逛逛商品市场',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              SizedBox(width: 5),
                              Icon(
                                Icons.arrow_forward_rounded,
                                color: Colors.white,
                                size: 16,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroPainter extends CustomPainter {
  const _HeroPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final glow = Paint()
      ..shader = ui.Gradient.radial(
        Offset(size.width * 0.86, size.height * 0.28),
        size.width * 0.5,
        [
          const Color(0xFF8FE3C0).withAlpha(70),
          const Color(0xFF8FE3C0).withAlpha(0),
        ],
      );
    canvas.drawRect(Offset.zero & size, glow);

    final center = Offset(size.width - 48, 75);
    final ring = Paint()
      ..color = Colors.white.withAlpha(22)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 13;
    canvas.drawCircle(center, 43, ring);

    final thinRing = Paint()
      ..color = Colors.white.withAlpha(42)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    canvas.drawCircle(center, 56, thinRing);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: 56),
      -math.pi * 0.7,
      math.pi * 0.62,
      false,
      Paint()
        ..color = const Color(0xFFB7F0D3).withAlpha(168)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round,
    );

    _drawSparkle(
      canvas,
      Offset(size.width - 106, size.height * 0.62),
      11,
      Colors.white.withAlpha(205),
    );
    _drawSparkle(
      canvas,
      Offset(size.width - 20, size.height * 0.63),
      6,
      const Color(0xFFB7F0D3).withAlpha(200),
    );
    _drawSparkle(
      canvas,
      Offset(size.width - 80, 26),
      5,
      Colors.white.withAlpha(110),
    );

    final orbit = Paint()
      ..color = Colors.white.withAlpha(28)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;
    final path = Path()
      ..moveTo(size.width * 0.54, size.height * 0.92)
      ..cubicTo(
        size.width * 0.7,
        size.height * 0.72,
        size.width * 0.88,
        size.height * 0.8,
        size.width * 1.02,
        size.height * 0.62,
      );
    canvas.drawPath(path, orbit);
  }

  void _drawSparkle(Canvas canvas, Offset center, double radius, Color color) {
    final path = Path()
      ..moveTo(center.dx, center.dy - radius)
      ..quadraticBezierTo(
        center.dx + radius * 0.18,
        center.dy - radius * 0.18,
        center.dx + radius,
        center.dy,
      )
      ..quadraticBezierTo(
        center.dx + radius * 0.18,
        center.dy + radius * 0.18,
        center.dx,
        center.dy + radius,
      )
      ..quadraticBezierTo(
        center.dx - radius * 0.18,
        center.dy + radius * 0.18,
        center.dx - radius,
        center.dy,
      )
      ..quadraticBezierTo(
        center.dx - radius * 0.18,
        center.dy - radius * 0.18,
        center.dx,
        center.dy - radius,
      )
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _HeroPainter oldDelegate) => false;
}

class _CapabilityRow extends StatelessWidget {
  const _CapabilityRow();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _CapabilityCard(
            icon: Icons.cloud_done_rounded,
            title: '真实接口',
            caption: '服务 · 商品 · 社区',
            color: Theme.of(context).colorScheme.primary,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _CapabilityCard(
            icon: Icons.blur_on_rounded,
            title: '液态玻璃',
            caption: '五栏导航',
            color: CoslinkColors.sky,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _CapabilityCard(
            icon: Icons.bolt_rounded,
            title: 'Flutter',
            caption: '跨端开发',
            color: CoslinkColors.amber,
          ),
        ),
      ],
    );
  }
}

class _CapabilityCard extends StatelessWidget {
  const _CapabilityCard({
    required this.icon,
    required this.title,
    required this.caption,
    required this.color,
  });

  final IconData icon;
  final String title;
  final String caption;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: scheme.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 10),
          Text(
            title,
            style: TextStyle(
              color: scheme.onSurface,
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            caption,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 10.5),
          ),
        ],
      ),
    );
  }
}

class _HealthCard extends StatelessWidget {
  const _HealthCard({
    required this.loading,
    required this.health,
    required this.error,
    required this.apiBaseUrl,
    required this.onRetry,
  });

  final bool loading;
  final HealthStatus? health;
  final String? error;
  final String apiBaseUrl;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final card = BoxDecoration(
      color: scheme.surface,
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: scheme.outline),
    );
    if (loading) {
      return Container(
        padding: const EdgeInsets.all(18),
        decoration: card,
        child: Row(
          children: [
            SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2.4,
                color: scheme.primary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '正在检测 PHP API',
                    style: TextStyle(
                      color: scheme.onSurface,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'GET /api/v1/health',
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    if (error != null || health == null) {
      return Container(
        padding: const EdgeInsets.all(18),
        decoration: card,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _StatusOrb(online: false),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'API 未连接',
                    style: TextStyle(
                      color: scheme.onSurface,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh_rounded, size: 17),
                  label: const Text('重新检测'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              error ?? '没有读取到健康状态',
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: scheme.onSurfaceVariant,
                fontSize: 12,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 10),
            _MetaLine(label: '接口地址', value: apiBaseUrl),
          ],
        ),
      );
    }

    final status = health!;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: card,
      child: Column(
        children: [
          Row(
            children: [
              _StatusOrb(online: status.isHealthy),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      status.isHealthy ? 'API 已连接' : 'API 状态异常',
                      style: TextStyle(
                        color: scheme.onSurface,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '服务 ${status.service} · 状态 ${status.status}',
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              TextButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded, size: 17),
                label: const Text('重新检测'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _MetaLine(label: '接口地址', value: apiBaseUrl),
          if (status.requestId != null) ...[
            const SizedBox(height: 8),
            _MetaLine(label: '请求 ID', value: status.requestId!),
          ],
        ],
      ),
    );
  }
}

class _StatusOrb extends StatelessWidget {
  const _StatusOrb({required this.online});

  final bool online;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = online ? scheme.primary : scheme.error;
    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        color: color.withAlpha(26),
        shape: BoxShape.circle,
      ),
      child: Icon(
        online ? Icons.check_circle_rounded : Icons.cloud_off_rounded,
        color: color,
        size: 19,
      ),
    );
  }
}

class _MetaLine extends StatelessWidget {
  const _MetaLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withAlpha(120),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Text(
            label,
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.end,
              style: TextStyle(
                color: scheme.onSurface,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
