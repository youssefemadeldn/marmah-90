import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../core/constants/spacing_constants.dart';
import '../../../../../core/di/injection_container.dart';
import '../../../../../core/helpers/snack_bar_helper.dart';
import '../../../../../core/keys.dart';
import '../../../../../core/l10n/l10n_extension.dart';
import '../../../../../core/media/media_api.dart';
import '../../../../../core/network/api_manager.dart';
import '../../../../../core/network/failure_messages.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_text_styles.dart';
import '../../../../../core/widgets/loading_button.dart';
import '../../../../../l10n/app_strings.dart';
import '../../../domain/entities/slot.dart';

/// Sends a report and answers null when it went, or the message to show when it did not.
/// Injected so a test can watch what the sheet sends without a network.
typedef PhotoReportSender = Future<String?> Function({
  required String mediaAssetId,
  required String slotId,
  required String reason,
  String? note,
});

/// G-MEDIA-10: a player reports another player's photo from the card that draws it.
///
/// The sheet names the picture the card showed, not the slot's current occupant, so a report cannot
/// land on someone who was not on screen. It closes with `true` when the report went; the board then
/// refetches, and the picture is gone because the server left it out - never because the app hid it.
class ReportPhotoSheet extends StatefulWidget {
  final Slot slot;
  final PhotoReportSender? send;
  const ReportPhotoSheet({super.key, required this.slot, this.send});

  /// The three reasons the API accepts, in the order the sheet offers them.
  static const List<String> reasons = ['NotThem', 'Inappropriate', 'Other'];

  @override
  State<ReportPhotoSheet> createState() => _ReportPhotoSheetState();
}

class _ReportPhotoSheetState extends State<ReportPhotoSheet> {
  final _note = TextEditingController();
  String? _reason;
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<String?> _send() async {
    final assetId = widget.slot.bookedByAvatarAssetId;
    if (assetId == null) return null;
    final send = widget.send ??
        ({required mediaAssetId, required slotId, required reason, note}) async {
          final result = await MediaApi(getIt<ApiManager>()).reportPhoto(
            mediaAssetId: mediaAssetId,
            slotId: slotId,
            reason: reason,
            note: note,
          );
          return result.fold((f) => failureToMessage(f), (_) => null);
        };
    return send(
      mediaAssetId: assetId,
      slotId: widget.slot.id,
      reason: _reason!,
      note: _note.text,
    );
  }

  Future<void> _submit() async {
    final l10n = context.l10n;
    // The button is disabled until a reason is picked, so this is a guard and not a message: there is
    // nothing to explain to someone who cannot tap it.
    if (_reason == null) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    final failure = await _send();
    if (!mounted) return;
    if (failure != null) {
      setState(() {
        _sending = false;
        _error = failure;
      });
      return;
    }
    getIt<SnackBarHelper>().showSuccess(l10n.reportSent);
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      key: ReportKeys.sheet,
      padding: EdgeInsetsDirectional.all(AppSpacing.s16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(l10n.reportPhotoTitle, style: AppTextStyles.headlineSmall),
          SizedBox(height: AppSpacing.v4),
          Text(l10n.reportPhotoSubtitle, style: AppTextStyles.bodyMedium),
          SizedBox(height: AppSpacing.v16),
          for (final reason in ReportPhotoSheet.reasons)
            ListTile(
              key: ReportKeys.reason(reason),
              selected: _reason == reason,
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                _reason == reason ? LucideIcons.circleCheck : LucideIcons.circle,
                color: _reason == reason ? AppColors.primary : AppColors.textSecondary,
                size: 20,
              ),
              title: Text(_label(l10n, reason), style: AppTextStyles.bodyMedium),
              onTap: () => setState(() {
                _reason = reason;
                _error = null;
              }),
            ),
          SizedBox(height: AppSpacing.v8),
          TextField(
            key: ReportKeys.note,
            controller: _note,
            maxLength: 500,
            maxLines: 2,
            style: AppTextStyles.bodyMedium,
            decoration: InputDecoration(hintText: l10n.reportNoteHint),
          ),
          if (_error != null) ...[
            SizedBox(height: AppSpacing.v4),
            Text(_error!, style: AppTextStyles.bodySmall.copyWith(color: AppColors.errorSurface)),
          ],
          SizedBox(height: AppSpacing.v16),
          LoadingButton(
            key: ReportKeys.submit,
            onPressed: _reason == null ? null : _submit,
            loading: _sending,
            label: l10n.reportSend,
          ),
          SizedBox(height: AppSpacing.v8),
          TextButton(
            key: ReportKeys.cancel,
            onPressed: _sending ? null : () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
        ],
      ),
    );
  }

  String _label(AppStrings l10n, String reason) => switch (reason) {
        'NotThem' => l10n.reportReasonNotThem,
        'Inappropriate' => l10n.reportReasonInappropriate,
        _ => l10n.reportReasonOther,
      };
}
