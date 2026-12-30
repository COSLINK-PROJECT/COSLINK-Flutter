import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/models/community_models.dart';
import '../../core/theme/coslink_theme.dart';
import '../../core/utils/format.dart';
import '../../shared/widgets/data_image.dart';
import '../exhibitions/exhibitions_screen.dart';
import '../products/products_screen.dart';
import 'home_toolbar.dart';

/// 首页顶部内容。数据由页面壳传入，组件本身不请求接口。
///
/// [extent] 包含组件自身的上下内边距，左右留白由父组件（通常为 18）提供。
class HomeHeader extends StatefulWidget {
  const HomeHeader({
    super.key,
    required this.onCommunity,
    required this.onServices,
    required this.onHot,
    required this.announcement,
    required this.photos,
    required this.onPost,
    required this.active,
  });

  static const double extent = 316;

  final VoidCallback onCommunity;
  final VoidCallback onServices;
  final VoidCallback onHot;
  final String? announcement;
  final List<CommunityPost> photos;
  final ValueChanged<CommunityPost> onPost;
  final bool active;

  @override
  State<HomeHeader> createState() => _HomeHeaderState();
}

class _HomeHeaderState extends State<HomeHeader> {
  final _controller = PageController();
  Timer? _timer;
  int _page = 0;
  bool get _fallback =>
      widget.photos.isEmpty && (widget.announcement?.trim().isEmpty ?? true);

  int get _pageCount => _fallback
      ? 2
      : (widget.announcement?.trim().isNotEmpty ?? false)
      ? widget.photos.length + 1
      : widget.photos.length;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncTimer();
  }

  @override
  void didUpdateWidget(covariant HomeHeader oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_page >= _pageCount && _pageCount > 0) {
      _page = _pageCount - 1;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _controller.hasClients) _controller.jumpToPage(_page);
      });
    }
    _syncTimer();
  }

  void _syncTimer() {
    _timer?.cancel();
    if (!widget.active ||
        _pageCount < 2 ||
        MediaQuery.disableAnimationsOf(context)) {
      return;
    }
    _timer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted || !_controller.hasClients || _pageCount < 2) return;
      if (_controller.position.isScrollingNotifier.value ||
          ModalRoute.of(context)?.isCurrent == false) {
        return;
      }
      final next = (_page + 1) % _pageCount;
      _controller.animateToPage(
        next,
        duration: CoslinkMotion.travel,
        curve: CoslinkMotion.settle,
      );
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _openProducts() => Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => const ProductsScreen()));

  void _openExhibitions() => Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => const ExhibitionsScreen()));

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hasAnnouncement = widget.announcement?.trim().isNotEmpty ?? false;
    return SizedBox(
      height: HomeHeader.extent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: CoslinkSpace.sm),
          HomeToolbar(
            onServices: widget.onServices,
            announcement: widget.announcement,
          ),
          const SizedBox(height: CoslinkSpace.md),
          Expanded(
            child: PageView.builder(
              controller: _controller,
              itemCount: _pageCount,
              onPageChanged: (value) => setState(() => _page = value),
              itemBuilder: (_, index) {
                if (_fallback) {
                  final calendars = index == 0;
                  return _FallbackCard(
                    kicker: '发现',
                    title: calendars ? '漫展日历' : '创作服务',
                    text: calendars ? '按城市和日期查找展会' : '找摄影师、妆娘和毛娘',
                    onTap: calendars ? _openExhibitions : widget.onServices,
                  );
                }
                if (hasAnnouncement && index == 0) {
                  final text = widget.announcement!.trim();
                  return _NoticeCard(
                    text: text,
                    onTap: () => showDialog<void>(
                      context: context,
                      builder: (context) => AlertDialog(
                        scrollable: true,
                        title: const Text('平台公告'),
                        content: Text(text),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(context),
                            child: const Text('关闭'),
                          ),
                        ],
                      ),
                    ),
                  );
                }
                final photoIndex = hasAnnouncement ? index - 1 : index;
                return _FeatureCard(
                  post: widget.photos[photoIndex],
                  onTap: () => widget.onPost(widget.photos[photoIndex]),
                );
              },
            ),
          ),
          const SizedBox(height: CoslinkSpace.sm),
          SizedBox(
            height: 6,
            child: _pageCount > 1
                ? Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < _pageCount; i++)
                        AnimatedContainer(
                          duration: MediaQuery.disableAnimationsOf(context)
                              ? Duration.zero
                              : CoslinkMotion.state,
                          curve: CoslinkMotion.settle,
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          width: i == _page ? 16 : 4,
                          height: 4,
                          decoration: BoxDecoration(
                            color: i == _page
                                ? scheme.primary
                                : scheme.onSurfaceVariant.withValues(
                                    alpha: 0.32,
                                  ),
                            borderRadius: BorderRadius.circular(
                              CoslinkRadius.pill,
                            ),
                          ),
                        ),
                    ],
                  )
                : null,
          ),
          const SizedBox(height: CoslinkSpace.sm),
          _QuickActions(
            onCommunity: widget.onCommunity,
            onServices: widget.onServices,
            onHot: widget.onHot,
            onExhibitions: _openExhibitions,
            onProducts: _openProducts,
          ),
        ],
      ),
    );
  }
}

/// 快捷入口：去掉彩色图标底块与琥珀强调，统一为墨色图标 + 文字，
/// 顶部一条细线把入口区与轮播区分开。
class _QuickActions extends StatelessWidget {
  const _QuickActions({
    required this.onCommunity,
    required this.onServices,
    required this.onHot,
    required this.onExhibitions,
    required this.onProducts,
  });

  final VoidCallback onCommunity, onServices, onHot, onExhibitions, onProducts;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final actions = <({String label, IconData icon, VoidCallback onTap})>[
      (label: '社区', icon: Icons.people_alt_outlined, onTap: onCommunity),
      (label: '服务', icon: Icons.design_services_outlined, onTap: onServices),
      (label: '今日热点', icon: Icons.local_fire_department_outlined, onTap: onHot),
      (label: '漫展', icon: Icons.celebration_outlined, onTap: onExhibitions),
      (label: '商品', icon: Icons.shopping_bag_outlined, onTap: onProducts),
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Divider(height: 1, thickness: 1),
        SizedBox(
          height: 52,
          child: Row(
            children: [
              for (final action in actions)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(
                          CoslinkRadius.control,
                        ),
                        onTap: action.onTap,
                        child: SizedBox(
                          height: 48,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                action.icon,
                                size: 21,
                                color: scheme.onSurfaceVariant,
                              ),
                              const SizedBox(height: 3),
                              // 窄屏 + 大字号时整体等比缩小，避免「今日热点」被截成省略号。
                              SizedBox(
                                height: 18,
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    action.label,
                                    maxLines: 1,
                                    softWrap: false,
                                    style: TextStyle(
                                      color: scheme.onSurface,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      height: 1.2,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const Divider(height: 1, thickness: 1),
      ],
    );
  }
}

/// 轮播页的统一纸面容器：白底 + 细描边 + 卡片圆角 18，不使用渐变与投影。
class _EditorialCard extends StatelessWidget {
  const _EditorialCard({required this.onTap, required this.child});

  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: CoslinkRadius.cardAll,
        side: BorderSide(color: scheme.outline),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: onTap, child: child),
    );
  }
}

/// 编辑式小标：一段深青短线 + 字距放开的标签，替代图标底块。
class _Kicker extends StatelessWidget {
  const _Kicker(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 2,
          decoration: BoxDecoration(
            color: scheme.primary,
            borderRadius: BorderRadius.circular(1),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          text,
          style: TextStyle(
            color: scheme.primary,
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 1,
            height: 1.2,
          ),
        ),
      ],
    );
  }
}

/// 平台公告：大字号公告标题 + 查看全文，右下角一枚细线四角星作为唯一的品牌装饰。
/// 四角星只占底部一行的高度，公告文字仍享满整行宽度，320 窄屏不会被挤压。
class _NoticeCard extends StatelessWidget {
  const _NoticeCard({required this.text, required this.onTap});

  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return _EditorialCard(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 16, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _Kicker('平台公告'),
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  text,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                    height: 1.35,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '查看全文',
                        style: TextStyle(
                          color: scheme.primary,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(
                        Icons.arrow_forward_rounded,
                        size: 15,
                        color: scheme.primary,
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                IgnorePointer(
                  child: _SparkleMark(
                    size: 40,
                    color: scheme.primary.withValues(alpha: 0.42),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// 品牌四角星线稿：纯描边 CustomPaint，低透明度 primary，无底块、无投影。
class _SparkleMark extends StatelessWidget {
  const _SparkleMark({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(painter: _SparklePainter(color: color)),
  );
}

class _SparklePainter extends CustomPainter {
  const _SparklePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    final c = size.center(Offset.zero);
    Offset at(double x, double y) => Offset(c.dx + x * r, c.dy + y * r);
    final top = at(0, -1);
    final right = at(1, 0);
    final bottom = at(0, 1);
    final left = at(-1, 0);
    // 四段二次贝塞尔在中心附近收腰，形成克制的四角星火花轮廓。
    final path = Path()
      ..moveTo(top.dx, top.dy)
      ..quadraticBezierTo(
        at(-0.06, 0.06).dx,
        at(-0.06, 0.06).dy,
        right.dx,
        right.dy,
      )
      ..quadraticBezierTo(
        at(-0.06, -0.06).dx,
        at(-0.06, -0.06).dy,
        bottom.dx,
        bottom.dy,
      )
      ..quadraticBezierTo(
        at(0.06, -0.06).dx,
        at(0.06, -0.06).dy,
        left.dx,
        left.dy,
      )
      ..quadraticBezierTo(
        at(0.06, 0.06).dx,
        at(0.06, 0.06).dy,
        top.dx,
        top.dy,
      )
      ..close();
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true
      ..color = color;
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_SparklePainter oldDelegate) => oldDelegate.color != color;
}

/// 无公告、无照片时的兜底入口：漫展日历 / 创作服务。
class _FallbackCard extends StatelessWidget {
  const _FallbackCard({
    required this.kicker,
    required this.title,
    required this.text,
    required this.onTap,
  });

  final String kicker, title, text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return _EditorialCard(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 16, 14),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Kicker(kicker),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: scheme.onSurface,
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              height: 1.25,
                              letterSpacing: -0.4,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            text,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: scheme.onSurfaceVariant,
                              fontSize: 13,
                              height: 1.45,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: CoslinkSpace.md),
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: scheme.outline),
              ),
              child: Icon(
                Icons.arrow_forward_rounded,
                size: 18,
                color: scheme.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 编辑式头条：左侧文字（推荐标、标题 / 正文、作者），右侧整幅媒体。
/// 不再用深色渐变压字，文字留在纸面，图片只做媒体本身。
class _FeatureCard extends StatelessWidget {
  const _FeatureCard({required this.post, required this.onTap});

  final CommunityPost post;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bodyColor = scheme.brightness == Brightness.dark
        ? CoslinkColors.darkBody
        : CoslinkColors.body;
    final image =
        post.image ?? (post.media.isNotEmpty ? post.media.first.url : null);
    final title = post.title?.trim() ?? '';
    final body = post.body.trim();
    final heading = title.isNotEmpty ? title : body;
    final time = formatCommunityTime(post.createdAt?.toIso8601String());

    return _EditorialCard(
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 12, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _Kicker('推荐作品'),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          heading,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: scheme.onSurface,
                            fontSize: 17.5,
                            fontWeight: FontWeight.w700,
                            height: 1.34,
                            letterSpacing: -0.3,
                          ),
                        ),
                        if (title.isNotEmpty && body.isNotEmpty) ...[
                          const SizedBox(height: CoslinkSpace.xs),
                          Text(
                            body,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: bodyColor,
                              fontSize: 13,
                              height: 1.45,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          post.author.displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: scheme.onSurface,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            height: 1.2,
                          ),
                        ),
                      ),
                      if (time.isNotEmpty) ...[
                        const SizedBox(width: 6),
                        Text(
                          '· $time',
                          maxLines: 1,
                          style: TextStyle(
                            color: scheme.onSurfaceVariant,
                            fontSize: 11.5,
                            height: 1.2,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
          SizedBox(
            width: 128,
            child: image != null && image.trim().isNotEmpty
                ? RemoteOrDataImage(
                    source: image,
                    height: double.infinity,
                    borderRadius: BorderRadius.zero,
                  )
                : ColoredBox(color: scheme.surfaceContainerHighest),
          ),
        ],
      ),
    );
  }
}
