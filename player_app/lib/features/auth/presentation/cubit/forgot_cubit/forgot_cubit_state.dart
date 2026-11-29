import 'package:equatable/equatable.dart';

sealed class ForgotState extends Equatable {
  const ForgotState();
  @override
  List<Object?> get props => const [];
}

final class ForgotInitial extends ForgotState {
  const ForgotInitial();
}

final class ForgotLoading extends ForgotState {
  const ForgotLoading();
}

final class ForgotSuccess extends ForgotState {
  const ForgotSuccess();
}

final class ForgotError extends ForgotState {
  final String message;
  final String? errorCode;
  const ForgotError(this.message, {this.errorCode});
  @override
  List<Object?> get props => [message, errorCode];
}
