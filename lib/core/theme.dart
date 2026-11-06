import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Brand palette: notebook paper and ink, with highlighter accents.
abstract final class AppColors {
  static const iris = Color(0xFF5B4BFF);
  static const irisDeep = Color(0xFF4638D9);
  static const irisLight = Color(0xFF7C6BFF);
  static const sun = Color(0xFFFFC542);
  static const coral = Color(0xFFFF6F7D);
  static const mint = Color(0xFF2EC4B6);
  static const mintContainer = Color(0xFFD3F5F1);
  static const onMintContainer = Color(0xFF00473F);
  static const ink = Color(0xFF1E1B3A);
  static const paper = Color(0xFFFFFBF5);
  static const danger = Color(0xFFB3261E);
  static const dangerBorder = Color(0xFFE8B4B0);
}

ThemeData buildAppTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: AppColors.iris).copyWith(
    primary: AppColors.iris,
    onPrimary: Colors.white,
    primaryContainer: const Color(0xFFE7E4FF),
    onPrimaryContainer: const Color(0xFF1A1266),
    secondary: AppColors.sun,
    onSecondary: AppColors.ink,
    secondaryContainer: const Color(0xFFFFEDB8),
    onSecondaryContainer: const Color(0xFF3D2E00),
    tertiary: AppColors.coral,
    onTertiary: Colors.white,
    tertiaryContainer: const Color(0xFFFFE1E4),
    onTertiaryContainer: const Color(0xFF5A0E18),
    surface: AppColors.paper,
    onSurface: AppColors.ink,
    onSurfaceVariant: const Color(0xFF6B6785),
    surfaceContainerLowest: Colors.white,
    outline: const Color(0xFFD9D4E4),
    outlineVariant: const Color(0xFFEDE8F2),
  );

  final base = ThemeData(colorScheme: scheme, useMaterial3: true);
  final t = base.textTheme;

  TextStyle? body(TextStyle? style) => GoogleFonts.dmSans(textStyle: style);

  TextStyle? display(TextStyle? style, double letterSpacing) => GoogleFonts.bricolageGrotesque(
        textStyle: style,
        fontWeight: FontWeight.w800,
        letterSpacing: letterSpacing,
      );

  final text = t.copyWith(
    displayLarge: body(t.displayLarge),
    displayMedium: display(t.displayMedium, -1.5),
    displaySmall: body(t.displaySmall),
    headlineLarge: body(t.headlineLarge),
    headlineMedium: display(t.headlineMedium, -0.8),
    headlineSmall: display(t.headlineSmall, -0.8),
    titleLarge: display(t.titleLarge, -0.5),
    titleMedium: body(t.titleMedium)?.copyWith(fontWeight: FontWeight.w700),
    titleSmall: body(t.titleSmall),
    bodyLarge: body(t.bodyLarge),
    bodyMedium: body(t.bodyMedium),
    bodySmall: body(t.bodySmall),
    labelLarge: body(t.labelLarge)?.copyWith(fontWeight: FontWeight.w700),
    labelMedium: body(t.labelMedium),
    labelSmall: body(t.labelSmall),
  );

  final fieldRadius = BorderRadius.circular(16);
  final buttonShape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(16));
  const buttonText = TextStyle(fontSize: 16, fontWeight: FontWeight.w700);

  return base.copyWith(
    textTheme: text,
    scaffoldBackgroundColor: AppColors.paper,
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      height: 76,
      indicatorColor: scheme.primaryContainer,
      indicatorShape: const StadiumBorder(),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontSize: 12,
          fontWeight: states.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
          color: states.contains(WidgetState.selected) ? AppColors.ink : scheme.onSurfaceVariant,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected) ? AppColors.irisDeep : scheme.onSurfaceVariant,
        ),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 8,
      shadowColor: Colors.black.withValues(alpha: 0.2),
      position: PopupMenuPosition.under,
      menuPadding: const EdgeInsets.symmetric(vertical: 6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      textStyle: text.bodyLarge?.copyWith(fontWeight: FontWeight.w600, color: AppColors.ink),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? scheme.primaryContainer : Colors.white,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? scheme.onPrimaryContainer : AppColors.ink,
        ),
        side: WidgetStateProperty.resolveWith(
          (states) => BorderSide(
            color: states.contains(WidgetState.selected) ? AppColors.iris : scheme.outline,
            width: states.contains(WidgetState.selected) ? 2 : 1,
          ),
        ),
        shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
        textStyle: const WidgetStatePropertyAll(TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: Colors.white,
      selectedColor: AppColors.ink,
      side: BorderSide(color: scheme.outline),
      shape: const StadiumBorder(),
      showCheckmark: false,
      labelStyle: TextStyle(
        fontWeight: FontWeight.w700,
        color: WidgetStateColor.resolveWith(
          (states) => states.contains(WidgetState.selected) ? Colors.white : AppColors.ink,
        ),
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.paper,
      foregroundColor: AppColors.ink,
      centerTitle: false,
      scrolledUnderElevation: 0,
      titleTextStyle: text.titleLarge?.copyWith(color: AppColors.ink),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: scheme.outlineVariant),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(minimumSize: const Size(64, 54), shape: buttonShape, textStyle: buttonText),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(minimumSize: const Size(64, 54), shape: buttonShape, textStyle: buttonText),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(textStyle: const TextStyle(fontWeight: FontWeight.w700)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      border: OutlineInputBorder(borderRadius: fieldRadius, borderSide: BorderSide(color: scheme.outline)),
      enabledBorder: OutlineInputBorder(borderRadius: fieldRadius, borderSide: BorderSide(color: scheme.outline)),
      focusedBorder: OutlineInputBorder(borderRadius: fieldRadius, borderSide: BorderSide(color: scheme.primary, width: 2)),
      errorBorder: OutlineInputBorder(borderRadius: fieldRadius, borderSide: BorderSide(color: scheme.error)),
      focusedErrorBorder: OutlineInputBorder(borderRadius: fieldRadius, borderSide: BorderSide(color: scheme.error, width: 2)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.ink,
      // The default action colour is hard to read on the dark ink background.
      actionTextColor: AppColors.sun,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
  );
}
