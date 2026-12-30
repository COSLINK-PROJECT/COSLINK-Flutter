import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/exhibition_models.dart';
import '../../core/platform/native_bridge.dart';
import '../../core/theme/coslink_theme.dart';
import '../../core/utils/format.dart';
import '../../shared/widgets/data_image.dart';

const _weekdays = <String>['周一', '周二', '周三', '周四', '周五', '周六', '周日'];

String _weekdayOf(DateTime value) => _weekdays[(value.weekday - 1).clamp(0, 6)];

bool _isDark(ColorScheme scheme) => scheme.brightness == Brightness.dark;

/// 暖琥珀在亮/暗主题下的文字色：亮色用 token，暗色提亮保证可读。
Color _amberInk(ColorScheme scheme) =>
    _isDark(scheme) ? const Color(0xFFD6A45D) : CoslinkColors.amber;

/// 状态语义色：保留「通过=青、待审=琥珀、驳回=红、下架=中性」，
/// 以低饱和底色 + 语义文字构成克制的胶囊。
({Color background, Color foreground}) _stateColors(
  ColorScheme scheme,
  String state,
) {
  final dark = _isDark(scheme);
  switch (state) {
    case 'approved':
      return dark
          ? (
              background: scheme.primary.withAlpha(34),
              foreground: scheme.primary,
            )
          : (
              background: CoslinkColors.mint,
              foreground: CoslinkColors.primaryDeep,
            );
    case 'pending':
      final amber = _amberInk(scheme);
      return (background: amber.withAlpha(dark ? 36 : 24), foreground: amber);
    case 'rejected':
      return (
        background: scheme.error.withAlpha(dark ? 36 : 24),
        foreground: scheme.error,
      );
    default:
      return (
        background: scheme.surfaceContainerHighest,
        foreground: scheme.onSurfaceVariant,
      );
  }
}

/// 来源标签：平台官方（深青描边 + 认证图标）/ 用户提交（纸面中性），任何时候都不混淆。
class ExhibitionSourceTag extends StatelessWidget {
  const ExhibitionSourceTag({
    super.key,
    required this.sourceType,
    required this.label,
    this.compact = false,
  });

  final String sourceType;
  final String label;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final official = sourceType == 'official';
    final foreground = official ? scheme.primary : scheme.onSurface;
    final iconColor = official ? scheme.primary : scheme.onSurfaceVariant;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 4 : 5,
      ),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(CoslinkRadius.pill),
        border: Border.all(
          color: official ? scheme.primary : scheme.outline,
          width: official ? 1.1 : 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            official ? Icons.verified_rounded : Icons.person_outline_rounded,
            size: compact ? 11 : 13,
            color: iconColor,
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: foreground,
              fontSize: compact ? 10.5 : 11.5,
              fontWeight: FontWeight.w700,
              height: 1.1,
              letterSpacing: 0.1,
            ),
          ),
        ],
      ),
    );
  }
}

/// 审核 / 上架状态标签（待审核、已通过、已驳回、已下架）：语义底色 + 语义文字。
class ExhibitionStateTag extends StatelessWidget {
  const ExhibitionStateTag({
    super.key,
    required this.state,
    required this.label,
    this.compact = false,
  });

  final String state;
  final String label;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = _stateColors(scheme, state);
    final icon = switch (state) {
      'approved' => Icons.check_circle_outline_rounded,
      'pending' => Icons.hourglass_top_rounded,
      'rejected' => Icons.error_outline_rounded,
      'offline' => Icons.link_off_rounded,
      _ => Icons.info_outline_rounded,
    };
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 4 : 5,
      ),
      decoration: BoxDecoration(
        color: colors.background,
        borderRadius: BorderRadius.circular(CoslinkRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: compact ? 11 : 13, color: colors.foreground),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: colors.foreground,
              fontSize: compact ? 10.5 : 11.5,
              fontWeight: FontWeight.w700,
              height: 1.1,
              letterSpacing: 0.1,
            ),
          ),
        ],
      ),
    );
  }
}

/// 活动阶段标签（即将开始 / 进行中 / 已结束）：进行中用实心深青，其余为纸面细线胶囊。
class ExhibitionPhaseTag extends StatelessWidget {
  const ExhibitionPhaseTag({
    super.key,
    required this.phase,
    this.compact = false,
  });

  final String phase;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final ongoing = phase == 'ongoing';
    final past = phase == 'past';
    final background = ongoing ? scheme.primary : scheme.surface;
    final foreground = ongoing
        ? scheme.onPrimary
        : (past ? scheme.onSurfaceVariant : scheme.onSurface);
    final dot = ongoing
        ? scheme.onPrimary.withAlpha(190)
        : (past ? scheme.onSurfaceVariant.withAlpha(150) : _amberInk(scheme));
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 4 : 5,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(CoslinkRadius.pill),
        border: ongoing ? null : Border.all(color: scheme.outline),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text(
            exhibitionPhaseLabel(phase),
            style: TextStyle(
              color: foreground,
              fontSize: compact ? 10.5 : 11.5,
              fontWeight: FontWeight.w700,
              height: 1.1,
              letterSpacing: 0.1,
            ),
          ),
        ],
      ),
    );
  }
}

/// 活动封面的统一视觉：有图展示图片（无装饰蒙层），无图使用纯色 + 低对比圆环占位。
class ExhibitionCoverVisual extends StatelessWidget {
  const ExhibitionCoverVisual({
    super.key,
    required this.item,
    this.height = 132,
    this.borderRadius = const BorderRadius.all(
      Radius.circular(CoslinkRadius.media),
    ),
  });

  final Exhibition item;
  final double height;
  final BorderRadius borderRadius;

  @override
  Widget build(BuildContext context) {
    final cover = item.cover;
    return ClipRRect(
      borderRadius: borderRadius,
      child: SizedBox(
        width: double.infinity,
        height: height,
        child: cover != null
            ? RemoteOrDataImage(
                source: cover,
                height: height,
                borderRadius: BorderRadius.zero,
                fit: BoxFit.cover,
              )
            : const _CoverPlaceholder(),
      ),
    );
  }
}

/// 无封面占位：纯色纸面 + 低对比细圆环，不再使用渐变、放射光或大装饰图标。
class _CoverPlaceholder extends StatelessWidget {
  const _CoverPlaceholder();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = _isDark(scheme);
    final line = scheme.primary.withAlpha(dark ? 28 : 22);
    return ColoredBox(
      color: dark ? CoslinkColors.darkSurfaceSoft : CoslinkColors.mint,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            right: -46,
            top: -58,
            child: _CoverRing(size: 176, color: line),
          ),
          Positioned(
            right: 40,
            bottom: 16,
            child: _CoverRing(size: 58, color: line),
          ),
        ],
      ),
    );
  }
}

class _CoverRing extends StatelessWidget {
  const _CoverRing({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: color, width: 1.2),
      ),
    );
  }
}

/// 列表卡片：媒体 + 日期锚点 + 来源/阶段标签 + 标题 + 地点/时间 + 审核状态与收藏数。
/// 纸面细线卡片（18 圆角、无投影），日期以深青日期块成为第一视觉锚点。
class ExhibitionCard extends StatelessWidget {
  const ExhibitionCard({
    super.key,
    required this.item,
    required this.onTap,
    this.footer,
  });

  final Exhibition item;
  final VoidCallback onTap;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final start = item.startAt?.toLocal();
    final favorited = item.favorited;
    return Material(
      color: scheme.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(CoslinkRadius.card),
        side: BorderSide(color: scheme.outline),
      ),
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                CoslinkSpace.sm,
                CoslinkSpace.sm,
                CoslinkSpace.sm,
                0,
              ),
              child: Stack(
                children: [
                  ExhibitionCoverVisual(
                    item: item,
                    height: 132,
                    borderRadius: CoslinkRadius.mediaAll,
                  ),
                  Positioned(
                    left: 10,
                    top: 10,
                    child: _DateBadge(start: start),
                  ),
                  Positioned(
                    right: 10,
                    top: 10,
                    child: ExhibitionSourceTag(
                      sourceType: item.sourceType,
                      label: item.sourceLabel,
                      compact: true,
                    ),
                  ),
                  Positioned(
                    left: 10,
                    bottom: 10,
                    child: ExhibitionPhaseTag(phase: item.phase, compact: true),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title.isEmpty ? '未命名活动' : item.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: scheme.onSurface,
                      fontSize: 17,
                      height: 1.3,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _MetaLine(
                    icon: Icons.place_outlined,
                    text: item.locationLabel.isEmpty
                        ? '地点待定'
                        : item.locationLabel,
                    color: scheme.onSurfaceVariant,
                  ),
                  const SizedBox(height: 4),
                  _MetaLine(
                    icon: Icons.event_outlined,
                    text: item.dateRangeLabel,
                    color: scheme.onSurface,
                    iconColor: scheme.primary,
                    weight: FontWeight.w600,
                    maxLines: 2,
                  ),
                  const SizedBox(height: 12),
                  Divider(height: 1, color: scheme.outline),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      ExhibitionStateTag(
                        state: item.state,
                        label: item.stateLabel,
                        compact: true,
                      ),
                      const SizedBox(width: 8),
                      Icon(
                        favorited
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        size: 14,
                        color: favorited
                            ? scheme.primary
                            : scheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        item.favoriteCount > 0
                            ? '${item.favoriteCount} 人收藏'
                            : '暂无收藏',
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const Spacer(),
                      Icon(
                        Icons.arrow_forward_rounded,
                        size: 18,
                        color: scheme.primary,
                      ),
                    ],
                  ),
                  if (footer != null) ...[
                    const SizedBox(height: 12),
                    Divider(height: 1, color: scheme.outline),
                    const SizedBox(height: 10),
                    footer!,
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetaLine extends StatelessWidget {
  const _MetaLine({
    required this.icon,
    required this.text,
    required this.color,
    this.iconColor,
    this.weight = FontWeight.w400,
    this.maxLines = 1,
  });

  final IconData icon;
  final String text;
  final Color color;
  final Color? iconColor;
  final FontWeight weight;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1.5),
          child: Icon(icon, size: 14, color: iconColor ?? color),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            maxLines: maxLines,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: color,
              fontSize: 12.5,
              height: 1.4,
              fontWeight: weight,
            ),
          ),
        ),
      ],
    );
  }
}

/// 日期锚点：深青实心日期块（月 / 日 / 周），是列表卡片的第一视觉落点。
class _DateBadge extends StatelessWidget {
  const _DateBadge({required this.start});

  final DateTime? start;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final value = start;
    final soft = scheme.onPrimary.withAlpha(205);
    return Container(
      width: 50,
      padding: const EdgeInsets.symmetric(vertical: 7),
      decoration: BoxDecoration(
        color: scheme.primary,
        borderRadius: BorderRadius.circular(CoslinkRadius.control),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value == null ? '待定' : '${value.month}月',
            style: TextStyle(
              color: soft,
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
              height: 1.1,
              letterSpacing: 0.2,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value == null ? '--' : twoDigits(value.day),
            style: TextStyle(
              color: scheme.onPrimary,
              fontSize: 22,
              fontWeight: FontWeight.w800,
              height: 1.05,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value == null ? '日期' : _weekdayOf(value),
            style: TextStyle(
              color: soft,
              fontSize: 9.5,
              fontWeight: FontWeight.w600,
              height: 1.1,
            ),
          ),
        ],
      ),
    );
  }
}

/// 本人可见的状态提示（待审核 / 已驳回 / 已下架）；公开活动不展示。
class ExhibitionOwnerNotice extends StatelessWidget {
  const ExhibitionOwnerNotice({super.key, required this.item});

  final Exhibition item;

  @override
  Widget build(BuildContext context) {
    if (item.isPublic) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    final rejected = item.state == 'rejected';
    final tone = rejected ? scheme.error : _amberInk(scheme);
    final icon = switch (item.state) {
      'pending' => Icons.hourglass_top_rounded,
      'rejected' => Icons.error_outline_rounded,
      'offline' => Icons.link_off_rounded,
      _ => Icons.info_outline_rounded,
    };
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: tone.withAlpha(_isDark(scheme) ? 34 : 20),
        borderRadius: BorderRadius.circular(CoslinkRadius.control),
        border: Border.all(color: tone.withAlpha(60)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(icon, size: 16, color: tone),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              item.ownerNotice,
              style: TextStyle(
                color: scheme.onSurface,
                fontSize: 12.5,
                height: 1.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 打开外部链接（官方链接 / 地图）；原生宿主不可用时复制并提示。
Future<void> openExhibitionLink(
  BuildContext context,
  String url, {
  String label = '链接',
}) async {
  final clean = url.trim();
  final uri = Uri.tryParse(clean);
  final valid =
      uri != null &&
      (uri.scheme == 'http' || uri.scheme == 'https') &&
      uri.host.isNotEmpty;
  if (!valid) {
    _showSnack(context, '链接无效，仅支持 http/https 地址');
    return;
  }
  final opened = await const NativeBridge().openUrl(clean);
  if (opened) return;
  await Clipboard.setData(ClipboardData(text: clean));
  if (!context.mounted) return;
  _showSnack(context, '无法直接打开$label，已复制链接');
}

void _showSnack(BuildContext context, String message) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
