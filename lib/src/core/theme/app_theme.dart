import 'package:flutter/material.dart';

class AppTheme {
  static const Color seedColor = Color(0xFF006545);
  static const Color secondaryColor = Color(0xFF84CC16);
  static const Color neutralAmount = Color(0xFF1F2937);
  static const Color neutralAmountLight = Color(0xFF475569);
  static const Color accentBlue = Color(0xFF0EA5E9);
  static const Color accentAmber = Color(0xFFF59E0B);

  static ThemeData lightTheme(ColorScheme? dynamicColorScheme) {
    final scheme =
        dynamicColorScheme ?? ColorScheme.fromSeed(seedColor: seedColor);
    return _buildTheme(scheme, Brightness.light);
  }

  static ThemeData darkTheme(ColorScheme? dynamicColorScheme,
      {bool isOled = false}) {
    var scheme = dynamicColorScheme ??
        ColorScheme.fromSeed(seedColor: seedColor, brightness: Brightness.dark);
    if (isOled) {
      scheme = scheme.copyWith(
        surface: Colors.black,
        surfaceContainerLowest: Colors.black,
        surfaceContainerLow: const Color(0xFF090909),
        surfaceContainer: const Color(0xFF111111),
        surfaceContainerHigh: const Color(0xFF181818),
        surfaceContainerHighest: const Color(0xFF222222),
      );
    }
    return _buildTheme(scheme, Brightness.dark);
  }

  static ThemeData _buildTheme(ColorScheme scheme, Brightness brightness) {
    final dark = brightness == Brightness.dark;
    scheme = scheme.copyWith(
      primary: dark ? const Color(0xFFA8EDC7) : seedColor,
      onPrimary: dark ? const Color(0xFF073429) : Colors.white,
      primaryContainer:
          dark ? const Color(0xFF144838) : const Color(0xFFD8F2E5),
      onPrimaryContainer:
          dark ? const Color(0xFFB7F6D0) : const Color(0xFF074732),
      surface: dark ? scheme.surface : const Color(0xFFF9F9F4),
      surfaceContainerLow: dark ? scheme.surfaceContainerLow : Colors.white,
      surfaceContainer:
          dark ? scheme.surfaceContainer : const Color(0xFFEDEFE9),
      onSurface: dark ? scheme.onSurface : const Color(0xFF132D28),
      onSurfaceVariant:
          dark ? scheme.onSurfaceVariant : const Color(0xFF536760),
    );
    final outline = scheme.outlineVariant.withValues(alpha: dark ? 0.30 : 0.55);
    final textTheme = ThemeData(
            colorScheme: scheme, fontFamily: 'DM Sans', useMaterial3: true)
        .textTheme;
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      fontFamily: 'DM Sans',
      textTheme: textTheme.copyWith(
        titleLarge: textTheme.titleLarge
            ?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -.7),
        titleMedium: textTheme.titleMedium
            ?.copyWith(fontWeight: FontWeight.w600, letterSpacing: -.25),
        headlineSmall: textTheme.headlineSmall
            ?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -.8),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {TargetPlatform.android: FadeUpwardsPageTransitionsBuilder()},
      ),
      appBarTheme: AppBarTheme(
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: textTheme.headlineSmall?.copyWith(
            fontSize: 23,
            color: scheme.onSurface,
            fontWeight: FontWeight.w700,
            letterSpacing: -.9),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: scheme.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: outline, width: 0.7),
        ),
        clipBehavior: Clip.antiAlias,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainer,
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: scheme.primary, width: 1.5)),
        errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: scheme.error)),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        backgroundColor: scheme.surfaceContainer,
        selectedColor: scheme.secondaryContainer,
        labelStyle: TextStyle(
            fontFamily: 'DM Sans',
            color: scheme.onSurface,
            fontSize: 12,
            fontWeight: FontWeight.w600),
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      ),
      listTileTheme: ListTileThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
      ),
      dialogTheme: DialogThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        elevation: 0,
        backgroundColor: scheme.surfaceContainerLow,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
        backgroundColor: scheme.surfaceContainerLow,
        elevation: 0,
        showDragHandle: true,
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 72,
        elevation: 0,
        backgroundColor: scheme.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        indicatorColor: scheme.primaryContainer,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
              fontFamily: 'DM Sans',
              fontSize: 12,
              fontWeight: states.contains(WidgetState.selected)
                  ? FontWeight.w700
                  : FontWeight.w500,
              color: states.contains(WidgetState.selected)
                  ? scheme.onPrimaryContainer
                  : scheme.onSurfaceVariant,
            )),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: scheme.surfaceContainerLow,
        indicatorColor: scheme.primaryContainer,
        selectedIconTheme: IconThemeData(color: scheme.onSecondaryContainer),
        unselectedIconTheme: IconThemeData(color: scheme.onSurfaceVariant),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        elevation: 2,
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(17)),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
            minimumSize: const Size(48, 48), padding: const EdgeInsets.all(10)),
      ),
      dividerTheme: DividerThemeData(color: outline, thickness: 0.7, space: 1),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected)
                ? scheme.onPrimary
                : scheme.outline),
        trackColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected)
                ? scheme.primary
                : scheme.surfaceContainerHighest),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }

  static TextStyle monospaceAmount(BuildContext context,
      {double? fontSize, FontWeight? fontWeight, Color? color}) {
    final theme = Theme.of(context);
    return TextStyle(
      fontFeatures: const [FontFeature.tabularFigures()],
      fontSize: fontSize ?? 17,
      fontWeight: fontWeight ?? FontWeight.w600,
      color: color ?? theme.colorScheme.onSurface,
      letterSpacing: -0.4,
    );
  }

  static Color getConfidenceColor(BuildContext context, String confidence) {
    final scheme = Theme.of(context).colorScheme;
    switch (confidence.toLowerCase()) {
      case 'high':
        return scheme.primary;
      case 'medium':
        return accentAmber;
      case 'low':
        return scheme.outline;
      default:
        return scheme.onSurfaceVariant;
    }
  }

  static Color getLifecycleColor(BuildContext context, String state) {
    final scheme = Theme.of(context).colorScheme;
    switch (state.toLowerCase()) {
      case 'active':
        return accentBlue;
      case 'trial':
        return scheme.tertiary;
      case 'paused':
        return accentAmber;
      case 'ended':
      case 'cancelled':
        return scheme.outline;
      default:
        return scheme.onSurfaceVariant;
    }
  }
}
