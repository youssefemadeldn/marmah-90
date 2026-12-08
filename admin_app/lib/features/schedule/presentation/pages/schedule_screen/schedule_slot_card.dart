import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../core/constants/spacing_constants.dart';
import '../../../../../core/helpers/format_helper.dart';
import '../../../../../core/keys.dart';
import '../../../../../core/helpers/launch_helper.dart';
import '../../../../../core/l10n/l10n_extension.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_text_styles.dart';
import '../../../domain/entities/schedule_slot.dart';
import 'schedule_status_chip.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

enum SlotAction { book, cancelBooking, close, reopen, editPrice, edit }

class ScheduleSlotCard extends StatelessWidget {
  final ScheduleSlot slot;
  final ValueChanged<SlotAction> onAction;
  const ScheduleSlotCard({super.key, required this.slot, required this.onAction});

  List<SlotAction> get _actions {
    if (slot.status == SlotStatus.past) return const [];
    return [
      if (slot.canBook) SlotAction.book,
      if (slot.hasActiveBooking) SlotAction.cancelBooking,
      if (slot.isClosed) SlotAction.reopen,
      if (!slot.isClosed && !slot.hasActiveBooking) SlotAction.close,
      SlotAction.editPrice,
      SlotAction.edit,
    ];
  }

  String _label(BuildContext context, SlotAction action) {
    final l10n = context.l10n;
    return switch (action) {
      SlotAction.book => l10n.actionBook,
      SlotAction.cancelBooking => l10n.actionCancelBooking,
      SlotAction.close => l10n.actionClose,
      SlotAction.reopen => l10n.actionReopen,
      SlotAction.editPrice => l10n.editPrice,
      SlotAction.edit => l10n.actionEditSlot,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final booking = slot.booking;
    final actions = _actions;
    return Card(
      key: ScheduleKeys.slotCard(slot.id),
      child: Padding(
        padding: EdgeInsetsDirectional.only(start: AppSpacing.s16, end: AppSpacing.s8, top: AppSpacing.v12, bottom: AppSpacing.v12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          FormatHelper.timeRange(l10n, slot.startsAt, slot.endsAt),
                          style: AppTextStyles.titleMedium,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      SizedBox(width: AppSpacing.s8),
                      ScheduleStatusChip(status: slot.status),
                    ],
                  ),
                  SizedBox(height: AppSpacing.v4),
                  Text(FormatHelper.price(l10n, slot.price), style: AppTextStyles.bodyMedium),
                  if (booking != null) ...[
                    SizedBox(height: AppSpacing.v8),
                    Row(
                      children: [
                        Icon(LucideIcons.user, size: 18.w, color: AppColors.textSecondary),
                        SizedBox(width: AppSpacing.s4),
                        Flexible(child: Text(booking.customerName, style: AppTextStyles.bodyLarge, maxLines: 1, overflow: TextOverflow.ellipsis)),
                      ],
                    ),
                    InkWell(
                      onTap: () => LaunchHelper.call(booking.customerPhone),
                      child: Padding(
                        padding: EdgeInsetsDirectional.symmetric(vertical: AppSpacing.v4),
                        child: Row(
                          children: [
                            Icon(LucideIcons.phone, size: 18.w, color: AppColors.primary),
                            SizedBox(width: AppSpacing.s4),
                            Text(FormatHelper.phone(booking.customerPhone), style: AppTextStyles.bodyMedium.copyWith(color: AppColors.primary)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (actions.isNotEmpty)
              PopupMenuButton<SlotAction>(
                key: ScheduleKeys.slotMenu(slot.id),
                icon: const Icon(LucideIcons.ellipsisVertical),
                onSelected: onAction,
                itemBuilder: (_) => [
                  for (final action in actions)
                    PopupMenuItem(
                      key: ScheduleKeys.slotMenuItem(slot.id, action.name),
                      value: action,
                      child: Text(_label(context, action)),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
