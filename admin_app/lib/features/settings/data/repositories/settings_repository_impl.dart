import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';

import '../../../../core/network/failure.dart';
import '../../domain/entities/pitch_settings.dart';
import '../../domain/repositories/settings_repository.dart';
import '../datasources/settings_remote_data_source.dart';
import '../models/update_settings_request.dart';

@LazySingleton(as: SettingsRepository)
class SettingsRepositoryImpl implements SettingsRepository {
  final SettingsRemoteDataSource _remote;
  SettingsRepositoryImpl(this._remote);

  @override
  Future<Either<Failure, PitchSettings>> get() => _remote.get();

  @override
  Future<Either<Failure, PitchSettings>> save(PitchSettings settings) => _remote.save(UpdateSettingsRequest(settings));
}
