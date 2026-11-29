import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../../../core/network/failure_messages.dart' as core;
import '../../../../../core/monitoring/monitoring_service.dart';
import '../../../domain/repositories/auth_repository.dart';
import 'login_cubit_state.dart';

@injectable
class LoginCubit extends Cubit<LoginState> {
  final AuthRepository _repository;
  LoginCubit(this._repository) : super(const LoginInitial());

  Future<void> login(String email, String password) async {
    emit(const LoginLoading());
    final result = await _repository.login(email.trim(), password);
    result.fold(
      (failure) => emit(LoginError(core.failureToMessage(failure), errorCode: failure.errorCode)),
      (_) {
        AppAnalytics.event('login_completed');
        emit(const LoginSuccess());
      },
    );
  }
}
