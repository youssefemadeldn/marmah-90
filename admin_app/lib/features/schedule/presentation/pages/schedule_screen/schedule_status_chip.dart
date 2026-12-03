import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../core/l10n/l10n_extension.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_text_styles.dart';
import '../../../domain/entities/schedule_slot.dart';

class ScheduleStatusChip extends StatelessWidget {
  final SlotStatus status;
  const ScheduleStatusChip({super.key, required this.status});

  Color get _color => switch (status) {
        SlotStatus.available => AppColors.primary,
        SlotStatus.held => AppColors.held,
        SlotStatus.booked => AppColors.booked,
        SlotStatus.inProgress => AppColors.brandLime,
        SlotStatus.closedForBooking || SlotStatus.closed => AppColors.closed,
        SlotStatus.past => AppColors.textHint,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final label = switch (status) {
      SlotStatus.available => l10n.statusAvailable,
      SlotStatus.held => l10n.statusHeld,
      SlotStatus.booked => l10n.statusBooked,
      SlotStatus.inProgress => l10n.statusInProgress,
      SlotStatus.closedForBooking => l10n.statusClosedForBooking,
      SlotStatus.closed => l10n.statusClosed,
      SlotStatus.past => l10n.statusPast,
    };
    return Container(
      padding: EdgeInsetsDirectional.symmetric(horizontal: 10.w, vertical: 4.h),
      decoration: BoxDecoration(color: _color.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(20.r)),
      child: Text(label, style: AppTextStyles.labelSmall.copyWith(color: _color)),
    );
  }
}
