import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;

import 'package:http/http.dart' as http;

import '../../activation/secure_device_store.dart';
import '../database/app_database.dart';

// Runs beside billing, never inside its Save callback. App foreground only.
// Server contract: POST /api/v1/sync/push -> {status:"APPLIED",event_uid:...}
//                  GET  /api/v1/sync/pull?after=N -> {events:[...]}.
// These endpoints must be implemented separately on the approved API branch.
class SyncEngine {
  SyncEngine({
    required this.database,
    required this.sessionProvider,
    http.Client? client,
    Uri? baseUri,
    this.interval = const Duration(seconds: 2),
  })  : _client = client ?? http.Client(),
        _ownsClient = client == null,
        _baseUri = baseUri ??
            Uri.parse(const String.fromEnvironment(
              'KALLAH_API_BASE_URL',
              defaultValue: 'https://api.kallah.in',
            ));

  final AppDatabase database;
  final Future<ActivationSession> Function() sessionProvider;
  final Duration interval;
  final http.Client _client;
  final bool _ownsClient;
  final Uri _baseUri;
  Timer? _timer;
  bool _enabled = false;
  bool _running = false;
  bool _endpointUnavailable = false;
  String? lastError;

  static const _timeout = Duration(seconds: 8);
  static const _pushPath = '/api/v1/sync/push';
  static const _pullPath = '/api/v1/sync/pull';

  // Starts one immediate cycle then checks every two seconds. No overlaps.
  void start() {
    if (_enabled) return;
    _enabled = true;
    _endpointUnavailable = false;
    _timer = Timer.periodic(interval, (_) => unawaited(syncOnce()));
    unawaited(syncOnce());
  }

  // UI or app can keep using the local database while network is unavailable.
  void stop() {
    _enabled = false;
    _timer?.cancel();
    _timer = null;
  }

  Future<void> syncOnce() async {
    if (!_enabled || _running || _endpointUnavailable) return;
    _running = true;
    try {
      final session = await sessionProvider();
      final token = session.accessToken;
      if (token == null || token.isEmpty ||
          session.deviceUid == null ||
          session.branchUid == null) {
        throw StateError('Verified device, branch and bearer token required');
      }

      // Independent network operations; SQLite transaction writes serialize.
      await Future.wait([
        _pushPending(session),
        _pullUpdates(session),
      ]);
      lastError = null;
    } catch (error, stack) {
      lastError = error.toString();
      developer.log('Sync cycle paused/retrying: $error',
          name: 'Kallah.Sync', error: error, stackTrace: stack);
    } finally {
      _running = false;
    }
  }

  Map<String, String> _headers(ActivationSession session) => {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
        'Authorization': 'Bearer ${session.accessToken}',
      };

  Map<String, dynamic> _jsonObject(http.Response response) {
    final decoded = jsonDecode(response.body);
    if (decoded is! Map) {
      throw const FormatException('Sync API JSON object expected');
    }
    final root = Map<String, dynamic>.from(decoded);
    final value = root['data'];
    return value is Map ? Map<String, dynamic>.from(value) : root;
  }

  bool _unsupported(http.Response response) {
    if (response.statusCode == 404 || response.statusCode == 501) {
      // API not deployed yet: avoid hammering shared hosting every 2 seconds.
      _endpointUnavailable = true;
      lastError = 'Sync API endpoints are not available on this hosting';
      return true;
    }
    return false;
  }

  Future<void> _pushPending(ActivationSession session) async {
    final pending = await database.pendingPush(limit: 10);
    for (final row in pending) {
      if (!_enabled || _endpointUnavailable) return;
      final eventUid = row['event_uid'] as String;
      final response = await _client.post(
        _baseUri.resolve(_pushPath),
        headers: _headers(session),
        body: jsonEncode({
          'event_uid': eventUid,
          'direction': 'PUSH',
          'table_name': row['table_name'],
          'record_uid': row['record_uid'],
          'changes': await database.portablePushChanges(row),
          'device_uid': row['device_uid'],
          'branch_uid': row['branch_uid'],
          'created_at': row['created_at'],
        }),
      ).timeout(_timeout);
      if (_unsupported(response)) return;
      if (response.statusCode == 409) {
        await database.markPushConflict(eventUid);
        return; // Do not overtake a conflicting earlier event.
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw StateError('PUSH HTTP ${response.statusCode}');
      }
      final ack = _jsonObject(response);
      if (ack['event_uid'] != eventUid ||
          ack['status'] != 'APPLIED') {
        // RECEIVED is not durable application to hosting business tables.
        throw const FormatException('PUSH must acknowledge APPLIED event_uid');
      }
      await database.acknowledgePush(eventUid);
    }
  }

  Future<void> _pullUpdates(ActivationSession session) async {
    if (!_enabled || _endpointUnavailable) return;
    final since = await database.lastPulledSequence();
    final uri = _baseUri.resolve(_pullPath).replace(
      queryParameters: {
        'after': since.toString(),
        'limit': '50',
      },
    );
    final response = await _client.get(
      uri,
      headers: _headers(session),
    ).timeout(_timeout);
    if (_unsupported(response)) return;
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StateError('PULL HTTP ${response.statusCode}');
    }
    final data = _jsonObject(response);
    final events = data['events'];
    if (events is! List) {
      throw const FormatException('PULL events list missing');
    }
    var previousSequence = since;
    for (final raw in events) {
      if (!_enabled || raw is! Map) return;
      final event = Map<String, dynamic>.from(raw);
      final sequence = event['server_sequence'];
      final changes = event['changes'];
      if (sequence is! int ||
          sequence <= previousSequence ||
          changes is! Map ||
          event['event_uid'] is! String ||
          event['table_name'] is! String ||
          event['record_uid'] is! String ||
          event['device_uid'] is! String ||
          event['branch_uid'] is! String) {
        throw const FormatException('Malformed or out-of-order PULL event');
      }
      // An incoming event and its local row are committed atomically.
      final applied = await database.applyPulledEvent(
        eventUid: event['event_uid'] as String,
        tableName: event['table_name'] as String,
        recordUid: event['record_uid'] as String,
        sourceDeviceUid: event['device_uid'] as String,
        sourceBranchUid: event['branch_uid'] as String,
        serverSequence: sequence,
        changes: Map<String, dynamic>.from(changes),
      );
      if (!applied) return; // Conflict: preserve cursor for next retry/review.
      previousSequence = sequence;
    }
  }

  void dispose() {
    stop();
    if (_ownsClient) _client.close();
  }
}
