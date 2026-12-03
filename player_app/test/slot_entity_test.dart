import 'package:flutter_test/flutter_test.dart';
import 'package:player_app/features/slots/domain/entities/slot.dart';

// Local, time-derived chip flips between server refreshes (PR2). Mirrors the backend lifecycle:
// booked -> inProgress at start, everything unbooked -> closedForBooking at start, all -> past at end.
void main() {
  final start = DateTime.utc(2026, 12, 3, 13, 0);
  final end = DateTime.utc(2026, 12, 3, 14, 30);

  Slot slotAt(SlotStatus status) =>
      Slot(id: 's1', startsAt: start, endsAt: end, price: 200, status: status);

  test('booked flips to inProgress exactly at start', () {
    expect(slotAt(SlotStatus.booked).displayStatus(start.subtract(const Duration(minutes: 1))), SlotStatus.booked);
    expect(slotAt(SlotStatus.booked).displayStatus(start), SlotStatus.inProgress);
    expect(slotAt(SlotStatus.booked).displayStatus(start.add(const Duration(minutes: 36))), SlotStatus.inProgress);
  });

  test('available flips to closedForBooking exactly at start', () {
    expect(slotAt(SlotStatus.available).displayStatus(start.subtract(const Duration(minutes: 1))), SlotStatus.available);
    expect(slotAt(SlotStatus.available).displayStatus(start), SlotStatus.closedForBooking);
  });

  test('held flips to closedForBooking after start', () {
    expect(slotAt(SlotStatus.held).displayStatus(start.subtract(const Duration(minutes: 1))), SlotStatus.held);
    expect(slotAt(SlotStatus.held).displayStatus(start.add(const Duration(minutes: 5))), SlotStatus.closedForBooking);
  });

  test('closed stays closed until the slot ends', () {
    expect(slotAt(SlotStatus.closed).displayStatus(start.subtract(const Duration(minutes: 1))), SlotStatus.closed);
    expect(slotAt(SlotStatus.closed).displayStatus(start.add(const Duration(minutes: 36))), SlotStatus.closed);
  });

  test('everything is past exactly at end', () {
    expect(slotAt(SlotStatus.booked).displayStatus(end), SlotStatus.past);
    expect(slotAt(SlotStatus.available).displayStatus(end), SlotStatus.past);
    expect(slotAt(SlotStatus.closed).displayStatus(end.add(const Duration(hours: 1))), SlotStatus.past);
  });

  test('parse knows the new statuses and still defaults unknown to closed', () {
    expect(SlotStatus.parse('InProgress'), SlotStatus.inProgress);
    expect(SlotStatus.parse('ClosedForBooking'), SlotStatus.closedForBooking);
    expect(SlotStatus.parse('SomethingNew'), SlotStatus.closed);
  });
}
