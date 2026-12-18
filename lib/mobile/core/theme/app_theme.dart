import 'package:material_ui/material_ui.dart';

import 'palettes.dart';
import '/mobile/core/theme/colors.dart';

class AppTheme {
  static const double cardRadius = 20;
  static const double buttonRadius = 16;
  static const EdgeInsets defaultPadding = EdgeInsets.all(20);
  static const EdgeInsets cardPadding = EdgeInsets.all(18);

  static final Map<String, ThemeData> _themeCache = {};

  static ThemeData light(AppPaletteOption option) => _themeCache.putIfAbsent(
    '${option.id}-light',
    () => _buildTheme(option.light, Brightness.light),
  );

  static ThemeData dark(AppPaletteOption option) => _themeCache.putIfAbsent(
    '${option.id}-dark',
    () => _buildTheme(option.dark, Brightness.dark),
  );

  static ThemeData _buildTheme(AppPalette palette, Brightness brightness) {
    final colorScheme =
        ColorScheme.fromSeed(
          seedColor: palette.primary,
          brightness: brightness,
          surface: palette.surface,
          error: palette.error,
        ).copyWith(
          primary: palette.primary,
          onPrimary: brightness == Brightness.light
              ? Colors.white
              : palette.background,
        );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: palette.background,
      extensions: [palette],
      fontFamily: 'Roboto',
      appBarTheme: AppBarTheme(
        backgroundColor: palette.background,
        foregroundColor: palette.textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: palette.textPrimary,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          fontFamily: 'Roboto',
        ),
      ),
      cardTheme: CardThemeData(
        color: palette.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(cardRadius),
          side: BorderSide(color: palette.border),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 17,
        ),
        labelStyle: TextStyle(color: palette.textSecondary),
        prefixIconColor: palette.textSecondary,
        suffixIconColor: palette.textSecondary,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(buttonRadius),
          borderSide: BorderSide(color: palette.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(buttonRadius),
          borderSide: BorderSide(color: palette.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(buttonRadius),
          borderSide: BorderSide(color: palette.primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(buttonRadius),
          borderSide: BorderSide(color: palette.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(buttonRadius),
          borderSide: BorderSide(color: palette.error, width: 1.5),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: palette.primary,
          foregroundColor: colorScheme.onPrimary,
          disabledBackgroundColor: palette.border,
          disabledForegroundColor: palette.textSecondary,
          elevation: 0,
          minimumSize: const Size(48, 52),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(buttonRadius),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: palette.primary,
          side: BorderSide(color: palette.border),
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(buttonRadius),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: palette.primary),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: palette.surface,
        selectedColor: palette.primarySoft,
        checkmarkColor: palette.primary,
        side: BorderSide(color: palette.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        labelStyle: TextStyle(color: palette.textSecondary),
      ),
      dividerTheme: DividerThemeData(color: palette.border),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: palette.textPrimary,
        contentTextStyle: TextStyle(color: palette.surface),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: palette.primary,
        linearTrackColor: palette.primarySoft,
      ),
    );
  }

  static BoxDecoration cardDecoration(BuildContext context) {
    return BoxDecoration(
      color: context.palette.surface,
      borderRadius: BorderRadius.circular(cardRadius),
      border: Border.all(color: context.palette.border),
    );
  }

  static TextStyle headingStyle(BuildContext context) {
    return TextStyle(
      color: context.palette.textPrimary,
      fontSize: 20,
      fontWeight: FontWeight.w700,
    );
  }

  static TextStyle bodyStyle(BuildContext context) {
    return TextStyle(color: context.palette.textSecondary, fontSize: 14);
  }

  static TextStyle titleStyle(BuildContext context) {
    return TextStyle(
      color: context.palette.textPrimary,
      fontSize: 24,
      fontWeight: FontWeight.w700,
    );
  }
}
