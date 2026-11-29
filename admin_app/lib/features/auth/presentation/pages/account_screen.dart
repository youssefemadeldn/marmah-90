import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/spacing_constants.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/helpers/dialog_helper.dart';
import '../../../../core/l10n/l10n_extension.dart';
import '../../../../core/l10n/locale_cubit.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../cubit/session_cubit/session_cubit.dart';
import '../cubit/session_cubit/session_state.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});

  Future<void> _confirmLogout(BuildContext context) async {
    final l10n = context.l10n;
    final cubit = context.read<SessionCubit>();
    final ok = await getIt<DialogHelper>().showConfirmDialog(
      title: l10n.logout,
      message: l10n.logoutConfirm,
      confirmLabel: l10n.logout,
      cancelLabel: l10n.cancel,
      destructive: true,
    );
    if (ok) await cubit.logout();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final locale = context.watch<LocaleCubit>().state.languageCode;
    return BlocListener<SessionCubit, SessionState>(
      listener: (context, state) {
        if (state is SessionEnded) context.go(AppRoutes.login);
      },
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.tabAccount)),
        body: SafeArea(
          child: ListView(
            padding: EdgeInsetsDirectional.all(AppSpacing.s16),
            children: [
              Text(l10n.language, style: AppTextStyles.labelLarge),
              SizedBox(height: AppSpacing.v8),
              SegmentedButton<String>(
                segments: [
                  ButtonSegment(value: 'ar', label: Text(l10n.languageArabic)),
                  ButtonSegment(value: 'en', label: Text(l10n.languageEnglish)),
                ],
                selected: {locale},
                onSelectionChanged: (s) => context.read<LocaleCubit>().change(s.first),
              ),
              SizedBox(height: AppSpacing.v32),
              OutlinedButton.icon(
                onPressed: () => _confirmLogout(context),
                icon: const Icon(LucideIcons.logOutDir, color: AppColors.error),
                label: Text(l10n.logout, style: AppTextStyles.labelLarge.copyWith(color: AppColors.error)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
