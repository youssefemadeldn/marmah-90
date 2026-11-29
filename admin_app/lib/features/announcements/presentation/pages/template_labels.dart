import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../l10n/app_strings.dart';
import '../../../../core/theme/app_colors.dart';

IconData typeIcon(String type) => switch (type) {
      'Offer' => LucideIcons.tag,
      'ScheduleChange' => LucideIcons.calendarClock,
      _ => LucideIcons.megaphone,
    };

String typeLabel(AppStrings l10n, String type) => switch (type) {
      'Offer' => l10n.annTypeOffer,
      'ScheduleChange' => l10n.annTypeScheduleChange,
      _ => l10n.annTypeAnnouncement,
    };

String statusLabel(AppStrings l10n, String status) => switch (status) {
      'Scheduled' => l10n.annStatusScheduled,
      'Sending' => l10n.annStatusSending,
      'Failed' => l10n.annStatusFailed,
      'Cancelled' => l10n.annStatusCancelled,
      _ => l10n.annStatusSent,
    };

Color statusColor(String status) => switch (status) {
      'Failed' => AppColors.error,
      'Cancelled' => AppColors.textSecondary,
      'Scheduled' => AppColors.warning,
      _ => AppColors.primary,
    };
