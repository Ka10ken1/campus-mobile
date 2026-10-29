import 'package:flutter/material.dart';

/// Brand palette: notebook paper and ink, with highlighter accents.
abstract final class AppColors {
  static const iris = Color(0xFF5B4BFF);
  static const irisLight = Color(0xFF7C6BFF);
  static const sun = Color(0xFFFFC542);
  static const coral = Color(0xFFFF6F7D);
  static const mint = Color(0xFF2EC4B6);
  static const mintContainer = Color(0xFFD3F5F1);
  static const onMintContainer = Color(0xFF00473F);
  static const ink = Color(0xFF1E1B3A);
  static const paper = Color(0xFFFFFBF5);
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
  final text = base.textTheme.copyWith(
    displayMedium: base.textTheme.displayMedium?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -1),
    headlineMedium: base.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.5),
    headlineSmall: base.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.5),
    titleLarge: base.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
    titleMedium: base.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
    labelLarge: base.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
  );

  final fieldRadius = BorderRadius.circular(16);
  final buttonShape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(16));
  const buttonText = TextStyle(fontSize: 16, fontWeight: FontWeight.w700);

  return base.copyWith(
    textTheme: text,
    scaffoldBackgroundColor: AppColors.paper,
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
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
  );
}
