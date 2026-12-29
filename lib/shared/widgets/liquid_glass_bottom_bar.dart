import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../core/theme/coslink_theme.dart';

class LiquidGlassBottomBar extends StatefulWidget {
  const LiquidGlassBottomBar({
    super.key,
    required this.currentIndex,
    required this.onChanged,
  });

  final int currentIndex;
  final ValueChanged<int> onChanged;

  @override
  State<LiquidGlassBottomBar> createState() => _LiquidGlassBottomBarState();
}

class _LiquidGlassBottomBarState extends State<LiquidGlassBottomBar>
    with SingleTickerProviderStateMixin {
  static const _items = <_GlassTabItem>[
    _GlassTabItem('首页', Icons.home_rounded, Icons.home_outlined),
    _GlassTabItem('社区', Icons.forum_rounded, Icons.forum_outlined),
    _GlassTabItem('服务', Icons.grid_view_rounded, Icons.grid_view_outlined),
    _GlassTabItem(
      '消息',
      Icons.chat_bubble_rounded,
      Icons.chat_bubble_outline_rounded,
    ),
    _GlassTabItem('我的', Icons.person_rounded, Icons.person_outline_rounded),
  ];

  late final AnimationController _controller;
  double _fromPosition = 0;
  double _targetPosition = 0;

  @override
  void initState() {
    super.initState();
    _fromPosition = widget.currentIndex.toDouble();
    _targetPosition = _fromPosition;
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 460),
      value: 1,
    );
  }

  @override
  void didUpdateWidget(covariant LiquidGlassBottomBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentIndex != widget.currentIndex) {
      _fromPosition = _position;
      _targetPosition = widget.currentIndex.toDouble();
      _controller
        ..reset()
        ..forward();
    }
  }

  double get _position {
    final curved = Curves.easeOutBack.transform(_controller.value);
    final raw = _fromPosition + (_targetPosition - _fromPosition) * curved;
    return raw.clamp(0.0, (_items.length - 1).toDouble());
  }

  void _select(int index) {
    if (index == widget.currentIndex) return;
    HapticFeedback.selectionClick();
    widget.onChanged(index);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(18, 0, 18, 10),
      child: Container(
        height: 68,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(34),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF173C34).withAlpha(46),
              blurRadius: 28,
              spreadRadius: -4,
              offset: const Offset(0, 12),
            ),
            BoxShadow(
              color: Colors.white.withAlpha(130),
              blurRadius: 10,
              offset: const Offset(0, -1),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(34),
          child: Stack(
            fit: StackFit.expand,
            children: [
              BackdropFilter(
                filter: ui.ImageFilter.blur(sigmaX: 28, sigmaY: 28),
                child: const SizedBox.expand(),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Colors.white.withAlpha(178),
                      const Color(0xFFE4F2E8).withAlpha(156),
                      Colors.white.withAlpha(148),
                    ],
                    stops: const [0, 0.48, 1],
                  ),
                ),
              ),
              const IgnorePointer(
                child: CustomPaint(painter: _GlassFieldPainter()),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(34),
                  border: Border.all(
                    color: Colors.white.withAlpha(176),
                    width: 1.1,
                  ),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.white.withAlpha(52),
                      Colors.transparent,
                      const Color(0xFF234D44).withAlpha(15),
                    ],
                    stops: const [0, 0.42, 1],
                  ),
                ),
              ),
              LayoutBuilder(
                builder: (context, constraints) {
                  final itemWidth = constraints.maxWidth / _items.length;
                  return AnimatedBuilder(
                    animation: _controller,
                    builder: (context, _) {
                      final position = _position;
                      final wave = math.sin(_controller.value * math.pi).abs();
                      final stretch = wave * 9;
                      final lensWidth = math.min(
                        itemWidth - 6 + stretch,
                        constraints.maxWidth - 8,
                      );
                      final rawLeft =
                          position * itemWidth + (itemWidth - lensWidth) / 2;
                      final lensLeft = rawLeft.clamp(
                        4.0,
                        constraints.maxWidth - lensWidth - 4,
                      );

                      return Stack(
                        children: [
                          Positioned(
                            left: lensLeft,
                            top: 7,
                            width: lensWidth,
                            height: 54,
                            child: IgnorePointer(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(27),
                                  gradient: LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [
                                      Colors.white.withAlpha(208),
                                      const Color(0xFFD9F0E1).withAlpha(174),
                                      Colors.white.withAlpha(142),
                                    ],
                                  ),
                                  border: Border.all(
                                    color: Colors.white.withAlpha(214),
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: CoslinkColors.primary.withAlpha(
                                        25,
                                      ),
                                      blurRadius: 12,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: const CustomPaint(
                                  painter: _LensHighlightPainter(),
                                ),
                              ),
                            ),
                          ),
                          Row(
                            children: List.generate(_items.length, (index) {
                              final item = _items[index];
                              final selected = index == widget.currentIndex;
                              return Expanded(
                                child: Semantics(
                                  button: true,
                                  selected: selected,
                                  label: '${item.label}栏目',
                                  child: Material(
                                    color: Colors.transparent,
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(27),
                                      onTap: () => _select(index),
                                      child: SizedBox(
                                        height: 68,
                                        child: Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            Icon(
                                              selected
                                                  ? item.activeIcon
                                                  : item.icon,
                                              size: 23,
                                              color: selected
                                                  ? CoslinkColors.primaryDeep
                                                  : const Color(0xFF586D65),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              item.label,
                                              style: TextStyle(
                                                color: selected
                                                    ? CoslinkColors.primaryDeep
                                                    : const Color(0xFF586D65),
                                                fontSize: 11,
                                                height: 1.15,
                                                fontWeight: selected
                                                    ? FontWeight.w800
                                                    : FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }),
                          ),
                        ],
                      );
                    },
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GlassTabItem {
  const _GlassTabItem(this.label, this.activeIcon, this.icon);

  final String label;
  final IconData activeIcon;
  final IconData icon;
}

class _GlassFieldPainter extends CustomPainter {
  const _GlassFieldPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final mint = Paint()
      ..color = const Color(0xFF86D6B4).withAlpha(48)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18);
    canvas.drawCircle(
      Offset(size.width * 0.18, size.height * 1.05),
      size.height * 0.92,
      mint,
    );

    final blue = Paint()
      ..color = const Color(0xFF94C8D4).withAlpha(32)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 20);
    canvas.drawCircle(
      Offset(size.width * 0.72, -size.height * 0.22),
      size.height * 0.86,
      blue,
    );

    final sheen = Paint()
      ..shader = ui.Gradient.linear(
        Offset(0, 0),
        Offset(size.width, 0),
        [
          Colors.white.withAlpha(0),
          Colors.white.withAlpha(102),
          Colors.white.withAlpha(8),
        ],
        const [0.0, 0.28, 0.62],
      )
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2;
    final path = Path()
      ..moveTo(size.width * 0.04, 7)
      ..quadraticBezierTo(size.width * 0.5, -2, size.width * 0.96, 7);
    canvas.drawPath(path, sheen);

    final bottomGlow = Paint()
      ..color = const Color(0xFF2A6D5C).withAlpha(18)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(size.width * 0.56, size.height + 6),
        width: size.width * 0.72,
        height: 28,
      ),
      bottomGlow,
    );
  }

  @override
  bool shouldRepaint(covariant _GlassFieldPainter oldDelegate) => false;
}

class _LensHighlightPainter extends CustomPainter {
  const _LensHighlightPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final radius = Radius.circular(size.height / 2);
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect, radius);

    final glow = Paint()
      ..shader = ui.Gradient.linear(Offset(0, 0), Offset(0, size.height), [
        Colors.white.withAlpha(110),
        Colors.white.withAlpha(0),
      ]);
    canvas.drawRRect(rrect.deflate(1.2), glow);

    final specular = Paint()
      ..color = Colors.white.withAlpha(190)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..strokeCap = StrokeCap.round;
    final path = Path()
      ..moveTo(size.width * 0.22, 4.2)
      ..quadraticBezierTo(size.width * 0.5, 1.2, size.width * 0.78, 4.2);
    canvas.drawPath(path, specular);
  }

  @override
  bool shouldRepaint(covariant _LensHighlightPainter oldDelegate) => false;
}
