import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../../core/network/failure_messages.dart' as core;
import '../../../../core/monitoring/monitoring_service.dart';
import '../../data/notifications_repository.dart';
import '../../domain/notification_models.dart';

enum NotificationsStatus { loading, loaded, error }

class NotificationsState extends Equatable {
  final NotificationsStatus status;
  final List<InboxItem> items;
  final NotificationSettings? settings;
  final bool hasMore;
  final int page;
  final String? message;
  const NotificationsState({
    this.status = NotificationsStatus.loading,
    this.items = const [],
    this.settings,
    this.hasMore = false,
    this.page = 1,
    this.message,
  });

  NotificationsState copyWith({NotificationsStatus? status, List<InboxItem>? items, NotificationSettings? settings, bool? hasMore, int? page, String? message}) =>
      NotificationsState(
        status: status ?? this.status,
        items: items ?? this.items,
        settings: settings ?? this.settings,
        hasMore: hasMore ?? this.hasMore,
        page: page ?? this.page,
        message: message,
      );

  int get unread => items.where((e) => !e.isRead).length;

  @override
  List<Object?> get props => [status, items, settings, hasMore, page, message];
}

@injectable
class NotificationsCubit extends Cubit<NotificationsState> {
  final NotificationsRepository _repository;
  NotificationsCubit(this._repository) : super(const NotificationsState());

  Future<void> load() async {
    emit(const NotificationsState());
    final results = await Future.wait([_repository.list(1), _repository.settings()]);
    final list = results[0] as dynamic;
    final settings = results[1] as dynamic;
    list.fold(
      (f) => emit(NotificationsState(status: NotificationsStatus.error, message: core.failureToMessage(f))),
      (paged) => emit(NotificationsState(
        status: NotificationsStatus.loaded,
        items: paged.items as List<InboxItem>,
        hasMore: paged.hasMore as bool,
        settings: settings.fold((_) => null, (s) => s as NotificationSettings),
      )),
    );
  }

  Future<void> loadMore() async {
    if (!state.hasMore || state.status != NotificationsStatus.loaded) return;
    final result = await _repository.list(state.page + 1);
    result.fold((_) {}, (paged) => emit(state.copyWith(items: [...state.items, ...paged.items], page: state.page + 1, hasMore: paged.hasMore)));
  }

  Future<void> open(InboxItem item) async {
    if (item.isRead) return;
    emit(state.copyWith(items: [for (final e in state.items) e.id == item.id ? e.asRead() : e]));
    await _repository.markRead(item.id);
  }

  Future<void> markAllRead() async {
    emit(state.copyWith(items: [for (final e in state.items) e.asRead()]));
    await _repository.markAllRead();
  }

  /// Returns an error message on failure; the toggle is rolled back.
  Future<String?> saveSettings(NotificationSettings next) async {
    final previous = state.settings;
    emit(state.copyWith(settings: next));
    final result = await _repository.saveSettings(next);
    return result.fold((f) {
      emit(state.copyWith(settings: previous));
      return core.failureToMessage(f);
    }, (_) {
      final prev = previous;
      if (prev != null) {
        if (prev.announcements != next.announcements) {
          AppAnalytics.event('notification_setting_changed', {'type': 'announcements', 'enabled': next.announcements});
        }
        if (prev.offers != next.offers) {
          AppAnalytics.event('notification_setting_changed', {'type': 'offers', 'enabled': next.offers});
        }
        if (prev.scheduleChanges != next.scheduleChanges) {
          AppAnalytics.event('notification_setting_changed', {'type': 'schedule_changes', 'enabled': next.scheduleChanges});
        }
      }
      return null;
    });
  }
}
