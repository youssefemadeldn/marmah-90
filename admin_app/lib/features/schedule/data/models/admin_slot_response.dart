import '../../../../core/helpers/format_helper.dart';
import '../../domain/entities/schedule_slot.dart';

class AdminSlotResponse {
  final String id;
  final String businessDate;
  final DateTime startsAt;
  final DateTime endsAt;
  final double price;
  final bool isClosed;
  final String status;
  final Map<String, dynamic>? booking;

  const AdminSlotResponse({
    required this.id,
    required this.businessDate,
    required this.startsAt,
    required this.endsAt,
    required this.price,
    required this.isClosed,
    required this.status,
    this.booking,
  });

  factory AdminSlotResponse.fromJson(Map<String, dynamic> json) => AdminSlotResponse(
        id: json['id'] as String,
        businessDate: json['businessDate'] as String,
        startsAt: DateTime.parse(json['startsAt'] as String),
        endsAt: DateTime.parse(json['endsAt'] as String),
        price: (json['price'] as num).toDouble(),
        isClosed: json['isClosed'] as bool,
        status: json['status'] as String,
        booking: json['booking'] as Map<String, dynamic>?,
      );

  ScheduleSlot toEntity() => ScheduleSlot(
        id: id,
        businessDate: FormatHelper.parseDate(businessDate),
        startsAt: startsAt,
        endsAt: endsAt,
        price: price,
        isClosed: isClosed,
        status: SlotStatus.parse(status),
        booking: booking == null
            ? null
            : SlotBooking(
                id: booking!['id'] as String,
                customerName: booking!['customerName'] as String,
                customerPhone: booking!['customerPhone'] as String,
                status: booking!['status'] as String,
              ),
      );
}
