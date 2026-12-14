import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:injectable/injectable.dart';
import 'package:signalr_netcore/hub_connection.dart';
import 'package:signalr_netcore/hub_connection_builder.dart';
import 'package:signalr_netcore/http_connection_options.dart';

import '../constants/api_constants.dart';
import '../monitoring/monitoring_service.dart';
import '../push/push_service.dart';
import '../storage/secure_storage_helper.dart';

/// Live "this day changed" feed over SignalR (poke-then-pull): the hub sends
/// `slotsChanged { date }` and screens re-pull the day over REST, which stays
/// the single source of truth. When the connection is down the silent 30s
/// poll in HomeScreen is the fallback, so nothing here may throw into the UI.
@lazySingleton
class LiveSlotsService {
  final SecureStorageHelper _storage;
  LiveSlotsService(this._storage);

  HubConnection? _hub;
  Completer<void>? _starting;

  /// Day groups (slots-<clubId>-yyyy-MM-dd) we asked the hub for; re-joined on reconnect.
  final Set<String> _groups = {};

  /// The club whose board is on screen. Groups are scoped to it.
  String? _clubId;

  /// Business dates (yyyy-MM-dd) that changed on the server. Same contract as
  /// [PushService.slotsChanged], so screens treat both channels identically.
  final _slotsChanged = StreamController<String>.broadcast();
  Stream<String> get slotsChanged => _slotsChanged.stream;

  bool get isConnected => _hub?.state == HubConnectionState.Connected;

  static String get _hubUrl {
    final api = ApiConstants.baseUrl; // .../api/v1
    final root = api.endsWith('/api/v1') ? api.substring(0, api.length - '/api/v1'.length) : api;
    return '$root/hubs/slots';
  }

  /// Connect once; safe to call on every home open. Never throws.
  Future<void> ensureStarted() async {
    if (isConnected) return;
    if (_starting != null) return _starting!.future;
    _starting = Completer<void>();
    try {
      _hub ??= _build();
      await _hub!.start();
      await _rejoinGroups();
      AppAnalytics.event('live_slots_connected');
    } catch (e) {
      debugPrint('LiveSlotsService start failed: $e');
      AppAnalytics.event('live_slots_connect_failed', {'error': e.toString().substring(0, e.toString().length > 60 ? 60 : e.toString().length)});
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
      AppAnalytics.event('live_slots_reconnected');
      await _rejoinGroups();
      // Resync: anything could have changed while we were away. One poke per
      // joined day sends every watching screen back to REST once.
      for (final g in _groups.toList()) {
        _slotsChanged.add(g.substring(g.length - 10));
      }
    });
    return hub;
  }

  /// Join the day groups for the dates visible on screen (the whole strip is a
  /// handful of days, under the server cap of 10). Called when slots load.
  Future<void> syncDays(String clubId, List<DateTime> dates) async {
    if (_clubId != clubId) {
      _groups.clear();
      _clubId = clubId;
    }
    _groups
      ..clear()
      ..addAll(dates.map((d) => PushService.topicFor(clubId, d)));
    if (!isConnected) return; // joined on connect/reconnect
    await _rejoinGroups();
  }

  Future<void> _rejoinGroups() async {
    final hub = _hub;
    if (hub == null || hub.state != HubConnectionState.Connected) return;
    for (final g in _groups.toList()) {
      try {
        final club = _clubId;
        if (club == null) return;
        await hub.invoke('JoinDay', args: [club, g.substring(g.length - 10)]);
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
