import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../core/constants/spacing_constants.dart';
import '../../../../../core/di/injection_container.dart';
import '../../../../../core/helpers/dialog_helper.dart';
import '../../../../../core/helpers/format_helper.dart';
import '../../../../../core/keys.dart';
import '../../../../../core/helpers/snack_bar_helper.dart';
import '../../../../../core/l10n/l10n_extension.dart';
import '../../../../../core/router/args/cancel_booking_args.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_text_styles.dart';
import '../../cubit/booking_action_cubit/booking_action_cubit.dart';
import '../../cubit/booking_action_cubit/booking_action_state.dart';
import '../../../../../core/widgets/loading_button.dart';

class CancelBookingScreen extends StatefulWidget {
  final CancelBookingArgs args;
  const CancelBookingScreen({super.key, required this.args});

  @override
  State<CancelBookingScreen> createState() => _CancelBookingScreenState();
}

class _CancelBookingScreenState extends State<CancelBookingScreen> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final l10n = context.l10n;
    final cubit = context.read<BookingActionCubit>();
    final ok = await getIt<DialogHelper>().showConfirmDialog(
      title: l10n.cancelBookingTitle,
      message: l10n.cancelBookingConfirm(widget.args.customerName),
      confirmLabel: l10n.cancelBookingYes,
      cancelLabel: l10n.keepBooking,
      destructive: true,
    );
    if (ok) await cubit.cancel(widget.args.bookingId, reason: _reason.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final args = widget.args;
    return BlocConsumer<BookingActionCubit, BookingActionState>(
      listener: (context, state) {
        if (state is BookingActionSuccess) {
          getIt<SnackBarHelper>().showSuccess(l10n.bookingCancelledDone);
          context.pop(true);
        }
        if (state is BookingActionError) getIt<SnackBarHelper>().showError(state.message);
      },
      builder: (context, state) {
        final loading = state is BookingActionLoading;
        return Scaffold(
          appBar: AppBar(title: Text(l10n.cancelBookingTitle)),
          body: SafeArea(
            child: ListView(
              padding: EdgeInsetsDirectional.all(AppSpacing.s16),
              children: [
                Text(args.customerName, style: AppTextStyles.titleLarge),
                Text(FormatHelper.phone(args.customerPhone), style: AppTextStyles.bodyMedium),
                SizedBox(height: AppSpacing.v12),
                Text(FormatHelper.fullDate(FormatHelper.pitchDateOf(args.startsAt)), style: AppTextStyles.bodyLarge),
                Text(FormatHelper.timeRange(l10n, args.startsAt, args.endsAt), style: AppTextStyles.bodyLarge),
                Text(FormatHelper.price(l10n, args.price), style: AppTextStyles.bodyMedium),
                SizedBox(height: AppSpacing.v24),
                TextField(
                  key: CancelBookingKeys.reasonField,
                  controller: _reason,
                  maxLength: 200,
                  maxLines: 3,
                  decoration: InputDecoration(labelText: l10n.reasonOptional),
                ),
                SizedBox(height: AppSpacing.v16),
                LoadingButton(
                  key: CancelBookingKeys.submitButton,
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
                  onPressed: _submit,
                  loading: loading,
                  label: l10n.cancelBookingYes,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
