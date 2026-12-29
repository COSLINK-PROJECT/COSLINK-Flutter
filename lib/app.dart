import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'core/auth/auth_controller.dart';
import 'core/state/app_scope.dart';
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

  @override
  void initState() {
    super.initState();
    unawaited(_theme.init());
    unawaited(_auth.restore());
  }

  @override
  void dispose() {
    _auth.dispose();
    _theme.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      auth: _auth,
      theme: _theme,
      child: Builder(
        builder: (context) {
          final theme = AppScope.of(context).theme;
          return MaterialApp(
            title: 'COSLINK',
            debugShowCheckedModeBanner: false,
            theme: CoslinkTheme.light(),
            darkTheme: CoslinkTheme.dark(),
            themeMode: theme.themeMode,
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
                child: child ?? const SizedBox.shrink(),
              );
            },
            home: const MainShell(),
          );
        },
      ),
    );
  }
}
