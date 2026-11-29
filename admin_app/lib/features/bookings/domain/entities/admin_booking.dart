import 'package:equatable/equatable.dart';

class AdminBooking extends Equatable {
  final String id;
  final DateTime startsAt;
  final DateTime endsAt;
  final String customerName;
  final String customerPhone;
  final String status;
  final double price;
  const AdminBooking({
    required this.id,
    required this.startsAt,
    required this.endsAt,
    required this.customerName,
    required this.customerPhone,
    required this.status,
    required this.price,
  });

  @override
  List<Object?> get props => [id, startsAt, endsAt, customerName, customerPhone, status, price];
}

class BookingsPage extends Equatable {
  final List<AdminBooking> items;
  final bool hasMore;
  const BookingsPage(this.items, {required this.hasMore});

  @override
  List<Object?> get props => [items, hasMore];
}
