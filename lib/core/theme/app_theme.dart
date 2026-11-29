import 'package:flutter/material.dart';
import '../../l10n/app_localizations.dart';

/// Centralized Theme and Color Palette for SetlistPad
abstract final class AppTheme {
  // Brand / Seed Colors
  static const Color primaryColor = Color(0xFFBC9AFF);
  static const Color secondaryColor = Color(0xFFCDB8FF);
  static const Color backgroundColor = Color(0xFF100E14);
  static const Color surfaceColor = Color(0xFF1B1822);
  static const Color cardColor = Color(0xFF221E2A);
  static const Color hairline = Color(0xFF41394E);

  // Status & Semantic Colors
  static const Color textPrimary = Color(0xFFF5F1FB);
  static const Color textSecondary = Color(0xFFB9AECA);
  static const Color accentIcon = Color(0xFF9D65FF);
  static const Color errorColor = Color(0xFFCF6679);
  static const Color successColor = Color(0xFF4CAF50);

  /// Dark theme configuration
  static ThemeData get darkTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: backgroundColor,
      colorScheme: const ColorScheme.dark(
        primary: primaryColor,
        secondary: secondaryColor,
        surface: surfaceColor,
        onPrimary: Color(0xFF25143E),
        primaryContainer: Color(0xFF41305C),
        onPrimaryContainer: Color(0xFFEADBFF),
        outline: Color(0xFF887B98),
        outlineVariant: hairline,
        onSurface: textPrimary,
        onSurfaceVariant: textSecondary,
        error: errorColor,
        onError: Colors.black,
        inversePrimary: primaryColor,
      ),
      dividerColor: hairline,
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: backgroundColor,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 70,
        backgroundColor: surfaceColor,
        indicatorColor: const Color(0xFF41305C),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? primaryColor
                : textSecondary,
            size: 22,
          ),
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: cardColor,
        contentTextStyle: TextStyle(color: textPrimary),
        actionTextColor: secondaryColor,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: surfaceColor,
        foregroundColor: textPrimary,
        elevation: 0,
        centerTitle: true,
      ),
      cardTheme: const CardThemeData(color: cardColor, elevation: 2),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: primaryColor,
        foregroundColor: Color(0xFF25143E),
      ),
    );
  }
}

/// Convenience extensions for accessing Theme and Localizations from BuildContext
extension BuildContextThemeX on BuildContext {
  ThemeData get theme => Theme.of(this);
  ColorScheme get colorScheme => Theme.of(this).colorScheme;
  AppLocalizations get l10n => AppLocalizations.of(this)!;
}
