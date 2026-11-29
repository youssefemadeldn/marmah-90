import 'package:equatable/equatable.dart';

sealed class SessionState extends Equatable {
  const SessionState();
  @override
  List<Object?> get props => const [];
}

final class SessionActive extends SessionState {
  const SessionActive();
}

final class SessionLoggingOut extends SessionState {
  const SessionLoggingOut();
}

final class SessionEnded extends SessionState {
  const SessionEnded();
}
