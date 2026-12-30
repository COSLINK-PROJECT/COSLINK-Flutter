import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../core/theme/coslink_theme.dart';

/// 悬浮底栏：五栏等分，选中项用一块跟随滑动的浅色胶囊指示。
/// 保留毛玻璃与胶囊形态，但只保留一层柔和阴影，减少装饰性高光。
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
      duration: CoslinkMotion.travel,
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
    final curved = CoslinkMotion.settle.transform(_controller.value);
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
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    final ink = scheme.onSurface;
    final muted = scheme.onSurfaceVariant;
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Container(
        height: 64,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(32),
          boxShadow: CoslinkShadow.floating(scheme.shadow, dark: dark),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(32),
          child: Stack(
            fit: StackFit.expand,
            children: [
              BackdropFilter(
                filter: ui.ImageFilter.blur(sigmaX: 22, sigmaY: 22),
                child: const SizedBox.expand(),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: scheme.surface.withAlpha(dark ? 210 : 224),
                ),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(32),
                  border: Border.all(
                    color: dark
                        ? Colors.white.withAlpha(24)
                        : Colors.white.withAlpha(190),
                    width: 1,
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
                      final lensWidth = itemWidth - 10;
                      final rawLeft =
                          position * itemWidth + (itemWidth - lensWidth) / 2;
                      final lensLeft = rawLeft.clamp(
                        5.0,
                        constraints.maxWidth - lensWidth - 5,
                      );
                      return Stack(
                        children: [
                          Positioned(
                            left: lensLeft,
                            top: 6,
                            width: lensWidth,
                            height: 52,
                            child: IgnorePointer(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: dark
                                      ? scheme.primary.withAlpha(38)
                                      : scheme.secondaryContainer,
                                  borderRadius: BorderRadius.circular(26),
                                ),
                              ),
                            ),
                          ),
                          Row(
                            children: List.generate(_items.length, (index) {
                              final item = _items[index];
                              final selected = index == widget.currentIndex;
                              final color = selected ? ink : muted;
                              return Expanded(
                                child: Semantics(
                                  button: true,
                                  selected: selected,
                                  label: '${item.label}栏目',
                                  child: Material(
                                    color: Colors.transparent,
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(26),
                                      onTap: () => _select(index),
                                      child: SizedBox(
                                        height: 64,
                                        child: Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            AnimatedScale(
                                              scale: selected ? 1.0 : 0.94,
                                              duration: CoslinkMotion.state,
                                              curve: CoslinkMotion.replace,
                                              child: Icon(
                                                selected
                                                    ? item.activeIcon
                                                    : item.icon,
                                                size: 22,
                                                color: color,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              item.label,
                                              style: TextStyle(
                                                color: color,
                                                fontSize: 11,
                                                height: 1.15,
                                                fontWeight: selected
                                                    ? FontWeight.w600
                                                    : FontWeight.w500,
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
