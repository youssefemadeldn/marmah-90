import 'package:equatable/equatable.dart';

sealed class SplashState extends Equatable {
  const SplashState();
  @override
  List<Object?> get props => const [];
}

final class SplashChecking extends SplashState {
  const SplashChecking();
}

final class SplashAuthenticated extends SplashState {
  const SplashAuthenticated();
}

final class SplashUnauthenticated extends SplashState {
  const SplashUnauthenticated();
}
