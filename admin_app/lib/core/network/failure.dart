import 'package:equatable/equatable.dart';

abstract class Failure extends Equatable {
  final String? errorCode;
  const Failure({this.errorCode});
}

class ServerFailure extends Failure {
  final int statusCode;
  final String message;
  const ServerFailure(this.statusCode, this.message, {super.errorCode});
  @override
  List<Object?> get props => [statusCode, message, errorCode];
}

class NetworkFailure extends Failure {
  const NetworkFailure();
  @override
  List<Object?> get props => const [];
}

class UnauthorizedFailure extends Failure {
  final String? message;
  const UnauthorizedFailure({this.message, super.errorCode});
  @override
  List<Object?> get props => [message, errorCode];
}

class ValidationFailure extends Failure {
  final String message;
  const ValidationFailure(this.message, {super.errorCode});
  @override
  List<Object?> get props => [message, errorCode];
}

class CacheFailure extends Failure {
  const CacheFailure();
  @override
  List<Object?> get props => const [];
}

class UnexpectedFailure extends Failure {
  final String message;
  const UnexpectedFailure(this.message);
  @override
  List<Object?> get props => [message];
}

class ForbiddenFailure extends Failure {
  const ForbiddenFailure({super.errorCode});
  @override
  List<Object?> get props => [errorCode];
}
