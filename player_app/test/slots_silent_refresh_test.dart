import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:player_app/core/network/failure.dart';
import 'package:player_app/features/slots/domain/entities/held_booking.dart';
import 'package:player_app/features/slots/domain/entities/pitch_calendar.dart';
import 'package:player_app/features/slots/domain/entities/slot.dart';
import 'package:player_app/features/slots/domain/repositories/slots_repository.dart';
import 'package:player_app/features/slots/presentation/cubit/slots_cubit/slots_cubit.dart';
import 'package:player_app/features/slots/presentation/cubit/slots_cubit/slots_state.dart';

class FakeSlotsRepository implements SlotsRepository {
  final List<Either<Failure, List<Slot>>> slotsResults;
  int slotsCalls = 0;
  FakeSlotsRepository(this.slotsResults);

  static final today = DateTime.utc(2026, 12, 3, 10);

  @override
  Future<Either<Failure, PitchCalendar>> getCalendar() async => Right(PitchCalendar(today: today, windowDays: 1));

  @override
  Future<Either<Failure, List<DayAvailability>>> getDays(DateTime from, DateTime to, {String? clubId}) async =>
      Right([DayAvailability(from, 7)]);

  @override
  Future<Either<Failure, List<Slot>>> getSlots(DateTime date, {String? clubId}) async => slotsResults[slotsCalls++];

  @override
  Future<Either<Failure, HeldBooking>> hold(String slotId) => throw UnimplementedError();
}

Slot _slot({SlotStatus status = SlotStatus.available, String? bookedByName}) => Slot(
      id: 's1',
      startsAt: DateTime.utc(2026, 12, 3, 13),
      endsAt: DateTime.utc(2026, 12, 3, 14, 30),
      price: 200,
      status: status,
      bookedByName: bookedByName,
    );

void main() {
  Future<SlotsCubit> loadedCubit(FakeSlotsRepository repo) async {
    final cubit = SlotsCubit(repo);
    await cubit.load();
    expect(cubit.state, isA<SlotsLoaded>());
    return cubit;
  }

  test('silent refresh with unchanged data emits nothing', () async {
    final repo = FakeSlotsRepository([Right([_slot()]), Right([_slot()])]);
    final cubit = await loadedCubit(repo);
    final before = cubit.state;
    await cubit.silentRefresh();
    expect(identical(cubit.state, before), isTrue, reason: 'unchanged poll must not re-emit');
    cubit.close();
  });

  test('silent refresh with a changed slot emits the new list', () async {
    final repo = FakeSlotsRepository([Right([_slot()]), Right([_slot(status: SlotStatus.booked, bookedByName: 'Kiro')])]);
    final cubit = await loadedCubit(repo);
    await cubit.silentRefresh();
    final state = cubit.state as SlotsLoaded;
    expect(state.slots.single.status, SlotStatus.booked);
    expect(state.slots.single.bookedByName, 'Kiro');
    cubit.close();
  });

  test('a bookedByName-only change counts as a change', () async {
    final repo = FakeSlotsRepository([Right([_slot(status: SlotStatus.booked)]), Right([_slot(status: SlotStatus.booked, bookedByName: 'Kiro')])]);
    final cubit = await loadedCubit(repo);
    final before = cubit.state;
    await cubit.silentRefresh();
    expect(identical(cubit.state, before), isFalse);
    cubit.close();
  });

  test('silent refresh failure keeps the last good list quietly', () async {
    final repo = FakeSlotsRepository([Right([_slot()]), const Left(NetworkFailure())]);
    final cubit = await loadedCubit(repo);
    final before = cubit.state;
    await cubit.silentRefresh();
    expect(identical(cubit.state, before), isTrue);
    expect(cubit.state, isA<SlotsLoaded>());
    cubit.close();
  });

  test('resume is silent when a list is on screen and a full load otherwise', () async {
    final repo = FakeSlotsRepository([Right([_slot()]), Right([_slot()]), Right([_slot()])]);
    final cubit = await loadedCubit(repo);
    final states = <SlotsState>[];
    final sub = cubit.stream.listen(states.add);
    await cubit.resumeRefresh();
    expect(states.whereType<SlotsLoading>(), isEmpty, reason: 'resume on a loaded screen must not show the spinner');

    final fresh = SlotsCubit(repo);
    final freshStates = <SlotsState>[];
    final freshSub = fresh.stream.listen(freshStates.add);
    await fresh.resumeRefresh();
    expect(freshStates.first, isA<SlotsLoading>(), reason: 'resume with nothing loaded does a first load');

    await sub.cancel();
    await freshSub.cancel();
    cubit.close();
    fresh.close();
  });
}
