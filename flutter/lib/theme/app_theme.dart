import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'app_colors.dart';

class AppTheme {
  AppTheme._();

  static ThemeData get darkTheme {
    return ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: AppColors.neutral0,
      canvasColor: AppColors.neutral1,
      cardColor: AppColors.neutral2,
      dividerColor: AppColors.neutral3,
      textTheme: GoogleFonts.googleSansTextTheme(
        ThemeData.dark().textTheme,
      ),
      colorScheme: const ColorScheme.dark(
        primary: AppColors.primaryBase,
        secondary: AppColors.primaryAccent,
        surface: AppColors.neutral2,
        error: AppColors.errorBase,
        onPrimary: AppColors.neutral13,
        onSecondary: AppColors.neutral13,
        onSurface: AppColors.neutral12,
        onError: AppColors.neutral13,
      ),
      scrollbarTheme: ScrollbarThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.hovered)) {
            return AppColors.neutral4;
          }
          return AppColors.neutral3;
        }),
        trackColor: WidgetStateProperty.all(AppColors.neutral1),
        radius: const Radius.circular(4),
        thickness: WidgetStateProperty.all(4),
      ),
    );
  }
}
