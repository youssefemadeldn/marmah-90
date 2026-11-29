import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../../../core/network/failure_messages.dart' as core;
import '../../../domain/entities/pitch_settings.dart';
import '../../../domain/repositories/settings_repository.dart';
import 'settings_save_state.dart';

@injectable
class SettingsSaveCubit extends Cubit<SettingsSaveState> {
  final SettingsRepository _repository;
  SettingsSaveCubit(this._repository) : super(const SettingsSaveInitial());

  Future<void> save(PitchSettings settings) async {
    emit(const SettingsSaveLoading());
    final result = await _repository.save(settings);
    result.fold(
      (failure) => emit(SettingsSaveError(core.failureToMessage(failure), errorCode: failure.errorCode)),
      (_) => emit(const SettingsSaveSuccess()),
    );
  }
}
