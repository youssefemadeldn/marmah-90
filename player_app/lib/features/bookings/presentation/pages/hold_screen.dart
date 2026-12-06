import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/spacing_constants.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/helpers/dialog_helper.dart';
import '../../../../core/helpers/format_helper.dart';
import '../../../../core/keys.dart';
import '../../../../core/helpers/snack_bar_helper.dart';
import '../../../../core/l10n/l10n_extension.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/router/args/hold_args.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../domain/repositories/bookings_repository.dart';
import '../cubit/hold_timer/hold_flow_cubit.dart';
import '../cubit/hold_timer/hold_flow_state.dart';
import '../../../../core/widgets/loading_button.dart';

class HoldScreen extends StatelessWidget {
  final HoldArgs args;
  const HoldScreen({super.key, required this.args});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => HoldFlowCubit(getIt<BookingsRepository>(), bookingId: args.bookingId, holdExpiresAt: args.holdExpiresAt),
      child: _HoldView(args: args),
    );
  }
}

class _HoldView extends StatelessWidget {
  final HoldArgs args;
  const _HoldView({required this.args});

  Future<void> _onState(BuildContext context, HoldFlowState state) async {
    final l10n = context.l10n;
    switch (state.phase) {
      case HoldPhase.confirmed:
        getIt<SnackBarHelper>().showSuccess(l10n.bookingConfirmedMsg);
        // Notification permission is asked once at first home open. To also ask after a booking,
        // call getIt<PushService>().requestAndRegister() here (not awaited).
        context.go(AppRoutes.myBookings);
      case HoldPhase.cancelled:
        getIt<SnackBarHelper>().showInfo(l10n.holdCancelled);
        context.go(AppRoutes.home);
      case HoldPhase.expired:
        await getIt<DialogHelper>().showAppDialog(title: l10n.holdReleased, message: l10n.holdReleasedHint, okLabel: l10n.ok);
        if (context.mounted) context.go(AppRoutes.home);
      case HoldPhase.holding:
        if (state.errorMessage != null) getIt<SnackBarHelper>().showError(state.errorMessage!);
      default:
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cubit = context.read<HoldFlowCubit>();
    return PopScope(
      canPop: false,
      child: BlocConsumer<HoldFlowCubit, HoldFlowState>(
        listenWhen: (p, c) => p.phase != c.phase || p.errorMessage != c.errorMessage,
        listener: _onState,
        builder: (context, state) => Scaffold(
          appBar: AppBar(title: Text(l10n.holdTitle), automaticallyImplyLeading: false),
          body: SafeArea(
            child: Padding(
              padding: EdgeInsetsDirectional.all(AppSpacing.s24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Spacer(),
                  Text(l10n.holdHint, textAlign: TextAlign.center, style: AppTextStyles.bodyMedium),
                  SizedBox(height: AppSpacing.v16),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(
                      FormatHelper.countdown(state.remaining),
                      textAlign: TextAlign.center,
                      key: HoldKeys.countdown,
                      style: AppTextStyles.displayLarge.copyWith(color: state.remaining.inMinutes < 1 ? AppColors.error : AppColors.primary),
                    ),
                  ),
                  SizedBox(height: AppSpacing.v24),
                  Text(FormatHelper.fullDate(FormatHelper.pitchDateOf(args.startsAt)), textAlign: TextAlign.center, style: AppTextStyles.bodyMedium),
                  Text(FormatHelper.timeRange(l10n, args.startsAt, args.endsAt), textAlign: TextAlign.center, style: AppTextStyles.headlineSmall),
                  SizedBox(height: AppSpacing.v8),
                  Text(FormatHelper.price(l10n, args.price), textAlign: TextAlign.center, style: AppTextStyles.titleMedium),
                  SizedBox(height: AppSpacing.v8),
                  Text(l10n.cashAtPitch, textAlign: TextAlign.center, style: AppTextStyles.bodySmall),
                  const Spacer(),
                  LoadingButton(
                    key: HoldKeys.confirmButton,
                    onPressed: state.phase == HoldPhase.holding ? cubit.confirm : null,
                    loading: state.phase == HoldPhase.confirming,
                    label: l10n.confirmBooking,
                  ),
                  SizedBox(height: AppSpacing.v12),
                  OutlinedButton(
                    key: HoldKeys.releaseButton,
                    onPressed: state.phase == HoldPhase.holding ? cubit.cancel : null,
                    child: Text(l10n.releaseSlot),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
