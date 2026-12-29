import 'package:material_ui/material_ui.dart';

abstract final class CoslinkColors {
  static const background = Color(0xFFF4F7F1);
  static const surface = Color(0xFFFFFFFF);
  static const primary = Color(0xFF234D44);
  static const primaryDeep = Color(0xFF173C34);
  static const primarySoft = Color(0xFF3D6C62);
  static const mint = Color(0xFFE3F1DF);
  static const mintLight = Color(0xFFEFF8EC);
  static const ink = Color(0xFF192C27);
  static const muted = Color(0xFF60736B);
  static const line = Color(0xFFE3EAE1);
  static const danger = Color(0xFFB94C43);
  static const amber = Color(0xFFD99943);
  static const sky = Color(0xFF5A88A4);
}

abstract final class CoslinkTheme {
  static ThemeData light() {
    const colorScheme = ColorScheme.light(
      primary: CoslinkColors.primary,
      onPrimary: Colors.white,
      secondary: CoslinkColors.mint,
      onSecondary: CoslinkColors.ink,
      surface: CoslinkColors.surface,
      onSurface: CoslinkColors.ink,
      error: CoslinkColors.danger,
      onError: Colors.white,
      outline: CoslinkColors.line,
    );

    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: CoslinkColors.background,
    );

    return base.copyWith(
      textTheme: base.textTheme.apply(
        bodyColor: CoslinkColors.ink,
        displayColor: CoslinkColors.ink,
      ),
      dividerTheme: const DividerThemeData(
        color: CoslinkColors.line,
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        hintStyle: const TextStyle(color: Color(0xFF8A9992), fontSize: 14),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: CoslinkColors.line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: CoslinkColors.line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(
            color: CoslinkColors.primarySoft,
            width: 1.4,
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: CoslinkColors.primaryDeep,
        contentTextStyle: const TextStyle(color: Colors.white),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
    );
  }
}
