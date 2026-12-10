import 'package:material_ui/material_ui.dart';

import '../../../../../core/constants/spacing_constants.dart';
import '../../../../../core/helpers/format_helper.dart';
import '../../../../../core/keys.dart';
import '../../../../../core/l10n/l10n_extension.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class BookingsFilters extends StatelessWidget {
  final TextEditingController searchController;
  final DateTime? date;
  final String? status;
  final ValueChanged<String> onSearch;
  final VoidCallback onPickDate;
  final VoidCallback onClearDate;
  final ValueChanged<String?> onStatus;
  const BookingsFilters({
    super.key,
    required this.searchController,
    required this.date,
    required this.status,
    required this.onSearch,
    required this.onPickDate,
    required this.onClearDate,
    required this.onStatus,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final statuses = {
      null: l10n.filterAll,
      'Confirmed': l10n.bookingConfirmed,
      'Held': l10n.statusHeld,
      'Cancelled': l10n.bookingCancelled,
      'Expired': l10n.bookingExpired,
    };
    return Padding(
      padding: EdgeInsetsDirectional.fromSTEB(AppSpacing.s16, AppSpacing.v8, AppSpacing.s16, 0),
      child: Column(
        children: [
          TextField(
            key: BookingsKeys.searchField,
            controller: searchController,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(hintText: l10n.searchNameOrPhone, prefixIcon: const Icon(LucideIcons.search)),
            onSubmitted: onSearch,
          ),
          SizedBox(height: AppSpacing.v8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                InputChip(
                  key: BookingsKeys.dateChip,
                  avatar: const Icon(LucideIcons.calendarDays, size: 18),
                  label: Text(date == null ? l10n.anyDate : FormatHelper.day(date!)),
                  onPressed: onPickDate,
                  onDeleted: date == null ? null : onClearDate,
                ),
                for (final entry in statuses.entries) ...[
                  SizedBox(width: AppSpacing.s8),
                  ChoiceChip(
                    key: BookingsKeys.statusChip(entry.key ?? 'all'),
                    label: Text(entry.value),
                    selected: status == entry.key,
                    onSelected: (_) => onStatus(entry.key),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
