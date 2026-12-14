import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:injectable/injectable.dart';
import 'package:signalr_netcore/hub_connection.dart';
import 'package:signalr_netcore/hub_connection_builder.dart';
import 'package:signalr_netcore/http_connection_options.dart';

import '../constants/api_constants.dart';
import 'day_group_tracker.dart';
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

  /// The one day group the board holds. The hub caps a connection at ten day groups, so the
  /// board holds the day on screen and nothing else.
  final DayGroupTracker _day = DayGroupTracker();

  /// Whether the day on screen is actually joined. A refused join leaves this false, the
  /// screen's own refresh takes over, and [slotsChanged] gets one poke so the board is not stale.
  bool _watching = false;

  /// Business dates (yyyy-MM-dd) that changed on the server. Same contract as
  /// [PushService.slotsChanged], so screens treat both channels identically.
  final _slotsChanged = StreamController<String>.broadcast();
  Stream<String> get slotsChanged => _slotsChanged.stream;

  bool get isConnected => _hub?.state == HubConnectionState.Connected;

  /// True only when the connection is up and the day on screen is joined: a connection whose
  /// day group was refused must not stand the refresh down.
  bool get isWatching => isConnected && _watching;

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
      await _rejoinDay();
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
      await _rejoinDay();
      // Resync: anything could have changed while we were away. One poke sends
      // the watching screen back to REST once.
      final date = _day.date;
      if (date != null) _slotsChanged.add(date);
    });
    return hub;
  }

  /// Hold the day on screen, and only that day.
  ///
  /// The hub refuses a connection's eleventh day group, and the refusals used to be swallowed:
  /// the board kept painting, but it was no longer live and nothing said so. So the previous day
  /// is left before the next is joined, a refusal is surfaced by handing the screen a poke (it
  /// re-pulls over REST, which is the same data), and [isWatching] goes false so the silent poll
  /// comes back instead of standing down for a feed that is not there.
  Future<void> syncDay(String clubId, String date) async {
    final plan = _day.next(clubId, date);
    final joining = plan.joinDate;
    if (joining == null) return;

    final hub = _hub;
    if (hub == null || hub.state != HubConnectionState.Connected) {
      // Joined when the connection comes up.
      _day.held(clubId, date);
      return;
    }

    final leavingClub = plan.leaveClubId;
    final leavingDate = plan.leaveDate;
    if (leavingClub != null && leavingDate != null) {
      try {
        await hub.invoke('LeaveDay', args: [leavingClub, leavingDate]);
      } catch (e) {
        debugPrint('LiveSlotsService leave $leavingClub $leavingDate failed: $e');
      }
    }

    try {
      await hub.invoke('JoinDay', args: [clubId, joining]);
      _day.held(clubId, date);
      _watching = true;
    } catch (e) {
      _watching = false;
      debugPrint('LiveSlotsService join $clubId $date failed: $e');
      _slotsChanged.add(date);
    }
  }

  Future<void> _rejoinDay() async {
    final hub = _hub;
    if (hub == null || hub.state != HubConnectionState.Connected) return;
    final club = _day.clubId;
    final date = _day.date;
    if (club == null || date == null) return;
    try {
      await hub.invoke('JoinDay', args: [club, date]);
      _watching = true;
    } catch (e) {
      _watching = false;
      debugPrint('LiveSlotsService rejoin $club $date failed: $e');
      _slotsChanged.add(date);
    }
  }

  Future<void> stop() async {
    _day.cleared();
    _watching = false;
    try {
      await _hub?.stop();
    } catch (_) {}
  }
}
