import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/state/app_scope.dart';
import '../../core/theme/coslink_theme.dart';
import '../../shared/widgets/editorial.dart';
import '../settings/settings_screen.dart';
import 'auth_form.dart';

/// 独立登录页：未登录状态下替代「我的」展示，也可作为独立路由推入（登录成功后自动返回）。
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.embedded = false});

  /// `true` 表示嵌入主壳「我的」Tab（底部留出悬浮底栏安全区、无返回键）；
  /// `false` 表示独立全屏页面（带返回键，登录成功后自动 pop）。
  final bool embedded;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool _popped = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!widget.embedded && !_popped && context.auth.state.signedIn) {
      _popped = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).maybePop();
      });
    }
  }

  void _toggleTheme() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    unawaited(AppScope.of(context).theme.setMode(isDark ? 1 : 2));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    final body = SafeArea(
      bottom: !widget.embedded,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            padding: EdgeInsets.fromLTRB(
              CoslinkSpace.lg,
              CoslinkSpace.sm,
              CoslinkSpace.lg,
              (widget.embedded ? 126 : CoslinkSpace.xxl) + bottomInset,
            ),
            child: Column(
              key: const Key('login-screen'),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    if (!widget.embedded)
                      IconButton(
                        tooltip: '返回',
                        onPressed: () => Navigator.of(context).maybePop(),
                        style: IconButton.styleFrom(
                          foregroundColor: scheme.onSurface,
                          backgroundColor: scheme.surface,
                          side: BorderSide(color: scheme.outline),
                        ),
                        icon: const Icon(Icons.arrow_back_rounded, size: 20),
                      ),
                    const Spacer(),
                    IconButton(
                      tooltip: isDark ? '切换浅色' : '切换深色',
                      onPressed: _toggleTheme,
                      style: IconButton.styleFrom(
                        foregroundColor: scheme.onSurface,
                        minimumSize: const Size.square(40),
                      ),
                      icon: Icon(
                        isDark
                            ? Icons.wb_sunny_outlined
                            : Icons.dark_mode_outlined,
                        size: 20,
                      ),
                    ),
                    IconButton(
                      tooltip: '设置',
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const SettingsScreen(),
                        ),
                      ),
                      style: IconButton.styleFrom(
                        foregroundColor: scheme.onSurface,
                        minimumSize: const Size.square(40),
                      ),
                      icon: const Icon(Icons.settings_outlined, size: 20),
                    ),
                  ],
                ),
                const SizedBox(height: CoslinkSpace.md),
                Center(
                  child: Column(
                    children: [
                      Container(
                        width: 58,
                        height: 58,
                        decoration: BoxDecoration(
                          color: scheme.primary,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: CustomPaint(
                          painter: _LoginStarPainter(color: scheme.onPrimary),
                        ),
                      ),
                      const SizedBox(height: CoslinkSpace.md),
                      Text(
                        'COSLINK',
                        style: TextStyle(
                          color: scheme.onSurface,
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.6,
                          height: 1.15,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '登录你的二次元创作与同好空间',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontSize: 13.5,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: CoslinkSpace.md),
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          SoftTag(
                            label: '每日签到 +10 分',
                            icon: Icons.event_available_outlined,
                            foreground: scheme.onSecondaryContainer,
                            background: scheme.secondaryContainer,
                          ),
                          SoftTag(
                            label: '解锁创作勋章',
                            icon: Icons.workspace_premium_outlined,
                            foreground: scheme.onSurfaceVariant,
                            background: scheme.surface,
                          ),
                          SoftTag(
                            label: '服务预约与私信',
                            icon: Icons.chat_bubble_outline_rounded,
                            foreground: scheme.onSurfaceVariant,
                            background: scheme.surface,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: CoslinkSpace.xl),
                const AuthForm(),
                const SizedBox(height: CoslinkSpace.lg),
                Text(
                  '登录后即可进入「我的」管理个人资料、勋章墙与已发布板块',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 12,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (widget.embedded) {
      return ColoredBox(
        color: Theme.of(context).scaffoldBackgroundColor,
        child: body,
      );
    }
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: body,
    );
  }
}

class _LoginStarPainter extends CustomPainter {
  const _LoginStarPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide * 0.31;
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
  bool shouldRepaint(_LoginStarPainter oldDelegate) =>
      oldDelegate.color != color;
}
