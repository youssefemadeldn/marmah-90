import 'package:equatable/equatable.dart';

sealed class RegisterState extends Equatable {
  const RegisterState();
  @override
  List<Object?> get props => const [];
}

final class RegisterInitial extends RegisterState {
  const RegisterInitial();
}

final class RegisterLoading extends RegisterState {
  const RegisterLoading();
}

final class RegisterSuccess extends RegisterState {
  const RegisterSuccess();
}

final class RegisterError extends RegisterState {
  final String message;
  final String? errorCode;
  const RegisterError(this.message, {this.errorCode});
  @override
  List<Object?> get props => [message, errorCode];
}
