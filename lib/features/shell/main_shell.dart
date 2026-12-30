import 'package:material_ui/material_ui.dart';

import '../../core/state/app_scope.dart';
import '../../core/theme/coslink_theme.dart';
import '../../shared/widgets/liquid_glass_bottom_bar.dart';
import '../community/community_screen.dart';
import '../home/home_screen.dart';
import '../messages/messages_screen.dart';
import '../profile/daily_checkin_dialog.dart';
import '../profile/profile_screen.dart';
import '../services/services_screen.dart';

/// 首页和社区共用一份动态流：在首页向下滑出整个首页头部后切入社区，
/// 切入社区后向上滑不再自动退回首页（到顶下拉即刷新社区），点底栏「首页」可回到首页。
///
/// 响应式：手机（<840）使用悬浮五栏胶囊；宽屏（≥840）改为左侧导航轨，
/// 内容区保留完整宽度，避免底部悬浮栏遮挡横向空间。
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;
  bool _inCommunity = false;
  bool _checkInPromptOpen = false;
  final _scroll = ScrollController(keepScrollOffset: false);

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_syncTab);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _maybePromptDailyCheckIn();
  }

  void _maybePromptDailyCheckIn() {
    if (_checkInPromptOpen) return;
    final scope = AppScope.of(context);
    if (scope.auth.state.restoring) return;
    final points = scope.points;
    if (!points.shouldShowStartupPrompt) return;
    _checkInPromptOpen = true;
    points.markStartupPromptHandled();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) {
        _checkInPromptOpen = false;
        return;
      }
      try {
        final outcome = await showDailyCheckInDialog(context, points: points);
        if (!mounted || outcome == null || outcome.alreadyCheckedIn) return;
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            content: Text(
              '签到成功！+${outcome.earnedPoints} 积分（已连续签到 ${outcome.streakDays} 天）',
            ),
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 112),
            behavior: SnackBarBehavior.floating,
          ),
        );
      } finally {
        _checkInPromptOpen = false;
      }
    });
  }

  void _syncTab() {
    if (_inCommunity || _index != 0 || !_scroll.hasClients) return;
    if (_scroll.offset >= HomeHeader.extent - 0.5) {
      _enterCommunity();
    }
  }

  void _enterCommunity() {
    if (_inCommunity) {
      if (_index != 1) setState(() => _index = 1);
      return;
    }
    setState(() {
      _inCommunity = true;
      _index = 1;
    });
    if (_scroll.hasClients && _scroll.offset != 0) {
      _scroll.jumpTo(0);
    }
  }

  void _animateOrJumpTo(double target) {
    if (MediaQuery.disableAnimationsOf(context)) {
      _scroll.jumpTo(target);
    } else {
      _scroll.animateTo(
        target,
        duration: CoslinkMotion.travel,
        curve: CoslinkMotion.settle,
      );
    }
  }

  void _selectTab(int index) {
    if (index > 1) {
      if (_index != index) setState(() => _index = index);
      return;
    }
    if (index == 0) {
      final wasCommunity = _inCommunity;
      final wasOtherTab = _index > 1;
      if (_inCommunity || _index != 0) {
        setState(() {
          _inCommunity = false;
          _index = 0;
        });
      }
      if (!_scroll.hasClients) return;
      if (wasCommunity || wasOtherTab) {
        if (_scroll.offset != 0) _scroll.jumpTo(0);
      } else if (_scroll.offset > 0) {
        _animateOrJumpTo(0);
      }
      return;
    }
    // index == 1（社区）
    if (_inCommunity) {
      final wasOtherTab = _index > 1;
      if (_index != 1) setState(() => _index = 1);
      if (!wasOtherTab && _scroll.hasClients && _scroll.offset > 0) {
        _animateOrJumpTo(0);
      }
      return;
    }
    if (_index > 1 || !_scroll.hasClients) {
      _enterCommunity();
      return;
    }
    if (MediaQuery.disableAnimationsOf(context)) {
      _enterCommunity();
    } else {
      _scroll.animateTo(
        HomeHeader.extent,
        duration: CoslinkMotion.travel,
        curve: CoslinkMotion.settle,
      );
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Widget _pages() => IndexedStack(
    index: _index < 2 ? 0 : _index - 1,
    children: [
      CommunityScreen(
        controller: _scroll,
        showHomeHeader: !_inCommunity,
        homeActive: _index == 0 && !_inCommunity,
        onCommunity: () => _selectTab(1),
        onServices: () => _selectTab(2),
      ),
      const ServicesScreen(),
      const MessagesScreen(),
      const ProfileScreen(),
    ],
  );

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= CoslinkBreakpoints.medium;
        if (wide) {
          return Scaffold(
            backgroundColor: Theme.of(context).scaffoldBackgroundColor,
            body: SafeArea(
              child: Row(
                children: [
                  _NavigationRail(
                    key: const Key('main-navigation-rail'),
                    index: _index,
                    onSelect: _selectTab,
                  ),
                  Expanded(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 760),
                        child: _pages(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }
        return Scaffold(
          backgroundColor: Theme.of(context).scaffoldBackgroundColor,
          body: Stack(
            children: [
              Positioned.fill(child: _pages()),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: LiquidGlassBottomBar(
                      currentIndex: _index,
                      onChanged: _selectTab,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// 宽屏导航轨：品牌四角星 + 五个等距入口，选中项用浅底胶囊标记。
class _NavigationRail extends StatelessWidget {
  const _NavigationRail({
    super.key,
    required this.index,
    required this.onSelect,
  });

  final int index;
  final ValueChanged<int> onSelect;

  static const _items = <({String label, IconData icon, IconData active})>[
    (label: '首页', icon: Icons.home_outlined, active: Icons.home_rounded),
    (label: '社区', icon: Icons.forum_outlined, active: Icons.forum_rounded),
    (
      label: '服务',
      icon: Icons.grid_view_outlined,
      active: Icons.grid_view_rounded,
    ),
    (
      label: '消息',
      icon: Icons.chat_bubble_outline_rounded,
      active: Icons.chat_bubble_rounded,
    ),
    (
      label: '我的',
      icon: Icons.person_outline_rounded,
      active: Icons.person_rounded,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: 88,
      height: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: CoslinkSpace.xl),
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(right: BorderSide(color: scheme.outline)),
      ),
      child: Column(
        children: [
          _BrandMark(color: scheme.primary),
          const SizedBox(height: CoslinkSpace.xl),
          for (var i = 0; i < _items.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: CoslinkSpace.sm,
                vertical: CoslinkSpace.xs,
              ),
              child: _RailItem(
                label: _items[i].label,
                icon: _items[i].icon,
                activeIcon: _items[i].active,
                selected: i == index,
                onTap: () => onSelect(i),
              ),
            ),
        ],
      ),
    );
  }
}

class _BrandMark extends StatelessWidget {
  const _BrandMark({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'COSLINK',
      image: true,
      excludeSemantics: true,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(CoslinkRadius.control),
        ),
        child: CustomPaint(painter: _StarMarkPainter(color: Colors.white)),
      ),
    );
  }
}

/// 四角星品牌符号：与 COSLINK 标识同形，只画轮廓，避免位图缩放失真。
class _StarMarkPainter extends CustomPainter {
  const _StarMarkPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide * 0.3;
    final path = Path();
    for (var i = 0; i < 8; i++) {
      final angle = i * 3.141592653589793 / 4 - 3.141592653589793 / 2;
      final radius = i.isEven ? r : r * 0.32;
      final point = c + Offset.fromDirection(angle, radius);
      if (i == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    path.close();
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.shortestSide * 0.055
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_StarMarkPainter oldDelegate) => oldDelegate.color != color;
}

class _RailItem extends StatelessWidget {
  const _RailItem({
    required this.label,
    required this.icon,
    required this.activeIcon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final IconData activeIcon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : CoslinkMotion.state;
    return Semantics(
      button: true,
      selected: selected,
      label: '$label栏目',
      excludeSemantics: true,
      child: SizedBox(
        width: 72,
        height: 56,
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(CoslinkRadius.control),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: AnimatedContainer(
              duration: duration,
              curve: CoslinkMotion.settle,
              decoration: BoxDecoration(
                color: selected
                    ? scheme.secondaryContainer
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(CoslinkRadius.control),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    selected ? activeIcon : icon,
                    size: 21,
                    color: selected ? scheme.onSecondaryContainer : scheme.onSurfaceVariant,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    label,
                    style: TextStyle(
                      color: selected ? scheme.onSecondaryContainer : scheme.onSurfaceVariant,
                      fontSize: 10.5,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      height: 1.15,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
