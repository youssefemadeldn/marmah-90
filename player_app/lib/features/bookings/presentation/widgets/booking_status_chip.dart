import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n_extension.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../domain/entities/booking.dart';

class BookingStatusChip extends StatelessWidget {
  final BookingStatus status;
  const BookingStatusChip({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final (label, color) = switch (status) {
      BookingStatus.held => (l10n.bookingHeld, AppColors.held),
      BookingStatus.confirmed => (l10n.bookingConfirmed, AppColors.primary),
      BookingStatus.cancelled => (l10n.bookingCancelled, AppColors.error),
      BookingStatus.expired => (l10n.bookingExpired, AppColors.closed),
    };
    return Container(
      padding: EdgeInsetsDirectional.symmetric(horizontal: 10.w, vertical: 4.h),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(20.r)),
      child: Text(label, style: AppTextStyles.labelSmall.copyWith(color: color)),
    );
  }
}
