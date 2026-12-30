import 'package:material_ui/material_ui.dart';

/// 纸墨青设计令牌：颜色、间距、圆角、动效与断点。
/// 所有页面只从这里取语义值，避免在业务代码里散落色值与圆角。
abstract final class CoslinkColors {
  // Light
  static const background = Color(0xFFF7F7F2);
  static const surface = Color(0xFFFFFFFF);
  static const surfaceSoft = Color(0xFFF1F3ED);
  static const primary = Color(0xFF1B5147);
  static const primaryDeep = Color(0xFF143D36);
  static const primarySoft = Color(0xFF3A6B60);
  static const mint = Color(0xFFE7F0E9);
  static const mintLight = Color(0xFFF0F6EE);
  static const ink = Color(0xFF17231F);
  static const body = Color(0xFF2B3934);
  static const muted = Color(0xFF5D6D66);
  static const faint = Color(0xFF8A9891);
  static const line = Color(0xFFE2E8DF);
  static const danger = Color(0xFFB2473F);
  static const amber = Color(0xFFA66A1C);
  static const sky = Color(0xFF4E7180);
  static const onAccent = Color(0xFFF6FAF4);

  // Dark
  static const darkBackground = Color(0xFF101815);
  static const darkSurface = Color(0xFF17221E);
  static const darkSurfaceSoft = Color(0xFF1D2A25);
  static const darkInk = Color(0xFFEDF3EC);
  static const darkBody = Color(0xFFD4DFD7);
  static const darkMuted = Color(0xFFA0B0A7);
  static const darkLine = Color(0xFF2B3A33);
}

/// 8px 基数、4px 半步的间距刻度（Ant Design / Carbon / Atlassian 的共同约束）。
abstract final class CoslinkSpace {
  static const double xxs = 2;
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double base = 16;
  static const double lg = 20;
  static const double xl = 24;
  static const double xxl = 32;
  static const double xxxl = 48;
}

/// 圆角按组件角色固定：控件 12、卡片 18、媒体 16、胶囊 999。
abstract final class CoslinkRadius {
  static const double small = 10;
  static const double control = 12;
  static const double card = 18;
  static const double media = 16;
  static const double pill = 999;

  static const BorderRadius smallAll = BorderRadius.all(Radius.circular(small));
  static const BorderRadius controlAll = BorderRadius.all(
    Radius.circular(control),
  );
  static const BorderRadius cardAll = BorderRadius.all(Radius.circular(card));
  static const BorderRadius mediaAll = BorderRadius.all(Radius.circular(media));
}

/// 断点：移动端单栏，宽屏按 Material 3 canonical 断点扩展。
abstract final class CoslinkBreakpoints {
  static const double compact = 600;
  static const double medium = 840;
  static const double expanded = 1200;
}

/// 动效时长与曲线：按压 120ms、状态 180ms、面板 260ms、页面 420ms。
abstract final class CoslinkMotion {
  static const Duration press = Duration(milliseconds: 120);
  static const Duration state = Duration(milliseconds: 180);
  static const Duration panel = Duration(milliseconds: 260);
  static const Duration travel = Duration(milliseconds: 420);
  static const Curve settle = Cubic(0.22, 0.8, 0.2, 1);
  static const Curve replace = Cubic(0.4, 0, 0.2, 1);
}

/// 阴影：只给悬浮层和极少数需要抬升的控件，内容卡片一律不投影。
abstract final class CoslinkShadow {
  static List<BoxShadow> floating(Color shadow, {bool dark = false}) => [
    BoxShadow(
      color: shadow.withAlpha(dark ? 110 : 24),
      blurRadius: 24,
      spreadRadius: -6,
      offset: const Offset(0, 10),
    ),
  ];

  static List<BoxShadow> soft(Color shadow, {bool dark = false}) => [
    BoxShadow(
      color: shadow.withAlpha(dark ? 80 : 14),
      blurRadius: 16,
      spreadRadius: -8,
      offset: const Offset(0, 6),
    ),
  ];
}

abstract final class CoslinkTheme {
  static ThemeData light({String? fontFamily}) {
    const scheme = ColorScheme.light(
      primary: CoslinkColors.primary,
      onPrimary: CoslinkColors.onAccent,
      primaryContainer: CoslinkColors.mint,
      onPrimaryContainer: CoslinkColors.primaryDeep,
      secondary: CoslinkColors.mint,
      onSecondary: CoslinkColors.ink,
      secondaryContainer: CoslinkColors.mint,
      onSecondaryContainer: CoslinkColors.primaryDeep,
      surface: CoslinkColors.surface,
      onSurface: CoslinkColors.ink,
      onSurfaceVariant: CoslinkColors.muted,
      surfaceContainerLowest: CoslinkColors.surface,
      surfaceContainerLow: CoslinkColors.surfaceSoft,
      surfaceContainer: CoslinkColors.surfaceSoft,
      surfaceContainerHigh: CoslinkColors.surfaceSoft,
      surfaceContainerHighest: CoslinkColors.surfaceSoft,
      error: CoslinkColors.danger,
      onError: Colors.white,
      outline: CoslinkColors.line,
      outlineVariant: CoslinkColors.line,
      shadow: Color(0xFF0E211C),
      scrim: Color(0xFF0B1512),
      inverseSurface: CoslinkColors.primaryDeep,
      onInverseSurface: CoslinkColors.onAccent,
      inversePrimary: CoslinkColors.mint,
    );
    return _build(
      brightness: Brightness.light,
      scheme: scheme,
      background: CoslinkColors.background,
      inputFill: CoslinkColors.surface,
      borderColor: CoslinkColors.line,
      dividerColor: CoslinkColors.line,
      hintColor: CoslinkColors.faint,
      fontFamily: fontFamily,
    );
  }

  static ThemeData dark({String? fontFamily}) {
    const scheme = ColorScheme.dark(
      primary: Color(0xFF9CC9B7),
      onPrimary: Color(0xFF0E3029),
      primaryContainer: CoslinkColors.darkSurfaceSoft,
      onPrimaryContainer: CoslinkColors.darkInk,
      secondary: CoslinkColors.darkSurfaceSoft,
      onSecondary: CoslinkColors.darkInk,
      secondaryContainer: CoslinkColors.darkSurfaceSoft,
      onSecondaryContainer: CoslinkColors.darkInk,
      surface: CoslinkColors.darkSurface,
      onSurface: CoslinkColors.darkInk,
      onSurfaceVariant: CoslinkColors.darkMuted,
      surfaceContainerLowest: CoslinkColors.darkBackground,
      surfaceContainerLow: CoslinkColors.darkSurfaceSoft,
      surfaceContainer: CoslinkColors.darkSurfaceSoft,
      surfaceContainerHigh: CoslinkColors.darkSurfaceSoft,
      surfaceContainerHighest: CoslinkColors.darkSurfaceSoft,
      error: Color(0xFFE58B82),
      onError: Color(0xFF3B0906),
      outline: CoslinkColors.darkLine,
      outlineVariant: CoslinkColors.darkLine,
      shadow: Colors.black,
      scrim: Colors.black,
      inverseSurface: CoslinkColors.darkInk,
      onInverseSurface: CoslinkColors.darkBackground,
      inversePrimary: CoslinkColors.primaryDeep,
    );
    return _build(
      brightness: Brightness.dark,
      scheme: scheme,
      background: CoslinkColors.darkBackground,
      inputFill: CoslinkColors.darkSurfaceSoft,
      borderColor: CoslinkColors.darkLine,
      dividerColor: CoslinkColors.darkLine,
      hintColor: Color(0xFF7F9388),
      fontFamily: fontFamily,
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
    String? fontFamily,
  }) {
    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      fontFamily: fontFamily,
      fontFamilyFallback: const ['PingFang SC', 'Noto Sans SC', 'sans-serif'],
      splashFactory: InkSparkle.splashFactory,
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
    );

    final applied = base.textTheme.apply(
      bodyColor: scheme.onSurface,
      displayColor: scheme.onSurface,
    );
    final textTheme = applied.copyWith(
          displaySmall: applied.displaySmall?.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: -0.7,
            height: 1.15,
          ),
          headlineMedium: applied.headlineMedium?.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: -0.5,
            height: 1.2,
          ),
          headlineSmall: applied.headlineSmall?.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
            height: 1.25,
          ),
          titleLarge: applied.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: -0.2,
          ),
          titleMedium: applied.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
          bodyLarge: applied.bodyLarge?.copyWith(height: 1.55),
          bodyMedium: applied.bodyMedium?.copyWith(height: 1.5),
          labelLarge: applied.labelLarge?.copyWith(
            fontWeight: FontWeight.w600,
            letterSpacing: 0.1,
          ),
        );

    final controlShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(CoslinkRadius.control),
    );

    return base.copyWith(
      textTheme: textTheme,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(
            allowSnapshotting: false,
          ),
        },
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: scheme.onSurface,
        centerTitle: true,
        titleTextStyle: textTheme.titleMedium?.copyWith(
          color: scheme.onSurface,
          fontSize: 17,
          fontWeight: FontWeight.w600,
        ),
      ),
      dividerTheme: DividerThemeData(
        color: dividerColor,
        thickness: 1,
        space: 1,
      ),
      cardTheme: CardThemeData(
        color: scheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(CoslinkRadius.card),
          side: BorderSide(color: scheme.outline),
        ),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: inputFill,
        isDense: true,
        hintStyle: textTheme.bodyMedium?.copyWith(
          color: hintColor,
          fontSize: 14,
        ),
        labelStyle: textTheme.bodyMedium?.copyWith(
          color: scheme.onSurfaceVariant,
          fontSize: 14,
        ),
        floatingLabelStyle: textTheme.labelLarge?.copyWith(
          color: scheme.primary,
          fontSize: 13,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: CoslinkSpace.base,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(CoslinkRadius.control),
          borderSide: BorderSide(color: borderColor),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(CoslinkRadius.control),
          borderSide: BorderSide(color: borderColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(CoslinkRadius.control),
          borderSide: BorderSide(color: scheme.primary, width: 1.5),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(CoslinkRadius.control),
          borderSide: BorderSide(color: borderColor.withAlpha(140)),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(CoslinkRadius.control),
          borderSide: BorderSide(color: scheme.error),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          shape: controlShape,
          textStyle: textTheme.labelLarge?.copyWith(fontSize: 15),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: controlShape,
          foregroundColor: scheme.onSurface,
          side: BorderSide(color: scheme.outline),
          textStyle: textTheme.labelLarge?.copyWith(fontSize: 15),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size.square(CoslinkSpace.xxxl),
          padding: const EdgeInsets.symmetric(horizontal: CoslinkSpace.md, vertical: CoslinkSpace.sm),
          shape: controlShape,
          textStyle: textTheme.labelLarge,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size.square(48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(CoslinkRadius.control),
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        side: BorderSide(color: scheme.outline),
        selectedColor: scheme.secondaryContainer,
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        showCheckmark: false,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        labelPadding: const EdgeInsets.symmetric(horizontal: 2),
        labelStyle: textTheme.labelLarge?.copyWith(
          color: scheme.onSurfaceVariant,
          fontSize: 13,
          fontWeight: FontWeight.w500,
          letterSpacing: 0,
        ),
        secondaryLabelStyle: textTheme.labelLarge?.copyWith(
          color: scheme.onSecondaryContainer,
          fontSize: 13,
          fontWeight: FontWeight.w600,
          letterSpacing: 0,
        ),
        shape: const StadiumBorder(),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: scheme.inverseSurface,
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: scheme.onInverseSurface,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(CoslinkRadius.control),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(CoslinkRadius.card),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        showDragHandle: true,
        dragHandleColor: scheme.outline,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: scheme.onSurfaceVariant,
        textColor: scheme.onSurface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        minVerticalPadding: 10,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(CoslinkRadius.control),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.primary,
        linearTrackColor: scheme.outline,
        circularTrackColor: scheme.outline,
        linearMinHeight: 2,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? scheme.onPrimary
              : scheme.surface,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? scheme.primary
              : scheme.surfaceContainerHighest,
        ),
        trackOutlineColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? scheme.primary
              : scheme.outline,
        ),
      ),
      tooltipTheme: TooltipThemeData(
        waitDuration: const Duration(milliseconds: 400),
        decoration: BoxDecoration(
          color: scheme.inverseSurface,
          borderRadius: BorderRadius.circular(CoslinkRadius.small),
        ),
        textStyle: textTheme.bodySmall?.copyWith(
          color: scheme.onInverseSurface,
          fontSize: 12.5,
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: scheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(CoslinkRadius.control),
          side: BorderSide(color: scheme.outline),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          shape: WidgetStatePropertyAll(controlShape),
          side: WidgetStatePropertyAll(BorderSide(color: scheme.outline)),
        ),
      ),
    );
  }
}
