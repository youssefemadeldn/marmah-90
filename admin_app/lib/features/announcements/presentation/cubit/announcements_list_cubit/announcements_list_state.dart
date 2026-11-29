import 'package:equatable/equatable.dart';

import '../../../domain/entities/announcement.dart';

sealed class AnnouncementsListState extends Equatable {
  const AnnouncementsListState();
  @override
  List<Object?> get props => const [];
}

final class AnnouncementsListInitial extends AnnouncementsListState {
  const AnnouncementsListInitial();
}

final class AnnouncementsListLoading extends AnnouncementsListState {
  const AnnouncementsListLoading();
}

final class AnnouncementsListLoaded extends AnnouncementsListState {
  final List<Announcement> items;
  final bool hasMore;
  final bool loadingMore;
  const AnnouncementsListLoaded(this.items, {required this.hasMore, this.loadingMore = false});
  @override
  List<Object?> get props => [items, hasMore, loadingMore];
}

final class AnnouncementsListError extends AnnouncementsListState {
  final String message;
  const AnnouncementsListError(this.message);
  @override
  List<Object?> get props => [message];
}
