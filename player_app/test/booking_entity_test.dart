import 'package:flutter_test/flutter_test.dart';
import 'package:player_app/features/bookings/data/models/booking_response.dart';
import 'package:player_app/features/bookings/domain/entities/booking.dart';

Map<String, dynamic> _json({String status = 'Confirmed', String? until, String? by, String? holdExpires}) => {
      'id': 'b1',
      'slot': {'id': 's1', 'startsAt': '2026-12-01T13:00:00Z', 'endsAt': '2026-12-01T14:30:00Z'},
      'status': status,
      'price': 180,
      'canCancelUntil': until,
      'cancelledBy': by,
      'holdExpiresAt': holdExpires,
    };

void main() {
  test('parses booking json', () {
    final b = BookingResponse.fromJson(_json(until: '2026-12-01T10:00:00Z'));
    expect(b.status, BookingStatus.confirmed);
    expect(b.price, 180.0);
    expect(b.startsAt, DateTime.utc(2026, 12, 1, 13));
  });

  test('canCancel only before canCancelUntil', () {
    final b = BookingResponse.fromJson(_json(until: '2026-12-01T10:00:00Z'));
    expect(b.canCancel(DateTime.utc(2026, 12, 1, 9, 59)), isTrue);
    expect(b.canCancel(DateTime.utc(2026, 12, 1, 10, 1)), isFalse);
  });

  test('cannot cancel cancelled booking or without deadline', () {
    expect(BookingResponse.fromJson(_json(status: 'Cancelled', until: '2026-12-01T10:00:00Z')).canCancel(DateTime.utc(2026, 12, 1, 9)), isFalse);
    expect(BookingResponse.fromJson(_json()).canCancel(DateTime.utc(2026, 12, 1, 9)), isFalse);
  });

  test('detects admin cancellation', () {
    expect(BookingResponse.fromJson(_json(status: 'Cancelled', by: 'Admin')).cancelledByAdmin, isTrue);
    expect(BookingResponse.fromJson(_json(status: 'Cancelled', by: 'Player')).cancelledByAdmin, isFalse);
  });

  test('a live hold is resumable until holdExpiresAt', () {
    final held = BookingResponse.fromJson(_json(status: 'Held', holdExpires: '2026-12-01T10:00:00Z'));
    expect(held.isResumableHold(DateTime.utc(2026, 12, 1, 9, 55)), isTrue);
    expect(held.isResumableHold(DateTime.utc(2026, 12, 1, 10, 1)), isFalse);
  });

  test('only held bookings are resumable, and only with a deadline', () {
    expect(BookingResponse.fromJson(_json(status: 'Confirmed', holdExpires: '2026-12-01T10:00:00Z'))
        .isResumableHold(DateTime.utc(2026, 12, 1, 9, 55)), isFalse);
    expect(BookingResponse.fromJson(_json(status: 'Held')).isResumableHold(DateTime.utc(2026, 12, 1, 9, 55)), isFalse);
  });
}
