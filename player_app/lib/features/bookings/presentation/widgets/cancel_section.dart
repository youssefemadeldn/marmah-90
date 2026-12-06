import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/spacing_constants.dart';
import '../../../../core/helpers/format_helper.dart';
import '../../../../core/keys.dart';
import '../../../../core/helpers/launch_helper.dart';
import '../../../../core/l10n/l10n_extension.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../domain/entities/booking.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Shows the Cancel button with a live countdown while the cancel window is open.
/// After it closes, shows the "contact the admin" text with a call button.
class CancelSection extends StatefulWidget {
  final Booking booking;
  final String? contactPhone;
  final Future<void> Function() onCancel;
  final bool cancelling;
  const CancelSection({super.key, required this.booking, required this.contactPhone, required this.onCancel, this.cancelling = false});

  @override
  State<CancelSection> createState() => _CancelSectionState();
}

class _CancelSectionState extends State<CancelSection> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final b = widget.booking;
    if (b.status != BookingStatus.confirmed || b.endsAt.isBefore(DateTime.now())) return const SizedBox.shrink();
    final now = DateTime.now();
    if (b.canCancel(now)) {
      final left = b.canCancelUntil!.difference(now);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OutlinedButton(
            key: BookingKeys.cancelButton,
            onPressed: widget.cancelling ? null : widget.onCancel,
            style: OutlinedButton.styleFrom(foregroundColor: AppColors.error, side: const BorderSide(color: AppColors.error)),
            child: widget.cancelling
                ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: AppColors.error))
                : Text('${l10n.cancelBooking}  ${FormatHelper.countdown(left)}'),
          ),
        ],
      );
    }
    final phone = widget.contactPhone;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.cancelContactAdmin, style: AppTextStyles.bodyMedium),
        if (phone != null) ...[
          SizedBox(height: AppSpacing.v8),
          OutlinedButton.icon(
            key: BookingKeys.callAdminButton,
            onPressed: () => LaunchHelper.call(phone),
            icon: const Icon(LucideIcons.phone),
            label: Text(l10n.callAdmin),
          ),
        ],
      ],
    );
  }
}
