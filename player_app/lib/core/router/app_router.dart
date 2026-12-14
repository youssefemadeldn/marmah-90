import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/auth/presentation/cubit/forgot_cubit/forgot_cubit.dart';
import '../../features/auth/presentation/cubit/login_cubit/login_cubit.dart';
import '../../features/auth/presentation/cubit/register_cubit/register_cubit.dart';
import '../../features/auth/presentation/cubit/splash_cubit/splash_cubit.dart';
import '../../features/auth/presentation/pages/forgot_password_screen.dart';
import '../../features/auth/presentation/pages/login_screen.dart';
import '../../features/auth/presentation/pages/register_screen.dart';
import '../../features/auth/presentation/pages/splash_screen.dart';
import '../../features/bookings/presentation/pages/booking_details_screen.dart';
import '../../features/bookings/presentation/pages/hold_screen.dart';
import '../../features/bookings/presentation/pages/my_bookings_screen.dart';
import '../../features/notifications/presentation/cubit/notifications_cubit.dart';
import '../../features/notifications/presentation/pages/notifications_screen.dart';
import '../../features/profile/presentation/cubit/profile_cubit/profile_cubit.dart';
import '../../features/profile/presentation/pages/profile_screen.dart';
import '../../features/profile/presentation/pages/privacy_screen.dart';
import '../../features/slots/presentation/cubit/hold_cubit/hold_cubit.dart';
import '../../features/slots/presentation/cubit/slots_cubit/slots_cubit.dart';
import '../../features/clubs/presentation/cubit/clubs_list_cubit/clubs_list_cubit.dart';
import '../../features/clubs/presentation/pages/clubs_list_screen.dart';
import '../../features/slots/presentation/pages/home_screen/home_screen.dart';
import '../di/injection_container.dart';
import '../monitoring/monitoring_service.dart';
import '../widgets/main_shell.dart';
import 'app_routes.dart';
import 'args/hold_args.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class AppRouter {
  const AppRouter._();

  static GoRouter router(GlobalKey<NavigatorState> navigatorKey) => GoRouter(
        navigatorKey: navigatorKey,
        observers: [AppAnalytics.observer],
        initialLocation: AppRoutes.splash,
        errorBuilder: (context, state) => const _UnknownScreen(),
        routes: [
          GoRoute(
            path: AppRoutes.splash,
            name: AppRoutes.splash,
            builder: (_, _) => BlocProvider(create: (_) => getIt<SplashCubit>(), child: const SplashScreen()),
          ),
          GoRoute(
            path: AppRoutes.login,
            name: AppRoutes.login,
            builder: (_, _) => BlocProvider(create: (_) => getIt<LoginCubit>(), child: const LoginScreen()),
          ),
          GoRoute(
            path: AppRoutes.register,
            name: AppRoutes.register,
            builder: (_, _) => BlocProvider(create: (_) => getIt<RegisterCubit>(), child: const RegisterScreen()),
          ),
          GoRoute(
            path: AppRoutes.forgotPassword,
            name: AppRoutes.forgotPassword,
            builder: (_, _) => BlocProvider(create: (_) => getIt<ForgotCubit>(), child: const ForgotPasswordScreen()),
          ),
          StatefulShellRoute.indexedStack(
            builder: (context, state, shell) => MainShell(shell: shell),
            branches: [
              StatefulShellBranch(routes: [
                GoRoute(
                  path: AppRoutes.home,
                  name: AppRoutes.home,
                  builder: (_, _) => BlocProvider(
                    create: (_) => getIt<ClubsListCubit>(),
                    child: const ClubsListScreen(),
                  ),
                  routes: [
                    GoRoute(
                      path: 'club/:id',
                      builder: (_, state) => MultiBlocProvider(
                        providers: [
                          BlocProvider(create: (_) => getIt<SlotsCubit>()),
                          BlocProvider(create: (_) => getIt<HoldCubit>()),
                        ],
                        child: HomeScreen(clubId: state.pathParameters['id']),
                      ),
                    ),
                  ],
                ),
              ]),
              StatefulShellBranch(routes: [
                GoRoute(path: AppRoutes.myBookings, name: AppRoutes.myBookings, builder: (_, _) => const MyBookingsScreen()),
              ]),
              StatefulShellBranch(routes: [
                GoRoute(
                  path: AppRoutes.profile,
                  name: AppRoutes.profile,
                  builder: (_, _) => BlocProvider(create: (_) => getIt<ProfileCubit>(), child: const ProfileScreen()),
                ),
              ]),
            ],
          ),
          GoRoute(
            path: AppRoutes.notifications,
            name: AppRoutes.notifications,
            builder: (_, _) => BlocProvider(create: (_) => getIt<NotificationsCubit>(), child: const NotificationsScreen()),
          ),
          GoRoute(
            path: AppRoutes.privacy,
            name: AppRoutes.privacy,
            builder: (_, _) => const PrivacyScreen(),
          ),
          GoRoute(
            path: AppRoutes.hold,
            name: AppRoutes.hold,
            builder: (_, state) {
              final args = state.extra;
              if (args is! HoldArgs) return const _UnknownScreen();
              return HoldScreen(args: args);
            },
          ),
          GoRoute(
            path: AppRoutes.bookingDetails,
            name: AppRoutes.bookingDetails,
            builder: (_, state) => BookingDetailsScreen(bookingId: state.pathParameters['id']!),
          ),
        ],
      );
}

class _UnknownScreen extends StatelessWidget {
  const _UnknownScreen();

  @override
  Widget build(BuildContext context) => const Scaffold(body: Center(child: Icon(LucideIcons.circleAlert)));
}
