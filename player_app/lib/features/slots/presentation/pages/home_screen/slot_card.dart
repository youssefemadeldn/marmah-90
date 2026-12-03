import 'package:material_ui/material_ui.dart';

import '../../../../../core/constants/spacing_constants.dart';
import '../../../../../core/helpers/format_helper.dart';
import '../../../../../core/l10n/l10n_extension.dart';
import '../../../../../core/theme/app_text_styles.dart';
import '../../../domain/entities/slot.dart';
import '../../widgets/slot_status_chip.dart';

class SlotCard extends StatelessWidget {
  final Slot slot;
  final VoidCallback? onTap;
  const SlotCard({super.key, required this.slot, this.onTap});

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
                    Text(slot.bookedByName ?? l10n.playerFallback, style: AppTextStyles.labelSmall),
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
