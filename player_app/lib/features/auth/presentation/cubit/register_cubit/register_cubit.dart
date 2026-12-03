import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../../../core/network/failure_messages.dart' as core;
import '../../../../../core/monitoring/monitoring_service.dart';
import '../../../domain/repositories/auth_repository.dart';
import 'register_cubit_state.dart';

@injectable
class RegisterCubit extends Cubit<RegisterState> {
  final AuthRepository _repository;
  RegisterCubit(this._repository) : super(const RegisterInitial());

  Future<void> register({
    required String fullName,
    required String nickname,
    required String phone,
    required String email,
    required String password,
    required String language,
  }) async {
    emit(const RegisterLoading());
    AppAnalytics.event('sign_up_started');
    final result = await _repository.register(
      fullName: fullName.trim(),
      nickname: nickname.trim(),
      phone: phone.trim(),
      email: email.trim(),
      password: password,
      language: language,
    );
    result.fold(
      (failure) => emit(RegisterError(core.failureToMessage(failure), errorCode: failure.errorCode)),
      (_) {
        AppAnalytics.event('sign_up_completed');
        emit(const RegisterSuccess());
      },
    );
  }
}
