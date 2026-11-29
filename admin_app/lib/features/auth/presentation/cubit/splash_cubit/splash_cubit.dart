import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../domain/repositories/auth_repository.dart';
import 'splash_state.dart';

@injectable
class SplashCubit extends Cubit<SplashState> {
  final AuthRepository _repository;
  SplashCubit(this._repository) : super(const SplashChecking());

  Future<void> check() async {
    final hasSession = await _repository.hasSession();
    emit(hasSession ? const SplashAuthenticated() : const SplashUnauthenticated());
  }
}
