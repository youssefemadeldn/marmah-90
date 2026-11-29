import '../../domain/entities/admin_booking.dart';

class AdminBookingResponse {
  final String id;
  final DateTime startsAt;
  final DateTime endsAt;
  final String customerName;
  final String customerPhone;
  final String status;
  final double price;
  const AdminBookingResponse({
    required this.id,
    required this.startsAt,
    required this.endsAt,
    required this.customerName,
    required this.customerPhone,
    required this.status,
    required this.price,
  });

  factory AdminBookingResponse.fromJson(Map<String, dynamic> json) {
    final slot = json['slot'] as Map<String, dynamic>;
    return AdminBookingResponse(
      id: json['id'] as String,
      startsAt: DateTime.parse(slot['startsAt'] as String),
      endsAt: DateTime.parse(slot['endsAt'] as String),
      customerName: json['customerName'] as String,
      customerPhone: json['customerPhone'] as String,
      status: json['status'] as String,
      price: (json['price'] as num).toDouble(),
    );
  }

  AdminBooking toEntity() => AdminBooking(
        id: id,
        startsAt: startsAt,
        endsAt: endsAt,
        customerName: customerName,
        customerPhone: customerPhone,
        status: status,
        price: price,
      );
}
