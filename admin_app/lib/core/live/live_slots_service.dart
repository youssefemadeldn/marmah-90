import 'dart:async';
import 'dart:convert';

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

  /// Day groups (slots-<clubId>-yyyy-MM-dd) we asked the hub for; re-joined on reconnect.
  final Set<String> _groups = {};

  /// The signed-in club admin's club. Every group is scoped to it, so a change at another club
  /// never wakes this app. Loaded from storage on the first connect.
  String? _clubId;

  /// Business dates (yyyy-MM-dd) that changed on the server.
  final _slotsChanged = StreamController<String>.broadcast();
  Stream<String> get slotsChanged => _slotsChanged.stream;

  bool get isConnected => _hub?.state == HubConnectionState.Connected;

  /// The business date part of a topic, which is what the poke carries and what screens compare.
  static String dayOf(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  /// True when a poke's date is the day [date] falls on.
  static bool isDay(DateTime date, String pokedDate) => dayOf(date) == pokedDate;

  /// The group for one club and day. Empty while the club is unknown, which keeps a screen from
  /// joining a group the server would refuse.
  String topicFor(DateTime date) => _clubId == null ? '' : 'slots-$_clubId-${dayOf(date)}';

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
      await _loadClub();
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

  Future<void> _loadClub() async {
    if (_clubId != null) return;
    try {
      final raw = await _storage.getClub();
      if (raw == null) return;
      final decoded = jsonDecode(raw);
      if (decoded is Map && decoded['id'] is String) _clubId = decoded['id'] as String;
    } catch (e) {
      debugPrint('LiveSlotsService could not read the stored club: $e');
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
        _slotsChanged.add(g.substring(g.length - 10));
      }
    });
    return hub;
  }

  /// Join the day group for [date]. Screens call this for the day on screen;
  /// the server caps groups per connection, so keep it to what is visible.
  Future<void> watchDay(DateTime date) async {
    await _loadClub();
    final club = _clubId;
    if (club == null) return;
    final g = topicFor(date);
    if (g.isEmpty || !_groups.add(g)) return;
    final hub = _hub;
    if (hub == null || hub.state != HubConnectionState.Connected) return; // joined on connect/reconnect
    try {
      await hub.invoke('JoinDay', args: [club, dayOf(date)]);
    } catch (e) {
      debugPrint('LiveSlotsService join $g failed: $e');
    }
  }

  Future<void> unwatchDay(DateTime date) async {
    final club = _clubId;
    if (club == null) return;
    final g = topicFor(date);
    if (g.isEmpty || !_groups.remove(g)) return;
    final hub = _hub;
    if (hub == null || hub.state != HubConnectionState.Connected) return;
    try {
      await hub.invoke('LeaveDay', args: [club, dayOf(date)]);
    } catch (e) {
      debugPrint('LiveSlotsService leave $g failed: $e');
    }
  }

  Future<void> _rejoinGroups() async {
    final hub = _hub;
    if (hub == null || hub.state != HubConnectionState.Connected) return;
    final club = _clubId;
    if (club == null) return;
    for (final g in _groups.toList()) {
      try {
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
