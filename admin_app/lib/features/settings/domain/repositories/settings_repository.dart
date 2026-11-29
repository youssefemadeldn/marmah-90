import 'package:dartz/dartz.dart';

import '../../../../core/network/failure.dart';
import '../entities/pitch_settings.dart';

abstract class SettingsRepository {
  Future<Either<Failure, PitchSettings>> get();
  Future<Either<Failure, PitchSettings>> save(PitchSettings settings);
}
