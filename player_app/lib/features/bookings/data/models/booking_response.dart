import '../../domain/entities/booking.dart';

DateTime? _date(Object? v) => v == null ? null : DateTime.parse(v as String);

class BookingResponse {
  const BookingResponse._();

  static Booking fromJson(Map<String, dynamic> json) {
    final slot = json['slot'] as Map<String, dynamic>;
    return Booking(
      id: json['id'] as String,
      startsAt: DateTime.parse(slot['startsAt'] as String),
      endsAt: DateTime.parse(slot['endsAt'] as String),
      status: BookingStatus.parse(json['status'] as String),
      price: (json['price'] as num).toDouble(),
      holdExpiresAt: _date(json['holdExpiresAt']),
      confirmedAt: _date(json['confirmedAt']),
      canCancelUntil: _date(json['canCancelUntil']),
      cancelledBy: json['cancelledBy'] as String?,
      cancelReason: json['cancelReason'] as String?,
      clubName: json['clubName'] as String?,
      clubNameAr: json['clubNameAr'] as String?,
      clubLogoUrl: json['clubLogoUrl'] as String?,
    );
  }
}
