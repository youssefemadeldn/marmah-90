import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

class BottomSheetHelper {
  const BottomSheetHelper._();

  static Future<T?> showAppBottomSheet<T>(
    BuildContext context,
    Widget child, {
    bool isScrollable = true,
    double? maxHeight,
  }) {
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: isScrollable,
      constraints: maxHeight == null ? null : BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * maxHeight),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  margin: EdgeInsets.symmetric(vertical: 12.h),
                  width: 40.w,
                  height: 4.h,
                  decoration: BoxDecoration(color: AppColors.divider, borderRadius: BorderRadius.circular(2.r)),
                ),
                child,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
