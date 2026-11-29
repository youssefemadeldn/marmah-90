import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_font_weight.dart';

class AppTextStyles {
  const AppTextStyles._();

  static TextStyle _base(double size, FontWeight weight, Color color) =>
      GoogleFonts.cairo(fontSize: size.sp, fontWeight: weight, color: color, height: 1.3);

  static TextStyle get displayLarge => _base(48, AppFontWeight.extraBold, AppColors.textPrimary);
  static TextStyle get displayMedium => _base(36, AppFontWeight.bold, AppColors.textPrimary);
  static TextStyle get headlineLarge => _base(28, AppFontWeight.bold, AppColors.textPrimary);
  static TextStyle get headlineMedium => _base(24, AppFontWeight.bold, AppColors.textPrimary);
  static TextStyle get headlineSmall => _base(20, AppFontWeight.semiBold, AppColors.textPrimary);
  static TextStyle get titleLarge => _base(18, AppFontWeight.semiBold, AppColors.textPrimary);
  static TextStyle get titleMedium => _base(16, AppFontWeight.semiBold, AppColors.textPrimary);
  static TextStyle get bodyLarge => _base(16, AppFontWeight.regular, AppColors.textPrimary);
  static TextStyle get bodyMedium => _base(14, AppFontWeight.regular, AppColors.textSecondary);
  static TextStyle get bodySmall => _base(12, AppFontWeight.regular, AppColors.textSecondary);
  static TextStyle get labelLarge => _base(14, AppFontWeight.semiBold, AppColors.textPrimary);
  static TextStyle get labelSmall => _base(11, AppFontWeight.medium, AppColors.textSecondary);
}
