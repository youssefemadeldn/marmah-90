import 'package:material_ui/material_ui.dart';

import '../../../../../core/constants/spacing_constants.dart';
import '../../../../../core/helpers/format_helper.dart';
import '../../../../../core/keys.dart';
import '../../../../../core/l10n/l10n_extension.dart';
import '../../../../../core/theme/app_text_styles.dart';
import '../../../domain/entities/pitch_settings.dart';
import 'limit_field.dart';
import '../../../../../core/widgets/loading_button.dart';

class SettingsForm extends StatefulWidget {
  final PitchSettings settings;
  final ValueChanged<PitchSettings> onSave;
  final bool saving;
  const SettingsForm({super.key, required this.settings, required this.onSave, this.saving = false});

  @override
  State<SettingsForm> createState() => _SettingsFormState();
}

class _SettingsFormState extends State<SettingsForm> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.settings.name);
  late final _nameAr = TextEditingController(text: widget.settings.nameAr);
  late final _phone = TextEditingController(text: widget.settings.contactPhone);
  late final _slotMinutes = TextEditingController(text: '${widget.settings.slotMinutes}');
  late final _price = TextEditingController(text: FormatHelper.priceAmount(widget.settings.defaultPrice));
  late final _hold = TextEditingController(text: '${widget.settings.holdMinutes}');
  late final _cancel = TextEditingController(text: '${widget.settings.playerCancelMinutes}');
  late final _reminder = TextEditingController(text: '${widget.settings.reminderMinutesBefore}');
  late final _window = TextEditingController(text: '${widget.settings.bookingWindowDays ?? 14}');
  late final _holds = TextEditingController(text: '${widget.settings.maxActiveHolds ?? 1}');
  late final _upcoming = TextEditingController(text: '${widget.settings.maxUpcoming ?? 3}');
  late String _open = widget.settings.openTime;
  late String _close = widget.settings.closeTime;
  late bool _windowOn = widget.settings.bookingWindowDays != null;
  late bool _holdsOn = widget.settings.maxActiveHolds != null;
  late bool _upcomingOn = widget.settings.maxUpcoming != null;

  List<TextEditingController> get _all =>
      [_name, _nameAr, _phone, _slotMinutes, _price, _hold, _cancel, _reminder, _window, _holds, _upcoming];

  @override
  void dispose() {
    for (final c in _all) {
      c.dispose();
    }
    super.dispose();
  }

  TimeOfDay _parse(String value) {
    final p = value.split(':');
    return TimeOfDay(hour: int.parse(p[0]), minute: int.parse(p[1]));
  }

  String _format(TimeOfDay t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}:00';

  String _display(String value) {
    final t = _parse(value);
    final hour = t.hourOfPeriod == 0 ? 12 : t.hourOfPeriod;
    return '$hour:${t.minute.toString().padLeft(2, '0')} ${t.period == DayPeriod.am ? context.l10n.periodAm : context.l10n.periodPm}';
  }

  Future<void> _pickTime(bool isOpen) async {
    final picked = await showTimePicker(context: context, initialTime: _parse(isOpen ? _open : _close));
    if (picked == null) return;
    setState(() => isOpen ? _open = _format(picked) : _close = _format(picked));
  }

  int _int(TextEditingController c) => int.parse(c.text.trim());

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    widget.onSave(PitchSettings(
      name: _name.text.trim(),
      nameAr: _nameAr.text.trim(),
      openTime: _open,
      closeTime: _close,
      slotMinutes: _int(_slotMinutes),
      defaultPrice: double.parse(_price.text.trim()),
      holdMinutes: _int(_hold),
      contactPhone: _phone.text.trim(),
      reminderMinutesBefore: _int(_reminder),
      playerCancelMinutes: _int(_cancel),
      bookingWindowDays: _windowOn ? _int(_window) : null,
      maxActiveHolds: _holdsOn ? _int(_holds) : null,
      maxUpcoming: _upcomingOn ? _int(_upcoming) : null,
    ));
  }

  String? _required(String? v) => (v == null || v.trim().isEmpty) ? context.l10n.errorRequired : null;

  String? _number(String? v) => (v == null || int.tryParse(v.trim()) == null || int.parse(v.trim()) < 1) ? context.l10n.errorNumber : null;

  Widget _numberField(TextEditingController controller, String label, {Key? key}) => Padding(
        padding: EdgeInsetsDirectional.only(bottom: AppSpacing.v12),
        child: TextFormField(
          key: key,
          controller: controller,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(labelText: label),
          validator: _number,
        ),
      );

  Widget _timeTile(String label, String value, bool isOpen, {Key? key}) => Padding(
        padding: EdgeInsetsDirectional.only(bottom: AppSpacing.v12),
        child: ListTile(
          key: key,
          tileColor: Theme.of(context).inputDecorationTheme.fillColor,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          title: Text(label, style: AppTextStyles.bodyMedium),
          trailing: Text(_display(value), style: AppTextStyles.titleMedium),
          onTap: () => _pickTime(isOpen),
        ),
      );

  Widget _field(TextEditingController c, String label, {bool required = true, TextInputType? type, Key? key}) => Padding(
        padding: EdgeInsetsDirectional.only(bottom: AppSpacing.v12),
        child: TextFormField(
          key: key,
          controller: c,
          keyboardType: type,
          textDirection: type == TextInputType.phone ? TextDirection.ltr : null,
          decoration: InputDecoration(labelText: label),
          validator: required ? _required : null,
        ),
      );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Form(
      key: _formKey,
      child: ListView(
        padding: EdgeInsetsDirectional.all(AppSpacing.s16),
        children: [
          _field(_name, l10n.pitchName, key: SettingsKeys.pitchNameField),
          _field(_nameAr, l10n.pitchNameAr, required: false, key: SettingsKeys.pitchNameArField),
          _field(_phone, l10n.contactPhone, type: TextInputType.phone, key: SettingsKeys.contactPhoneField),
          _timeTile(l10n.openingTime, _open, true, key: SettingsKeys.openingTimeTile),
          _timeTile(l10n.closingTime, _close, false, key: SettingsKeys.closingTimeTile),
          _numberField(_slotMinutes, l10n.slotMinutes, key: SettingsKeys.slotMinutesField),
          _field(_price, l10n.defaultPrice, type: const TextInputType.numberWithOptions(decimal: true), key: SettingsKeys.defaultPriceField),
          _numberField(_hold, l10n.holdMinutes, key: SettingsKeys.holdMinutesField),
          _numberField(_cancel, l10n.playerCancelMinutes, key: SettingsKeys.playerCancelMinutesField),
          _numberField(_reminder, l10n.reminderMinutes, key: SettingsKeys.reminderMinutesField),
          SizedBox(height: AppSpacing.v8),
          Text(l10n.playerLimits, style: AppTextStyles.titleMedium),
          Text(l10n.limitsHint, style: AppTextStyles.bodySmall),
          LimitField(
            label: l10n.limitWindowDays,
            enabled: _windowOn,
            controller: _window,
            switchKey: SettingsKeys.windowDaysSwitch,
            fieldKey: SettingsKeys.windowDaysField,
            onToggle: (v) => setState(() => _windowOn = v),
          ),
          LimitField(
            label: l10n.limitActiveHolds,
            enabled: _holdsOn,
            controller: _holds,
            switchKey: SettingsKeys.activeHoldsSwitch,
            fieldKey: SettingsKeys.activeHoldsField,
            onToggle: (v) => setState(() => _holdsOn = v),
          ),
          LimitField(
            label: l10n.limitUpcoming,
            enabled: _upcomingOn,
            controller: _upcoming,
            switchKey: SettingsKeys.upcomingSwitch,
            fieldKey: SettingsKeys.upcomingField,
            onToggle: (v) => setState(() => _upcomingOn = v),
          ),
          SizedBox(height: AppSpacing.v24),
          LoadingButton(key: SettingsKeys.saveButton, onPressed: _submit, loading: widget.saving, label: l10n.save),
        ],
      ),
    );
  }
}
