import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/spacing_constants.dart';
import '../../../../core/l10n/l10n_extension.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../cubit/splash_cubit/splash_cubit.dart';
import '../cubit/splash_cubit/splash_state.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    context.read<SplashCubit>().check();
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<SplashCubit, SplashState>(
      listener: (context, state) => switch (state) {
        SplashAuthenticated() => context.go(AppRoutes.schedule),
        SplashUnauthenticated() => context.go(AppRoutes.login),
        SplashChecking() => null,
      },
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.sports_soccer, size: 72.w, color: AppColors.primary),
                SizedBox(height: AppSpacing.v16),
                Text(context.l10n.appName, style: AppTextStyles.headlineMedium),
                Text(context.l10n.adminSubtitle, style: AppTextStyles.bodyMedium),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
