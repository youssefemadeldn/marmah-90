import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../core/constants/spacing_constants.dart';
import '../../../../../core/di/injection_container.dart';
import '../../../../../core/helpers/dialog_helper.dart';
import '../../../../../core/helpers/format_helper.dart';
import '../../../../../core/keys.dart';
import '../../../../../core/helpers/snack_bar_helper.dart';
import '../../../../../core/l10n/l10n_extension.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_text_styles.dart';
import '../../../domain/entities/announcement.dart';
import '../../cubit/compose_cubit/compose_cubit.dart';
import '../../cubit/compose_cubit/compose_state.dart';
import '../template_labels.dart';

class ComposeScreen extends StatefulWidget {
  final AnnouncementTemplate? template;
  const ComposeScreen({super.key, this.template});

  @override
  State<ComposeScreen> createState() => _ComposeScreenState();
}

class _ComposeScreenState extends State<ComposeScreen> {
  final _titleAr = TextEditingController();
  final _bodyAr = TextEditingController();
  final _titleEn = TextEditingController();
  final _bodyEn = TextEditingController();
  String _type = 'Announcement';
  String _audience = 'AllPlayers';
  DateTime? _scheduledFor;
  bool _schedule = false;
  AnnouncementDraft? _pending;

  @override
  void initState() {
    super.initState();
    final t = widget.template;
    if (t != null) _fill(t);
    for (final c in [_titleAr, _bodyAr, _titleEn, _bodyEn]) {
      c.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    for (final c in [_titleAr, _bodyAr, _titleEn, _bodyEn]) {
      c.dispose();
    }
    super.dispose();
  }

  void _fill(AnnouncementTemplate t) {
    _type = t.type;
    _titleAr.text = t.titleAr;
    _bodyAr.text = t.bodyAr;
    _titleEn.text = t.titleEn;
    _bodyEn.text = t.bodyEn;
  }

  Future<void> _pickWhen() async {
    final now = FormatHelper.pitchNowDate();
    final date = await showDatePicker(
      context: context,
      initialDate: _scheduledFor == null ? now : FormatHelper.pitchDateOf(_scheduledFor!),
      firstDate: now,
      lastDate: now.add(const Duration(days: 60)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(context: context, initialTime: const TimeOfDay(hour: 18, minute: 0));
    if (time == null) return;
    setState(() => _scheduledFor = FormatHelper.pitchUtc(date, time.hour, time.minute));
  }

  bool get _arOk => _titleAr.text.trim().isNotEmpty && _bodyAr.text.trim().isNotEmpty;
  bool get _enOk => _titleEn.text.trim().isNotEmpty && _bodyEn.text.trim().isNotEmpty;
  bool get _arHalf => (_titleAr.text.trim().isEmpty) != (_bodyAr.text.trim().isEmpty);
  bool get _enHalf => (_titleEn.text.trim().isEmpty) != (_bodyEn.text.trim().isEmpty);

  void _submit() {
    final l10n = context.l10n;
    final snack = getIt<SnackBarHelper>();
    if (_arHalf || _enHalf) return snack.showError(l10n.annHalfLanguage);
    if (!_arOk && !_enOk) return snack.showError(l10n.annNeedText);
    if (_schedule) {
      if (_scheduledFor == null || !_scheduledFor!.isAfter(DateTime.now().toUtc())) {
        return snack.showError(l10n.annScheduleInPast);
      }
    }
    _pending = AnnouncementDraft(
      title: _titleEn.text.trim(),
      body: _bodyEn.text.trim(),
      titleAr: _titleAr.text.trim(),
      bodyAr: _bodyAr.text.trim(),
      type: _type,
      audience: _audience,
      scheduledFor: _schedule ? _scheduledFor : null,
    );
    context.read<ComposeCubit>().preview(_audience);
  }

  Future<void> _onPreviewed(AudiencePreview p) async {
    final l10n = context.l10n;
    final cubit = context.read<ComposeCubit>();
    final draft = _pending;
    if (draft == null) return;
    if (p.recipients == 0) {
      cubit.reset();
      getIt<SnackBarHelper>().showWarning(l10n.annNoRecipients);
      return;
    }
    final when = draft.scheduledFor;
    final message = when == null
        ? l10n.annConfirmSendNow('${p.recipients}', '${p.devices}')
        : l10n.annConfirmSchedule(_whenLabel(when), '${p.recipients}');
    final ok = await getIt<DialogHelper>().showConfirmDialog(
      title: l10n.annConfirmTitle,
      message: message,
      confirmLabel: when == null ? l10n.annSend : l10n.annSchedulePlace,
      cancelLabel: l10n.cancel,
    );
    if (ok) {
      await cubit.send(draft);
    } else {
      cubit.reset();
    }
  }

  String _whenLabel(DateTime utc) {
    final local = FormatHelper.pitchTime(utc);
    return '${FormatHelper.day(FormatHelper.pitchDateOf(utc))} ${FormatHelper.time(context.l10n, local)}';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return BlocConsumer<ComposeCubit, ComposeState>(
      listener: (context, state) {
        if (state is ComposePreviewed) _onPreviewed(state.preview);
        if (state is ComposeError) {
          getIt<SnackBarHelper>().showError(state.message);
          context.read<ComposeCubit>().reset();
        }
        if (state is ComposeSent) {
          getIt<SnackBarHelper>().showSuccess(_schedule ? l10n.annScheduledOk : l10n.annSentOk);
          context.pop();
        }
      },
      builder: (context, state) {
        final busy = state is ComposeBusy || state is ComposePreviewed || state is ComposeSent;
        return Scaffold(
          appBar: AppBar(title: Text(l10n.newAnnouncement)),
          body: SafeArea(
            child: ListView(
              padding: EdgeInsetsDirectional.all(AppSpacing.s16),
              children: [
                Text(l10n.announcementsExamples, style: AppTextStyles.labelLarge),
                SizedBox(height: AppSpacing.v8),
                SizedBox(
                  height: 40,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (final t in announcementTemplates)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(end: 8),
                          child: ActionChip(
                            avatar: Icon(typeIcon(t.type), size: 16),
                            label: Text(t.titleAr),
                            onPressed: () => setState(() => _fill(t)),
                          ),
                        ),
                    ],
                  ),
                ),
                SizedBox(height: AppSpacing.v16),
                Text(l10n.annType, style: AppTextStyles.labelLarge),
                SizedBox(height: AppSpacing.v8),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final t in const ['Announcement', 'Offer', 'ScheduleChange'])
                      ChoiceChip(
                        key: ComposeKeys.typeChip(t),
                        label: Text(typeLabel(l10n, t)),
                        selected: _type == t,
                        onSelected: (_) => setState(() => _type = t),
                      ),
                  ],
                ),
                SizedBox(height: AppSpacing.v16),
                Text(l10n.annAudience, style: AppTextStyles.labelLarge),
                SizedBox(height: AppSpacing.v8),
                Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      key: ComposeKeys.audienceChip('AllPlayers'),
                      label: Text(l10n.annAudienceAll),
                      selected: _audience == 'AllPlayers',
                      onSelected: (_) => setState(() => _audience = 'AllPlayers'),
                    ),
                    ChoiceChip(
                      key: ComposeKeys.audienceChip('BookedThisWeek'),
                      label: Text(l10n.annAudienceBooked),
                      selected: _audience == 'BookedThisWeek',
                      onSelected: (_) => setState(() => _audience = 'BookedThisWeek'),
                    ),
                  ],
                ),
                SizedBox(height: AppSpacing.v16),
                Text(l10n.annLanguagesHint, style: AppTextStyles.bodySmall),
                SizedBox(height: AppSpacing.v8),
                TextField(
                  key: ComposeKeys.titleArField,
                  controller: _titleAr,
                  maxLength: 80,
                  decoration: InputDecoration(labelText: l10n.annTitleAr),
                ),
                TextField(
                  key: ComposeKeys.bodyArField,
                  controller: _bodyAr,
                  maxLength: 500,
                  maxLines: 3,
                  decoration: InputDecoration(labelText: l10n.annBodyAr),
                ),
                SizedBox(height: AppSpacing.v8),
                TextField(
                  key: ComposeKeys.titleEnField,
                  controller: _titleEn,
                  maxLength: 80,
                  textDirection: TextDirection.ltr,
                  decoration: InputDecoration(labelText: l10n.annTitleEn),
                ),
                TextField(
                  key: ComposeKeys.bodyEnField,
                  controller: _bodyEn,
                  maxLength: 500,
                  maxLines: 3,
                  textDirection: TextDirection.ltr,
                  decoration: InputDecoration(labelText: l10n.annBodyEn),
                ),
                SizedBox(height: AppSpacing.v16),
                Text(l10n.annPreview, style: AppTextStyles.labelLarge),
                SizedBox(height: AppSpacing.v8),
                _PreviewCard(
                  label: l10n.annPreviewArabic,
                  title: _titleAr.text.trim().isEmpty ? _titleEn.text.trim() : _titleAr.text.trim(),
                  body: _bodyAr.text.trim().isEmpty ? _bodyEn.text.trim() : _bodyAr.text.trim(),
                  icon: typeIcon(_type),
                  empty: l10n.annPreviewEmpty,
                ),
                SizedBox(height: AppSpacing.v8),
                _PreviewCard(
                  label: l10n.annPreviewEnglish,
                  title: _titleEn.text.trim().isEmpty ? _titleAr.text.trim() : _titleEn.text.trim(),
                  body: _bodyEn.text.trim().isEmpty ? _bodyAr.text.trim() : _bodyEn.text.trim(),
                  icon: typeIcon(_type),
                  empty: l10n.annPreviewEmpty,
                  ltr: true,
                ),
                SizedBox(height: AppSpacing.v16),
                SwitchListTile(
                  key: ComposeKeys.scheduleSwitch,
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.annSchedule),
                  value: _schedule,
                  onChanged: (v) => setState(() => _schedule = v),
                ),
                if (_schedule)
                  OutlinedButton.icon(
                    onPressed: _pickWhen,
                    icon: const Icon(LucideIcons.calendarClock),
                    label: Text(_scheduledFor == null ? l10n.annPickWhen : _whenLabel(_scheduledFor!)),
                  ),
                SizedBox(height: AppSpacing.v24),
                ElevatedButton.icon(
                  key: ComposeKeys.submitButton,
                  onPressed: busy ? null : _submit,
                  icon: const Icon(LucideIcons.sendDir),
                  label: Text(_schedule ? l10n.annSchedulePlace : l10n.annSend),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _PreviewCard extends StatelessWidget {
  final String label;
  final String title;
  final String body;
  final IconData icon;
  final String empty;
  final bool ltr;
  const _PreviewCard({required this.label, required this.title, required this.body, required this.icon, required this.empty, this.ltr = false});

  @override
  Widget build(BuildContext context) {
    final blank = title.isEmpty && body.isEmpty;
    return Directionality(
      textDirection: ltr ? TextDirection.ltr : TextDirection.rtl,
      child: Card(
        child: Padding(
          padding: EdgeInsetsDirectional.all(AppSpacing.s12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: AppColors.primary, size: 20),
              SizedBox(width: AppSpacing.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: AppTextStyles.labelSmall),
                    if (blank)
                      Text(empty, style: AppTextStyles.bodyMedium)
                    else ...[
                      Text(title, style: AppTextStyles.titleMedium),
                      Text(body, style: AppTextStyles.bodyMedium),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
