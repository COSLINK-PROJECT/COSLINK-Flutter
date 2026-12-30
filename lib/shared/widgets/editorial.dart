import 'package:material_ui/material_ui.dart';

import '../../core/theme/coslink_theme.dart';

/// 区块标题：一个可选的短引导线 + 标题 + 可选 trailing。
/// 用留白和字重建立层级，而不是给每个区块套卡片。
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.caption,
    this.trailing,
    this.padding = const EdgeInsets.only(
      top: CoslinkSpace.xl,
      bottom: CoslinkSpace.md,
    ),
  });

  final String title;
  final String? caption;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: padding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                    letterSpacing: -0.4,
                  ),
                ),
                if (caption != null && caption!.trim().isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    caption!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 13,
                      height: 1.35,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: CoslinkSpace.sm),
            trailing!,
          ],
        ],
      ),
    );
  }
}

/// 编辑式空行提示：一条细线 + 一句说明，用于列表分组或轻量分隔。
class Hairline extends StatelessWidget {
  const Hairline({
    super.key,
    this.indent = 0,
    this.endIndent = 0,
    this.color,
  });

  final double indent;
  final double endIndent;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Divider(
      height: 1,
      thickness: 1,
      indent: indent,
      endIndent: endIndent,
      color: color ?? scheme.outline,
    );
  }
}

/// 克制的纸面面板：细描边 + 低圆角，不使用阴影。
class PaperPanel extends StatelessWidget {
  const PaperPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(CoslinkSpace.base),
    this.radius = CoslinkRadius.card,
    this.color,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color? color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: BorderSide(color: scheme.outline),
    );
    final content = Padding(padding: padding, child: child);
    if (onTap == null) {
      return Material(
        color: color ?? scheme.surface,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: content,
      );
    }
    return Material(
      color: color ?? scheme.surface,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: onTap, child: content),
    );
  }
}

/// 小号标签：浅底 + 深字，用于分类/状态/来源；不做渐变。
class SoftTag extends StatelessWidget {
  const SoftTag({
    super.key,
    required this.label,
    this.icon,
    this.foreground,
    this.background,
    this.dense = false,
  });

  final String label;
  final IconData? icon;
  final Color? foreground;
  final Color? background;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fg = foreground ?? scheme.onSurfaceVariant;
    final bg = background ?? scheme.surfaceContainerHighest;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: dense ? 7 : 9,
        vertical: dense ? 3 : 4,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(CoslinkRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: dense ? 11 : 12, color: fg),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: fg,
              fontSize: dense ? 10.5 : 11,
              fontWeight: FontWeight.w600,
              height: 1.1,
            ),
          ),
        ],
      ),
    );
  }
}

/// 装裱像框容器：外框（深青墨调细描边 + 5px 浅纸衬边）+ 同心内框（白色画布），
/// 用于社区帖子与服务卡片的统一板块界定。
class GalleryFrame extends StatelessWidget {
  const GalleryFrame({super.key, required this.child, this.onTap});

  final Widget child;
  final VoidCallback? onTap;

  static const double matWidth = 5;
  static const BorderRadius innerRadius = BorderRadius.all(
    Radius.circular(CoslinkRadius.card - matWidth),
  );

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = scheme.brightness == Brightness.dark;
    final frameBorder = Color.lerp(
      scheme.outline,
      scheme.primary,
      isDark ? 0.30 : 0.24,
    )!;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: CoslinkRadius.cardAll,
        border: Border.all(color: frameBorder, width: 1.2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(matWidth),
        child: Material(
          color: scheme.surface,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: innerRadius,
            side: BorderSide(color: scheme.outline),
          ),
          child: onTap == null ? child : InkWell(onTap: onTap, child: child),
        ),
      ),
    );
  }
}

/// 按压反馈：轻微收缩（120ms），尊重系统减少动效设置。
class PressScale extends StatefulWidget {
  const PressScale({
    super.key,
    required this.child,
    this.onTap,
    this.scale = 0.985,
    this.borderRadius = CoslinkRadius.control,
  });

  final Widget child;
  final VoidCallback? onTap;
  final double scale;
  final double borderRadius;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    return AnimatedScale(
      scale: _down && !reduce ? widget.scale : 1,
      duration: CoslinkMotion.press,
      curve: CoslinkMotion.replace,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(widget.borderRadius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.onTap,
          onHighlightChanged: (value) => setState(() => _down = value),
          child: widget.child,
        ),
      ),
    );
  }
}
