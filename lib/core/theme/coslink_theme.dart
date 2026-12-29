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

  // Dark palette previews.
  static const darkBackground = Color(0xFF13211E);
  static const darkSurface = Color(0xFF192A25);
  static const darkInk = Color(0xFFE4EDE5);
  static const darkLine = Color(0xFF2C3F38);
}

abstract final class CoslinkTheme {
  static ThemeData light() {
    const scheme = ColorScheme.light(
      primary: CoslinkColors.primary,
      onPrimary: Colors.white,
      secondary: CoslinkColors.mint,
      onSecondary: CoslinkColors.ink,
      secondaryContainer: CoslinkColors.mint,
      onSecondaryContainer: CoslinkColors.primary,
      surface: CoslinkColors.surface,
      onSurface: CoslinkColors.ink,
      error: CoslinkColors.danger,
      onError: Colors.white,
      outline: CoslinkColors.line,
    );
    return _build(
      brightness: Brightness.light,
      scheme: scheme,
      background: CoslinkColors.background,
      inputFill: Colors.white,
      borderColor: CoslinkColors.line,
      dividerColor: CoslinkColors.line,
      hintColor: const Color(0xFF8A9992),
    );
  }

  static ThemeData dark() {
    const scheme = ColorScheme.dark(
      primary: Color(0xFFAAD4C3),
      onPrimary: Color(0xFF173B32),
      secondary: Color(0xFF2B493F),
      onSecondary: Color(0xFFD5E9DB),
      secondaryContainer: Color(0xFF2B493F),
      onSecondaryContainer: Color(0xFFD5E9DB),
      surface: CoslinkColors.darkSurface,
      onSurface: CoslinkColors.darkInk,
      error: Color(0xFFE58B82),
      onError: Color(0xFF3B0906),
      outline: Color(0xFF3D5149),
    );
    return _build(
      brightness: Brightness.dark,
      scheme: scheme,
      background: CoslinkColors.darkBackground,
      inputFill: const Color(0xFF1F322C),
      borderColor: const Color(0xFF33473F),
      dividerColor: const Color(0xFF2C3F38),
      hintColor: const Color(0xFF8DA39A),
    );
  }

  static ThemeData _build({
    required Brightness brightness,
    required ColorScheme scheme,
    required Color background,
    required Color inputFill,
    required Color borderColor,
    required Color dividerColor,
    required Color hintColor,
  }) {
    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
    );

    return base.copyWith(
      textTheme: base.textTheme.apply(
        bodyColor: scheme.onSurface,
        displayColor: scheme.onSurface,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: scheme.onSurface,
      ),
      dividerTheme: DividerThemeData(
        color: dividerColor,
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: inputFill,
        hintStyle: TextStyle(color: hintColor, fontSize: 14),
        labelStyle: TextStyle(color: scheme.onSurfaceVariant),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: borderColor),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: borderColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: scheme.primary, width: 1.4),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: borderColor.withAlpha(150)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: brightness == Brightness.light
            ? CoslinkColors.primaryDeep
            : const Color(0xFF2B493F),
        contentTextStyle: const TextStyle(color: Colors.white),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
      ),
      chipTheme: base.chipTheme.copyWith(
        side: BorderSide(color: borderColor),
        selectedColor: scheme.secondaryContainer,
        backgroundColor: scheme.surface,
        labelStyle: TextStyle(color: scheme.onSurface, fontSize: 12.5),
        secondaryLabelStyle: TextStyle(
          color: scheme.onSecondaryContainer,
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
