import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';

import '../../../../core/network/api_envelope.dart';
import '../../../../core/network/api_manager.dart';
import '../../../../core/network/failure.dart';
import '../../domain/entities/pitch_settings.dart';
import '../models/settings_model.dart';
import '../models/update_settings_request.dart';

@lazySingleton
class SettingsRemoteDataSource {
  final ApiManager _api;
  SettingsRemoteDataSource(this._api);

  PitchSettings _parse(Object? json) => unwrapServiceResult(json, (d) => SettingsModel.fromJson(d as Map<String, dynamic>));

  Future<Either<Failure, PitchSettings>> get() => _api.get<PitchSettings>(path: '/admin/settings', fromJson: _parse);

  Future<Either<Failure, PitchSettings>> save(UpdateSettingsRequest request) =>
      _api.put<PitchSettings>(path: '/admin/settings', body: request.toJson(), fromJson: _parse);
}
