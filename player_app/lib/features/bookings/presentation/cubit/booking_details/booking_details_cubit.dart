import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../../../core/network/failure_messages.dart' as core;
import '../../../../../core/monitoring/monitoring_service.dart';
import '../../../domain/entities/booking.dart';
import '../../../domain/repositories/bookings_repository.dart';

class BookingDetailsState extends Equatable {
  final bool loading;
  final Booking? booking;
  final String? error;
  final String? contactPhone;
  final bool cancelling;
  const BookingDetailsState({this.loading = true, this.booking, this.error, this.contactPhone, this.cancelling = false});

  BookingDetailsState copyWith({bool? loading, Booking? booking, String? error, String? contactPhone, bool? cancelling, bool clearError = false}) =>
      BookingDetailsState(
        loading: loading ?? this.loading,
        booking: booking ?? this.booking,
        error: clearError ? null : (error ?? this.error),
        contactPhone: contactPhone ?? this.contactPhone,
        cancelling: cancelling ?? this.cancelling,
      );

  @override
  List<Object?> get props => [loading, booking, error, contactPhone, cancelling];
}

@injectable
class BookingDetailsCubit extends Cubit<BookingDetailsState> {
  final BookingsRepository _repository;
  BookingDetailsCubit(this._repository) : super(const BookingDetailsState());

  Future<void> load(String id) async {
    emit(state.copyWith(loading: true, clearError: true));
    final phone = await _repository.contactPhone();
    final result = await _repository.details(id);
    result.fold(
      (failure) => emit(state.copyWith(loading: false, error: core.failureToMessage(failure))),
      (b) => emit(state.copyWith(loading: false, booking: b, contactPhone: phone.fold((_) => null, (p) => p))),
    );
  }

  /// Returns an error message, or null on success.
  Future<String?> cancel() async {
    final b = state.booking;
    if (b == null) return null;
    emit(state.copyWith(cancelling: true));
    final result = await _repository.cancel(b.id);
    final message = result.fold<String?>((f) => core.failureToMessage(f), (_) => null);
    emit(state.copyWith(cancelling: false));
    if (message == null) {
      AppAnalytics.event('booking_cancelled', {'hours_before_start': b.startsAt.difference(DateTime.now()).inHours});
      await load(b.id);
    }
    return message;
  }
}
