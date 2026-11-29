import 'package:equatable/equatable.dart';

sealed class BookingActionState extends Equatable {
  const BookingActionState();
  @override
  List<Object?> get props => const [];
}

final class BookingActionInitial extends BookingActionState {
  const BookingActionInitial();
}

final class BookingActionLoading extends BookingActionState {
  const BookingActionLoading();
}

final class BookingActionSuccess extends BookingActionState {
  const BookingActionSuccess();
}

final class BookingActionError extends BookingActionState {
  final String message;
  final String? errorCode;
  const BookingActionError(this.message, {this.errorCode});
  @override
  List<Object?> get props => [message, errorCode];
}
