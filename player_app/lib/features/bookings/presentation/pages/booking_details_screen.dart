import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/spacing_constants.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/helpers/dialog_helper.dart';
import '../../../../core/helpers/format_helper.dart';
import '../../../../core/helpers/snack_bar_helper.dart';
import '../../../../core/l10n/l10n_extension.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_loading_indicator.dart';
import '../../../../core/widgets/error_state_widget.dart';
import '../cubit/booking_details/booking_details_cubit.dart';
import '../widgets/booking_status_chip.dart';
import '../widgets/cancel_section.dart';

class BookingDetailsScreen extends StatelessWidget {
  final String bookingId;
  const BookingDetailsScreen({super.key, required this.bookingId});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => getIt<BookingDetailsCubit>()..load(bookingId),
      child: _View(bookingId: bookingId),
    );
  }
}

class _View extends StatelessWidget {
  final String bookingId;
  const _View({required this.bookingId});

  Future<void> _cancel(BuildContext context) async {
    final l10n = context.l10n;
    final cubit = context.read<BookingDetailsCubit>();
    final ok = await getIt<DialogHelper>().showConfirmDialog(
      title: l10n.cancelBooking,
      message: l10n.cancelConfirm,
      confirmLabel: l10n.yes,
      cancelLabel: l10n.no,
    );
    if (!ok) return;
    final error = await cubit.cancel();
    getIt<SnackBarHelper>().showInfo(error ?? l10n.bookingCancelledMsg);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.bookingDetails)),
      body: SafeArea(
        child: BlocBuilder<BookingDetailsCubit, BookingDetailsState>(
          builder: (context, state) {
            if (state.loading) return const AppLoadingIndicator();
            final b = state.booking;
            if (b == null) {
              return ErrorStateWidget(message: state.error ?? '', onRetry: () => context.read<BookingDetailsCubit>().load(bookingId));
            }
            return ListView(
              padding: EdgeInsetsDirectional.all(AppSpacing.s16),
              children: [
                Align(alignment: AlignmentDirectional.centerStart, child: BookingStatusChip(status: b.status)),
                SizedBox(height: AppSpacing.v16),
                Text(FormatHelper.fullDate(FormatHelper.pitchDateOf(b.startsAt)), style: AppTextStyles.bodyMedium),
                Text(FormatHelper.timeRange(l10n, b.startsAt, b.endsAt), style: AppTextStyles.headlineMedium),
                SizedBox(height: AppSpacing.v8),
                Text(FormatHelper.price(l10n, b.price), style: AppTextStyles.titleMedium),
                SizedBox(height: AppSpacing.v8),
                Text(l10n.cashAtPitch, style: AppTextStyles.bodyMedium),
                if (b.cancelledByAdmin) ...[
                  SizedBox(height: AppSpacing.v16),
                  Text(l10n.cancelledByAdmin, style: AppTextStyles.titleMedium),
                  if (b.cancelReason != null && b.cancelReason!.isNotEmpty) Text(b.cancelReason!, style: AppTextStyles.bodyMedium),
                ],
                SizedBox(height: AppSpacing.v24),
                CancelSection(booking: b, contactPhone: state.contactPhone, cancelling: state.cancelling, onCancel: () => _cancel(context)),
              ],
            );
          },
        ),
      ),
    );
  }
}
