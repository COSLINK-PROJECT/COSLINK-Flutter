import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/coslink_theme.dart';

/// 动效只响应本地点击；状态与计数由调用方提供，刷新不会重播。
class ReactionButton extends StatefulWidget {
  const ReactionButton({
    super.key,
    required this.favorite,
    required this.active,
    required this.count,
    required this.onPressed,
    required this.signedIn,
    this.compact = false,
  });

  final bool favorite, active, signedIn, compact;
  final int count;
  final VoidCallback? onPressed;

  @override
  State<ReactionButton> createState() => _ReactionButtonState();
}

class _ReactionButtonState extends State<ReactionButton>
    with SingleTickerProviderStateMixin {
  late final _motion = AnimationController(vsync: this);
  bool _adding = false;

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  void _press() {
    if (widget.signedIn && !MediaQuery.disableAnimationsOf(context)) {
      _adding = !widget.active;
      _motion.duration = _adding ? CoslinkMotion.travel : CoslinkMotion.state;
      _motion.forward(from: 0);
    }
    widget.onPressed?.call();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // 纸墨青只用一枚深青强调色：点赞与收藏的激活态都取 primary，不再引入红色点缀。
    final accent = scheme.primary;
    final name = widget.favorite ? '收藏' : '赞';
    final label = '${widget.active ? '已' : ''}$name ${widget.count}';
    final onPressed = widget.onPressed == null ? null : _press;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final content = Semantics(
      toggled: widget.active,
      label: '${widget.favorite ? '收藏' : '点赞'} ${widget.count}',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedBuilder(
            animation: _motion,
            builder: (_, _) {
              final moving = !reduced && widget.signedIn && _motion.isAnimating;
              final t = moving ? _motion.value : 1.0;
              final active = moving ? _adding : widget.active;
              final icon = widget.favorite
                  ? (active
                        ? Icons.bookmark_rounded
                        : Icons.bookmark_border_rounded)
                  : (active
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded);
              // 收藏：图标轻抬 6px 后归位；点赞：一次克制的放大回落。
              // 不使用过冲曲线，避免底部导航与按钮出现橡皮筋手感。
              final wave = math.sin(math.pi * t);
              final scale = !_adding
                  ? 1 - .08 * wave
                  : widget.favorite
                  ? 1 + .06 * wave
                  : 1 + .22 * math.sin(math.pi * t) * (1 - t);
              return CustomPaint(
                foregroundPainter: moving && _adding
                    ? _Burst(t, widget.favorite, accent)
                    : null,
                child: Transform.translate(
                  offset: Offset(
                    0,
                    widget.favorite && _adding
                        ? -6 * CoslinkMotion.settle.transform(t) * (1 - t)
                        : 0,
                  ),
                  child: Transform.scale(
                    scale: scale,
                    child: Icon(icon, size: 20, color: active ? accent : null),
                  ),
                ),
              );
            },
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              widget.compact ? '${widget.count}' : label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: widget.compact
                  ? const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)
                  : null,
            ),
          ),
        ],
      ),
    );
    if (widget.compact) {
      return TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          padding: EdgeInsets.zero,
          minimumSize: const Size(48, 48),
          foregroundColor: widget.active ? accent : scheme.onSurfaceVariant,
        ),
        child: content,
      );
    }
    return FilledButton.tonal(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        minimumSize: const Size(48, 44),
      ),
      child: content,
    );
  }
}

class _Burst extends CustomPainter {
  const _Burst(this.t, this.bookmark, this.color);
  final double t;
  final bool bookmark;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Interval(bookmark ? .28 : .08, 1).transform(t);
    if (p <= 0 || p >= 1) return;
    final pulse = math.sin(math.pi * p);
    final paint = Paint()..color = color.withValues(alpha: pulse);
    final center = size.center(Offset.zero);
    if (bookmark) {
      final star = center + const Offset(9, -9);
      paint
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 1.6;
      for (var i = 0; i < 4; i++) {
        canvas.drawLine(
          star,
          star + Offset.fromDirection(i * math.pi / 2, 5 * pulse),
          paint,
        );
      }
    } else {
      for (var i = 0; i < 8; i++) {
        final delta = Offset.fromDirection(
          (i + .5) * math.pi / 4,
          10 + (i.isEven ? 9 : 6) * Curves.easeOut.transform(p),
        );
        canvas.drawCircle(center + delta, 1.7 * pulse, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_Burst old) =>
      t != old.t || bookmark != old.bookmark || color != old.color;
}
