import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'core/auth/auth_controller.dart';
import 'core/dev/hot_update_banner.dart';
import 'core/state/app_scope.dart';
import 'core/state/points_controller.dart';
import 'core/state/theme_controller.dart';
import 'core/theme/coslink_theme.dart';
import 'features/shell/main_shell.dart';

class CoslinkApp extends StatefulWidget {
  const CoslinkApp({super.key});

  @override
  State<CoslinkApp> createState() => _CoslinkAppState();
}

class _CoslinkAppState extends State<CoslinkApp> {
  late final AuthController _auth = AuthController();
  late final ThemeController _theme = ThemeController();
  late final PointsController _points = PointsController(
    store: FilePointsStore(),
    autoPromptCheckIn: true,
  );

  @override
  void initState() {
    super.initState();
    _auth.addListener(_syncPointsAccount);
    unawaited(_theme.init());
    unawaited(_auth.restore().whenComplete(_syncPointsAccount));
  }

  void _syncPointsAccount() {
    if (_auth.state.restoring) return;
    final userId = _auth.state.signedIn ? _auth.state.user?.id : null;
    unawaited(_points.bindAccount(userId));
  }

  @override
  void dispose() {
    _auth.removeListener(_syncPointsAccount);
    _auth.dispose();
    _theme.dispose();
    _points.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      auth: _auth,
      theme: _theme,
      points: _points,
      child: Builder(
        builder: (context) {
          final theme = AppScope.of(context).theme;
          return MaterialApp(
            title: 'COSLINK',
            debugShowCheckedModeBanner: false,
            theme: CoslinkTheme.light(),
            darkTheme: CoslinkTheme.dark(),
            themeMode: theme.themeMode,
            themeAnimationDuration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : CoslinkMotion.state,
            themeAnimationCurve: CoslinkMotion.replace,
            builder: (context, child) {
              final isDark = Theme.of(context).brightness == Brightness.dark;
              final background = Theme.of(context).scaffoldBackgroundColor;
              return AnnotatedRegion<SystemUiOverlayStyle>(
                value: SystemUiOverlayStyle(
                  statusBarColor: Colors.transparent,
                  statusBarIconBrightness: isDark
                      ? Brightness.light
                      : Brightness.dark,
                  statusBarBrightness: isDark
                      ? Brightness.dark
                      : Brightness.light,
                  systemNavigationBarColor: background,
                  systemNavigationBarIconBrightness: isDark
                      ? Brightness.light
                      : Brightness.dark,
                  systemNavigationBarDividerColor: background,
                ),
                child: HotUpdateOverlay(
                  child: child ?? const SizedBox.shrink(),
                ),
              );
            },
            home: const MainShell(),
          );
        },
      ),
    );
  }
}
