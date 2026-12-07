import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../core/constants/spacing_constants.dart';
import '../../../../../core/di/injection_container.dart';
import '../../../../../core/helpers/dialog_helper.dart';
import '../../../../../core/helpers/format_helper.dart';
import '../../../../../core/helpers/snack_bar_helper.dart';
import '../../../../../core/keys.dart';
import '../../../../../core/l10n/l10n_extension.dart';
import '../../../../../core/router/args/slot_editor_args.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_text_styles.dart';
import '../../cubit/schedule_action_cubit/schedule_action_cubit.dart';
import '../../cubit/schedule_action_cubit/schedule_action_state.dart';
import '../../../../../core/widgets/loading_button.dart';

class SlotEditorScreen extends StatefulWidget {
  final SlotEditorArgs args;
  const SlotEditorScreen({super.key, required this.args});

  @override
  State<SlotEditorScreen> createState() => _SlotEditorScreenState();
}

class _SlotEditorScreenState extends State<SlotEditorScreen> {
  late final TextEditingController _price = TextEditingController(text: FormatHelper.priceAmount(widget.args.price ?? 0));
  late TimeOfDay _start = _initialTime(widget.args.startsAt, const TimeOfDay(hour: 15, minute: 0));
  late TimeOfDay _end = _initialTime(widget.args.endsAt, const TimeOfDay(hour: 16, minute: 30));
  late bool _closed = widget.args.isClosed;

  TimeOfDay _initialTime(DateTime? utc, TimeOfDay fallback) {
    if (utc == null) return fallback;
    final t = FormatHelper.pitchTime(utc);
    return TimeOfDay(hour: t.hour, minute: t.minute);
  }

  @override
  void dispose() {
    _price.dispose();
    super.dispose();
  }

  Future<void> _pick(bool isStart) async {
    final picked = await showTimePicker(context: context, initialTime: isStart ? _start : _end);
    if (picked == null) return;
    setState(() => isStart ? _start = picked : _end = picked);
  }

  void _save() {
    final price = double.tryParse(_price.text.trim());
    if (price == null || price < 0) {
      getIt<SnackBarHelper>().showError(context.l10n.errorRequired);
      return;
    }
    final date = widget.args.date;
    final start = FormatHelper.pitchUtc(date, _start.hour, _start.minute);
    var end = FormatHelper.pitchUtc(date, _end.hour, _end.minute);
    if (!end.isAfter(start)) end = end.add(const Duration(days: 1));
    final cubit = context.read<ScheduleActionCubit>();
    if (widget.args.isEdit) {
      cubit.update(widget.args.slotId!, startsAt: start, endsAt: end, price: price, isClosed: _closed);
    } else {
      cubit.create(startsAt: start, endsAt: end, price: price);
    }
  }

  Future<void> _delete() async {
    final l10n = context.l10n;
    final cubit = context.read<ScheduleActionCubit>();
    final ok = await getIt<DialogHelper>().showConfirmDialog(
      title: l10n.deleteSlot,
      message: l10n.deleteSlotConfirm,
      confirmLabel: l10n.delete,
      cancelLabel: l10n.cancel,
      destructive: true,
    );
    if (ok) await cubit.delete(widget.args.slotId!);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return BlocConsumer<ScheduleActionCubit, ScheduleActionState>(
      listener: (context, state) {
        if (state is ScheduleActionSuccess) context.pop(true);
        if (state is ScheduleActionError) getIt<SnackBarHelper>().showError(state.message);
      },
      builder: (context, state) {
        final loading = state is ScheduleActionLoading;
        return Scaffold(
          appBar: AppBar(title: Text(widget.args.isEdit ? l10n.editSlot : l10n.addSlot)),
          body: SafeArea(
            child: ListView(
              padding: EdgeInsetsDirectional.all(AppSpacing.s16),
              children: [
                Text(FormatHelper.fullDate(widget.args.date), style: AppTextStyles.titleMedium),
                SizedBox(height: AppSpacing.v16),
                _TimeTile(
                  key: SlotEditorKeys.startTimeTile,
                  label: l10n.startTime,
                  time: _start,
                  onTap: () => _pick(true),
                ),
                SizedBox(height: AppSpacing.v8),
                _TimeTile(
                  key: SlotEditorKeys.endTimeTile,
                  label: l10n.endTime,
                  time: _end,
                  onTap: () => _pick(false),
                ),
                SizedBox(height: AppSpacing.v16),
                TextField(
                  key: SlotEditorKeys.priceField,
                  controller: _price,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(labelText: l10n.priceLabel),
                ),
                if (widget.args.isEdit)
                  SwitchListTile(
                    key: SlotEditorKeys.closedSwitch,
                    contentPadding: EdgeInsets.zero,
                    title: Text(l10n.slotClosed),
                    value: _closed,
                    onChanged: (v) => setState(() => _closed = v),
                  ),
                SizedBox(height: AppSpacing.v24),
                LoadingButton(
                  key: SlotEditorKeys.saveButton,
                  onPressed: _save,
                  loading: loading,
                  label: l10n.save,
                ),
                if (widget.args.isEdit) ...[
                  SizedBox(height: AppSpacing.v12),
                  OutlinedButton(
                    key: SlotEditorKeys.deleteButton,
                    onPressed: loading ? null : _delete,
                    child: Text(l10n.deleteSlot, style: AppTextStyles.labelLarge.copyWith(color: AppColors.error)),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _TimeTile extends StatelessWidget {
  final String label;
  final TimeOfDay time;
  final VoidCallback onTap;
  const _TimeTile({super.key, required this.label, required this.time, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final text = '${time.hourOfPeriod == 0 ? 12 : time.hourOfPeriod}:${time.minute.toString().padLeft(2, '0')} '
        '${time.period == DayPeriod.am ? context.l10n.periodAm : context.l10n.periodPm}';
    return ListTile(
      tileColor: AppColors.inputFill,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      title: Text(label, style: AppTextStyles.bodyMedium),
      trailing: Text(text, style: AppTextStyles.titleMedium),
      onTap: onTap,
    );
  }
}
