import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:player_app/core/network/api_envelope.dart';
import 'package:player_app/core/network/failure.dart';
import 'package:player_app/features/bookings/domain/entities/booking.dart';
import 'package:player_app/features/bookings/domain/repositories/bookings_repository.dart';
import 'package:player_app/features/bookings/presentation/cubit/hold_timer/hold_flow_cubit.dart';
import 'package:player_app/features/bookings/presentation/cubit/hold_timer/hold_flow_state.dart';

class FakeRepo implements BookingsRepository {
  Either<Failure, Booking> confirmResult;
  Either<Failure, Unit> cancelResult = const Right(unit);
  FakeRepo(this.confirmResult);

  @override
  Future<Either<Failure, Booking>> confirm(String id) async => confirmResult;
  @override
  Future<Either<Failure, Unit>> cancel(String id) async => cancelResult;
  @override
  Future<Either<Failure, Booking>> details(String id) => throw UnimplementedError();
  @override
  Future<Either<Failure, PagedData<Booking>>> mine(BookingScope scope, int page) => throw UnimplementedError();
  @override
  Future<Either<Failure, String?>> contactPhone() async => const Right('0112');
}

Booking _booking() => Booking(
      id: 'b1',
      startsAt: DateTime.utc(2026, 12, 1, 13),
      endsAt: DateTime.utc(2026, 12, 1, 14, 30),
      status: BookingStatus.confirmed,
      price: 180,
    );

void main() {
  late DateTime now;
  HoldFlowCubit make(FakeRepo repo, Duration left) {
    now = DateTime.utc(2026, 12, 1, 10);
    return HoldFlowCubit(repo, bookingId: 'b1', holdExpiresAt: now.add(left), now: () => now);
  }

  test('starts holding with remaining time', () {
    final c = make(FakeRepo(Right(_booking())), const Duration(minutes: 5));
    expect(c.state.phase, HoldPhase.holding);
    expect(c.state.remaining, const Duration(minutes: 5));
    c.close();
  });

  test('already expired hold starts as expired', () {
    final c = make(FakeRepo(Right(_booking())), const Duration(seconds: -3));
    expect(c.state.phase, HoldPhase.expired);
    c.close();
  });

  test('tick moves to expired when time runs out', () {
    final c = make(FakeRepo(Right(_booking())), const Duration(seconds: 10));
    now = now.add(const Duration(seconds: 4));
    c.tick();
    expect(c.state.remaining, const Duration(seconds: 6));
    now = now.add(const Duration(seconds: 7));
    c.tick();
    expect(c.state.phase, HoldPhase.expired);
    c.close();
  });

  test('confirm success', () async {
    final c = make(FakeRepo(Right(_booking())), const Duration(minutes: 5));
    await c.confirm();
    expect(c.state.phase, HoldPhase.confirmed);
    c.close();
  });

  test('HOLD_EXPIRED on confirm shows expired', () async {
    final c = make(FakeRepo(const Left(ServerFailure(409, 'gone', errorCode: 'HOLD_EXPIRED'))), const Duration(minutes: 5));
    await c.confirm();
    expect(c.state.phase, HoldPhase.expired);
    c.close();
  });

  test('other confirm errors keep holding and expose message', () async {
    final c = make(FakeRepo(const Left(ServerFailure(403, 'blocked', errorCode: 'USER_BLOCKED'))), const Duration(minutes: 5));
    await c.confirm();
    expect(c.state.phase, HoldPhase.holding);
    expect(c.state.errorMessage, 'blocked');
    expect(c.state.errorCode, 'USER_BLOCKED');
    c.close();
  });

  test('cancel releases the hold', () async {
    final c = make(FakeRepo(Right(_booking())), const Duration(minutes: 5));
    await c.cancel();
    expect(c.state.phase, HoldPhase.cancelled);
    c.close();
  });
}
