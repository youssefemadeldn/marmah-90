import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:injectable/injectable.dart';
import 'package:signalr_netcore/hub_connection.dart';
import 'package:signalr_netcore/hub_connection_builder.dart';
import 'package:signalr_netcore/http_connection_options.dart';

import '../constants/api_constants.dart';
import '../monitoring/crash_service.dart';
import '../storage/secure_storage_helper.dart';

/// Live "this day changed" feed over SignalR (poke-then-pull): the hub sends
/// `slotsChanged { date }` and screens re-pull over REST, which stays the
/// single source of truth. When the connection is down the silent 30s polls
/// in the schedule and bookings screens are the fallback, so nothing here may
/// throw into the UI. The admin app has no FCM; this is its only push channel.
@lazySingleton
class LiveSlotsService {
  final SecureStorageHelper _storage;
  LiveSlotsService(this._storage);

  HubConnection? _hub;
  Completer<void>? _starting;

  /// Day groups (slots-yyyy-MM-dd) we asked the hub for; re-joined on reconnect.
  final Set<String> _groups = {};

  /// Business dates (yyyy-MM-dd) that changed on the server.
  final _slotsChanged = StreamController<String>.broadcast();
  Stream<String> get slotsChanged => _slotsChanged.stream;

  bool get isConnected => _hub?.state == HubConnectionState.Connected;

  static String topicFor(DateTime date) =>
      'slots-${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  static String get _hubUrl {
    final api = ApiConstants.baseUrl; // .../api/v1
    final root = api.endsWith('/api/v1') ? api.substring(0, api.length - '/api/v1'.length) : api;
    return '$root/hubs/slots';
  }

  /// Connect once; safe to call on every screen open. Never throws.
  Future<void> ensureStarted() async {
    if (isConnected) return;
    if (_starting != null) return _starting!.future;
    _starting = Completer<void>();
    try {
      _hub ??= _build();
      await _hub!.start();
      await _rejoinGroups();
    } catch (e) {
      debugPrint('LiveSlotsService start failed: $e');
      AppCrash.nonFatal(e, null, 'live_slots_connect');
    } finally {
      _starting!.complete();
      _starting = null;
    }
  }

  HubConnection _build() {
    final hub = HubConnectionBuilder()
        .withUrl(
          _hubUrl,
          options: HttpConnectionOptions(accessTokenFactory: () async => await _storage.getToken() ?? ''),
        )
        .withAutomaticReconnect(retryDelays: [1000, 2000, 5000, 10000, 30000])
        .build();
    hub.on('slotsChanged', (args) {
      if (args == null || args.isEmpty) return;
      final first = args.first;
      if (first is Map && first['date'] is String) _slotsChanged.add(first['date'] as String);
    });
    hub.onreconnected(({connectionId}) async {
      await _rejoinGroups();
      // Resync: anything could have changed while we were away. One poke per
      // joined day sends every watching screen back to REST once.
      for (final g in _groups.toList()) {
        _slotsChanged.add(g.substring('slots-'.length));
      }
    });
    return hub;
  }

  /// Join the day group for [date]. Screens call this for the day on screen;
  /// the server caps groups per connection, so keep it to what is visible.
  Future<void> watchDay(DateTime date) async {
    final g = topicFor(date);
    if (!_groups.add(g)) return;
    final hub = _hub;
    if (hub == null || hub.state != HubConnectionState.Connected) return; // joined on connect/reconnect
    try {
      await hub.invoke('JoinDay', args: [g.substring('slots-'.length)]);
    } catch (e) {
      debugPrint('LiveSlotsService join $g failed: $e');
    }
  }

  Future<void> unwatchDay(DateTime date) async {
    final g = topicFor(date);
    if (!_groups.remove(g)) return;
    final hub = _hub;
    if (hub == null || hub.state != HubConnectionState.Connected) return;
    try {
      await hub.invoke('LeaveDay', args: [g.substring('slots-'.length)]);
    } catch (e) {
      debugPrint('LiveSlotsService leave $g failed: $e');
    }
  }

  Future<void> _rejoinGroups() async {
    final hub = _hub;
    if (hub == null || hub.state != HubConnectionState.Connected) return;
    for (final g in _groups.toList()) {
      try {
        await hub.invoke('JoinDay', args: [g.substring('slots-'.length)]);
      } catch (e) {
        debugPrint('LiveSlotsService join $g failed: $e');
      }
    }
  }

  Future<void> stop() async {
    _groups.clear();
    try {
      await _hub?.stop();
    } catch (_) {}
  }
}
