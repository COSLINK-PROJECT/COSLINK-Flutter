import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'core/theme/coslink_theme.dart';
import 'features/shell/main_shell.dart';

class CoslinkApp extends StatelessWidget {
  const CoslinkApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'COSLINK',
      debugShowCheckedModeBanner: false,
      theme: CoslinkTheme.light(),
      builder: (context, child) {
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: const SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: Brightness.dark,
            statusBarBrightness: Brightness.light,
            systemNavigationBarColor: CoslinkColors.background,
            systemNavigationBarIconBrightness: Brightness.dark,
            systemNavigationBarDividerColor: CoslinkColors.background,
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: const MainShell(),
    );
  }
}
