import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../../../core/network/failure_messages.dart' as core;
import '../../../domain/repositories/auth_repository.dart';
import 'forgot_cubit_state.dart';

@injectable
class ForgotCubit extends Cubit<ForgotState> {
  final AuthRepository _repository;
  ForgotCubit(this._repository) : super(const ForgotInitial());

  Future<void> send(String email) async {
    emit(const ForgotLoading());
    final result = await _repository.forgotPassword(email.trim());
    result.fold(
      (failure) => emit(ForgotError(core.failureToMessage(failure), errorCode: failure.errorCode)),
      (_) => emit(const ForgotSuccess()),
    );
  }
}
