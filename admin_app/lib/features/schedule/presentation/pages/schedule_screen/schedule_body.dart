import 'package:material_ui/material_ui.dart';

import '../../../../../core/constants/spacing_constants.dart';
import '../../../../../core/l10n/l10n_extension.dart';
import '../../../domain/entities/schedule_slot.dart';
import '../../../../../core/widgets/empty_state_widget.dart';
import 'schedule_slot_card.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class ScheduleBody extends StatelessWidget {
  final List<ScheduleSlot> slots;
  final Future<void> Function() onRefresh;
  final void Function(ScheduleSlot slot, SlotAction action) onAction;
  const ScheduleBody({super.key, required this.slots, required this.onRefresh, required this.onAction});

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: slots.isEmpty
          ? LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                child: SizedBox(
                  height: constraints.maxHeight,
                  child: EmptyStateWidget(
                    icon: LucideIcons.calendarX,
                    title: context.l10n.noSlots,
                    subtitle: context.l10n.noSlotsHint,
                  ),
                ),
              ),
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsetsDirectional.fromSTEB(AppSpacing.s16, AppSpacing.v8, AppSpacing.s16, AppSpacing.v32),
              itemCount: slots.length,
              separatorBuilder: (_, _) => SizedBox(height: AppSpacing.v8),
              itemBuilder: (_, i) => ScheduleSlotCard(slot: slots[i], onAction: (a) => onAction(slots[i], a)),
            ),
    );
  }
}
