import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_palette.dart';
import 'app_typography.dart';

/// Central color tokens for the My Squad design system.
/// Surfaces and accents follow the active [AppPalette], so one theme pick in
/// the Me tab changes the whole app. Semantic colours (gold, danger, success)
/// stay the same in every theme.
class AppColors {
  const AppColors._();

  static AppPalette get _palette => AppPaletteController.instance.value;

  // Surfaces (tonal ladder: bgDeep -> deepNavy -> navySurface -> cardSurface -> surfaceRaised)
  static Color get deepNavy => _palette.deepNavy;
  static Color get navySurface => _palette.navySurface;
  static Color get cardSurface => _palette.cardSurface;
  static Color get bgDeep => _palette.bgDeep;
  static Color get surfaceRaised => _palette.surfaceRaised;

  // Crisp borders and glass fills
  static Color get borderLight => _palette.borderLight;
  static Color get borderSubtle => _palette.borderSubtle;
  static const Color glassBorder = Color(0x1FFFFFFF); // 12% white
  static const Color glassFill = Color(0x0FFFFFFF); // 6% white
  static const Color highlight = Color(0x33FFFFFF); // 20% white

  // Theme accents (follow the active palette)
  static Color get cyanAccent => _palette.cyanAccent;
  static Color get cyanDeep => _palette.cyanDeep;
  static Color get skyAccent => _palette.skyAccent;
  static Color get iceCyan => _palette.iceCyan;
  static Color get tealAccent => _palette.tealAccent;
  static Color get tealSoft => _palette.tealSoft;
  static Color get mintAccent => _palette.mintAccent;
  static Color get purpleAccent => _palette.purpleAccent;
  static Color get magentaAccent => _palette.magentaAccent;
  static Color get pinkAccent => _palette.pinkAccent;
  static Color get roseSoft => _palette.roseSoft;

  // Fixed semantic accents (same meaning in every theme)
  static const Color goldAccent = Color(0xFFF5B04C);
  static const Color yellowAccent = Color(0xFFFACC15);
  static const Color amberSoft = Color(0xFFFFD58A);
  static const Color orangeAccent = Color(0xFFFB923C);
  static const Color coralAccent = Color(0xFFFF7589);
  static const Color danger = Color(0xFFF43F5E);
  static const Color success = Color(0xFF34D399);
  static const Color online = Color(0xFF2DD881);
  static const Color onAccent = Color(0xFF03151C);

  // Text colors
  static const Color textPrimary = Color(0xFFF8FAFC);
  static const Color textSecondary = Color(0xFF9AA8BC);
  // Lighter muted tone: about 5:1 contrast on dark cards.
  static const Color textMuted = Color(0xFF8A99AE);
  static const Color textDisabled = Color(0xFF475569);
  static const Color textSubtle = Color(0xB8FFFFFF); // 72% white

  // Gradients (follow the active palette)
  static LinearGradient get navyGradient => LinearGradient(
    colors: [deepNavy, navySurface],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static LinearGradient get tealGradient => LinearGradient(
    colors: [cyanAccent, cyanDeep],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static LinearGradient get purpleGoldGradient => LinearGradient(
    colors: [Color.lerp(purpleAccent, cyanAccent, 0.25)!, goldAccent],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static LinearGradient get primaryGradient => LinearGradient(
    colors: [iceCyan, cyanDeep],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static LinearGradient get joinGradient => LinearGradient(
    colors: [
      Color.lerp(cyanAccent, Colors.white, 0.15)!,
      Color.lerp(cyanDeep, navySurface, 0.20)!,
    ],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient leaveGradient = LinearGradient(
    colors: [Color(0xFFF43F5E), Color(0xFFBE123C)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient goldGradient = LinearGradient(
    colors: [Color(0xFFFFE0A3), Color(0xFFE79A2C)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

/// 4pt spacing grid, page gutters and layout constants.
class AppSpacing {
  const AppSpacing._();

  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 20;
  static const double xl = 24;
  static const double xxl = 32;
  static const double huge = 40;

  static const double pageX = 20;
  static const double pageXCompact = 16;
  static const double sectionGap = 20;
  static const double navClearance = 84;

  // Semantic layout tokens used by every screen.
  /// Horizontal screen gutter.
  static const double screenX = pageX;
  static const double screenXCompact = pageXCompact;

  /// Gap between two sections.
  static const double sectionSpace = sectionGap;

  /// Gap between a section header and its content.
  static const double headerGap = sm;

  /// Gap between cards in a grid or list.
  static const double cardGap = sm;
  static const double gridGap = md;

  /// Vertical padding at the top of a screen.
  static const double screenTop = sm;

  static const EdgeInsets pagePadding = EdgeInsets.symmetric(
    horizontal: pageX,
    vertical: sm,
  );
  static const EdgeInsets cardPadding = EdgeInsets.all(md);
  static const EdgeInsets cardPaddingWide = EdgeInsets.all(lg);
}

/// Radius scale. Use these instead of ad-hoc numbers.
class AppRadii {
  const AppRadii._();

  static const double chip = 14;
  static const double button = 16;
  static const double cardSmall = 16;
  static const double card = 22;
  static const double hero = 28;
  static const double sheet = 32;
  static const double navPill = 32;
  static const double pill = 999;

  static const BorderRadius chipRadius = BorderRadius.all(
    Radius.circular(chip),
  );
  static const BorderRadius buttonRadius = BorderRadius.all(
    Radius.circular(button),
  );
  static const BorderRadius cardSmallRadius = BorderRadius.all(
    Radius.circular(cardSmall),
  );
  static const BorderRadius cardRadius = BorderRadius.all(
    Radius.circular(card),
  );
  static const BorderRadius heroRadius = BorderRadius.all(
    Radius.circular(hero),
  );
  static const BorderRadius sheetRadius = BorderRadius.all(
    Radius.circular(sheet),
  );
}

/// Motion tokens and reduced-motion helpers.
class AppMotion {
  const AppMotion._();

  // Core duration ladder: short / base / long.
  static const Duration short = Duration(milliseconds: 150);
  static const Duration base = Duration(milliseconds: 250);
  static const Duration long = Duration(milliseconds: 350);

  static const Duration fast = Duration(milliseconds: 180);
  static const Duration medium = Duration(milliseconds: 280);
  static const Duration slow = Duration(milliseconds: 460);
  static const Duration page = Duration(milliseconds: 320);
  static const Duration tab = Duration(milliseconds: 260);
  static const Duration idle = Duration(milliseconds: 2600);

  /// Bottom navigation tile glide.
  static const Duration navMorph = Duration(milliseconds: 340);

  /// Explore morph transition: card to full-screen detail and back.
  static const Duration morph = Duration(milliseconds: 460);
  static const Duration morphReverse = Duration(milliseconds: 380);

  /// Material-style emphasized curves: quick start, soft settle.
  static const Curve emphasizedDecelerate = Cubic(0.05, 0.7, 0.1, 1.0);
  static const Curve emphasizedAccelerate = Cubic(0.3, 0.0, 0.8, 0.15);

  static const Curve easeOut = Curves.easeOutCubic;
  static const Curve standard = Curves.easeInOutCubic;
  static const Curve emphasized = Curves.easeInOutCubicEmphasized;
  static const Curve settle = Curves.easeOutBack;
  static const Curve enter = Curves.easeOutQuart;

  static bool reduceMotion(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  static Duration duration(BuildContext context, Duration value) =>
      reduceMotion(context) ? Duration.zero : value;
}

/// Gradient roles shared by cards, tiles and hero surfaces.
class AppGradients {
  const AppGradients._();

  /// Primary dark card surface, lit from the top left.
  static LinearGradient get panel => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color.lerp(AppColors.surfaceRaised, AppColors.navySurface, 0.45)!,
      AppColors.cardSurface,
      AppColors.deepNavy,
    ],
    stops: const [0.0, 0.55, 1.0],
  );

  /// Community join hero: deep ink with an accent lift from the active palette.
  static LinearGradient get wave => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color.lerp(AppColors.cyanDeep, AppColors.navySurface, 0.35)!,
      Color.lerp(AppColors.navySurface, AppColors.deepNavy, 0.45)!,
      AppColors.deepNavy,
    ],
    stops: const [0.0, 0.5, 1.0],
  );

  /// Community join hero when the user is connected.
  static LinearGradient get waveActive => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color.lerp(AppColors.navySurface, AppColors.purpleAccent, 0.35)!,
      Color.lerp(AppColors.deepNavy, AppColors.purpleAccent, 0.16)!,
      AppColors.deepNavy,
    ],
    stops: const [0.0, 0.5, 1.0],
  );

  /// Spotlight / premium feature surface.
  static LinearGradient get spotlight => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color.lerp(AppColors.cardSurface, AppColors.cyanAccent, 0.08)!,
      AppColors.navySurface,
    ],
  );

  /// Soft aurora wash used behind section headers and empty states.
  static LinearGradient get aurora => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      AppColors.cyanAccent,
      AppColors.purpleAccent,
      AppColors.pinkAccent,
    ],
  );

  /// Warm spotlight accent for creator content.
  static const LinearGradient ember = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFFD58A), Color(0xFFF59E0B), Color(0xFFEA580C)],
  );
}

/// Elevation ladder. Level 1 sits on the page, level 3 floats above it.
class AppElevation {
  const AppElevation._();

  static const List<BoxShadow> level1 = [
    BoxShadow(
      color: Color(0x40000000),
      blurRadius: 14,
      spreadRadius: -4,
      offset: Offset(0, 6),
    ),
  ];

  static const List<BoxShadow> level2 = [
    BoxShadow(
      color: Color(0x66000000),
      blurRadius: 24,
      spreadRadius: -8,
      offset: Offset(0, 12),
    ),
  ];

  static const List<BoxShadow> level3 = [
    BoxShadow(
      color: Color(0x8C000000),
      blurRadius: 34,
      spreadRadius: -10,
      offset: Offset(0, 18),
    ),
  ];

  /// Level 2 shadow with a soft accent glow for focused surfaces.
  static List<BoxShadow> lift(Color accent, {double glow = 0.20}) => [
    BoxShadow(
      color: accent.withValues(alpha: glow),
      blurRadius: 28,
      spreadRadius: -8,
      offset: const Offset(0, 12),
    ),
    ...level2,
  ];
}

/// Reusable depth, lighting and border layers for glass surfaces.
class AppDepth {
  const AppDepth._();

  /// Soft ambient drop shadow with a restrained accent glow.
  static List<BoxShadow> glow(
    Color color, {
    double opacity = 0.16,
    double blur = 24,
    double offsetY = 10,
  }) {
    return [
      BoxShadow(
        color: color.withValues(alpha: opacity),
        blurRadius: blur,
        spreadRadius: -8,
        offset: Offset(0, offsetY),
      ),
      BoxShadow(
        color: Colors.black.withValues(alpha: 0.42),
        blurRadius: 22,
        spreadRadius: -4,
        offset: const Offset(0, 10),
      ),
    ];
  }

  static const List<BoxShadow> ambient = [
    BoxShadow(
      color: Color(0x59000000), // black 35%
      blurRadius: 20,
      spreadRadius: -4,
      offset: Offset(0, 8),
    ),
  ];

  /// Soft top-down light that gives glass panels a lit top edge.
  static const LinearGradient topSheen = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0x1AFFFFFF), Color(0x00FFFFFF)],
    stops: [0.0, 0.32],
  );

  /// 1px specular highlight line for the top edge of cards.
  static const LinearGradient topHighlightLine = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [Color(0x00FFFFFF), Color(0x52FFFFFF), Color(0x00FFFFFF)],
    stops: [0.0, 0.5, 1.0],
  );
}

/// Shared route transition: a short fade-through with a subtle scale and
/// lift, used for every pushed page. Honors the system reduce-motion flag.
class SquadPageTransitionsBuilder extends PageTransitionsBuilder {
  const SquadPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      return child;
    }
    final Animation<double> curved = CurvedAnimation(
      parent: animation,
      curve: AppMotion.emphasizedDecelerate,
      reverseCurve: AppMotion.emphasizedAccelerate,
    );
    // Outgoing page eases down a little as the new page arrives.
    final Animation<double> secondary = CurvedAnimation(
      parent: secondaryAnimation,
      curve: AppMotion.easeOut,
      reverseCurve: AppMotion.easeOut,
    );
    return FadeTransition(
      opacity: curved,
      child: ScaleTransition(
        scale: Tween<double>(begin: 0.985, end: 1.0).animate(curved),
        child: FadeTransition(
          opacity: Tween<double>(begin: 1.0, end: 0.85).animate(secondary),
          child: child,
        ),
      ),
    );
  }
}

/// The single My Squad dark theme.
class AppTheme {
  const AppTheme._();

  /// Edge-to-edge transparent system bars with light icons.
  static const SystemUiOverlayStyle systemOverlayStyle = SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    statusBarBrightness: Brightness.dark,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarDividerColor: Colors.transparent,
    systemNavigationBarIconBrightness: Brightness.light,
    systemStatusBarContrastEnforced: false,
    systemNavigationBarContrastEnforced: false,
  );

  static ThemeData get darkTheme {
    const TextTheme textTheme = AppTypeScale.textTheme;

    final TextStyle buttonTextStyle = textTheme.labelLarge!.copyWith(
      fontSize: 15,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.1,
    );

    final ColorScheme colorScheme = ColorScheme.dark(
      brightness: Brightness.dark,
      primary: AppColors.cyanAccent,
      onPrimary: AppColors.onAccent,
      secondary: AppColors.purpleAccent,
      onSecondary: Colors.white,
      tertiary: AppColors.tealAccent,
      onTertiary: AppColors.onAccent,
      error: AppColors.danger,
      onError: Colors.white,
      surface: AppColors.navySurface,
      onSurface: AppColors.textPrimary,
      surfaceContainerLowest: AppColors.bgDeep,
      surfaceContainerLow: AppColors.deepNavy,
      surfaceContainer: AppColors.navySurface,
      surfaceContainerHigh: AppColors.cardSurface,
      surfaceContainerHighest: AppColors.surfaceRaised,
      onSurfaceVariant: AppColors.textSecondary,
      outline: AppColors.borderLight,
      outlineVariant: AppColors.borderSubtle,
      shadow: Colors.black,
      scrim: Colors.black,
      inverseSurface: AppColors.textPrimary,
      onInverseSurface: AppColors.deepNavy,
      inversePrimary: AppColors.cyanDeep,
    );

    final InputDecorationTheme inputDecorationTheme = InputDecorationTheme(
      filled: true,
      fillColor: AppColors.navySurface.withValues(alpha: 0.82),
      hintStyle: textTheme.bodyMedium?.copyWith(
        color: AppColors.textMuted,
        fontSize: 14,
      ),
      labelStyle: textTheme.bodyMedium,
      prefixIconColor: AppColors.cyanAccent,
      suffixIconColor: AppColors.textSecondary,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: 15,
      ),
      border: OutlineInputBorder(
        borderRadius: AppRadii.chipRadius,
        borderSide: BorderSide(color: AppColors.borderSubtle, width: 1),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: AppRadii.chipRadius,
        borderSide: BorderSide(color: AppColors.borderSubtle, width: 1),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: AppRadii.chipRadius,
        borderSide: BorderSide(color: AppColors.cyanAccent, width: 1.5),
      ),
      errorBorder: const OutlineInputBorder(
        borderRadius: AppRadii.chipRadius,
        borderSide: BorderSide(color: AppColors.danger, width: 1),
      ),
      focusedErrorBorder: const OutlineInputBorder(
        borderRadius: AppRadii.chipRadius,
        borderSide: BorderSide(color: AppColors.danger, width: 1.5),
      ),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AppColors.deepNavy,
      canvasColor: AppColors.deepNavy,
      primaryColor: AppColors.cyanAccent,
      textTheme: textTheme,
      iconTheme: const IconThemeData(color: AppColors.textSecondary, size: 22),
      // No Material ink ripple: custom controls answer with a soft pressed
      // fill and the shared tactile squish instead.
      splashFactory: NoSplash.splashFactory,
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
      hoverColor: Colors.white.withValues(alpha: 0.04),
      focusColor: Colors.white.withValues(alpha: 0.06),
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        systemOverlayStyle: systemOverlayStyle,
        titleTextStyle: textTheme.titleLarge,
        iconTheme: const IconThemeData(color: AppColors.textPrimary, size: 22),
      ),
      cardTheme: CardThemeData(
        color: AppColors.cardSurface.withValues(alpha: 0.94),
        elevation: 0,
        shadowColor: Colors.black.withValues(alpha: 0.35),
        shape: const RoundedRectangleBorder(
          borderRadius: AppRadii.cardRadius,
          side: BorderSide(color: AppColors.glassBorder, width: 1),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.cyanAccent,
          foregroundColor: AppColors.onAccent,
          disabledBackgroundColor: AppColors.surfaceRaised,
          disabledForegroundColor: AppColors.textMuted,
          elevation: 0,
          shadowColor: Colors.transparent,
          minimumSize: const Size(64, 52),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xl,
            vertical: AppSpacing.md,
          ),
          shape: const RoundedRectangleBorder(
            borderRadius: AppRadii.buttonRadius,
          ),
          textStyle: buttonTextStyle,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.cyanAccent,
          foregroundColor: AppColors.onAccent,
          disabledBackgroundColor: AppColors.surfaceRaised,
          disabledForegroundColor: AppColors.textMuted,
          elevation: 0,
          minimumSize: const Size(64, 52),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xl,
            vertical: AppSpacing.md,
          ),
          shape: const RoundedRectangleBorder(
            borderRadius: AppRadii.buttonRadius,
          ),
          textStyle: buttonTextStyle,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.textPrimary,
          minimumSize: const Size(64, 52),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xl,
            vertical: AppSpacing.md,
          ),
          side: const BorderSide(color: AppColors.glassBorder, width: 1),
          shape: const RoundedRectangleBorder(
            borderRadius: AppRadii.buttonRadius,
          ),
          textStyle: buttonTextStyle,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style:
            TextButton.styleFrom(
              foregroundColor: AppColors.cyanAccent,
              minimumSize: const Size(48, 44),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              shape: const RoundedRectangleBorder(
                borderRadius: AppRadii.chipRadius,
              ),
              textStyle: textTheme.labelLarge?.copyWith(
                fontSize: 13,
                letterSpacing: 0.1,
              ),
            ).copyWith(
              overlayColor: WidgetStateProperty.resolveWith<Color?>(
                (Set<WidgetState> states) =>
                    states.contains(WidgetState.pressed)
                    ? Colors.white.withValues(alpha: 0.06)
                    : null,
              ),
            ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(44, 44)),
          tapTargetSize: MaterialTapTargetSize.padded,
          iconSize: const WidgetStatePropertyAll(20),
          foregroundColor: const WidgetStatePropertyAll(AppColors.textPrimary),
          shape: const WidgetStatePropertyAll<OutlinedBorder>(
            RoundedRectangleBorder(borderRadius: AppRadii.chipRadius),
          ),
          // Soft pressed fill instead of an ink ripple.
          overlayColor: WidgetStateProperty.resolveWith<Color?>(
            (Set<WidgetState> states) => states.contains(WidgetState.pressed)
                ? Colors.white.withValues(alpha: 0.08)
                : null,
          ),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: AppColors.surfaceRaised,
        surfaceTintColor: Colors.transparent,
        elevation: 6,
        shadowColor: Colors.black.withValues(alpha: 0.45),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.chip),
          side: const BorderSide(color: AppColors.glassBorder),
        ),
        textStyle: textTheme.bodyMedium?.copyWith(
          color: AppColors.textPrimary,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
      inputDecorationTheme: inputDecorationTheme,
      dividerTheme: DividerThemeData(
        color: Colors.white.withValues(alpha: 0.07),
        thickness: 1,
        space: 1,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: AppColors.cyanAccent,
        linearTrackColor: AppColors.borderSubtle,
        circularTrackColor: Colors.transparent,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.cardSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        insetPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
        shape: const RoundedRectangleBorder(borderRadius: AppRadii.sheetRadius),
        titleTextStyle: textTheme.headlineSmall,
        contentTextStyle: textTheme.bodyMedium,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.transparent,
        modalBackgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        modalElevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadii.sheet),
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.surfaceRaised,
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: AppColors.textPrimary,
          fontWeight: FontWeight.w600,
        ),
        actionTextColor: AppColors.cyanAccent,
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        shape: const RoundedRectangleBorder(
          borderRadius: AppRadii.cardSmallRadius,
          side: BorderSide(color: AppColors.glassBorder, width: 1),
        ),
        insetPadding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          0,
          AppSpacing.md,
          AppSpacing.md,
        ),
      ),
      // One transition behavior for every route on every platform.
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: SquadPageTransitionsBuilder(),
          TargetPlatform.iOS: SquadPageTransitionsBuilder(),
          TargetPlatform.macOS: SquadPageTransitionsBuilder(),
          TargetPlatform.windows: SquadPageTransitionsBuilder(),
          TargetPlatform.linux: SquadPageTransitionsBuilder(),
          TargetPlatform.fuchsia: SquadPageTransitionsBuilder(),
        },
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: AppColors.surfaceRaised,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.glassBorder, width: 1),
        ),
        textStyle: textTheme.bodySmall?.copyWith(color: AppColors.textPrimary),
        waitDuration: const Duration(milliseconds: 500),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: AppColors.cyanAccent,
        selectionColor: AppColors.cyanAccent.withValues(alpha: 0.3),
        selectionHandleColor: AppColors.cyanAccent,
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: Colors.transparent,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
        selectedItemColor: AppColors.cyanAccent,
        unselectedItemColor: AppColors.textMuted,
      ),
    );
  }
}
