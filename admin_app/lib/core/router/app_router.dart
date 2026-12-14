import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/announcements/domain/entities/announcement.dart';
import '../../features/announcements/presentation/cubit/announcements_list_cubit/announcements_list_cubit.dart';
import '../../features/announcements/presentation/cubit/compose_cubit/compose_cubit.dart';
import '../../features/announcements/presentation/pages/announcements_screen/announcements_screen.dart';
import '../../features/announcements/presentation/pages/compose_screen/compose_screen.dart';
import '../../features/auth/presentation/cubit/login_cubit/login_cubit.dart';
import '../../features/auth/presentation/cubit/session_cubit/session_cubit.dart';
import '../../features/auth/presentation/cubit/splash_cubit/splash_cubit.dart';
import '../../features/auth/presentation/pages/account_screen.dart';
import '../../features/auth/presentation/pages/login_screen.dart';
import '../../features/club/presentation/pages/register_club_screen.dart';
import '../../features/auth/presentation/pages/splash_screen.dart';
import '../../features/bookings/presentation/cubit/booking_action_cubit/booking_action_cubit.dart';
import '../../features/bookings/presentation/cubit/bookings_list_cubit/bookings_list_cubit.dart';
import '../../features/bookings/presentation/pages/add_booking_screen/add_booking_screen.dart';
import '../../features/bookings/presentation/pages/bookings_screen/bookings_screen.dart';
import '../../features/bookings/presentation/pages/cancel_booking_screen/cancel_booking_screen.dart';
import '../../features/schedule/presentation/cubit/schedule_action_cubit/schedule_action_cubit.dart';
import '../../features/schedule/presentation/cubit/schedule_list_cubit/schedule_list_cubit.dart';
import '../../features/schedule/presentation/pages/generate_prices_screen/generate_prices_screen.dart';
import '../../features/schedule/presentation/pages/schedule_screen/schedule_screen.dart';
import '../../features/schedule/presentation/pages/slot_editor_screen/slot_editor_screen.dart';
import '../../features/settings/presentation/cubit/settings_cubit/settings_cubit.dart';
import '../../features/settings/presentation/cubit/settings_save_cubit/settings_save_cubit.dart';
import '../../features/settings/presentation/pages/settings_screen/settings_screen.dart';
import '../../features/users/presentation/cubit/block_user_cubit/block_user_cubit.dart';
import '../../features/users/presentation/cubit/users_list_cubit/users_list_cubit.dart';
import '../../features/users/presentation/pages/users_screen.dart';
import '../di/injection_container.dart';
import '../widgets/main_shell.dart';
import 'app_routes.dart';
import 'args/add_booking_args.dart';
import 'args/cancel_booking_args.dart';
import 'args/slot_editor_args.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class AppRouter {
  const AppRouter._();

  static GoRouter router(GlobalKey<NavigatorState> navigatorKey) => GoRouter(
        navigatorKey: navigatorKey,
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
            path: AppRoutes.registerClub,
            name: AppRoutes.registerClub,
            builder: (_, _) => const RegisterClubScreen(),
          ),
          StatefulShellRoute.indexedStack(
            builder: (context, state, shell) => MainShell(shell: shell),
            branches: [
              StatefulShellBranch(routes: [
                GoRoute(
                  path: AppRoutes.schedule,
                  name: AppRoutes.schedule,
                  builder: (_, _) => MultiBlocProvider(
                    providers: [
                      BlocProvider(create: (_) => getIt<ScheduleListCubit>()),
                      BlocProvider(create: (_) => getIt<ScheduleActionCubit>()),
                    ],
                    child: const ScheduleScreen(),
                  ),
                ),
              ]),
              StatefulShellBranch(routes: [
                GoRoute(
                  path: AppRoutes.bookings,
                  name: AppRoutes.bookings,
                  builder: (_, _) => BlocProvider(create: (_) => getIt<BookingsListCubit>(), child: const BookingsScreen()),
                ),
              ]),
              StatefulShellBranch(routes: [
                GoRoute(
                  path: AppRoutes.users,
                  name: AppRoutes.users,
                  builder: (_, _) => MultiBlocProvider(
                    providers: [
                      BlocProvider(create: (_) => getIt<UsersListCubit>()),
                      BlocProvider(create: (_) => getIt<BlockUserCubit>()),
                    ],
                    child: const UsersScreen(),
                  ),
                ),
              ]),
              StatefulShellBranch(routes: [
                GoRoute(
                  path: AppRoutes.settings,
                  name: AppRoutes.settings,
                  builder: (_, _) => MultiBlocProvider(
                    providers: [
                      BlocProvider(create: (_) => getIt<SettingsCubit>()),
                      BlocProvider(create: (_) => getIt<SettingsSaveCubit>()),
                    ],
                    child: const SettingsScreen(),
                  ),
                ),
              ]),
              StatefulShellBranch(routes: [
                GoRoute(
                  path: AppRoutes.account,
                  name: AppRoutes.account,
                  builder: (_, _) => BlocProvider(create: (_) => getIt<SessionCubit>(), child: const AccountScreen()),
                ),
              ]),
            ],
          ),
          GoRoute(
            path: AppRoutes.announcements,
            name: AppRoutes.announcements,
            builder: (_, _) => BlocProvider(create: (_) => getIt<AnnouncementsListCubit>(), child: const AnnouncementsScreen()),
          ),
          GoRoute(
            path: AppRoutes.announcementCompose,
            name: AppRoutes.announcementCompose,
            builder: (_, state) => BlocProvider(
              create: (_) => getIt<ComposeCubit>(),
              child: ComposeScreen(template: state.extra is AnnouncementTemplate ? state.extra as AnnouncementTemplate : null),
            ),
          ),
          GoRoute(
            path: AppRoutes.addBooking,
            name: AppRoutes.addBooking,
            builder: (_, state) {
              final args = state.extra;
              if (args is! AddBookingArgs) return _unknown(state);
              return BlocProvider(create: (_) => getIt<BookingActionCubit>(), child: AddBookingScreen(args: args));
            },
          ),
          GoRoute(
            path: AppRoutes.cancelBooking,
            name: AppRoutes.cancelBooking,
            builder: (_, state) {
              final args = state.extra;
              if (args is! CancelBookingArgs) return _unknown(state);
              return BlocProvider(create: (_) => getIt<BookingActionCubit>(), child: CancelBookingScreen(args: args));
            },
          ),
          GoRoute(
            path: AppRoutes.slotEditor,
            name: AppRoutes.slotEditor,
            builder: (_, state) {
              final args = state.extra;
              if (args is! SlotEditorArgs) return _unknown(state);
              return BlocProvider(create: (_) => getIt<ScheduleActionCubit>(), child: SlotEditorScreen(args: args));
            },
          ),
          GoRoute(
            path: AppRoutes.generatePrices,
            name: AppRoutes.generatePrices,
            builder: (_, state) {
              final date = state.extra;
              if (date is! DateTime) return _unknown(state);
              return BlocProvider(create: (_) => getIt<ScheduleActionCubit>(), child: GeneratePricesScreen(initialDate: date));
            },
          ),
        ],
      );

  static Widget _unknown(GoRouterState state) => const _UnknownScreen();
}

class _UnknownScreen extends StatelessWidget {
  const _UnknownScreen();

  @override
  Widget build(BuildContext context) => const Scaffold(body: Center(child: Icon(LucideIcons.circleAlert)));
}
