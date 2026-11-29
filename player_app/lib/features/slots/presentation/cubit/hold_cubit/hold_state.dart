import 'package:equatable/equatable.dart';

import '../../../domain/entities/held_booking.dart';

sealed class HoldState extends Equatable {
  const HoldState();
  @override
  List<Object?> get props => const [];
}

final class HoldInitial extends HoldState {
  const HoldInitial();
}

final class HoldLoading extends HoldState {
  const HoldLoading();
}

final class HoldSuccess extends HoldState {
  final HeldBooking booking;
  const HoldSuccess(this.booking);
  @override
  List<Object?> get props => [booking];
}

final class HoldError extends HoldState {
  final String message;
  final String? errorCode;
  const HoldError(this.message, {this.errorCode});
  @override
  List<Object?> get props => [message, errorCode];
}
