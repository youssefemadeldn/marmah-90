import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../core/constants/spacing_constants.dart';
import '../../../../../core/helpers/format_helper.dart';
import '../../../../../core/helpers/media_helper.dart';
import '../../../../../core/keys.dart';
import '../../../../../core/l10n/l10n_extension.dart';
import '../../../../../core/theme/app_text_styles.dart';
import '../../../domain/entities/slot.dart';
import '../../widgets/slot_status_chip.dart';

class SlotCard extends StatelessWidget {
  final Slot slot;
  final VoidCallback? onTap;

  /// Offered only when the card draws another player's photo: a long-press on it reports that
  /// picture. Null on a card with no photo, so there is nothing to long-press.
  final VoidCallback? onReportPhoto;
  const SlotCard({super.key, required this.slot, this.onTap, this.onReportPhoto});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsetsDirectional.all(AppSpacing.s16),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(FormatHelper.timeRange(l10n, slot.startsAt, slot.endsAt), style: AppTextStyles.titleMedium),
                    SizedBox(height: AppSpacing.v4),
                    Text(FormatHelper.price(l10n, slot.price), style: AppTextStyles.bodyMedium),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  SlotStatusChip(status: slot.displayStatus(DateTime.now())),
                  if (slot.displayStatus(DateTime.now()) == SlotStatus.booked ||
                      slot.displayStatus(DateTime.now()) == SlotStatus.inProgress) ...[
                    SizedBox(height: AppSpacing.v4),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Who else is playing, the way he decided it: public, and the board card is the
                        // one place a player sees another player.
                        if (absoluteMediaUrl(slot.bookedByAvatarUrl) case final photo?) ...[
                          // The size sits on the target, not on the picture: a photo that is still loading,
                          // or that failed, must not shrink the circle to nothing. A zero-sized target cannot
                          // be long-pressed, and that is exactly what the report sheet needs it for.
                          GestureDetector(
                            key: BoardKeys.playerAvatarReport,
                            onLongPress: onReportPhoto,
                            child: SizedBox(
                              width: 24.r,
                              height: 24.r,
                              child: ClipOval(
                                child: Image.network(
                                  photo,
                                  key: BoardKeys.playerAvatar,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                                ),
                              ),
                            ),
                          ),
                          SizedBox(width: AppSpacing.s8),
                        ],
                        Text(slot.bookedByName ?? l10n.playerFallback, style: AppTextStyles.labelSmall),
                      ],
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
