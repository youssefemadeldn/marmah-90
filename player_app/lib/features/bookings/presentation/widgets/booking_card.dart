import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/spacing_constants.dart';
import '../../../../core/helpers/format_helper.dart';
import '../../../../core/l10n/l10n_extension.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../domain/entities/booking.dart';
import 'booking_status_chip.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class BookingCard extends StatelessWidget {
  final Booking booking;
  final VoidCallback onTap;
  final Widget? footer;
  const BookingCard({super.key, required this.booking, required this.onTap, this.footer});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsetsDirectional.all(AppSpacing.s16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(child: Text(FormatHelper.day(FormatHelper.pitchDateOf(booking.startsAt)), style: AppTextStyles.titleMedium)),
                  BookingStatusChip(status: booking.status),
                ],
              ),
              if (booking.clubName != null && booking.clubName!.trim().isNotEmpty) ...[
                SizedBox(height: AppSpacing.v4),
                Row(
                  children: [
                    Icon(LucideIcons.building2, size: 14.r, color: AppTextStyles.bodyMedium.color),
                    SizedBox(width: AppSpacing.s4),
                    Expanded(
                      child: Text(
                        booking.clubName!,
                        style: AppTextStyles.bodySmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ],
              SizedBox(height: AppSpacing.v4),
              Text(FormatHelper.timeRange(l10n, booking.startsAt, booking.endsAt), style: AppTextStyles.bodyLarge),
              Text(FormatHelper.price(l10n, booking.price), style: AppTextStyles.bodyMedium),
              if (booking.cancelledByAdmin) ...[
                SizedBox(height: AppSpacing.v4),
                Text(l10n.cancelledByAdmin, style: AppTextStyles.bodySmall),
              ],
              if (footer != null) ...[SizedBox(height: AppSpacing.v12), footer!],
            ],
          ),
        ),
      ),
    );
  }
}
