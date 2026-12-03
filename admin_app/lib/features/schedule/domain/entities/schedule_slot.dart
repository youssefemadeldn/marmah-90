import 'package:equatable/equatable.dart';

enum SlotStatus {
  available,
  held,
  booked,
  inProgress,
  closedForBooking,
  closed,
  past;

  static SlotStatus parse(String value) => SlotStatus.values
      .firstWhere((s) => s.name.toLowerCase() == value.toLowerCase(), orElse: () => SlotStatus.closed);
}

class SlotBooking extends Equatable {
  final String id;
  final String customerName;
  final String customerPhone;
  final String status;
  const SlotBooking({required this.id, required this.customerName, required this.customerPhone, required this.status});

  @override
  List<Object?> get props => [id, customerName, customerPhone, status];
}

class ScheduleSlot extends Equatable {
  final String id;
  final DateTime businessDate;
  final DateTime startsAt;
  final DateTime endsAt;
  final double price;
  final bool isClosed;
  final SlotStatus status;
  final SlotBooking? booking;
  const ScheduleSlot({
    required this.id,
    required this.businessDate,
    required this.startsAt,
    required this.endsAt,
    required this.price,
    required this.isClosed,
    required this.status,
    this.booking,
  });

  bool get hasActiveBooking =>
      booking != null &&
      (status == SlotStatus.held || status == SlotStatus.booked || status == SlotStatus.inProgress);
  bool get canBook => status == SlotStatus.available;

  @override
  List<Object?> get props => [id, businessDate, startsAt, endsAt, price, isClosed, status, booking];
}
