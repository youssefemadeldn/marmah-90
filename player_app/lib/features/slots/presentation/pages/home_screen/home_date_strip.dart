import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../core/constants/spacing_constants.dart';
import '../../../../../core/helpers/format_helper.dart';
import '../../../../../core/keys.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_text_styles.dart';
import '../../../domain/entities/pitch_calendar.dart';

class HomeDateStrip extends StatelessWidget {
  final List<DayAvailability> days;
  final DateTime selected;
  final ValueChanged<DateTime> onSelect;
  const HomeDateStrip({super.key, required this.days, required this.selected, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 84.h,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsetsDirectional.symmetric(horizontal: AppSpacing.s16),
        itemCount: days.length,
        separatorBuilder: (_, _) => SizedBox(width: AppSpacing.s8),
        itemBuilder: (_, i) {
          final day = days[i];
          final isSelected = day.date == selected;
          final enabled = day.availableCount > 0 || isSelected;
          return GestureDetector(
            key: HomeKeys.dayTab(day.date),
            onTap: () => onSelect(day.date),
            child: Opacity(
              opacity: enabled ? 1 : 0.5,
              child: Container(
                width: 60.w,
                decoration: BoxDecoration(
                  color: isSelected ? AppColors.primary : AppColors.cardBackground,
                  borderRadius: BorderRadius.circular(16.r),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      FormatHelper.weekday(day.date),
                      style: AppTextStyles.labelSmall.copyWith(color: isSelected ? AppColors.onPrimary : AppColors.textSecondary),
                    ),
                    Text(
                      FormatHelper.dayNumber(day.date),
                      style: AppTextStyles.titleLarge.copyWith(color: isSelected ? AppColors.onPrimary : AppColors.textPrimary),
                    ),
                    Text(
                      '${day.availableCount}',
                      style: AppTextStyles.labelSmall.copyWith(color: isSelected ? AppColors.onPrimary : AppColors.primary),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
