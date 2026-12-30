import 'package:material_ui/material_ui.dart';

import '../../core/state/app_scope.dart';
import '../../core/state/points_controller.dart';
import '../../core/theme/coslink_theme.dart';
import '../../shared/widgets/editorial.dart';
import 'profile_badges.dart';

/// 每日启动签到弹窗：展示 7 日连签阶梯，点击一键领取今日 +10（里程碑 +15/+30）积分。
Future<CheckInOutcome?> showDailyCheckInDialog(
  BuildContext context, {
  required PointsController points,
}) {
  return showDialog<CheckInOutcome>(
    context: context,
    barrierDismissible: true,
    builder: (dialogContext) => _DailyCheckInDialog(points: points),
  );
}

class _DailyCheckInDialog extends StatefulWidget {
  const _DailyCheckInDialog({required this.points});

  final PointsController points;

  @override
  State<_DailyCheckInDialog> createState() => _DailyCheckInDialogState();
}

class _DailyCheckInDialogState extends State<_DailyCheckInDialog> {
  bool _submitting = false;

  Future<void> _submit() async {
    if (_submitting) return;
    setState(() => _submitting = true);
    final outcome = await widget.points.checkInToday();
    if (!mounted) return;
    Navigator.of(context).pop(outcome);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final points = widget.points;
    final checkedIn = points.checkedInToday;
    final todayDay = points.nextCycleDay;
    final todayReward = points.todayRewardPoints;

    return AlertDialog(
      key: const Key('daily-checkin-dialog'),
      contentPadding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
      content: SizedBox(
        width: 320,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: scheme.primary.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    Icons.event_available_rounded,
                    color: scheme.primary,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '每日签到领积分',
                        style: TextStyle(
                          color: scheme.onSurface,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        checkedIn
                            ? '今日已签到，明天继续连签领更多积分'
                            : '今日签到立得 +$todayReward 积分，解锁勋章还能加分',
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontSize: 12,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _SevenDayStrip(
              currentDay: todayDay,
              checkedInToday: checkedIn,
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(CoslinkRadius.control),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.local_fire_department_rounded,
                    size: 16,
                    color: scheme.primary,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '当前连续签到 ${points.effectiveStreakDays} 天 · 累计签到 +${points.state.totalCheckInPoints} 积分',
                      style: TextStyle(
                        color: scheme.onSurface,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              key: const Key('daily-checkin-confirm'),
              onPressed: (checkedIn || _submitting) ? null : _submit,
              child: Text(
                checkedIn
                    ? '今日已签到'
                    : (_submitting ? '签到中…' : '立即签到 +$todayReward 积分'),
              ),
            ),
            const SizedBox(height: 4),
            TextButton(
              key: const Key('daily-checkin-later'),
              onPressed: _submitting ? null : () => Navigator.of(context).pop(),
              child: Text(checkedIn ? '知道了' : '今日暂不'),
            ),
          ],
        ),
      ),
    );
  }
}

class _SevenDayStrip extends StatelessWidget {
  const _SevenDayStrip({
    required this.currentDay,
    required this.checkedInToday,
  });

  final int currentDay;
  final bool checkedInToday;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        for (var day = 1; day <= 7; day++) ...[
          if (day > 1) const SizedBox(width: 4),
          Expanded(
            child: _DayCell(
              day: day,
              points: PointsController.pointsForCycleDay(day),
              done: checkedInToday ? day <= currentDay : day < currentDay,
              isToday: day == currentDay,
              scheme: scheme,
            ),
          ),
        ],
      ],
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.points,
    required this.done,
    required this.isToday,
    required this.scheme,
  });

  final int day;
  final int points;
  final bool done;
  final bool isToday;
  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    final bg = done
        ? scheme.primary
        : isToday
            ? scheme.secondaryContainer
            : scheme.surfaceContainerLow;
    final fg = done
        ? scheme.onPrimary
        : isToday
            ? scheme.onSecondaryContainer
            : scheme.onSurfaceVariant;
    final border = isToday && !done ? scheme.primary : scheme.outline;

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: done ? scheme.primary : border,
          width: isToday ? 1.2 : 1,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'D$day',
            style: TextStyle(
              color: fg.withValues(alpha: done ? 0.9 : 0.75),
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 3),
          done
              ? Icon(Icons.check_rounded, size: 14, color: fg)
              : FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '+$points',
                    style: TextStyle(
                      color: fg,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
        ],
      ),
    );
  }
}

/// 积分与等级中心弹窗：支持一键签到、查看积分构成、升级阶梯与签到记录。
Future<void> showPointsCenterSheet(
  BuildContext context, {
  required ProfileBadgeMetrics metrics,
  required List<ProfileBadge> badges,
  required VoidCallback onOpenBadgesWall,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _PointsCenterSheet(
      baseMetrics: metrics,
      onOpenBadgesWall: onOpenBadgesWall,
    ),
  );
}

class _PointsCenterSheet extends StatelessWidget {
  const _PointsCenterSheet({
    required this.baseMetrics,
    required this.onOpenBadgesWall,
  });

  final ProfileBadgeMetrics baseMetrics;
  final VoidCallback onOpenBadgesWall;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final points = context.points;
    final liveMetrics = ProfileBadgeMetrics(
      signedIn: baseMetrics.signedIn,
      postsCount: baseMetrics.postsCount,
      likesReceived: baseMetrics.likesReceived,
      followersCount: baseMetrics.followersCount,
      isCreator: baseMetrics.isCreator,
      servicesCount: baseMetrics.servicesCount,
      productsCount: baseMetrics.productsCount,
      checkInDays: points.state.totalCheckInDays,
      checkInPoints: points.state.totalCheckInPoints,
    );
    final badges = evaluateProfileBadges(liveMetrics);
    final level = computeProfileLevel(liveMetrics, badges);
    final unlockedCount = badges.where((b) => b.unlocked).length;
    final checkedIn = points.checkedInToday;
    final todayReward = points.todayRewardPoints;

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.84,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                CoslinkSpace.lg,
                0,
                CoslinkSpace.md,
                CoslinkSpace.sm,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '积分与等级中心',
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '每日签到、解锁勋章与社区创作均可累计积分升级',
                          style: TextStyle(
                            color: scheme.onSurfaceVariant,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: '关闭',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, size: 21),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(
                  CoslinkSpace.base,
                  CoslinkSpace.md,
                  CoslinkSpace.base,
                  CoslinkSpace.xl,
                ),
                children: [
                  // 1. 当前等级卡片
                  PaperPanel(
                    padding: const EdgeInsets.all(16),
                    color: scheme.surfaceContainerLow,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              '${level.label}  ·  ${level.title}',
                              style: TextStyle(
                                color: scheme.primary,
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              '${level.exp} 积分',
                              style: TextStyle(
                                color: scheme.onSurface,
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(CoslinkRadius.pill),
                          child: LinearProgressIndicator(
                            value: level.progress,
                            minHeight: 7,
                            color: scheme.primary,
                            backgroundColor: scheme.outline,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          level.isMaxLevel
                              ? '已达到最高等级，继续创作积累荣誉！'
                              : '距离 Lv.${level.level + 1} 还差 ${level.pointsToNext} 积分',
                          style: TextStyle(
                            color: scheme.onSurfaceVariant,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: CoslinkSpace.md),

                  // 2. 今日签到卡片
                  PaperPanel(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '每日签到',
                                    style: TextStyle(
                                      color: scheme.onSurface,
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    checkedIn
                                        ? '今日已签 · 已连续 ${points.effectiveStreakDays} 天'
                                        : '基础 +10 分，连签第 3 天 +15、第 7 天 +30',
                                    style: TextStyle(
                                      color: scheme.onSurfaceVariant,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            FilledButton(
                              key: const Key('points-sheet-checkin'),
                              onPressed: checkedIn
                                  ? null
                                  : () async {
                                      final res = await points.checkInToday();
                                      if (!context.mounted) return;
                                      if (!res.alreadyCheckedIn) {
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              '签到成功！+${res.earnedPoints} 积分（已连续 ${res.streakDays} 天）',
                                            ),
                                          ),
                                        );
                                      }
                                    },
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(0, 38),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                ),
                              ),
                              child: Text(
                                checkedIn ? '已签到 ✓' : '签到 +$todayReward',
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _SevenDayStrip(
                          currentDay: points.nextCycleDay,
                          checkedInToday: checkedIn,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: CoslinkSpace.md),

                  // 3. 积分来源明细
                  PaperPanel(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '积分明细与获取方式',
                                style: TextStyle(
                                  color: scheme.onSurface,
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: () {
                                Navigator.of(context).pop();
                                onOpenBadgesWall();
                              },
                              style: TextButton.styleFrom(
                                minimumSize: const Size(0, 32),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                ),
                                visualDensity: VisualDensity.compact,
                              ),
                              child: const Text('查看勋章奖励 ›'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        _BreakdownRow(
                          icon: Icons.event_available_outlined,
                          title: '每日签到',
                          subtitle: '累计签到 ${points.state.totalCheckInDays} 天，每日 +10 起',
                          points: level.checkInPoints,
                        ),
                        Divider(height: 16, color: scheme.outline),
                        _BreakdownRow(
                          icon: Icons.workspace_premium_outlined,
                          title: '勋章奖励',
                          subtitle: '已点亮 $unlockedCount / ${badges.length} 枚（单枚 +20 至 +600）',
                          points: level.badgePoints,
                        ),
                        Divider(height: 16, color: scheme.outline),
                        _BreakdownRow(
                          icon: Icons.auto_awesome_outlined,
                          title: '创作与互动',
                          subtitle: '发帖 +5/篇 · 获赞 +2/赞 · 发布板块 +15/个',
                          points: level.activityPoints,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: CoslinkSpace.md),

                  // 4. 等级阶梯
                  PaperPanel(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '等级阶梯',
                          style: TextStyle(
                            color: scheme.onSurface,
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final tier in kLevelTiers)
                              SoftTag(
                                label:
                                    'Lv.${tier.level} ${tier.title} (${tier.minPoints}+)',
                                foreground: tier.level == level.level
                                    ? scheme.onPrimary
                                    : scheme.onSurfaceVariant,
                                background: tier.level == level.level
                                    ? scheme.primary
                                    : scheme.surfaceContainerLow,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (points.state.history.isNotEmpty) ...[
                    const SizedBox(height: CoslinkSpace.md),
                    PaperPanel(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '最近签到记录',
                            style: TextStyle(
                              color: scheme.onSurface,
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 8),
                          for (final item in points.state.history.take(5))
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Row(
                                children: [
                                  Text(
                                    item.dateKey,
                                    style: TextStyle(
                                      color: scheme.onSurface,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    '连续第 ${item.streakDay} 天',
                                    style: TextStyle(
                                      color: scheme.onSurfaceVariant,
                                      fontSize: 12,
                                    ),
                                  ),
                                  const Spacer(),
                                  Text(
                                    '+${item.points} 积分',
                                    style: TextStyle(
                                      color: scheme.primary,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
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

class _BreakdownRow extends StatelessWidget {
  const _BreakdownRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.points,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final int points;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(icon, size: 20, color: scheme.primary),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: scheme.onSurface,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(
                  color: scheme.onSurfaceVariant,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
        Text(
          '+$points',
          style: TextStyle(
            color: scheme.primary,
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}
