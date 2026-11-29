import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../../../core/network/failure_messages.dart' as core;
import '../../../domain/repositories/settings_repository.dart';
import 'settings_state.dart';

@injectable
class SettingsCubit extends Cubit<SettingsState> {
  final SettingsRepository _repository;
  SettingsCubit(this._repository) : super(const SettingsInitial());

  Future<void> load() async {
    emit(const SettingsLoading());
    final result = await _repository.get();
    result.fold(
      (failure) => emit(SettingsError(core.failureToMessage(failure), errorCode: failure.errorCode)),
      (settings) => emit(SettingsLoaded(settings)),
    );
  }
}
