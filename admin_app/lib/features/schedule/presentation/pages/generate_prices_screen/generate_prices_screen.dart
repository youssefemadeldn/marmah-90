import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../core/constants/spacing_constants.dart';
import '../../../../../core/di/injection_container.dart';
import '../../../../../core/helpers/format_helper.dart';
import '../../../../../core/helpers/snack_bar_helper.dart';
import '../../../../../core/keys.dart';
import '../../../../../core/l10n/l10n_extension.dart';
import '../../../../../core/theme/app_text_styles.dart';
import '../../cubit/schedule_action_cubit/schedule_action_cubit.dart';
import '../../cubit/schedule_action_cubit/schedule_action_state.dart';
import '../../../../../core/widgets/loading_button.dart';

class GeneratePricesScreen extends StatefulWidget {
  final DateTime initialDate;
  const GeneratePricesScreen({super.key, required this.initialDate});

  @override
  State<GeneratePricesScreen> createState() => _GeneratePricesScreenState();
}

class _GeneratePricesScreenState extends State<GeneratePricesScreen> {
  late DateTime _from = widget.initialDate;
  late DateTime _to = widget.initialDate.add(const Duration(days: 6));
  final _price = TextEditingController();
  final Set<int> _weekdays = {};
  TimeOfDay? _fromTime;
  TimeOfDay? _toTime;
  bool _isPrice = false;

  @override
  void dispose() {
    _price.dispose();
    super.dispose();
  }

  Future<void> _pickDate(bool isFrom) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: isFrom ? _from : _to,
      firstDate: DateTime(2024),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() => isFrom ? _from = picked : _to = picked);
  }

  Future<void> _pickTime(bool isFrom) async {
    final picked = await showTimePicker(context: context, initialTime: const TimeOfDay(hour: 15, minute: 0));
    if (picked == null) return;
    setState(() => isFrom ? _fromTime = picked : _toTime = picked);
  }

  String _hhmm(TimeOfDay t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}:00';

  void _submit() {
    final cubit = context.read<ScheduleActionCubit>();
    if (_to.isBefore(_from)) {
      getIt<SnackBarHelper>().showError(context.l10n.errorDateRange);
      return;
    }
    if (!_isPrice) {
      cubit.generate(_from, _to);
      return;
    }
    final price = double.tryParse(_price.text.trim());
    if (price == null || price < 0) {
      getIt<SnackBarHelper>().showError(context.l10n.errorRequired);
      return;
    }
    cubit.setPrices(
      from: _from,
      to: _to,
      price: price,
      weekdays: _weekdays.isEmpty ? null : (_weekdays.toList()..sort()),
      fromTime: _fromTime == null ? null : _hhmm(_fromTime!),
      toTime: _toTime == null ? null : _hhmm(_toTime!),
    );
  }

  String _timeText(TimeOfDay? t) {
    if (t == null) return context.l10n.any;
    return '${t.hourOfPeriod == 0 ? 12 : t.hourOfPeriod}:${t.minute.toString().padLeft(2, '0')} '
        '${t.period == DayPeriod.am ? context.l10n.periodAm : context.l10n.periodPm}';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final weekdayDates = List.generate(7, (i) => DateTime(2024, 1, 1 + i));
    return BlocConsumer<ScheduleActionCubit, ScheduleActionState>(
      listener: (context, state) {
        if (state is ScheduleActionError) getIt<SnackBarHelper>().showError(state.message);
        if (state is ScheduleActionSuccess) {
          final r = state.result;
          getIt<SnackBarHelper>().showSuccess(_isPrice ? l10n.pricesUpdated(r?.changed ?? 0) : l10n.slotsGenerated(r?.changed ?? 0, r?.skipped ?? 0));
          context.pop(true);
        }
      },
      builder: (context, state) {
        final loading = state is ScheduleActionLoading;
        return Scaffold(
          appBar: AppBar(title: Text(l10n.generateAndPrices)),
          body: SafeArea(
            child: ListView(
              padding: EdgeInsetsDirectional.all(AppSpacing.s16),
              children: [
                SegmentedButton<bool>(
                  key: GeneratePricesKeys.modeSelector,
                  segments: [
                    ButtonSegment(value: false, label: Text(l10n.generateSlots)),
                    ButtonSegment(value: true, label: Text(l10n.bulkPrice)),
                  ],
                  selected: {_isPrice},
                  onSelectionChanged: (s) => setState(() => _isPrice = s.first),
                ),
                SizedBox(height: AppSpacing.v16),
                _Tile(
                  key: GeneratePricesKeys.fromDateTile,
                  label: l10n.fromDate,
                  value: FormatHelper.fullDate(_from),
                  onTap: () => _pickDate(true),
                ),
                SizedBox(height: AppSpacing.v8),
                _Tile(
                  key: GeneratePricesKeys.toDateTile,
                  label: l10n.toDate,
                  value: FormatHelper.fullDate(_to),
                  onTap: () => _pickDate(false),
                ),
                if (_isPrice) ...[
                  SizedBox(height: AppSpacing.v16),
                  TextField(
                    key: GeneratePricesKeys.priceField,
                    controller: _price,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(labelText: l10n.priceLabel),
                  ),
                  SizedBox(height: AppSpacing.v16),
                  Text(l10n.weekdaysOptional, style: AppTextStyles.labelLarge),
                  SizedBox(height: AppSpacing.v8),
                  Wrap(
                    spacing: AppSpacing.s8,
                    children: [
                      for (final d in weekdayDates)
                        FilterChip(
                          key: GeneratePricesKeys.weekdayChip(d.weekday),
                          label: Text(FormatHelper.weekday(d)),
                          selected: _weekdays.contains(d.weekday),
                          onSelected: (on) => setState(() => on ? _weekdays.add(d.weekday) : _weekdays.remove(d.weekday)),
                        ),
                    ],
                  ),
                  SizedBox(height: AppSpacing.v16),
                  _Tile(
                    key: GeneratePricesKeys.fromTimeTile,
                    label: l10n.fromTime,
                    value: _timeText(_fromTime),
                    onTap: () => _pickTime(true),
                  ),
                  SizedBox(height: AppSpacing.v8),
                  _Tile(
                    key: GeneratePricesKeys.toTimeTile,
                    label: l10n.toTime,
                    value: _timeText(_toTime),
                    onTap: () => _pickTime(false),
                  ),
                ],
                SizedBox(height: AppSpacing.v24),
                LoadingButton(
                  key: GeneratePricesKeys.submitButton,
                  onPressed: _submit,
                  loading: loading,
                  label: _isPrice ? l10n.applyPrices : l10n.generateSlots,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Tile extends StatelessWidget {
  final String label;
  final String value;
  final VoidCallback onTap;
  const _Tile({super.key, required this.label, required this.value, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      tileColor: Theme.of(context).inputDecorationTheme.fillColor,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      title: Text(label, style: AppTextStyles.bodyMedium),
      trailing: Text(value, style: AppTextStyles.titleMedium),
      onTap: onTap,
    );
  }
}
