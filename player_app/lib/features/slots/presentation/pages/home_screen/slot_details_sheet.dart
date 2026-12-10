import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../core/constants/spacing_constants.dart';
import '../../../../../core/helpers/format_helper.dart';
import '../../../../../core/keys.dart';
import '../../../../../core/l10n/l10n_extension.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_text_styles.dart';
import '../../../domain/entities/slot.dart';
import '../../cubit/hold_cubit/hold_cubit.dart';
import '../../cubit/hold_cubit/hold_state.dart';
import '../../../../../core/widgets/loading_button.dart';

import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Closes the modal route that holds [context]. Safe when that route is already gone or is not on top
/// (for example a dialog opened over it). It never pops any other route, so it can not empty the navigator.
void closeOwnRoute(BuildContext context) {
  final route = ModalRoute.of(context);
  if (route == null || !route.isActive) return;
  if (route.isCurrent) {
    route.navigator?.pop();
  } else {
    route.navigator?.removeRoute(route);
  }
}

class SlotDetailsSheet extends StatelessWidget {
  final Slot slot;
  final DateTime date;
  const SlotDetailsSheet({super.key, required this.slot, required this.date});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return BlocListener<HoldCubit, HoldState>(
      listenWhen: (_, s) => s is HoldSuccess || s is HoldError,
      listener: (context, _) => closeOwnRoute(context),
      child: Padding(
        padding: EdgeInsetsDirectional.all(AppSpacing.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(FormatHelper.fullDate(date), style: AppTextStyles.bodyMedium),
            SizedBox(height: AppSpacing.v4),
            Text(
              FormatHelper.timeRange(l10n, slot.startsAt, slot.endsAt),
              style: AppTextStyles.headlineSmall,
            ),
            SizedBox(height: AppSpacing.v8),
            Text(
              FormatHelper.price(l10n, slot.price),
              style: AppTextStyles.titleMedium.copyWith(
                color: AppColors.primary,
              ),
            ),
            SizedBox(height: AppSpacing.v8),
            Row(
              children: [
                const Icon(
                  LucideIcons.banknote,
                  size: 18,
                  color: AppColors.textSecondary,
                ),
                SizedBox(width: AppSpacing.s8),
                Expanded(
                  child: Text(
                    l10n.cashAtPitch,
                    style: AppTextStyles.bodyMedium,
                  ),
                ),
              ],
            ),
            SizedBox(height: AppSpacing.v24),
            BlocBuilder<HoldCubit, HoldState>(
              builder: (context, state) => LoadingButton(
                key: SlotSheetKeys.bookButton,
                onPressed: () => context.read<HoldCubit>().hold(slot.id),
                loading: state is HoldLoading,
                label: l10n.book,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
