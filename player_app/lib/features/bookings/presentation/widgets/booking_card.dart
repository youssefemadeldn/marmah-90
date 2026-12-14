import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/spacing_constants.dart';
import '../../../../core/helpers/format_helper.dart';
import '../../../../core/helpers/media_helper.dart';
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
    // The club writes its own name in both languages; an Arabic screen shows the Arabic one.
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    final clubName = (arabic ? booking.clubNameAr : booking.clubName)?.trim();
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
              if (clubName != null && clubName.isNotEmpty) ...[
                SizedBox(height: AppSpacing.v4),
                Row(
                  children: [
                    if (absoluteMediaUrl(booking.clubLogoUrl) case final logo?)
                      Padding(
                        padding: EdgeInsetsDirectional.only(end: AppSpacing.s4),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(4.r),
                          child: Image.network(
                            logo,
                            width: 16.r,
                            height: 16.r,
                            fit: BoxFit.cover,
                            semanticLabel: clubName,
                            errorBuilder: (_, _, _) => Icon(
                              LucideIcons.building2,
                              size: 14.r,
                              color: AppTextStyles.bodyMedium.color,
                            ),
                          ),
                        ),
                      )
                    else
                      Icon(LucideIcons.building2, size: 14.r, color: AppTextStyles.bodyMedium.color),
                    SizedBox(width: AppSpacing.s4),
                    Expanded(
                      child: Text(
                        clubName,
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
