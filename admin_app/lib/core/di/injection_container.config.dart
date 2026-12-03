// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format width=80

// **************************************************************************
// InjectableConfigGenerator
// **************************************************************************

// ignore_for_file: type=lint
// coverage:ignore-file

// ignore_for_file: no_leading_underscores_for_library_prefixes

import 'package:admin_app/core/di/register_module.dart' as _i744;
import 'package:admin_app/core/helpers/dialog_helper.dart' as _i599;
import 'package:admin_app/core/helpers/snack_bar_helper.dart' as _i185;
import 'package:admin_app/core/l10n/locale_cubit.dart' as _i76;
import 'package:admin_app/core/live/live_slots_service.dart' as _i435;
import 'package:admin_app/core/network/api_manager.dart' as _i79;
import 'package:admin_app/core/network/dio_factory.dart' as _i115;
import 'package:admin_app/core/storage/secure_storage_helper.dart' as _i428;
import 'package:admin_app/features/announcements/data/datasources/announcements_remote_data_source.dart'
    as _i1012;
import 'package:admin_app/features/announcements/data/repositories/announcements_repository_impl.dart'
    as _i304;
import 'package:admin_app/features/announcements/domain/repositories/announcements_repository.dart'
    as _i523;
import 'package:admin_app/features/announcements/presentation/cubit/announcements_list_cubit/announcements_list_cubit.dart'
    as _i78;
import 'package:admin_app/features/announcements/presentation/cubit/compose_cubit/compose_cubit.dart'
    as _i711;
import 'package:admin_app/features/auth/data/datasources/auth_remote_data_source.dart'
    as _i344;
import 'package:admin_app/features/auth/data/repositories/auth_repository_impl.dart'
    as _i453;
import 'package:admin_app/features/auth/domain/repositories/auth_repository.dart'
    as _i571;
import 'package:admin_app/features/auth/presentation/cubit/login_cubit/login_cubit.dart'
    as _i1008;
import 'package:admin_app/features/auth/presentation/cubit/session_cubit/session_cubit.dart'
    as _i889;
import 'package:admin_app/features/auth/presentation/cubit/splash_cubit/splash_cubit.dart'
    as _i933;
import 'package:admin_app/features/bookings/data/datasources/bookings_remote_data_source.dart'
    as _i172;
import 'package:admin_app/features/bookings/data/repositories/bookings_repository_impl.dart'
    as _i257;
import 'package:admin_app/features/bookings/domain/repositories/bookings_repository.dart'
    as _i249;
import 'package:admin_app/features/bookings/presentation/cubit/booking_action_cubit/booking_action_cubit.dart'
    as _i70;
import 'package:admin_app/features/bookings/presentation/cubit/bookings_list_cubit/bookings_list_cubit.dart'
    as _i554;
import 'package:admin_app/features/schedule/data/datasources/schedule_remote_data_source.dart'
    as _i618;
import 'package:admin_app/features/schedule/data/repositories/schedule_repository_impl.dart'
    as _i624;
import 'package:admin_app/features/schedule/domain/repositories/schedule_repository.dart'
    as _i643;
import 'package:admin_app/features/schedule/presentation/cubit/schedule_action_cubit/schedule_action_cubit.dart'
    as _i173;
import 'package:admin_app/features/schedule/presentation/cubit/schedule_list_cubit/schedule_list_cubit.dart'
    as _i649;
import 'package:admin_app/features/settings/data/datasources/settings_remote_data_source.dart'
    as _i178;
import 'package:admin_app/features/settings/data/repositories/settings_repository_impl.dart'
    as _i372;
import 'package:admin_app/features/settings/domain/repositories/settings_repository.dart'
    as _i147;
import 'package:admin_app/features/settings/presentation/cubit/settings_cubit/settings_cubit.dart'
    as _i1033;
import 'package:admin_app/features/settings/presentation/cubit/settings_save_cubit/settings_save_cubit.dart'
    as _i656;
import 'package:admin_app/features/users/data/datasources/users_remote_data_source.dart'
    as _i117;
import 'package:admin_app/features/users/data/repositories/users_repository_impl.dart'
    as _i862;
import 'package:admin_app/features/users/domain/repositories/users_repository.dart'
    as _i447;
import 'package:admin_app/features/users/presentation/cubit/block_user_cubit/block_user_cubit.dart'
    as _i83;
import 'package:admin_app/features/users/presentation/cubit/users_list_cubit/users_list_cubit.dart'
    as _i713;
import 'package:dio/dio.dart' as _i361;
import 'package:flutter_secure_storage/flutter_secure_storage.dart' as _i558;
import 'package:get_it/get_it.dart' as _i174;
import 'package:go_router/go_router.dart' as _i583;
import 'package:injectable/injectable.dart' as _i526;
import 'package:material_ui/material_ui.dart' as _i818;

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
    gh.lazySingleton<_i428.SecureStorageHelper>(
      () => _i428.SecureStorageHelper(gh<_i558.FlutterSecureStorage>()),
    );
    gh.lazySingleton<_i76.LocaleCubit>(
      () => _i76.LocaleCubit(gh<_i428.SecureStorageHelper>()),
    );
    gh.lazySingleton<_i435.LiveSlotsService>(
      () => _i435.LiveSlotsService(gh<_i428.SecureStorageHelper>()),
    );
    gh.singleton<_i583.GoRouter>(
      () => registerModule.router(gh<_i818.GlobalKey<_i818.NavigatorState>>()),
    );
    gh.lazySingleton<_i599.DialogHelper>(
      () => _i599.DialogHelper(gh<_i818.GlobalKey<_i818.NavigatorState>>()),
    );
    gh.lazySingleton<_i185.SnackBarHelper>(
      () => _i185.SnackBarHelper(gh<_i818.GlobalKey<_i818.NavigatorState>>()),
    );
    gh.lazySingleton<_i115.DioFactory>(
      () => _i115.DioFactory(
        gh<_i428.SecureStorageHelper>(),
        gh<_i583.GoRouter>(),
      ),
    );
    gh.singleton<_i361.Dio>(() => registerModule.dio(gh<_i115.DioFactory>()));
    gh.lazySingleton<_i79.ApiManager>(() => _i79.ApiManager(gh<_i361.Dio>()));
    gh.lazySingleton<_i1012.AnnouncementsRemoteDataSource>(
      () => _i1012.AnnouncementsRemoteDataSource(gh<_i79.ApiManager>()),
    );
    gh.lazySingleton<_i344.AuthRemoteDataSource>(
      () => _i344.AuthRemoteDataSource(gh<_i79.ApiManager>()),
    );
    gh.lazySingleton<_i172.BookingsRemoteDataSource>(
      () => _i172.BookingsRemoteDataSource(gh<_i79.ApiManager>()),
    );
    gh.lazySingleton<_i618.ScheduleRemoteDataSource>(
      () => _i618.ScheduleRemoteDataSource(gh<_i79.ApiManager>()),
    );
    gh.lazySingleton<_i178.SettingsRemoteDataSource>(
      () => _i178.SettingsRemoteDataSource(gh<_i79.ApiManager>()),
    );
    gh.lazySingleton<_i117.UsersRemoteDataSource>(
      () => _i117.UsersRemoteDataSource(gh<_i79.ApiManager>()),
    );
    gh.lazySingleton<_i147.SettingsRepository>(
      () => _i372.SettingsRepositoryImpl(gh<_i178.SettingsRemoteDataSource>()),
    );
    gh.lazySingleton<_i523.AnnouncementsRepository>(
      () => _i304.AnnouncementsRepositoryImpl(
        gh<_i1012.AnnouncementsRemoteDataSource>(),
      ),
    );
    gh.factory<_i1033.SettingsCubit>(
      () => _i1033.SettingsCubit(gh<_i147.SettingsRepository>()),
    );
    gh.factory<_i656.SettingsSaveCubit>(
      () => _i656.SettingsSaveCubit(gh<_i147.SettingsRepository>()),
    );
    gh.lazySingleton<_i643.ScheduleRepository>(
      () => _i624.ScheduleRepositoryImpl(gh<_i618.ScheduleRemoteDataSource>()),
    );
    gh.factory<_i173.ScheduleActionCubit>(
      () => _i173.ScheduleActionCubit(gh<_i643.ScheduleRepository>()),
    );
    gh.factory<_i649.ScheduleListCubit>(
      () => _i649.ScheduleListCubit(gh<_i643.ScheduleRepository>()),
    );
    gh.lazySingleton<_i249.BookingsRepository>(
      () => _i257.BookingsRepositoryImpl(gh<_i172.BookingsRemoteDataSource>()),
    );
    gh.lazySingleton<_i447.UsersRepository>(
      () => _i862.UsersRepositoryImpl(gh<_i117.UsersRemoteDataSource>()),
    );
    gh.factory<_i78.AnnouncementsListCubit>(
      () => _i78.AnnouncementsListCubit(gh<_i523.AnnouncementsRepository>()),
    );
    gh.factory<_i711.ComposeCubit>(
      () => _i711.ComposeCubit(gh<_i523.AnnouncementsRepository>()),
    );
    gh.lazySingleton<_i571.AuthRepository>(
      () => _i453.AuthRepositoryImpl(
        gh<_i344.AuthRemoteDataSource>(),
        gh<_i428.SecureStorageHelper>(),
      ),
    );
    gh.factory<_i83.BlockUserCubit>(
      () => _i83.BlockUserCubit(gh<_i447.UsersRepository>()),
    );
    gh.factory<_i713.UsersListCubit>(
      () => _i713.UsersListCubit(gh<_i447.UsersRepository>()),
    );
    gh.factory<_i1008.LoginCubit>(
      () => _i1008.LoginCubit(gh<_i571.AuthRepository>()),
    );
    gh.factory<_i889.SessionCubit>(
      () => _i889.SessionCubit(gh<_i571.AuthRepository>()),
    );
    gh.factory<_i933.SplashCubit>(
      () => _i933.SplashCubit(gh<_i571.AuthRepository>()),
    );
    gh.factory<_i70.BookingActionCubit>(
      () => _i70.BookingActionCubit(gh<_i249.BookingsRepository>()),
    );
    gh.factory<_i554.BookingsListCubit>(
      () => _i554.BookingsListCubit(gh<_i249.BookingsRepository>()),
    );
    return this;
  }
}

class _$RegisterModule extends _i744.RegisterModule {}
