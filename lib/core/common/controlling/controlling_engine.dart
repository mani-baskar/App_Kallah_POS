
import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:sqflite_common/sqlite_api.dart';

import 'package:http/http.dart' as http;

import '../../../features/sales/sales_service.dart';
import '../../../activation/activation_service.dart';
import '../../../activation/secure_device_store.dart';
import '../../database/app_database.dart';
import '../../config/app_environment.dart';
import '../app_data_provider.dart';
import '../notification/notification_engine.dart';
import '../device_data_access/device_data_request_engine.dart';
import '../image_process/media_sync_service.dart';
import '../voice_model/voice_model_store.dart';
import '../sync/business_transaction/business_transaction_engine.dart';
import '../sync/infrastructure/infrastructure_engine.dart';
import '../sync/system_sync/system_sync_engine.dart';
import '../sync/sync_policy.dart';

export '../sync/sync_health_models.dart';

enum SyncChannel { system, outbox, page, recovery, commands, health }

class ControllingEngine {
  ControllingEngine({
    required AppDatabase database,
    required ActivationSession initialSession,
    required Future<ActivationSession> Function() sessionProvider,
    required AppDataProvider provider,
    required void Function(bool, List<SystemNotice>) onState,
    required Future<void> Function() onCatalogChanged,
    required void Function() onSessionRejected,
    BusinessReplica? replica,
    WriteLeaseAuthority? writeLeases,
    DeviceCommandChannel? commandChannel,
    BackendTransport? infrastructureTransport,
    http.Client? client,
    Future<void> Function()? syncMedia,
    this.notifications,
    this.androidBackgroundJobs = true,
  }) : _onSessionRejected = onSessionRejected,
       _system = SystemSyncEngine(
         database: database,
         initialSession: initialSession,
         writeLeases: writeLeases,
         client: client,
         sessionProvider: sessionProvider,
         provider: provider,
         onState: (loading, notices) {
           onState(loading, notices);
           final engine = notifications;
           if (engine != null) {
             unawaited(
               engine
                   .replaceSystemNotices(
                     notices.map((n) => n.toNotificationProjection()).toList(),
                   )
                   .catchError((Object error, StackTrace stack) {
                     developer.log(
                       'System notice projection failed',
                       error: error,
                       stackTrace: stack,
                       name: 'NotificationEngine',
                     );
                   }),
             );
           }
         },
         onCatalogChanged: onCatalogChanged,
         onSessionRejected: onSessionRejected,
       ),
       _provider = provider,
       _business = BusinessTransactionEngine(
         database,
         sessionProvider,
         replica: replica,
         writeLeases: writeLeases,
         onDataApplied: () {
           provider.notifyCatalogChanged();
         },
       ),
       infrastructure = InfrastructureEngine(
         database,
         sessionProvider,
         transport: infrastructureTransport ?? BackendTransport(client: client),
       ),
       _ownsInfrastructureTransport = infrastructureTransport == null,
       _sessionProvider = sessionProvider,
       _connectivityClient = client ?? http.Client(),
       _ownsConnectivityClient = client == null,
       _syncMedia =
           syncMedia ??
           (() async {
             await MediaSyncService.instance.syncNow();
           }) {
    _requests = DeviceDataRequestEngine(
      database,
      sessionProvider,
      channel: commandChannel,
      onRepairCommitted: () async {
        _provider.notifyCatalogChanged();
        request({
          SyncChannel.outbox,
          SyncChannel.recovery,
          SyncChannel.page,
        });
      },
    );
    MediaSyncService.instance.attachSessionProvider(sessionProvider);
    _subscription = database.outboxCommitted.listen(
      (_) {
        _scheduleAndroidSync();
        request({SyncChannel.outbox});
      },
    );
    if (Platform.isAndroid && androidBackgroundJobs) {
      _backgroundChannel.setMethodCallHandler((call) async {
        if (call.method == 'run') return syncPendingInBackground(mode: call.arguments as String? ?? 'refresh');
        if (call.method == 'stop') { cancelBackgroundSync(); return null; }
        throw MissingPluginException();
      });
      _scheduleAndroidSync();
    }
  }
  final bool androidBackgroundJobs;
  static const _backgroundChannel = MethodChannel('kallah/pending_sync');
  Future<bool>? _backgroundRun;
  Timer? _adminWake;
  int _backgroundGeneration = 0;
  String? _lastStatus;
  DateTime _lastStatusTime = DateTime.fromMillisecondsSinceEpoch(0);

  void _scheduleAndroidSync() {
    if (!Platform.isAndroid || !androidBackgroundJobs || _disposed) return;
    unawaited(_backgroundChannel.invokeMethod<void>('schedule').catchError((Object _) {}));
  }

  void cancelBackgroundSync() { _backgroundGeneration++; }

  /// A bounded background sync pass independent of UI visibility; runs remote
  /// admin/device commands (DB snapshot, SQLite repair), pushes pending bills,
  /// and pulls latest peer changes even when the app is closed.
  Future<bool> syncPendingInBackground({String mode = 'refresh'}) {
    if (!const {'refresh', 'push', 'pull'}.contains(mode)) return Future.value(false);
    if (_disposed || _recordSyncInProgress) return Future.value(false);
    final running = _backgroundRun;
    if (running != null) return running;
    final done = Completer<bool>();
    _backgroundRun = done.future;
    final generation = _backgroundGeneration;
    final until = DateTime.now().add(const Duration(seconds: 120));
    bool active() => !_disposed && generation == _backgroundGeneration && DateTime.now().isBefore(until);
    unawaited(() async {
      try {
        // Existing foreground uploads/token refresh finish first; new cycles
        // are gated by _backgroundRun until this pass completes.
        await _cycle;
        if (!active()) return false;
        await infrastructure.refreshCounts();
        await infrastructure.checkCompatibility(negotiation: true);
        if (!active()) return false;
        final replica = _business.replica;
        final epoch = infrastructure.serverEpoch;
        if (infrastructure.capabilityStatus == 'compatible' && epoch != null && replica is HttpBusinessReplica) {
          replica.adoptEpoch(epoch);
        }
        // Always check and execute pending remote device commands (e.g.
        // device.upload_db_snapshot, device.sqlite_repair) even when there are
        // zero pending outgoing bills.
        if (active() &&
            infrastructure.deviceCommands &&
            _requests.channel?.installation == infrastructure.serverInstallation) {
          _lastCommandsCheckAt = DateTime.now();
          try {
            await _requests.check(active);
          } catch (_) {
            // Remote command errors must not block business sync below.
          }
        }
        if (!active()) return false;
        if (!infrastructure.businessWrites ||
            replica == null ||
            replica.installation != infrastructure.serverInstallation ||
            replica.epoch != epoch ||
            replica.filterVersion != infrastructure.serverFilter ||
            replica.domains.intersection(infrastructure.serverDomains).isEmpty) {
          return false;
        }
        var pullsComplete = true;
        if (mode != 'pull') {
          try {
            await _business.enqueueLegacyInventory(infrastructure.serverDomains);
          } catch (_) {
            pullsComplete = false;
          }
          try {
            // Leave time for reads even when a branch has a large backlog.
            for (var i = 0; i < 5 && active(); i++) {
              if (!await _business.run(active: active, push: true,
                  enabledDomains: infrastructure.serverDomains)) break;
            }
          } catch (error) {
            if (error is BackendHttpError && error.status == 401 ||
                error is ActivationException && error.requiresActivation) rethrow;
            pullsComplete = false;
          }
        }
        // Pull latest peer updates & snapshots so the device stays fresh in
        // the background (best-effort; never drops local queued bills).
        for (final stream in (mode == 'push' ? const <String>[] : const ['general', 'page:sales'])) {
          if (!active()) break;
          try {
            while (active() && await _business.run(
              active: active,
              push: false,
              stream: stream,
              enabledDomains: infrastructure.serverDomains,
            )) {}
          } catch (_) {
            // Let the other stream proceed, but retry a missed peer pull.
            pullsComplete = false;
          }
        }
        if (!active()) return false;
        if (pullsComplete && mode != 'push') await _auditSales(active);
        await infrastructure.refreshCounts();
        return pullsComplete && (mode == 'pull' ||
            (infrastructure.pendingCommands == 0 && infrastructure.pendingLegacyRows == 0));
      } catch (_) {
        // Network, permission, schema and receipt conflicts retain the queue.
        return false;
      }
    }().then((result) {
      _backgroundRun = null;
      _startDrain();
      done.complete(result);
    }, onError: (Object _, StackTrace __) {
      _backgroundRun = null;
      _startDrain();
      done.complete(false);
    }));
    return done.future;
  }

  final Future<ActivationSession> Function() _sessionProvider;
  final http.Client _connectivityClient;
  final bool _ownsConnectivityClient;
  final bool _ownsInfrastructureTransport;
  final Future<void> Function() _syncMedia;
  final AppDataProvider _provider;
  final NotificationEngine? notifications;
  final SystemSyncEngine _system;
  final BusinessTransactionEngine _business;

  bool _checkMissingSales = false;
  bool _saleCheckFailed = false;
  DateTime? _nextBillCheck;

  Future<void> _auditSales(bool Function() active) async {
    final retry = _nextBillCheck;
    if ((_checkMissingSales || (retry != null && !DateTime.now().isBefore(retry))) && active()) {
      _checkMissingSales = false;
      _nextBillCheck = null;
      try {
        await _business.recoverMissingSales(
          active: active,
          enabledDomains: infrastructure.serverDomains,
          capture: SalesService(_business.database).captureSaleForSync,
        );
        _saleCheckFailed = false;
      } catch (error) {
        _saleCheckFailed = true;
        if (SaleReconciliation.transientCheck(error)) {
          _nextBillCheck = DateTime.now().add(const Duration(minutes: 1));
        }
        developer.log('Bill inventory deferred: ${error.runtimeType}', name: 'sync');
      }
    }
    try {
      await _business.reconcileSales(
        active: active,
        enabledDomains: infrastructure.serverDomains,
        capture: SalesService(_business.database).captureSaleForSync,
      );
    } catch (error) {
      developer.log('Sale audit deferred: ${error.runtimeType}', name: 'sync');
    }
  }
  final InfrastructureEngine infrastructure;
  final ValueNotifier<SyncHealthSnapshot> syncHealth =
      ValueNotifier<SyncHealthSnapshot>(const SyncHealthSnapshot());
  final void Function() _onSessionRejected;
  late final DeviceDataRequestEngine _requests;
  late final StreamSubscription<void> _subscription;
  final _pending = <SyncChannel>{};
  final _businessRetries = <String, Timer>{};
  void _clearBusinessRetries() {
    for (final timer in _businessRetries.values) {
      timer.cancel();
    }
    _businessRetries.clear();
  }

  final _businessHolds = <String, String>{};
  Timer? _hourly, _pagePoll, _retry, _outboxWake, _network, _recoveryPoll;
  int _wakeGeneration = 0;
  bool _active = false, _disposed = false, _checkingNetwork = false;
  int _generation = 0;
  Future<void>? _cycle;
  bool _recordSyncInProgress = false;
  Future<void>? _mediaCycle;
  DateTime? _lastMediaSync;
  DateTime? _lastCompatCheckAt;
  DateTime? _lastCommandsCheckAt;
  String? _lastSyncAlertSignature;
  String? _lastSyncAlertUid;
  String? _interfaces, _page;
  static const _interfaceInterval = Duration(seconds: 5);
  static const pagePollInterval = Duration(seconds: 2);
  static const _mediaInterval = Duration(minutes: 1);
  static const _commandsInterval = Duration(seconds: 30);
  static const _compatRetryCooldown = Duration(seconds: 5);

  bool get canCommitBusiness => !_disposed && _active && _business.compatible;
  String? get replicaInstallationUid => _business.replica?.installation;

  String get syncStatusMessage {
    if (_saleCheckFailed) return _billCheckMessage;
    if (_business.reconciliationReviews > 0) {
      return _business.billReviewMessage;
    }
    final snap = syncHealth.value;
    final heldItem = snap.items.where((i) => i.isHeld).firstOrNull;
    if (heldItem != null && (heldItem.errorMessage?.isNotEmpty ?? false)) {
      return '${heldItem.label}: ${heldItem.errorMessage}';
    }
    if (_businessHolds.containsKey('server_domains')) {
      return 'Some saved changes are waiting for server support or current access permission.';
    }
    if (infrastructure.unresolvedCommands > infrastructure.pendingCommands ||
        infrastructure.unresolvedLegacyRows >
            infrastructure.pendingLegacyRows) {
      return 'Some changes need review. Saved data has been retained.';
    }
    if (infrastructure.lastHold != null &&
        infrastructure.lastHold!.isNotEmpty) {
      return 'Some updates are waiting for confirmation. Your data is saved.';
    }
    return 'Sync is pending. Saved changes will retry automatically when the connection and server are ready.';
  }

  /// Refreshes the OneDrive-style [syncHealth] snapshot, schedules automatic
  /// backoff wakeup for held outbox items, and keeps the Notification Drawer
  /// synchronized so sync failures are never silent.
  Future<void> refreshSyncHealth({bool? syncing}) async {
    if (_disposed) return;
    try {
      await infrastructure.refreshCounts();
      final items = await _business.inspectOutboxItems();
      if (_disposed) return;
      final heldItems = items.where((i) => i.isHeld).toList(growable: false);
      final isOnline =
          infrastructure.readiness != ApiReadiness.unavailable &&
          !const {'network_unavailable', 'network_timeout'}.contains(_businessHolds['control']);
      // A heartbeat confirms connectivity only. Wait for a successful pull.
      final general = infrastructure.lastGeneralRecovery;
      final page = infrastructure.lastPageSync;
      final lastSynced = general == null || (page != null && page.isAfter(general))
          ? page
          : general;
      syncHealth.value = SyncHealthSnapshot(
        isSyncing: syncing ?? (_cycle != null),
        isOnline: isOnline,
        pendingCount: infrastructure.pendingCommands,
        heldCount: heldItems.length,
        legacyPendingCount: infrastructure.unresolvedLegacyRows,
        lastSyncedAt: lastSynced,
        lastHoldMessage: infrastructure.lastHold ?? (_saleCheckFailed
            ? _billCheckMessage
            : _business.reconciliationReviews > 0
            ? _business.billReviewMessage : null),
        items: items,
      );
      if (Platform.isAndroid && androidBackgroundJobs) {
        final health = syncHealth.value;
        final description = '${health.headline} · ${health.pendingCount + health.legacyPendingCount} pending · ${health.heldCount} review';
        if (_lastStatus != description || DateTime.now().difference(_lastStatusTime).inMinutes >= 1) {
          _lastStatus = description;
          _lastStatusTime = DateTime.now();
          unawaited(_backgroundChannel.invokeMethod<void>('status', description).catchError((Object _) {}));
        }
      }
      await _scheduleNextOutboxWake();
      _syncAttentionNotification(heldItems);
    } catch (_) {
      // Never break sync loop on UI health refresh error.
    }
  }

  Future<void> _scheduleNextOutboxWake() async {
    final wake = ++_wakeGeneration;
    _outboxWake?.cancel();
    _outboxWake = null;
    if (!_active || _disposed || !infrastructure.businessWrites ||
        _businessHolds.containsKey('compatibility') ||
        _businessHolds.containsKey('outbox') || _retry?.isActive == true) return;
    final nextMs = await _business.nextScheduledOutboxAttemptMs(
      enabledDomains: infrastructure.serverDomains,
    );
    if (nextMs == null || wake != _wakeGeneration || !_active || _disposed) return;
    final delayMs = (nextMs - DateTime.now().millisecondsSinceEpoch).clamp(
      1000,
      900000,
    );
    _outboxWake = Timer(Duration(milliseconds: delayMs), () {
      _outboxWake = null;
      if (_active && !_disposed && _retry?.isActive != true) {
        request({SyncChannel.outbox});
      }
    });
  }

  void _syncAttentionNotification(List<SyncQueueItem> heldItems) {
    final engine = notifications;
    if (engine == null || _disposed) return;
    if (heldItems.isEmpty) {
      if (_lastSyncAlertUid != null) {
        final uid = _lastSyncAlertUid!;
        _lastSyncAlertUid = null;
        _lastSyncAlertSignature = null;
        unawaited(engine.cancel(uid).catchError((Object _) {}));
      }
      return;
    }
    final first = heldItems.first;
    final reason = (first.errorMessage ?? 'Needs review').trim();
    final sig = '${heldItems.length}|${first.recordUid}|$reason';
    if (sig == _lastSyncAlertSignature) return;
    _lastSyncAlertSignature = sig;
    final title = heldItems.length == 1
        ? 'Sync needs attention: ${first.label}'
        : 'Sync needs attention (${heldItems.length} items)';
    final message = heldItems.length == 1
        ? '$reason (Saved locally — tap to open Sync Center)'
        : '${first.label}: $reason — tap to open Sync Center';
    final oldUid = _lastSyncAlertUid;
    unawaited(() async {
      try {
        if (oldUid != null) {
          await engine.cancel(oldUid);
        }
        final uid = await engine.publish(
          source: 'sync.business',
          eventKey: 'sync_attention_${sig.hashCode}',
          title: title,
          message: message,
          priority: NotificationPriority.warning,
          actionKey: 'sync.open_center',
          payload: {'aggregate_uid': first.aggregateUid, 'domain': first.domain},
        );
        _lastSyncAlertUid = uid;
      } catch (_) {
        // Notification projection is best-effort; Sync Center badge always reflects state.
      }
    }());
  }

  /// Clears backoff timers on all (or one) held PENDING commands and triggers
  /// an immediate sync cycle.
  Future<bool> retryAllFailedNow({String? recordUid}) async {
    if (!_active || _disposed) return false;
    await _business.clearBackoffForRetry(recordUid: recordUid);
    return refreshAll(checkMissingSales: recordUid == null);
  }

  /// Record the user's decision and check the result of the subsequent pull.
  Future<String> resolveConflictUseHosting(String recordUid) async {
    if (!_active || _disposed) return 'Sync is paused. Open the app and retry.';
    final ok = await _business.resolveConflictUseHosting(recordUid);
    if (!ok) {
      return 'This record cannot be discarded automatically. Verify it from its screen or send an error report.';
    }
    final refreshed = await refreshAll();
    await refreshSyncHealth(syncing: false);
    if (!refreshed || !await _business.hostingDecisionApplied(recordUid)) {
      return 'Hosting selected. Refresh pending. Check Sync before editing again.';
    }
    return 'Cleared local conflict and refreshed from hosting.';
  }

  /// Re-queues a conflicted non-financial local edit with `force_overwrite`
  /// and pushes it immediately so this device's version updates Hosting and
  /// all peer devices.
  Future<String> resolveConflictForceSyncMine(String recordUid) async {
    if (!_active || _disposed) return 'Sync is paused. Open the app and retry.';
    final ok = await _business.resolveConflictForceSyncMine(recordUid);
    if (!ok) {
      return 'Force sync is only available for settings, names, customers, and catalog items.';
    }
    final synced = await refreshAll();
    await refreshSyncHealth(syncing: false);
    return synced
        ? 'Your version was synced to hosting and other devices.'
        : syncStatusMessage;
  }

  Future<void> commit(LocalBusinessCommand command) async {
    if (_disposed || !_active) throw StateError('Inactive business session');
    await _business.commit(command);
    _resetPagePoll();
    request({SyncChannel.outbox});
  }

  /// The caller owns commit/rollback; the database commit event schedules upload.
  Future<void> commitInTransaction(
    Transaction txn,
    LocalBusinessCommand command,
  ) async {
    if (_disposed || !_active) throw StateError('Inactive business session');
    await _business.commitInTransaction(txn, command);
  }

  void _resetPagePoll() {
    _schedulePagePoll();
  }

  void _schedulePagePoll() {
    _pagePoll?.cancel();
    _pagePoll = null;
    if (!_active || _disposed || _page == null) return;
    _pagePoll = Timer(pagePollInterval, () {
      _pagePoll = null;
      if (!_active || _disposed || _page == null) return;
      if (_cycle == null && _retry?.isActive != true) {
        request({SyncChannel.page});
      }
      _schedulePagePoll();
    });
  }

  bool get updating => _system.updating;
  double? get updateProgress => _system.updateProgress;
  String? get updateStatus => _system.updateStatus;
  String? get updateError => _system.updateError;
  DateTime? get lastSystemSyncAt => _system.lastCheckedAt;
  String? get systemCatalogRevision => _system.catalogRevision;
  String get installedVersion => _system.installedVersion;
  int get installedBuildNumber => _system.installedBuildNumber;
  List<SystemNotice> get cachedNotices => _system.cachedNotices;
  Future<bool> installUpdate(SystemNotice notice) =>
      _system.installUpdate(notice);
  Future<void> dismiss(SystemNotice notice) => _system.dismiss(notice);
  Future<void> dismissAll() => _system.dismissAll();

  void resume() {
    _adminWake?.cancel();
    _adminWake = null;
    if (_active || _disposed) return;
    _active = true;
    notifications?.resume();
    _system.activate();
    _hourly = Timer.periodic(
      SystemSyncEngine.interval,
      (_) => request(SyncChannel.values.toSet()),
    );
    _resetPagePoll();
    // A page poll covers only its own domains. Catch up peer changes even
    // while the user stays on a different page or has no selected module.
    _recoveryPoll = Timer.periodic(const Duration(minutes: 1), (_) {
      if (_active && !_disposed && _retry?.isActive != true) {
        request({SyncChannel.recovery, SyncChannel.commands});
      }
    });
    _network = Timer.periodic(
      _interfaceInterval,
      (_) => unawaited(_checkInterfaces()),
    );
    unawaited(_checkInterfaces());
    _catchUp();
  }

  Future<void> _checkInterfaces() async {
    if (_checkingNetwork || !_active) return;
    _checkingNetwork = true;
    final generation = _generation;
    try {
      final interfaces = await NetworkInterface.list();
      final addresses =
          interfaces.expand((i) => i.addresses.map((a) => a.address)).toList()
            ..sort();
      if (!_active || generation != _generation) return;
      final previous = _interfaces;
      _interfaces = addresses.join(',');
      if (previous != null && previous != _interfaces && addresses.isNotEmpty) {
        _retry?.cancel();
        _retry = null;
        _catchUp();
      } else if ((_retry?.isActive == true || _businessRetries.keys.any((key) => key != 'control')) && _cycle == null) {
        // Internet recovery does not always change the LAN address. A public
        // health response only nudges authenticated negotiation; it grants no
        // business access and never acknowledges pending records.
        try {
          final session = _system.initialSession;
          final response = await AppEnvironment.send(
            _connectivityClient,
            'GET',
            AppEnvironment.endpoint(
              AppEnvironment.sessionBase(session),
              '/api/v1/health',
            ),
            headers: {
              'Accept': 'application/json',
              ...AppEnvironment.sessionHeaders(session),
            },
          ).timeout(const Duration(seconds: 3));
          final decoded = jsonDecode(response.body);
          final data = decoded is Map ? decoded['data'] : null;
          if (_active &&
              generation == _generation &&
              response.statusCode == 200 &&
              decoded is Map &&
              decoded['success'] == true &&
              data is Map &&
              data['status'] == 'ok' &&
              (session.environment == null ||
                  data['environment'] == session.environment)) {
            _retry?.cancel();
            _retry = null;
            _catchUp();
          }
        } catch (_) {
          // Keep the durable queue and its bounded authenticated retry.
        }
      }
    } on SocketException {
      // The authenticated heartbeat is authoritative.
    } finally {
      _checkingNetwork = false;
    }
  }

  void _catchUp() {
    final retryControl = _businessRetries.containsKey('control');
    _clearBusinessRetries();
    request({
      SyncChannel.health,
      SyncChannel.commands,
      SyncChannel.outbox,
      SyncChannel.page,
      if (retryControl || _system.due || infrastructure.readiness != ApiReadiness.ready)
        SyncChannel.system,
      SyncChannel.recovery,
    });
  }

  void selectPage(String? page) {
    if (_page == page) return;
    _businessRetries.remove('page:$_page')?.cancel();
    _businessHolds.removeWhere((key, _) => key.startsWith('page:'));
    infrastructure.lastHold = _businessHolds.isEmpty
        ? null
        : _businessHolds.entries.map((e) => '${e.key}: ${e.value}').join('; ');
    _retry?.cancel();
    _retry = null;
    _page = page;
    _resetPagePoll();
    if (page != null) request({SyncChannel.page});
  }

  String get _billCheckMessage => _nextBillCheck == null
      ? 'Bill verification incomplete. Retry Refresh All.'
      : 'Bill verification interrupted. Automatic retry scheduled.';

  /// Waits for the queued refresh channels, or for work to be handed to retry.
  Future<bool> refreshAll({bool checkMissingSales = true}) async {
    if (!_active || _disposed) return false;
    if (checkMissingSales) _checkMissingSales = true;
    _retry?.cancel();
    _retry = null;
    _clearBusinessRetries();
    _pending.addAll(SyncChannel.values.toSet());
    while (true) {
      _startDrain();
      final cycle = _cycle;
      if (cycle == null) break;
      await cycle;
    }
    if (!_disposed) {
      _resetPagePoll();
      _provider.notifyCatalogChanged();
    }
    return !_checkMissingSales && !_saleCheckFailed && _business.reconciliationReviews == 0 &&
        _pending.isEmpty &&
        _retry?.isActive != true &&
        _businessHolds.isEmpty &&
        infrastructure.unresolvedLegacyRows == 0 &&
        infrastructure.unresolvedCommands == 0 &&
        infrastructure.lastHold == null;
  }

  void request(Set<SyncChannel> channels) {
    if (!_active || _disposed) return;
    // New durable work must not wait behind an older page/network retry.
    if (channels.contains(SyncChannel.outbox)) {
      _retry?.cancel();
      _retry = null;
    }
    _pending.addAll(channels);
    _startDrain();
  }

  void _startDrain() {
    if (!_active ||
        _disposed ||
        _recordSyncInProgress ||
        _backgroundRun != null ||
        _cycle != null ||
        _retry?.isActive == true ||
        _pending.isEmpty) {
      return;
    }
    _cycle = _drain().whenComplete(() {
      _cycle = null;
      if (!_disposed) {
        unawaited(refreshSyncHealth(syncing: false));
      }
      _startDrain();
    });
  }

  bool get canPreviewRecordRepair => _business.replica is HttpBusinessReplica;

  Future<T> _withRecordRepair<T>(Future<T> Function() work) async {
    await _backgroundRun;
    if (!_active || _disposed || _recordSyncInProgress || !canPreviewRecordRepair) {
      throw StateError('Record repair is unavailable');
    }
    _recordSyncInProgress = true;
    final generation = _generation;
    try {
      await _cycle;
      if (!_active || _disposed || generation != _generation) {
        throw StateError('Record repair is paused');
      }
      return await work();
    } finally {
      _recordSyncInProgress = false;
      _startDrain();
    }
  }

  Future<({Object? hosting, Object device, Future<String> Function() apply})>
      previewRecordRepair(
    String domain,
    String uid,
    Future<Object> Function(Transaction) capture,
  ) => _withRecordRepair(() async {
    await infrastructure.checkCompatibility(negotiation: true);
    final replica = _business.replica;
    final epoch = infrastructure.serverEpoch;
    if (replica is! HttpBusinessReplica || epoch == null ||
        !infrastructure.businessWrites ||
        infrastructure.serverInstallation != replica.installation ||
        infrastructure.serverFilter != replica.filterVersion ||
        !infrastructure.serverDomains.contains(domain)) {
      throw StateError('Hosting repair is unavailable for this record');
    }
    replica.adoptEpoch(epoch);
    return _business.previewRecordRepair(
      domain: domain,
      uid: uid,
      capture: capture,
      runApply: (apply) async {
        try {
          return await _withRecordRepair(apply);
        } on BackendHttpError catch (error) {
          if (error.status == 409 || error.status == 403) {
            return error.message ?? 'Hosting declined the repair. Open a fresh preview.';
          }
          rethrow;
        }
      },
    );
  });

  Future<String> syncRecord(
    String domain,
    String uid,
    Future<Object> Function(Transaction) capture,
  ) async {
    await _backgroundRun;
    if (!_active || _disposed) return 'Sync is paused. Open the app and retry.';
    if (_recordSyncInProgress)
      return 'Another record is being checked. Try again shortly.';
    _recordSyncInProgress = true;
    final generation = _generation;
    bool active() => _active && !_disposed && generation == _generation;
    try {
      await _cycle;
      if (!active()) return 'Sync paused. Your data is saved.';
      final replica = _business.replica;
      await infrastructure.checkCompatibility(negotiation: true);
      if (replica is HttpBusinessReplica &&
          infrastructure.capabilityStatus == 'compatible') {
        final epoch = infrastructure.serverEpoch;
        if (epoch != null && epoch.isNotEmpty) replica.adoptEpoch(epoch);
      }
      if (!active()) return 'Sync paused. Your data is saved.';
      if (!infrastructure.businessWrites ||
          replica == null ||
          replica.epoch != infrastructure.serverEpoch ||
          replica.filterVersion != infrastructure.serverFilter ||
          replica.installation != infrastructure.serverInstallation) {
        final reason = !infrastructure.businessWrites
            ? 'business_writes_disabled'
            : replica == null
            ? 'replica_missing'
            : replica.epoch != infrastructure.serverEpoch
            ? 'epoch_mismatch'
            : replica.filterVersion != infrastructure.serverFilter
            ? 'filter_mismatch'
            : 'installation_mismatch';
        final msg =
            'Could not verify this record with hosting now ($reason). Your data is saved.';
        _business.lastRecordSyncIssue = {
          'aggregate_kind': domain,
          'aggregate_uid': uid,
          'status': 'unavailable',
          'reason': reason,
          'message': msg,
        };
        return msg;
      }
      return await _business.syncRecord(
        domain: domain,
        uid: uid,
        capture: capture,
        active: active,
        enabledDomains: infrastructure.serverDomains,
      );
    } on BackendHttpError catch (error) {
      final msg = switch (error.status) {
        404 => 'Hosting record check is unavailable. Your data is saved.',
        409 => error.message != null && error.message!.isNotEmpty
            ? 'Hosting could not apply this record: ${error.message}'
            : 'Hosting could not apply this record. Your data is saved and needs review.',
        _ =>
          'Hosting sync is unavailable (${error.status}). Your data is saved.',
      };
      _business.lastRecordSyncIssue = {
        'aggregate_kind': domain,
        'aggregate_uid': uid,
        'status': 'http_${error.status}',
        'reason': error.code ?? 'http_${error.status}',
        'message': msg,
        'diff': {
          'http_status': error.status,
          if (error.code != null) 'server_code': error.code,
          if (error.message != null) 'server_message': error.message,
          if (error.requestId != null) 'request_id': error.requestId,
        },
      };
      return msg;
    } on TimeoutException {
      const msg =
          'Hosting did not respond. Your data is saved. Try again when online.';
      _business.lastRecordSyncIssue = {
        'aggregate_kind': domain,
        'aggregate_uid': uid,
        'status': 'timeout',
        'message': msg,
      };
      return msg;
    } catch (error) {
      final detail = '$error'.replaceAll(RegExp(r'\s+'), ' ').trim();
      final shortDetail = detail.length > 220
          ? '${detail.substring(0, 220)}…'
          : detail;
      developer.log(
        'Record sync did not finish: ${error.runtimeType}: $shortDetail',
        name: 'Kallah.Sync',
        error: error.runtimeType,
      );
      final msg =
          'Record verification could not finish ($shortDetail). Your data is saved.';
      _business.lastRecordSyncIssue = {
        'aggregate_kind': domain,
        'aggregate_uid': uid,
        'status': 'exception',
        'reason': '${error.runtimeType}',
        'message': msg,
      };
      return msg;
    } finally {
      _recordSyncInProgress = false;
      _startDrain();
    }
  }

  Future<String> reportRecordSyncIssue({
    String? domain,
    String? uid,
    String? label,
    String? message,
  }) async {
    if (!_active || _disposed) {
      return 'Sync is paused. Open the app and retry.';
    }
    final replica = _business.replica;
    if (replica is! HttpBusinessReplica) {
      return 'Hosting sync is unavailable.';
    }
    try {
      if (_business.lastRecordSyncIssue != null) {
        if (label != null && label.isNotEmpty) {
          _business.lastRecordSyncIssue!['label'] = label;
        }
        return await _business.reportLastRecordSyncIssue(
          overrideMessage: message,
        );
      }
      final session = await _business.sessionProvider();
      final res = await replica.reportIssue(
        session,
        domain: domain ?? 'unknown',
        uid: uid ?? 'unknown',
        status: 'error',
        label: label,
        message: message ?? 'Record sync issue reported by user.',
      );
      final reportId = '${res['report_id'] ?? ''}';
      return reportId.isEmpty
          ? 'Error report saved on hosting.'
          : 'Error report sent to hosting ($reportId).';
    } on BackendHttpError catch (error) {
      return 'Could not send error report (${error.status}).';
    } on TimeoutException {
      return 'Hosting did not respond. Try again when online.';
    } catch (_) {
      return 'Could not send error report right now.';
    }
  }

  Future<bool> _runBusiness({
    required bool Function() active,
    required bool push,
    String? stream,
  }) async {
    final key = stream ?? 'outbox';
    // Back off the failed stream only. A new local commit can always wake push.
    if (stream != null && _businessRetries.containsKey(key) &&
        !(_businessHolds[key]?.startsWith('snapshot_incomplete:') ?? false)) {
      return false;
    }
    try {
      final more = await _business.run(
        active: active,
        push: push,
        stream: stream,
        enabledDomains: infrastructure.serverDomains,
      );
      _businessRetries.remove(key)?.cancel();
      _businessHolds.remove(key);
      infrastructure.lastHold = _businessHolds.isEmpty
          ? null
          : _businessHolds.entries
                .map((e) => e.key + ': ' + e.value)
                .join('; ');
      return more;
    } catch (error) {
      if ((error is ActivationException && error.requiresActivation) ||
          (error is BackendHttpError && error.status == 401)) {
        if (active()) _onSessionRejected();
      }
      final reason = error is ReplicaHold
          ? error.reason
          : error is ActivationException
          ? error.requiresActivation
                ? 'authentication_required'
                : 'session_refresh_unavailable'
          : error is BackendHttpError
          ? (error.message != null && error.message!.isNotEmpty
                ? 'http_${error.status}: ${error.message}'
                : 'http_${error.status}')
          : error is SocketException ||
                error is http.ClientException ||
                error is HttpException ||
                error is TlsException
          ? 'network_unavailable'
          : error is TimeoutException
          ? 'network_timeout'
          : error is FormatException
          ? 'invalid_projection'
          : 'local_apply_failed';
      if (!active()) return false;
      if (!reason.startsWith('snapshot_incomplete:') &&
          (_businessHolds[key]?.startsWith('snapshot_incomplete:') ?? false)) {
        _businessRetries.remove(key)?.cancel();
      }
      _businessHolds[key] = reason;
      infrastructure.lastHold = _businessHolds.entries
          .map((e) => e.key + ': ' + e.value)
          .join('; ');
      developer.log(
        'Business sync held for ' + key + ': ' + reason,
        name: 'Kallah.Sync',
      );
      final transient =
          error is SocketException ||
          error is http.ClientException ||
          error is HttpException ||
          error is TlsException ||
          error is TimeoutException ||
          (error is ActivationException && !error.requiresActivation) ||
          (error is BackendHttpError &&
              (error.status >= 500 ||
                  error.status == 408 ||
                  error.status == 429));
      // A partial snapshot has already committed independent records. Retry
      // the gaps even on idle devices, without advancing the stream cursor.
      final partial = reason.startsWith('snapshot_incomplete:');
      if ((transient || partial) && active()) {
        final channel = stream == 'general'
            ? SyncChannel.recovery
            : stream == null ? SyncChannel.outbox : SyncChannel.page;
        _businessRetries.putIfAbsent(key, () => Timer(
          partial ? const Duration(seconds: 30) : infrastructure.retryDelay(), () {
          _businessRetries.remove(key);
          if (active()) request({channel});
        }));
      }
      // Preserve each checkpoint and continue unrelated active-page work.
      return false;
    }
  }

  Future<void> _drain() async {
    final generation = _generation;
    bool active() => _active && generation == _generation;
    while (active() && _pending.isNotEmpty && _retry?.isActive != true) {
      final work = Set.of(_pending);
      _pending.clear();
      try {
        // Local queue visibility must not depend on a successful network call.
        await infrastructure.refreshCounts();
        // Attempt control-plane refresh first, but do not let an optional
        // catalog/notice refresh failure suppress Business Sync. Business writes
        // still require a fresh authenticated v2 capability check and the API
        // revalidates current license, role, feature and branch scope per command.
        if (work.contains(SyncChannel.system) ||
            infrastructure.readiness != ApiReadiness.ready) {
          final ok = await _system.syncNow();
          if (!active()) return;
          infrastructure.heartbeat(ok);
          if (!ok) {
            _businessHolds['control'] =
                _system.lastFailure ?? 'system_sync_unavailable';
            infrastructure.lastHold = _businessHolds['control'];
            // A healthy outbox can coexist with a failed catalog read.
            // Retry only the control channel, never a denied session or certificate.
            if (const {'network_unavailable', 'network_timeout', 'tls_protocol_alert'}
                .contains(_system.lastFailure)) {
              _businessRetries.putIfAbsent('control', () {
                return Timer(infrastructure.retryDelay(), () {
                  _businessRetries.remove('control');
                  if (active()) request({SyncChannel.system});
                });
              });
            }
            // Continue to authenticated capability negotiation below. If the
            // session/license was actually revoked, that endpoint will fail
            // closed and Business Sync will remain held.
          } else {
            _businessRetries.remove('control')?.cancel();
            _businessHolds.remove('control');
          }
        }
        if (!active()) return;
        if (!_disposed) {
          syncHealth.value = syncHealth.value.copyWith(isSyncing: true);
        }
        if (active() &&
            (work.contains(SyncChannel.health) ||
                infrastructure.readiness != ApiReadiness.ready ||
                (!infrastructure.businessWrites &&
                    (_lastCompatCheckAt == null ||
                        DateTime.now().difference(_lastCompatCheckAt!) >=
                            _compatRetryCooldown)))) {
          final writesWereAvailable = infrastructure.businessWrites;
          _lastCompatCheckAt = DateTime.now();
          await infrastructure.checkCompatibility(
            negotiation: _business.compatible || _requests.channel != null,
          );
          if (active() && !writesWereAvailable && infrastructure.businessWrites) {
            // Negotiation can recover on a page-only poll after offline saves.
            work.add(SyncChannel.recovery);
          }
          final negotiatedEpoch = infrastructure.serverEpoch;
          if (infrastructure.capabilityStatus == 'compatible' &&
              negotiatedEpoch != null &&
              negotiatedEpoch.isNotEmpty &&
              _business.replica is HttpBusinessReplica) {
            (_business.replica as HttpBusinessReplica).adoptEpoch(
              negotiatedEpoch,
            );
          }
        }
        final replica = _business.replica;
        if (infrastructure.businessWrites &&
            replica != null &&
            _business.compatible &&
            active() &&
            replica.installation == infrastructure.serverInstallation &&
            replica.epoch == infrastructure.serverEpoch &&
            replica.filterVersion == infrastructure.serverFilter &&
            infrastructure.serverDomains
                .intersection(replica.domains)
                .isNotEmpty) {
          if (work.contains(SyncChannel.outbox) ||
              work.contains(SyncChannel.recovery)) {
            try {
              await _business.enqueueLegacyInventory(
                infrastructure.serverDomains,
              );
              _businessHolds.remove('legacy_inventory');
            } catch (error) {
              _businessHolds['legacy_inventory'] = error is ReplicaHold
                  ? error.reason
                  : 'legacy_conversion_failed';
              developer.log(
                'Could not convert legacy inventory rows',
                name: 'Kallah.Sync',
                error: error,
              );
            }
            // A fresh snapshot can be held while local proposals are pending.
            // Finish all runnable push batches before trying either pull stream.
            while (active() &&
                await _runBusiness(active: active, push: true)) {}
            if (active() && work.contains(SyncChannel.recovery)) {
              final more = await _runBusiness(
                active: active,
                push: false,
                stream: 'general',
              );
              if (active() && more) {
                _pending.add(SyncChannel.recovery);
              } else if (active() && !_businessHolds.containsKey('general')) {
                infrastructure.lastGeneralRecovery = DateTime.now().toUtc();
                await _auditSales(active);
              }
            }
          }
          final page = _page;
          bool pageActive() => active() && page == _page;
          if (page != null && pageActive() && work.contains(SyncChannel.page)) {
            final more = await _runBusiness(
              active: pageActive,
              push: false,
              stream: 'page:$page',
            );
            if (more && pageActive()) _pending.add(SyncChannel.page);
            if (pageActive() && !_businessHolds.containsKey('page:' + page)) {
              infrastructure.lastPageSync = DateTime.now().toUtc();
            }
          }
        }
        if (active() && replica == null) {
          _businessHolds['compatibility'] = 'replica_not_configured';
        } else if (active() &&
            replica != null &&
            (!infrastructure.businessWrites ||
                replica.installation != infrastructure.serverInstallation ||
                replica.epoch != infrastructure.serverEpoch ||
                replica.filterVersion != infrastructure.serverFilter ||
                infrastructure.serverDomains
                    .intersection(replica.domains)
                    .isEmpty)) {
          _businessHolds['compatibility'] =
              infrastructure.capabilityStatus == 'compatible'
              ? 'installation_filter_or_domain_mismatch'
              : infrastructure.capabilityStatus ?? 'unavailable';
          infrastructure.lastHold =
              'Business sync unavailable: ' + _businessHolds['compatibility']!;
        } else {
          _businessHolds.remove('compatibility');
        }
        final commandsDue =
            work.contains(SyncChannel.commands) ||
            _lastCommandsCheckAt == null ||
            DateTime.now().difference(_lastCommandsCheckAt!) >=
                _commandsInterval;
        if (active() &&
            infrastructure.deviceCommands &&
            _requests.channel?.installation ==
                infrastructure.serverInstallation &&
            commandsDue) {
          _lastCommandsCheckAt = DateTime.now();
          try {
            await _requests.check(active);
            _businessHolds.remove('device_commands');
          } catch (error) {
            if (error is ActivationException || error is BackendHttpError && error.status == 401) rethrow;
            _businessHolds['device_commands'] = 'retry_pending';
          }
        }
        // Best-effort offline-first media sync (original files only in R2;
        // never blocks business sync or puts core channels into retry hold).
        if (active() &&
            (work.contains(SyncChannel.outbox) ||
                work.contains(SyncChannel.recovery) ||
                work.contains(SyncChannel.page))) {
          _startMediaSync();
        }
        await infrastructure.refreshCounts();
        final unavailable = await _business.pendingUnavailableDomains(
          infrastructure.serverDomains,
        );
        if (unavailable.isEmpty) {
          _businessHolds.remove('server_domains');
        } else {
          _businessHolds['server_domains'] =
              'unavailable:${(unavailable.toList()..sort()).join(',')}';
        }
        if (infrastructure.unresolvedLegacyRows > 0) {
          _businessHolds['legacy_rows'] =
              'legacy_reconciliation_required:${infrastructure.unresolvedLegacyRows}';
        } else {
          _businessHolds.remove('legacy_rows');
        }
        if (infrastructure.unresolvedCommands > 0) {
          _businessHolds['outbox_records'] = 'unresolved_commands';
        } else {
          _businessHolds.remove('outbox_records');
        }
        infrastructure.lastHold = _businessHolds.isEmpty
            ? null
            : _businessHolds.entries
                  .map((e) => '${e.key}: ${e.value}')
                  .join('; ');
        if (_retry?.isActive != true && _businessRetries.isEmpty) infrastructure.recovered();
        await refreshSyncHealth(syncing: _pending.isNotEmpty);
      } catch (error) {
        if (error is ActivationException && error.requiresActivation) {
          infrastructure.lastHold = 'authentication_required';
          _businessHolds['control'] = 'authentication_required';
          if (active()) _onSessionRejected();
          continue;
        }
        if (error is FormatException ||
            error is ReplicaHold ||
            (error is BackendHttpError &&
                error.status >= 400 &&
                error.status < 500 &&
                error.status != 408 &&
                error.status != 429)) {
          infrastructure.lastHold = error is BackendHttpError
              ? 'http_${error.status}'
              : error is ReplicaHold
              ? error.reason
              : 'invalid_response';
          developer.log(
            'Sync hold (${infrastructure.lastHold}): $error',
            name: 'Kallah.Sync',
          );
          _businessHolds['control'] =
              infrastructure.lastHold ?? 'invalid_response';
          // Preserve pending records. A future authorized refresh or recovery
          // can resolve a policy denial, missing predecessor or contract change.
          continue;
        }
        if (active()) {
          developer.log(
            'Sync postponed (${error.runtimeType})',
            name: 'Kallah.Sync',
          );
          _pending.addAll(work);
          _retry = Timer(infrastructure.retryDelay(), () {
            _retry = null;
            request({});
          });
        }
        return;
      }
    }
  }

  void _startMediaSync() {
    final last = _lastMediaSync;
    if (_mediaCycle != null ||
        (last != null && DateTime.now().difference(last) < _mediaInterval)) {
      return;
    }
    _lastMediaSync = DateTime.now();
    _mediaCycle = Future<void>.sync(() async {
          try {
            await _system.checkAppUpdateNow();
          } catch (_) {}
          await _syncMedia();
          await VoiceModelStore(sessionLoader: _sessionProvider).pullLatestFromR2();
        })
        .catchError((Object error, StackTrace stack) {
          developer.log(
            'Media sync postponed',
            error: error,
            stackTrace: stack,
            name: 'Kallah.MediaSync',
          );
        })
        .whenComplete(() => _mediaCycle = null);
  }

  void pause() {
    _scheduleAndroidSync();
    _adminWake?.cancel();
    _adminWake = null;
    // While Android keeps the UI isolate alive, request a network-bound job
    // even without outgoing bills. The persisted job covers process death.
    if (!_disposed && Platform.isAndroid && androidBackgroundJobs &&
        _requests.channel != null) {
      _adminWake = Timer.periodic(const Duration(minutes: 1), (_) {
        if (!_active && !_disposed && _backgroundRun == null) {
          _scheduleAndroidSync();
        }
      });
    }
    _active = false;
    notifications?.pause();
    _generation++;
    _pending.clear();
    _clearBusinessRetries();
    _hourly?.cancel();
    _pagePoll?.cancel();
    _pagePoll = null;
    _retry?.cancel();
    _outboxWake?.cancel();
    _outboxWake = null;
    _wakeGeneration++;
    _recoveryPoll?.cancel();
    _network?.cancel();
    if (!_disposed) _system.pause();
  }

  Future<void> dispose() async {
    _disposed = true;
    MediaSyncService.instance.detachSessionProvider(_sessionProvider);
    pause();
    cancelBackgroundSync();
    await _backgroundRun;
    if (Platform.isAndroid && androidBackgroundJobs) {
      _backgroundChannel.setMethodCallHandler(null);
    }
    _system.dispose();
    if (_ownsInfrastructureTransport) {
      infrastructure.dispose();
    }
    syncHealth.dispose();
    await _subscription.cancel();
    await _cycle;
    await _mediaCycle;
    if (_ownsConnectivityClient) _connectivityClient.close();
    await notifications?.dispose();
  }
}
