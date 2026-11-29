import 'package:equatable/equatable.dart';

class HeldBooking extends Equatable {
  final String id;
  final DateTime holdExpiresAt;
  final DateTime startsAt;
  final DateTime endsAt;
  final double price;
  const HeldBooking({required this.id, required this.holdExpiresAt, required this.startsAt, required this.endsAt, required this.price});

  @override
  List<Object?> get props => [id, holdExpiresAt, startsAt, endsAt, price];
}
