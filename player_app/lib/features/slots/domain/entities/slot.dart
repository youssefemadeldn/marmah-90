import 'package:equatable/equatable.dart';

enum SlotStatus {
  available,
  held,
  booked,
  inProgress,
  closedForBooking,
  closed,
  past;

  static SlotStatus parse(String value) =>
      SlotStatus.values.firstWhere((s) => s.name == value.toLowerCase(), orElse: () => SlotStatus.closed);
}

class Slot extends Equatable {
  final String id;
  final DateTime startsAt;
  final DateTime endsAt;
  final double price;
  final SlotStatus status;
  const Slot({required this.id, required this.startsAt, required this.endsAt, required this.price, required this.status});

  @override
  List<Object?> get props => [id, startsAt, endsAt, price, status];
}
