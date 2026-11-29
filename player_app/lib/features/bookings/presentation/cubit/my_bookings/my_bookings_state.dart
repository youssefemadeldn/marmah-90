import 'package:equatable/equatable.dart';

import '../../../domain/entities/booking.dart';

enum MyBookingsStatus { loading, loaded, error }

class MyBookingsState extends Equatable {
  final MyBookingsStatus status;
  final List<Booking> items;
  final int page;
  final bool hasMore;
  final bool loadingMore;
  final String? message;
  final String? contactPhone;
  const MyBookingsState({
    this.status = MyBookingsStatus.loading,
    this.items = const [],
    this.page = 0,
    this.hasMore = false,
    this.loadingMore = false,
    this.message,
    this.contactPhone,
  });

  MyBookingsState copyWith({
    MyBookingsStatus? status,
    List<Booking>? items,
    int? page,
    bool? hasMore,
    bool? loadingMore,
    String? message,
    String? contactPhone,
  }) =>
      MyBookingsState(
        status: status ?? this.status,
        items: items ?? this.items,
        page: page ?? this.page,
        hasMore: hasMore ?? this.hasMore,
        loadingMore: loadingMore ?? this.loadingMore,
        message: message ?? this.message,
        contactPhone: contactPhone ?? this.contactPhone,
      );

  @override
  List<Object?> get props => [status, items, page, hasMore, loadingMore, message, contactPhone];
}
