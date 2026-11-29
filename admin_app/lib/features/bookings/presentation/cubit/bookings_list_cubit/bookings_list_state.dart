import 'package:equatable/equatable.dart';

import '../../../domain/entities/admin_booking.dart';

sealed class BookingsListState extends Equatable {
  const BookingsListState();
  @override
  List<Object?> get props => const [];
}

final class BookingsListInitial extends BookingsListState {
  const BookingsListInitial();
}

final class BookingsListLoading extends BookingsListState {
  const BookingsListLoading();
}

final class BookingsListLoaded extends BookingsListState {
  final List<AdminBooking> items;
  final bool hasMore;
  final bool loadingMore;
  const BookingsListLoaded(this.items, {required this.hasMore, this.loadingMore = false});
  @override
  List<Object?> get props => [items, hasMore, loadingMore];
}

final class BookingsListError extends BookingsListState {
  final String message;
  final String? errorCode;
  const BookingsListError(this.message, {this.errorCode});
  @override
  List<Object?> get props => [message, errorCode];
}
