import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../core/constants/spacing_constants.dart';
import '../../../../../core/helpers/format_helper.dart';
import '../../../../../core/helpers/launch_helper.dart';
import '../../../../../core/l10n/l10n_extension.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_text_styles.dart';
import '../../../domain/entities/admin_booking.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class BookingCard extends StatelessWidget {
  final AdminBooking booking;
  final VoidCallback? onCancel;

  /// Key on the cancel button, so a goal test can cancel one named booking.
  final Key? cancelButtonKey;
  const BookingCard({super.key, required this.booking, this.onCancel, this.cancelButtonKey});

  Color get _color => switch (booking.status) {
        'Confirmed' => AppColors.primary,
        'Held' => AppColors.held,
        'Cancelled' => AppColors.booked,
        _ => AppColors.textHint,
      };

  String _label(BuildContext context) {
    final l10n = context.l10n;
    return switch (booking.status) {
      'Confirmed' => l10n.bookingConfirmed,
      'Held' => l10n.statusHeld,
      'Cancelled' => l10n.bookingCancelled,
      _ => l10n.bookingExpired,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final start = FormatHelper.pitchDateOf(booking.startsAt);
    return Card(
      child: Padding(
        padding: EdgeInsetsDirectional.all(AppSpacing.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(booking.customerName, style: AppTextStyles.titleMedium, maxLines: 1, overflow: TextOverflow.ellipsis)),
                Container(
                  padding: EdgeInsetsDirectional.symmetric(horizontal: 10.w, vertical: 4.h),
                  decoration: BoxDecoration(color: _color.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(20.r)),
                  child: Text(_label(context), style: AppTextStyles.labelSmall.copyWith(color: _color)),
                ),
              ],
            ),
            SizedBox(height: AppSpacing.v4),
            Text('${FormatHelper.day(start)}  ${FormatHelper.timeRange(l10n, booking.startsAt, booking.endsAt)}', style: AppTextStyles.bodyMedium),
            Text(FormatHelper.price(l10n, booking.price), style: AppTextStyles.bodyMedium),
            SizedBox(height: AppSpacing.v8),
            Row(
              children: [
                TextButton.icon(
                  onPressed: () => LaunchHelper.call(booking.customerPhone),
                  icon: const Icon(LucideIcons.phone, size: 18),
                  label: Text(FormatHelper.phone(booking.customerPhone)),
                ),
                const Spacer(),
                if (onCancel != null)
                  TextButton(
                    key: cancelButtonKey,
                    onPressed: onCancel,
                    style: TextButton.styleFrom(foregroundColor: AppColors.error),
                    child: Text(l10n.actionCancelBooking),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
