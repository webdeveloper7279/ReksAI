import 'package:material_ui/material_ui.dart';

/// Ilova ranglari (TZ bo'yicha).
abstract final class AppColors {
  static const bg = Color(0xFF0A1430);
  static const bgDeep = Color(0xFF070E24);
  static const surface = Color(0xFF111E42);
  static const surfaceHigh = Color(0xFF172750);
  static const border = Color(0xFF243663);
  static const cyan = Color(0xFF22D3EE);
  static const violet = Color(0xFFE255F0);
  static const text = Color(0xFFF2F5FF);
  static const muted = Color(0xFF93A2C9);
  static const green = Color(0xFF34D399);
  static const yellow = Color(0xFFFACC15);
  static const orange = Color(0xFFFB923C);
  static const red = Color(0xFFF87171);

  static const brand = LinearGradient(
    colors: [cyan, violet],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

ThemeData buildTheme() {
  final base = ThemeData(
    brightness: Brightness.dark,
    useMaterial3: true,
    fontFamily: 'Inter',
    scaffoldBackgroundColor: AppColors.bg,
    colorScheme: const ColorScheme.dark(
      primary: AppColors.cyan,
      secondary: AppColors.violet,
      surface: AppColors.surface,
      onSurface: AppColors.text,
      error: AppColors.red,
    ),
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(bodyColor: AppColors.text, displayColor: AppColors.text),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: AppColors.surfaceHigh,
      contentTextStyle: TextStyle(color: AppColors.text, fontFamily: 'Inter'),
      behavior: SnackBarBehavior.floating,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.bgDeep,
      hintStyle: const TextStyle(color: AppColors.muted),
      contentPadding: const EdgeInsets.all(18),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.cyan, width: 1.4),
      ),
    ),
  );
}
