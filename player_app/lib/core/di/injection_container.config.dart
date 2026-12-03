// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format width=80

// **************************************************************************
// InjectableConfigGenerator
// **************************************************************************

// ignore_for_file: type=lint
// coverage:ignore-file

// ignore_for_file: no_leading_underscores_for_library_prefixes

import 'package:dio/dio.dart' as _i361;
import 'package:flutter_secure_storage/flutter_secure_storage.dart' as _i558;
import 'package:get_it/get_it.dart' as _i174;
import 'package:go_router/go_router.dart' as _i583;
import 'package:injectable/injectable.dart' as _i526;
import 'package:material_ui/material_ui.dart' as _i818;
import 'package:player_app/core/di/register_module.dart' as _i280;
import 'package:player_app/core/helpers/dialog_helper.dart' as _i125;
import 'package:player_app/core/helpers/snack_bar_helper.dart' as _i218;
import 'package:player_app/core/l10n/locale_cubit.dart' as _i853;
import 'package:player_app/core/live/live_slots_service.dart' as _i767;
import 'package:player_app/core/monitoring/analytics_consent_cubit.dart'
    as _i729;
import 'package:player_app/core/monitoring/monitoring_service.dart' as _i466;
import 'package:player_app/core/network/api_manager.dart' as _i527;
import 'package:player_app/core/network/dio_factory.dart' as _i996;
import 'package:player_app/core/push/push_service.dart' as _i152;
import 'package:player_app/core/storage/secure_storage_helper.dart' as _i65;
import 'package:player_app/features/auth/data/datasources/auth_remote_data_source.dart'
    as _i293;
import 'package:player_app/features/auth/data/repositories/auth_repository_impl.dart'
    as _i415;
import 'package:player_app/features/auth/domain/repositories/auth_repository.dart'
    as _i831;
import 'package:player_app/features/auth/presentation/cubit/forgot_cubit/forgot_cubit.dart'
    as _i342;
import 'package:player_app/features/auth/presentation/cubit/login_cubit/login_cubit.dart'
    as _i803;
import 'package:player_app/features/auth/presentation/cubit/register_cubit/register_cubit.dart'
    as _i937;
import 'package:player_app/features/auth/presentation/cubit/splash_cubit/splash_cubit.dart'
    as _i769;
import 'package:player_app/features/bookings/data/datasources/bookings_remote_data_source.dart'
    as _i9;
import 'package:player_app/features/bookings/data/repositories/bookings_repository_impl.dart'
    as _i947;
import 'package:player_app/features/bookings/domain/repositories/bookings_repository.dart'
    as _i736;
import 'package:player_app/features/bookings/presentation/cubit/booking_details/booking_details_cubit.dart'
    as _i922;
import 'package:player_app/features/notifications/data/notifications_repository.dart'
    as _i67;
import 'package:player_app/features/notifications/presentation/cubit/notifications_cubit.dart'
    as _i420;
import 'package:player_app/features/profile/data/repositories/profile_repository_impl.dart'
    as _i495;
import 'package:player_app/features/profile/domain/repositories/profile_repository.dart'
    as _i283;
import 'package:player_app/features/profile/presentation/cubit/profile_cubit/profile_cubit.dart'
    as _i809;
import 'package:player_app/features/slots/data/datasources/slots_remote_data_source.dart'
    as _i1018;
import 'package:player_app/features/slots/data/repositories/slots_repository_impl.dart'
    as _i557;
import 'package:player_app/features/slots/domain/repositories/slots_repository.dart'
    as _i230;
import 'package:player_app/features/slots/presentation/cubit/hold_cubit/hold_cubit.dart'
    as _i986;
import 'package:player_app/features/slots/presentation/cubit/slots_cubit/slots_cubit.dart'
    as _i660;

extension GetItInjectableX on _i174.GetIt {
  // initializes the registration of main-scope dependencies inside of GetIt
  _i174.GetIt init({
    String? environment,
    _i526.EnvironmentFilter? environmentFilter,
  }) {
    final gh = _i526.GetItHelper(this, environment, environmentFilter);
    final registerModule = _$RegisterModule();
    gh.singleton<_i818.GlobalKey<_i818.NavigatorState>>(
      () => registerModule.navigatorKey,
    );
    gh.lazySingleton<_i558.FlutterSecureStorage>(
      () => registerModule.secureStorage,
    );
    gh.lazySingleton<_i65.SecureStorageHelper>(
      () => _i65.SecureStorageHelper(gh<_i558.FlutterSecureStorage>()),
    );
    gh.lazySingleton<_i853.LocaleCubit>(
      () => _i853.LocaleCubit(gh<_i65.SecureStorageHelper>()),
    );
    gh.lazySingleton<_i767.LiveSlotsService>(
      () => _i767.LiveSlotsService(gh<_i65.SecureStorageHelper>()),
    );
    gh.lazySingleton<_i466.MonitoringService>(
      () => _i466.MonitoringService(gh<_i65.SecureStorageHelper>()),
    );
    gh.singleton<_i583.GoRouter>(
      () => registerModule.router(gh<_i818.GlobalKey<_i818.NavigatorState>>()),
    );
    gh.lazySingleton<_i125.DialogHelper>(
      () => _i125.DialogHelper(gh<_i818.GlobalKey<_i818.NavigatorState>>()),
    );
    gh.lazySingleton<_i218.SnackBarHelper>(
      () => _i218.SnackBarHelper(gh<_i818.GlobalKey<_i818.NavigatorState>>()),
    );
    gh.lazySingleton<_i996.DioFactory>(
      () => _i996.DioFactory(
        gh<_i65.SecureStorageHelper>(),
        gh<_i583.GoRouter>(),
      ),
    );
    gh.singleton<_i361.Dio>(() => registerModule.dio(gh<_i996.DioFactory>()));
    gh.lazySingleton<_i729.AnalyticsConsentCubit>(
      () => _i729.AnalyticsConsentCubit(gh<_i466.MonitoringService>()),
    );
    gh.lazySingleton<_i527.ApiManager>(() => _i527.ApiManager(gh<_i361.Dio>()));
    gh.lazySingleton<_i152.PushService>(
      () => _i152.PushService(
        gh<_i527.ApiManager>(),
        gh<_i65.SecureStorageHelper>(),
      ),
    );
    gh.lazySingleton<_i293.AuthRemoteDataSource>(
      () => _i293.AuthRemoteDataSource(gh<_i527.ApiManager>()),
    );
    gh.lazySingleton<_i9.BookingsRemoteDataSource>(
      () => _i9.BookingsRemoteDataSource(gh<_i527.ApiManager>()),
    );
    gh.lazySingleton<_i67.NotificationsRepository>(
      () => _i67.NotificationsRepository(gh<_i527.ApiManager>()),
    );
    gh.lazySingleton<_i1018.SlotsRemoteDataSource>(
      () => _i1018.SlotsRemoteDataSource(gh<_i527.ApiManager>()),
    );
    gh.lazySingleton<_i831.AuthRepository>(
      () => _i415.AuthRepositoryImpl(
        gh<_i293.AuthRemoteDataSource>(),
        gh<_i65.SecureStorageHelper>(),
      ),
    );
    gh.lazySingleton<_i736.BookingsRepository>(
      () => _i947.BookingsRepositoryImpl(gh<_i9.BookingsRemoteDataSource>()),
    );
    gh.factory<_i420.NotificationsCubit>(
      () => _i420.NotificationsCubit(gh<_i67.NotificationsRepository>()),
    );
    gh.lazySingleton<_i230.SlotsRepository>(
      () => _i557.SlotsRepositoryImpl(gh<_i1018.SlotsRemoteDataSource>()),
    );
    gh.factory<_i342.ForgotCubit>(
      () => _i342.ForgotCubit(gh<_i831.AuthRepository>()),
    );
    gh.factory<_i803.LoginCubit>(
      () => _i803.LoginCubit(gh<_i831.AuthRepository>()),
    );
    gh.factory<_i937.RegisterCubit>(
      () => _i937.RegisterCubit(gh<_i831.AuthRepository>()),
    );
    gh.factory<_i769.SplashCubit>(
      () => _i769.SplashCubit(gh<_i831.AuthRepository>()),
    );
    gh.lazySingleton<_i283.ProfileRepository>(
      () => _i495.ProfileRepositoryImpl(
        gh<_i527.ApiManager>(),
        gh<_i65.SecureStorageHelper>(),
        gh<_i152.PushService>(),
      ),
    );
    gh.factory<_i986.HoldCubit>(
      () => _i986.HoldCubit(gh<_i230.SlotsRepository>()),
    );
    gh.factory<_i660.SlotsCubit>(
      () => _i660.SlotsCubit(gh<_i230.SlotsRepository>()),
    );
    gh.factory<_i809.ProfileCubit>(
      () => _i809.ProfileCubit(gh<_i283.ProfileRepository>()),
    );
    gh.factory<_i922.BookingDetailsCubit>(
      () => _i922.BookingDetailsCubit(gh<_i736.BookingsRepository>()),
    );
    return this;
  }
}

class _$RegisterModule extends _i280.RegisterModule {}
