import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../domain/repositories/auth_repository.dart';
import 'session_state.dart';

@injectable
class SessionCubit extends Cubit<SessionState> {
  final AuthRepository _repository;
  SessionCubit(this._repository) : super(const SessionActive());

  Future<void> logout() async {
    emit(const SessionLoggingOut());
    await _repository.logout();
    emit(const SessionEnded());
  }
}
