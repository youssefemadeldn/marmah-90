import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../../core/constants/spacing_constants.dart';
import '../../../../../core/di/injection_container.dart';
import '../../../../../core/helpers/format_helper.dart';
import '../../../../../core/keys.dart';
import '../../../../../core/l10n/l10n_extension.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_text_styles.dart';
import '../../../../bookings/domain/entities/booking.dart';
import '../../../../bookings/domain/repositories/bookings_repository.dart';

/// Home banner for a live hold: countdown, slot time and price, and Resume back
/// into the confirm flow. Data comes from GET /bookings/mine?scope=upcoming and
/// is refetched whenever the parent bumps [refreshTick] (live poke or fallback
/// poll), so a hold confirmed or expired elsewhere disappears within a beat.
class HoldBanner extends StatefulWidget {
  /// Bump to make the banner refetch from the server.
  final int refreshTick;
  final void Function(Booking booking) onResume;

  const HoldBanner({super.key, required this.refreshTick, required this.onResume});

  @override
  State<HoldBanner> createState() => _HoldBannerState();
}

class _HoldBannerState extends State<HoldBanner> {
  Booking? _hold;

  /// Set once when the countdown hits zero; cleared when the server says so.
  bool _countdownEnded = false;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _load();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void didUpdateWidget(HoldBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshTick != widget.refreshTick) _load();
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final result = await getIt<BookingsRepository>().mine(BookingScope.upcoming, 1);
    if (!mounted) return;
    result.fold(
      (_) {}, // keep whatever is on screen; the next tick retries
      (page) {
        final now = DateTime.now();
        final hold = page.items.where((b) => b.isResumableHold(now)).firstOrNull;
        setState(() {
          _hold = hold;
          if (hold != null) _countdownEnded = false;
        });
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final hold = _hold;
    if (hold == null || hold.holdExpiresAt == null) return const SizedBox.shrink();
    final l10n = context.l10n;
    final remaining = hold.holdExpiresAt!.difference(DateTime.now());
    if (remaining.isNegative && !_countdownEnded) _countdownEnded = true;

    return Container(
      margin: EdgeInsetsDirectional.fromSTEB(AppSpacing.s16, 0, AppSpacing.s16, AppSpacing.v8),
      padding: EdgeInsetsDirectional.all(AppSpacing.s12),
      decoration: BoxDecoration(
        color: AppColors.brandLime,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _countdownEnded ? l10n.holdReleased : l10n.holdBannerTitle,
                  style: AppTextStyles.titleMedium.copyWith(color: AppColors.brandInk),
                ),
                SizedBox(height: AppSpacing.v4),
                Text(
                  _countdownEnded
                      ? l10n.holdReleasedHint
                      : '${FormatHelper.timeRange(l10n, hold.startsAt, hold.endsAt)} · '
                          '${FormatHelper.price(l10n, hold.price)} · '
                          '${l10n.holdExpiresIn(FormatHelper.countdown(remaining))}',
                  style: AppTextStyles.bodyMedium.copyWith(color: AppColors.brandInk),
                ),
              ],
            ),
          ),
          if (!_countdownEnded) ...[
            SizedBox(width: AppSpacing.s8),
            FilledButton(
              key: HomeKeys.holdBannerResumeButton,
              style: FilledButton.styleFrom(backgroundColor: AppColors.brandInk, foregroundColor: AppColors.brandLime),
              onPressed: () => widget.onResume(hold),
              child: Text(l10n.resumeHold),
            ),
          ],
        ],
      ),
    );
  }
}
