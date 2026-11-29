import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../core/constants/spacing_constants.dart';
import '../../../../../core/helpers/format_helper.dart';
import '../../../../../core/theme/app_text_styles.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class ScheduleDateBar extends StatelessWidget {
  final DateTime date;
  final ValueChanged<DateTime> onChanged;
  const ScheduleDateBar({super.key, required this.date, required this.onChanged});

  Future<void> _pick(BuildContext context) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: date,
      firstDate: DateTime(2024),
      lastDate: DateTime(2100),
    );
    if (picked != null) onChanged(DateTime(picked.year, picked.month, picked.day));
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsetsDirectional.symmetric(horizontal: AppSpacing.s8, vertical: AppSpacing.v8),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(LucideIcons.chevronLeftDir),
            style: IconButton.styleFrom(iconSize: 28.w),
            onPressed: () => onChanged(date.subtract(const Duration(days: 1))),
          ),
          Expanded(
            child: TextButton(
              onPressed: () => _pick(context),
              child: Text(FormatHelper.fullDate(date), style: AppTextStyles.titleMedium),
            ),
          ),
          IconButton(
            icon: const Icon(LucideIcons.chevronRightDir),
            style: IconButton.styleFrom(iconSize: 28.w),
            onPressed: () => onChanged(date.add(const Duration(days: 1))),
          ),
        ],
      ),
    );
  }
}
