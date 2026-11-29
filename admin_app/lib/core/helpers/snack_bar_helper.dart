import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:injectable/injectable.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

@lazySingleton
class SnackBarHelper {
  final GlobalKey<NavigatorState> _navigatorKey;
  SnackBarHelper(this._navigatorKey);

  void showSuccess(String message) => _show(message, AppColors.primaryDark, Icons.check_circle_outline);
  void showError(String message) => _show(message, const Color(0xFFB91C1C), Icons.error_outline);
  void showInfo(String message) => _show(message, AppColors.cardBackground, Icons.info_outline);
  void showWarning(String message) => _show(message, const Color(0xFFB45309), Icons.warning_amber_rounded);

  void _show(String message, Color color, IconData icon) {
    final context = _navigatorKey.currentContext;
    if (context == null) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          backgroundColor: color,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
          margin: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
          content: Row(
            children: [
              Icon(icon, color: AppColors.textPrimary, size: 20.w),
              SizedBox(width: 12.w),
              Expanded(child: Text(message, style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textPrimary))),
            ],
          ),
        ),
      );
  }
}
