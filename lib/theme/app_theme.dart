import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppColors {
  AppColors._();

  // Light — "Addis Editorial" (Alabaster Stone + Architectural Obsidian + Coffee Bronze)
  static const Color lightBackground = Color(0xFFF7F5F2);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceSubtle = Color(0xFFEFEDE8);
  static const Color lightBorder = Color(0xFFE4E0D8);
  static const Color lightForeground = Color(0xFF141413);
  static const Color lightMuted = Color(0xFF57534E);
  static const Color lightPrimary = Color(0xFF141413);
  static const Color lightAccent = Color(0xFF9A5A2B);
  static const Color lightAccentTint = Color(0xFFF6EFE7);
  static const Color lightError = Color(0xFFB42318);
  static const Color lightErrorTint = Color(0xFFFEF3F2);

  // Dark — Warm Obsidian Charcoal + Ivory + Brushed Brass
  static const Color darkBackground = Color(0xFF0E0E0D);
  static const Color darkSurface = Color(0xFF171614);
  static const Color darkSurfaceSubtle = Color(0xFF22211E);
  static const Color darkBorder = Color(0xFF2C2A26);
  static const Color darkForeground = Color(0xFFF4F1EC);
  static const Color darkMuted = Color(0xFFA8A29E);
  static const Color darkPrimary = Color(0xFFF4F1EC);
  static const Color darkAccent = Color(0xFFD4955F);
  static const Color darkAccentTint = Color(0xFF2A2018);
  static const Color darkError = Color(0xFFF97066);
  static const Color darkErrorTint = Color(0xFF331817);

  // Star rating warm gold
  static const Color ratingStar = Color(0xFFC88A2E);

  // Strictly reserved for financial revenue/gains only
  static const Color financialPositive = Color(0xFF067647);

  // Neutral metallic stone/slate status badges
  static const Color badgeLightBg = Color(0xFFECE9E2);
  static const Color badgeLightFg = Color(0xFF3F3D38);
  static const Color badgeDarkBg = Color(0xFF252420);
  static const Color badgeDarkFg = Color(0xFFD6D3D1);

  static Color accentOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? darkAccent
          : lightAccent;

  static Color accentTintOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? darkAccentTint
          : lightAccentTint;
}

class AppTypography {
  AppTypography._();

  static String? get _displayFamily => GoogleFonts.playfairDisplay().fontFamily;
  static String? get _bodyFamily => GoogleFonts.dmSans().fontFamily;

  static TextStyle display(
    BuildContext context, {
    double size = 28,
    FontWeight weight = FontWeight.w700,
    Color? color,
    double height = 1.15,
    double letterSpacing = -0.5,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return TextStyle(
      fontFamily: _displayFamily,
      fontSize: size,
      fontWeight: weight,
      color: color ?? scheme.onSurface,
      height: height,
      letterSpacing: letterSpacing,
    );
  }

  static TextStyle numeric(
    BuildContext context, {
    double size = 24,
    FontWeight weight = FontWeight.w700,
    Color? color,
    double letterSpacing = -0.6,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return TextStyle(
      fontFamily: _bodyFamily,
      fontSize: size,
      fontWeight: weight,
      color: color ?? scheme.onSurface,
      letterSpacing: letterSpacing,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }
}

class AppTheme {
  AppTheme._();

  static ThemeData light() {
    const colorScheme = ColorScheme(
      brightness: Brightness.light,
      primary: AppColors.lightPrimary,
      onPrimary: Color(0xFFFAF9F6),
      primaryContainer: AppColors.lightAccentTint,
      onPrimaryContainer: AppColors.lightAccent,
      secondary: AppColors.lightAccent,
      onSecondary: Colors.white,
      secondaryContainer: AppColors.lightSurfaceSubtle,
      onSecondaryContainer: AppColors.lightForeground,
      error: AppColors.lightError,
      onError: Colors.white,
      errorContainer: AppColors.lightErrorTint,
      onErrorContainer: AppColors.lightError,
      surface: AppColors.lightSurface,
      onSurface: AppColors.lightForeground,
      surfaceContainerHighest: AppColors.lightSurfaceSubtle,
      onSurfaceVariant: AppColors.lightMuted,
      outline: AppColors.lightBorder,
      outlineVariant: Color(0xFFD6D1C7),
    );

    return _buildTheme(
      colorScheme: colorScheme,
      scaffoldBackground: AppColors.lightBackground,
      surfaceSubtle: AppColors.lightSurfaceSubtle,
      borderColor: AppColors.lightBorder,
      mutedText: AppColors.lightMuted,
    );
  }

  static ThemeData dark() {
    const colorScheme = ColorScheme(
      brightness: Brightness.dark,
      primary: AppColors.darkPrimary,
      onPrimary: Color(0xFF141413),
      primaryContainer: AppColors.darkAccentTint,
      onPrimaryContainer: AppColors.darkAccent,
      secondary: AppColors.darkAccent,
      onSecondary: Color(0xFF141413),
      secondaryContainer: AppColors.darkSurfaceSubtle,
      onSecondaryContainer: AppColors.darkForeground,
      error: AppColors.darkError,
      onError: Color(0xFF331817),
      errorContainer: AppColors.darkErrorTint,
      onErrorContainer: AppColors.darkError,
      surface: AppColors.darkSurface,
      onSurface: AppColors.darkForeground,
      surfaceContainerHighest: AppColors.darkSurfaceSubtle,
      onSurfaceVariant: AppColors.darkMuted,
      outline: AppColors.darkBorder,
      outlineVariant: Color(0xFF3A3732),
    );

    return _buildTheme(
      colorScheme: colorScheme,
      scaffoldBackground: AppColors.darkBackground,
      surfaceSubtle: AppColors.darkSurfaceSubtle,
      borderColor: AppColors.darkBorder,
      mutedText: AppColors.darkMuted,
    );
  }

  static ThemeData _buildTheme({
    required ColorScheme colorScheme,
    required Color scaffoldBackground,
    required Color surfaceSubtle,
    required Color borderColor,
    required Color mutedText,
  }) {
    final baseText = colorScheme.brightness == Brightness.dark
        ? ThemeData.dark().textTheme
        : ThemeData.light().textTheme;

    final bodyFamily = GoogleFonts.dmSans().fontFamily;
    final displayFamily = GoogleFonts.playfairDisplay().fontFamily;

    final textTheme = baseText
        .apply(
          fontFamily: bodyFamily,
          bodyColor: colorScheme.onSurface,
          displayColor: colorScheme.onSurface,
        )
        .copyWith(
          displayLarge: TextStyle(
            fontFamily: displayFamily,
            fontWeight: FontWeight.w700,
            letterSpacing: -1.0,
            color: colorScheme.onSurface,
          ),
          displayMedium: TextStyle(
            fontFamily: displayFamily,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.8,
            color: colorScheme.onSurface,
          ),
          displaySmall: TextStyle(
            fontFamily: displayFamily,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.6,
            color: colorScheme.onSurface,
          ),
          headlineMedium: TextStyle(
            fontFamily: displayFamily,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.4,
            color: colorScheme.onSurface,
          ),
        );

    final radius = BorderRadius.circular(12);

    return ThemeData(
      useMaterial3: true,
      brightness: colorScheme.brightness,
      colorScheme: colorScheme,
      fontFamily: bodyFamily,
      scaffoldBackgroundColor: scaffoldBackground,
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: colorScheme.surface,
        foregroundColor: colorScheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleMedium?.copyWith(
          fontFamily: bodyFamily,
          fontWeight: FontWeight.w700,
          fontSize: 17,
          letterSpacing: -0.2,
          color: colorScheme.onSurface,
        ),
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        color: colorScheme.surface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: borderColor, width: 1),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: borderColor,
        thickness: 1,
        space: 1,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: colorScheme.surface,
        selectedColor: colorScheme.primary,
        side: BorderSide(color: borderColor),
        labelStyle: TextStyle(
          fontFamily: bodyFamily,
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: colorScheme.onSurface,
        ),
        secondaryLabelStyle: TextStyle(
          fontFamily: bodyFamily,
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: colorScheme.onPrimary,
        ),
        checkmarkColor: colorScheme.onPrimary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceSubtle.withValues(
          alpha: colorScheme.brightness == Brightness.dark ? 0.72 : 0.65,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 15,
        ),
        labelStyle: textTheme.bodyMedium?.copyWith(
          color: mutedText,
          fontWeight: FontWeight.w500,
        ),
        floatingLabelStyle: textTheme.bodySmall?.copyWith(
          color: colorScheme.secondary,
          fontWeight: FontWeight.w700,
        ),
        hintStyle: textTheme.bodyMedium?.copyWith(
          color: mutedText.withValues(alpha: 0.75),
        ),
        border: OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: borderColor, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: borderColor, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: colorScheme.primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: colorScheme.error, width: 1.2),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: colorScheme.error, width: 1.5),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: colorScheme.primary,
          foregroundColor: colorScheme.onPrimary,
          elevation: 0,
          minimumSize: const Size(64, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
          shape: RoundedRectangleBorder(borderRadius: radius),
          textStyle: textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w700,
            fontSize: 14.5,
            letterSpacing: -0.1,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: colorScheme.onSurface,
          backgroundColor: colorScheme.surface,
          minimumSize: const Size(64, 48),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          side: BorderSide(color: borderColor, width: 1.1),
          shape: RoundedRectangleBorder(borderRadius: radius),
          textStyle: textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w600,
            fontSize: 14.5,
            letterSpacing: -0.1,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: colorScheme.secondary,
          textStyle: textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w700,
            fontSize: 14,
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colorScheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: borderColor, width: 1),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colorScheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: colorScheme.surface,
        elevation: 0,
        indicatorColor: colorScheme.primaryContainer,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontFamily: bodyFamily,
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? colorScheme.onSurface : mutedText,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 22,
            color: selected ? colorScheme.secondary : mutedText,
          );
        }),
      ),
    );
  }
}
