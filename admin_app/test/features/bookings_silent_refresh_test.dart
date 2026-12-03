import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:admin_app/core/network/failure.dart';
import 'package:admin_app/features/bookings/domain/entities/admin_booking.dart';
import 'package:admin_app/features/bookings/domain/repositories/bookings_repository.dart';
import 'package:admin_app/features/bookings/presentation/cubit/bookings_list_cubit/bookings_list_cubit.dart';
import 'package:admin_app/features/bookings/presentation/cubit/bookings_list_cubit/bookings_list_state.dart';

class FakeBookingsRepository implements BookingsRepository {
  final List<Either<Failure, BookingsPage>> results;
  int calls = 0;
  FakeBookingsRepository(this.results);

  @override
  Future<Either<Failure, BookingsPage>> list({DateTime? date, String? status, String? query, required int page}) async =>
      results[calls++];

  @override
  Future<Either<Failure, Unit>> create({required String slotId, required String customerName, required String customerPhone}) =>
      throw UnimplementedError();
  @override
  Future<Either<Failure, Unit>> cancel(String bookingId, {String? reason}) => throw UnimplementedError();
}

AdminBooking _booking({String status = 'Confirmed'}) => AdminBooking(
      id: 'b1',
      startsAt: DateTime.utc(2026, 12, 3, 13),
      endsAt: DateTime.utc(2026, 12, 3, 14, 30),
      customerName: 'Kiro',
      customerPhone: '0112',
      status: status,
      price: 200,
    );

void main() {
  test('silent refresh with unchanged data emits nothing', () async {
    final repo = FakeBookingsRepository([Right(BookingsPage([_booking()], hasMore: false)), Right(BookingsPage([_booking()], hasMore: false))]);
    final cubit = BookingsListCubit(repo);
    await cubit.load();
    final before = cubit.state;
    await cubit.silentRefresh();
    expect(identical(cubit.state, before), isTrue, reason: 'unchanged poll must not re-emit');
    cubit.close();
  });

  test('silent refresh with a changed booking emits the new page', () async {
    final repo = FakeBookingsRepository(
        [Right(BookingsPage([_booking()], hasMore: false)), Right(BookingsPage([_booking(status: 'Cancelled')], hasMore: false))]);
    final cubit = BookingsListCubit(repo);
    await cubit.load();
    await cubit.silentRefresh();
    final state = cubit.state as BookingsListLoaded;
    expect(state.items.single.status, 'Cancelled');
    cubit.close();
  });

  test('silent refresh failure keeps the last good list quietly', () async {
    final repo = FakeBookingsRepository([Right(BookingsPage([_booking()], hasMore: false)), const Left(NetworkFailure())]);
    final cubit = BookingsListCubit(repo);
    await cubit.load();
    final before = cubit.state;
    await cubit.silentRefresh();
    expect(identical(cubit.state, before), isTrue);
    expect(cubit.state, isA<BookingsListLoaded>());
    cubit.close();
  });

  test('resume is silent when a list is on screen', () async {
    final repo = FakeBookingsRepository([Right(BookingsPage([_booking()], hasMore: false)), Right(BookingsPage([_booking()], hasMore: false))]);
    final cubit = BookingsListCubit(repo);
    await cubit.load();
    final states = <BookingsListState>[];
    final sub = cubit.stream.listen(states.add);
    await cubit.resumeRefresh();
    expect(states.whereType<BookingsListLoading>(), isEmpty, reason: 'resume on a loaded screen must not show the spinner');
    await sub.cancel();
    cubit.close();
  });
}
