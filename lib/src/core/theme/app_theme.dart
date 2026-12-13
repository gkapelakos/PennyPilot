import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTheme {
  static const Color seedColor = Color(0xFF0F766E);
  static const Color secondaryColor = Color(0xFF84CC16);
  static const Color neutralAmount = Color(0xFF1F2937);
  static const Color neutralAmountLight = Color(0xFF475569);
  static const Color accentBlue = Color(0xFF0EA5E9);
  static const Color accentAmber = Color(0xFFF59E0B);

  static ThemeData lightTheme(ColorScheme? dynamicColorScheme) {
    final scheme = (dynamicColorScheme ??
            ColorScheme.fromSeed(seedColor: seedColor, brightness: Brightness.light))
        .copyWith(
      surface: const Color(0xFFF7F8FA),
      surfaceContainerLowest: Colors.white,
      surfaceContainerLow: const Color(0xFFFFFFFF),
      surfaceContainer: const Color(0xFFF0F3F5),
      surfaceContainerHigh: const Color(0xFFE9EEF0),
      surfaceContainerHighest: const Color(0xFFE3E9EB),
    );
    return _buildTheme(scheme, Brightness.light);
  }

  static ThemeData darkTheme(ColorScheme? dynamicColorScheme, {bool isOled = false}) {
    var scheme = dynamicColorScheme ??
        ColorScheme.fromSeed(seedColor: seedColor, brightness: Brightness.dark);
    scheme = scheme.copyWith(
      surface: isOled ? Colors.black : const Color(0xFF101719),
      surfaceContainerLowest: isOled ? Colors.black : const Color(0xFF101719),
      surfaceContainerLow: isOled ? const Color(0xFF080B0C) : const Color(0xFF172124),
      surfaceContainer: isOled ? const Color(0xFF0D1112) : const Color(0xFF1B292C),
      surfaceContainerHigh: isOled ? const Color(0xFF121718) : const Color(0xFF223236),
      surfaceContainerHighest: isOled ? const Color(0xFF181F20) : const Color(0xFF293B3F),
    );
    return _buildTheme(scheme, Brightness.dark, isOled: isOled);
  }

  static ThemeData _buildTheme(ColorScheme scheme, Brightness brightness, {bool isOled = false}) {
    final dark = brightness == Brightness.dark;
    final outline = scheme.outlineVariant.withValues(alpha: dark ? 0.30 : 0.55);
    final textTheme = GoogleFonts.outfitTextTheme(
      dark ? ThemeData.dark().textTheme : ThemeData.light().textTheme,
    ).apply(
      bodyColor: scheme.onSurface,
      displayColor: scheme.onSurface,
    ).copyWith(
      displayLarge: GoogleFonts.outfit(fontSize: 46, fontWeight: FontWeight.w600, letterSpacing: -1.8, height: 1.08, color: scheme.onSurface),
      displayMedium: GoogleFonts.outfit(fontSize: 38, fontWeight: FontWeight.w600, letterSpacing: -1.4, height: 1.12, color: scheme.onSurface),
      displaySmall: GoogleFonts.outfit(fontSize: 30, fontWeight: FontWeight.w600, letterSpacing: -1.0, height: 1.18, color: scheme.onSurface),
      headlineLarge: GoogleFonts.outfit(fontSize: 28, fontWeight: FontWeight.w600, letterSpacing: -0.8, color: scheme.onSurface),
      headlineMedium: GoogleFonts.outfit(fontSize: 24, fontWeight: FontWeight.w600, letterSpacing: -0.5, color: scheme.onSurface),
      headlineSmall: GoogleFonts.outfit(fontSize: 21, fontWeight: FontWeight.w600, letterSpacing: -0.35, color: scheme.onSurface),
      titleLarge: GoogleFonts.outfit(fontSize: 19, fontWeight: FontWeight.w600, letterSpacing: -0.25, color: scheme.onSurface),
      titleMedium: GoogleFonts.outfit(fontSize: 15, fontWeight: FontWeight.w600, color: scheme.onSurface),
      titleSmall: GoogleFonts.outfit(fontSize: 13, fontWeight: FontWeight.w600, color: scheme.onSurface),
      bodyLarge: GoogleFonts.outfit(fontSize: 15, height: 1.45, color: scheme.onSurface),
      bodyMedium: GoogleFonts.outfit(fontSize: 14, height: 1.4, color: scheme.onSurface),
      bodySmall: GoogleFonts.outfit(fontSize: 12, height: 1.35, color: scheme.onSurfaceVariant),
      labelLarge: GoogleFonts.outfit(fontSize: 13, fontWeight: FontWeight.w600, letterSpacing: 0.15, color: scheme.onSurface),
      labelMedium: GoogleFonts.outfit(fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: 0.35, color: scheme.onSurface),
      labelSmall: GoogleFonts.outfit(fontSize: 10, fontWeight: FontWeight.w600, letterSpacing: 0.55, color: scheme.onSurfaceVariant),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      textTheme: textTheme,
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
        titleTextStyle: textTheme.titleLarge,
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
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainer,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: scheme.primary, width: 1.5)),
        errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: scheme.error)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        backgroundColor: scheme.surfaceContainer,
        selectedColor: scheme.secondaryContainer,
        labelStyle: TextStyle(color: scheme.onSurface, fontSize: 12, fontWeight: FontWeight.w600),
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
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
        backgroundColor: scheme.surfaceContainerLow,
        elevation: 0,
        showDragHandle: true,
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 68,
        elevation: 0,
        backgroundColor: scheme.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        indicatorColor: scheme.secondaryContainer,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
          fontSize: 10,
          fontWeight: states.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
          color: states.contains(WidgetState.selected) ? scheme.onSecondaryContainer : scheme.onSurfaceVariant,
        )),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: scheme.surfaceContainerLow,
        indicatorColor: scheme.secondaryContainer,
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
        style: IconButton.styleFrom(minimumSize: const Size(44, 44), padding: const EdgeInsets.all(10)),
      ),
      dividerTheme: DividerThemeData(color: outline, thickness: 0.7, space: 1),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) => states.contains(WidgetState.selected) ? scheme.onPrimary : scheme.outline),
        trackColor: WidgetStateProperty.resolveWith((states) => states.contains(WidgetState.selected) ? scheme.primary : scheme.surfaceContainerHighest),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }

  static TextStyle monospaceAmount(BuildContext context, {double? fontSize, FontWeight? fontWeight, Color? color}) {
    final theme = Theme.of(context);
    return GoogleFonts.robotoMono(
      fontSize: fontSize ?? 17,
      fontWeight: fontWeight ?? FontWeight.w600,
      color: color ?? theme.colorScheme.onSurface,
      letterSpacing: -0.4,
    );
  }

  static Color getConfidenceColor(BuildContext context, String confidence) {
    final scheme = Theme.of(context).colorScheme;
    switch (confidence.toLowerCase()) {
      case 'high': return scheme.primary;
      case 'medium': return accentAmber;
      case 'low': return scheme.outline;
      default: return scheme.onSurfaceVariant;
    }
  }

  static Color getLifecycleColor(BuildContext context, String state) {
    final scheme = Theme.of(context).colorScheme;
    switch (state.toLowerCase()) {
      case 'active': return accentBlue;
      case 'trial': return scheme.tertiary;
      case 'paused': return accentAmber;
      case 'ended':
      case 'cancelled': return scheme.outline;
      default: return scheme.onSurfaceVariant;
    }
  }
}
