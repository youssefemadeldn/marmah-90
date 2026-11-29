import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';

import '../../../core/network/api_envelope.dart';
import '../../../core/network/api_manager.dart';
import '../../../core/network/failure.dart';
import '../domain/notification_models.dart';

@lazySingleton
class NotificationsRepository {
  final ApiManager _api;
  NotificationsRepository(this._api);

  Future<Either<Failure, PagedData<InboxItem>>> list(int page) =>
      _api.get<PagedData<InboxItem>>(path: '/me/notifications', query: {'page': page}, fromJson: (j) => unwrapPaged(j, InboxItem.fromJson));

  Future<Either<Failure, int>> unreadCount() => _api.get<int>(
        path: '/me/notifications/unread-count',
        fromJson: (j) => unwrapServiceResult(j, (d) => (d as Map<String, dynamic>)['unread'] as int),
      );

  Future<Either<Failure, Unit>> markRead(String id) => _api.post<Unit>(path: '/me/notifications/$id/read', fromJson: (_) => unit);

  /// Sends a push to this player's own devices. Returns (devices, delivered, failed).
  Future<Either<Failure, (int, int, int)>> sendTest() => _api.post<(int, int, int)>(
        path: '/me/notifications/test',
        fromJson: (j) => unwrapServiceResult(j, (d) {
          final m = d as Map<String, dynamic>;
          return (m['devices'] as int, m['delivered'] as int, m['failed'] as int);
        }),
      );

  Future<Either<Failure, Unit>> markAllRead() => _api.post<Unit>(path: '/me/notifications/read-all', fromJson: (_) => unit);

  Future<Either<Failure, NotificationSettings>> settings() => _api.get<NotificationSettings>(
        path: '/me/notifications/settings',
        fromJson: (j) => unwrapServiceResult(j, (d) => NotificationSettings.fromJson(d as Map<String, dynamic>)),
      );

  Future<Either<Failure, NotificationSettings>> saveSettings(NotificationSettings s) => _api.put<NotificationSettings>(
        path: '/me/notifications/settings',
        body: s.toJson(),
        fromJson: (j) => unwrapServiceResult(j, (d) => NotificationSettings.fromJson(d as Map<String, dynamic>)),
      );
}
