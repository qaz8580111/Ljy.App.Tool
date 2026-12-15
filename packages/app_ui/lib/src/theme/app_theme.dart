import 'package:material_ui/material_ui.dart';

/// 全局主题：以 iOS 视觉为准，Material 3 负责组件能力。
abstract final class AppTheme {
  static const Color seed = Color(0xFF2F6BFF);
  static const Color pageBackground = Color(0xFFF4F5F7);

  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: Brightness.light,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: pageBackground,
      splashFactory: NoSplash.splashFactory,
      dividerTheme: const DividerThemeData(
        color: Color(0x14000000),
        thickness: 0.5,
        space: 0.5,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: pageBackground,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          color: Color(0xFF111114),
          fontSize: 17,
          fontWeight: FontWeight.w600,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      textTheme: const TextTheme(
        headlineSmall: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w700,
          color: Color(0xFF111114),
        ),
        titleMedium: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: Color(0xFF111114),
        ),
        bodyMedium: TextStyle(
          fontSize: 15,
          height: 1.45,
          color: Color(0xFF3A3A40),
        ),
        bodySmall: TextStyle(
          fontSize: 13,
          height: 1.4,
          color: Color(0xFF8A8A91),
        ),
      ),
    );
  }
}
