import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/exhibition_models.dart';
import '../../core/platform/native_bridge.dart';
import '../../core/theme/coslink_theme.dart';
import '../../core/utils/format.dart';
import '../../shared/widgets/data_image.dart';

const _weekdays = <String>['周一', '周二', '周三', '周四', '周五', '周六', '周日'];

String _weekdayOf(DateTime value) => _weekdays[(value.weekday - 1).clamp(0, 6)];

({Color background, Color foreground}) _stateColors(
  ColorScheme scheme,
  String state,
) {
  switch (state) {
    case 'approved':
      return (
        background: scheme.secondaryContainer,
        foreground: scheme.onSecondaryContainer,
      );
    case 'pending':
      return (
        background: CoslinkColors.amber.withAlpha(32),
        foreground: scheme.brightness == Brightness.dark
            ? const Color(0xFFF2C987)
            : const Color(0xFF855710),
      );
    case 'rejected':
      return (background: scheme.error.withAlpha(26), foreground: scheme.error);
    default:
      return (
        background: scheme.surfaceContainerHighest,
        foreground: scheme.onSurfaceVariant,
      );
  }
}

/// 来源标签：平台官方（深色强调）/ 用户提交（中性），任何时候都不混淆。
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
    final background = official
        ? scheme.primary
        : scheme.surfaceContainerHighest;
    final foreground = official ? scheme.onPrimary : scheme.onSurfaceVariant;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 7 : 9,
        vertical: compact ? 3.5 : 5,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
        border: official ? null : Border.all(color: scheme.outline),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            official ? Icons.verified_rounded : Icons.person_outline_rounded,
            size: compact ? 11 : 13,
            color: foreground,
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: foreground,
              fontSize: compact ? 10.5 : 11.5,
              fontWeight: FontWeight.w800,
              height: 1.1,
            ),
          ),
        ],
      ),
    );
  }
}

/// 审核 / 上架状态标签（待审核、已通过、已驳回、已下架）。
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
        horizontal: compact ? 7 : 9,
        vertical: compact ? 3.5 : 5,
      ),
      decoration: BoxDecoration(
        color: colors.background,
        borderRadius: BorderRadius.circular(999),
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
              fontWeight: FontWeight.w800,
              height: 1.1,
            ),
          ),
        ],
      ),
    );
  }
}

/// 活动封面的统一视觉：有图展示图片（底部渐变压暗），无图使用品牌渐变占位。
class ExhibitionCoverVisual extends StatelessWidget {
  const ExhibitionCoverVisual({
    super.key,
    required this.item,
    this.height = 136,
    this.borderRadius = const BorderRadius.all(Radius.circular(24)),
  });

  final Exhibition item;
  final double height;
  final BorderRadius borderRadius;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final cover = item.cover;
    return ClipRRect(
      borderRadius: borderRadius,
      child: SizedBox(
        width: double.infinity,
        height: height,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (cover != null)
              RemoteOrDataImage(
                source: cover,
                height: height,
                borderRadius: BorderRadius.zero,
                fit: BoxFit.cover,
              )
            else
              const _CoverPlaceholder(),
            if (cover != null)
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x14000000), Color(0x66000000)],
                  ),
                ),
              )
            else
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      CoslinkColors.primaryDeep.withAlpha(70),
                    ],
                  ),
                ),
              ),
            Positioned(
              right: 16,
              bottom: 14,
              child: Text(
                'COSLINK · 漫展',
                style: TextStyle(
                  color: Colors.white.withAlpha(cover == null ? 150 : 220),
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.1,
                ),
              ),
            ),
            if (cover == null && scheme.brightness == Brightness.dark)
              const Positioned.fill(
                child: ColoredBox(color: Color(0x22000000)),
              ),
          ],
        ),
      ),
    );
  }
}

class _CoverPlaceholder extends StatelessWidget {
  const _CoverPlaceholder();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF2D5C54), Color(0xFF1B463E), Color(0xFF143A33)],
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -28,
            top: -36,
            child: Container(
              width: 150,
              height: 150,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    const Color(0xFF8FE3C0).withAlpha(85),
                    const Color(0xFF8FE3C0).withAlpha(0),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            right: 44,
            top: 34,
            child: Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white.withAlpha(42),
                  width: 1.2,
                ),
              ),
            ),
          ),
          Positioned(
            left: 18,
            bottom: 16,
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: Colors.white.withAlpha(28),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white.withAlpha(40)),
                  ),
                  child: const Icon(
                    Icons.celebration_rounded,
                    color: Color(0xFFE4F2E1),
                    size: 19,
                  ),
                ),
                const SizedBox(width: 9),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      '下一场见面',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '同城漫展 · 同好相聚',
                      style: TextStyle(
                        color: Colors.white.withAlpha(175),
                        fontSize: 10.5,
                        height: 1.2,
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

/// 列表卡片：封面 + 日期角标 + 来源/状态标签 + 标题 + 地点/时间 + 收藏数。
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
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: scheme.outline),
        boxShadow: [
          BoxShadow(
            color: scheme.shadow.withAlpha(12),
            blurRadius: 22,
            spreadRadius: -10,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                children: [
                  ExhibitionCoverVisual(
                    item: item,
                    height: 140,
                    borderRadius: BorderRadius.zero,
                  ),
                  Positioned(
                    left: 14,
                    top: 12,
                    child: _DateBadge(start: start),
                  ),
                  Positioned(
                    right: 14,
                    top: 12,
                    child: ExhibitionSourceTag(
                      sourceType: item.sourceType,
                      label: item.sourceLabel,
                    ),
                  ),
                  Positioned(
                    left: 14,
                    bottom: 12,
                    child: _PhaseTag(phase: item.phase),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(15, 13, 15, 14),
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
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 9),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.place_outlined,
                          size: 15,
                          color: scheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            item.locationLabel.isEmpty
                                ? '地点待定'
                                : item.locationLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: scheme.onSurfaceVariant,
                              fontSize: 12.5,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.event_outlined,
                          size: 15,
                          color: scheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            item.dateRangeLabel,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: scheme.onSurfaceVariant,
                              fontSize: 12.5,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 11),
                    Row(
                      children: [
                        ExhibitionStateTag(
                          state: item.state,
                          label: item.stateLabel,
                          compact: true,
                        ),
                        const SizedBox(width: 6),
                        if (item.favorited) ...[
                          Icon(
                            Icons.favorite_rounded,
                            size: 13,
                            color: scheme.error,
                          ),
                          const SizedBox(width: 3),
                        ] else ...[
                          Icon(
                            Icons.favorite_border_rounded,
                            size: 13,
                            color: scheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 3),
                        ],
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
                          size: 17,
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
      ),
    );
  }
}

class _DateBadge extends StatelessWidget {
  const _DateBadge({required this.start});

  final DateTime? start;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final value = start;
    return Container(
      width: 48,
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: scheme.surface.withAlpha(242),
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(26),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value == null ? '待定' : '${value.month}月',
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 1),
          Text(
            value == null ? '--' : twoDigits(value.day),
            style: TextStyle(
              color: scheme.onSurface,
              fontSize: 20,
              fontWeight: FontWeight.w900,
              height: 1.08,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 1),
          Text(
            value == null ? '日期' : _weekdayOf(value),
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontSize: 9,
              fontWeight: FontWeight.w700,
              height: 1.1,
            ),
          ),
        ],
      ),
    );
  }
}

class _PhaseTag extends StatelessWidget {
  const _PhaseTag({required this.phase});

  final String phase;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final ongoing = phase == 'ongoing';
    final background = ongoing ? scheme.primary : scheme.surface.withAlpha(236);
    final foreground = ongoing ? scheme.onPrimary : scheme.onSurface;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: ongoing ? const Color(0xFFB7F0D3) : CoslinkColors.amber,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 5),
          Text(
            exhibitionPhaseLabel(phase),
            style: TextStyle(
              color: foreground,
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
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
    final tone = rejected ? scheme.error : CoslinkColors.amber;
    final icon = switch (item.state) {
      'pending' => Icons.hourglass_top_rounded,
      'rejected' => Icons.error_outline_rounded,
      'offline' => Icons.link_off_rounded,
      _ => Icons.info_outline_rounded,
    };
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: tone.withAlpha(24),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: tone.withAlpha(70)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: tone),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              item.ownerNotice,
              style: TextStyle(
                color: scheme.onSurface,
                fontSize: 12.5,
                height: 1.5,
                fontWeight: FontWeight.w600,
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
