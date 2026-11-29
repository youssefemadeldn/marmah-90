import 'package:dartz/dartz.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../../../core/network/failure.dart';
import '../../../../../core/network/failure_messages.dart' as core;
import '../../../domain/repositories/bookings_repository.dart';
import 'booking_action_state.dart';

@injectable
class BookingActionCubit extends Cubit<BookingActionState> {
  final BookingsRepository _repository;
  BookingActionCubit(this._repository) : super(const BookingActionInitial());

  Future<void> create({required String slotId, required String customerName, required String customerPhone}) =>
      _run(() => _repository.create(slotId: slotId, customerName: customerName, customerPhone: customerPhone));

  Future<void> cancel(String bookingId, {String? reason}) => _run(() => _repository.cancel(bookingId, reason: reason));

  Future<void> _run(Future<Either<Failure, Unit>> Function() action) async {
    emit(const BookingActionLoading());
    final result = await action();
    result.fold(
      (failure) => emit(BookingActionError(core.failureToMessage(failure), errorCode: failure.errorCode)),
      (_) => emit(const BookingActionSuccess()),
    );
  }
}
