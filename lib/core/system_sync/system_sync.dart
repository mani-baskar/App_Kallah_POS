import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../activation/secure_device_store.dart';
import '../common/app_data_provider.dart';
import '../database/app_database.dart';

// System-only: activation, effective modules/features, app update & license.
// Announcements, promotional alerts, orders and financial PUSH/PULL stay separate.
class SystemNotice {
  const SystemNotice({
    required this.id, required this.kind, required this.title,
    required this.message, required this.dismissPolicy,
    required this.condition,
  });
  final String id, kind, title, message, dismissPolicy;
  final Map<String, dynamic> condition;

  factory SystemNotice.fromJson(Map<String, dynamic> json) {
    final id = json['id'], kind = json['kind'];
    final title = json['title'], message = json['message'];
    final policy = json['dismiss_policy'], condition = json['condition'];
    if (id is! String || id.isEmpty || id.length > 160 ||
        kind is! String ||
        !const {'app_update', 'license_renewal', 'license_extended'}.contains(kind) ||
        title is! String || title.isEmpty || title.length > 120 ||
        message is! String || message.length > 400 ||
        (policy != 'once' && policy != 'repeat') || condition is! Map) {
      throw const FormatException('Invalid system notice');
    }
    return SystemNotice(
      id: id, kind: kind, title: title, message: message,
      dismissPolicy: policy as String,
      condition: Map<String, dynamic>.from(condition),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id, 'kind': kind, 'title': title, 'message': message,
    'dismiss_policy': dismissPolicy, 'condition': condition,
  };
}

class SystemSync {
  SystemSync({
    required this.database,
    required this.initialSession,
    required this.sessionProvider,
    required this.provider,
    required this.onState,
    required this.onCatalogChanged,
    required this.onSessionRejected,
    http.Client? client,
    SharedPreferencesAsync? preferences,
  }) : _client = client ?? http.Client(),
       _ownsClient = client == null,
       _prefs = preferences ?? SharedPreferencesAsync();

  final AppDatabase database;
  final ActivationSession initialSession;
  final Future<ActivationSession> Function() sessionProvider;
  final AppDataProvider provider;
  final void Function(bool loading, List<SystemNotice> notices) onState;
  final Future<void> Function() onCatalogChanged;
  final void Function() onSessionRejected;

  static const interval = Duration(hours: 1);
  static const _timeout = Duration(seconds: 8);
  static const _path = '/api/v1/devices/system-sync';

  final http.Client _client;
  final bool _ownsClient;
  final SharedPreferencesAsync _prefs;
  final Set<String> _dismissed = {};
  final Set<String> _repeatHidden = {};
  List<SystemNotice> _cached = [];
  Timer? _timer;
  bool _active = false, _disposed = false, _inFlight = false, _loaded = false;
  DateTime? _lastCheckedAt;
  String? _catalogRevision, _noticesRevision, _lastExpiry;
  String _installedVersion = '1.0.0';

  String get _key =>
      'kallah.system.v1.${initialSession.tenantUid}.${initialSession.branchUid}.${initialSession.deviceUid}';

  void start() {
    if (_active || _disposed) return;
    _active = true;
    _timer = Timer.periodic(interval, (_) => unawaited(syncNow()));
    unawaited(syncNow());
  }

  void pause() {
    _active = false;
    _timer?.cancel();
    _timer = null;
    _emit(false);
  }

  void resume() {
    if (_active || _disposed) return;
    _active = true;
    _timer = Timer.periodic(interval, (_) => unawaited(syncNow()));
    if (_lastCheckedAt == null ||
        DateTime.now().difference(_lastCheckedAt!) >= interval) {
      unawaited(syncNow());
    } else {
      _emit(false);
    }
  }

  Future<void> _loadCache() async {
    if (_loaded) return;
    _loaded = true;
    try {
      _catalogRevision = await _prefs.getString('$_key.catalog');
      _noticesRevision = await _prefs.getString('$_key.notices_rev');
      _lastExpiry = await _prefs.getString('$_key.expiry');
      _dismissed.addAll(await _prefs.getStringList('$_key.dismissed') ?? []);
      final raw = await _prefs.getString('$_key.notices');
      if (raw != null) {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          _cached = decoded.whereType<Map>().map((v) =>
              SystemNotice.fromJson(Map<String, dynamic>.from(v))).toList();
        }
      }
    } catch (error) {
      developer.log('Optional system cache unavailable: $error',
          name: 'Kallah.SystemSync');
      _catalogRevision = null;
      _noticesRevision = null;
      _cached = [];
    }
  }

  static List<int> _version(String input) {
    final parts = input.split('.');
    if (parts.length != 3 ||
        parts.any((part) => int.tryParse(part) == null)) {
      return const [0, 0, 0];
    }
    return parts.map(int.parse).toList();
  }

  static bool _older(String installed, String target) {
    final a = _version(installed), b = _version(target);
    for (var i = 0; i < 3; i++) {
      if (a[i] != b[i]) return a[i] < b[i];
    }
    return false;
  }

  bool _eligible(SystemNotice notice) {
    if (_dismissed.contains(notice.id) ||
        _repeatHidden.contains(notice.id)) return false;
    if (notice.kind == 'app_update') {
      final target = notice.condition['until_app_version'];
      return target is String && _older(_installedVersion, target);
    }
    if (notice.kind == 'license_renewal') {
      final expiry = DateTime.tryParse(
          notice.condition['license_expires_at']?.toString() ?? '');
      final latest = DateTime.tryParse(_lastExpiry ?? '');
      if (expiry == null || latest == null ||
          expiry.toUtc() != latest.toUtc()) return false;
      final left = expiry.toUtc().difference(DateTime.now().toUtc());
      return left > Duration.zero && left <= const Duration(days: 30);
    }
    return notice.kind == 'license_extended';
  }

  void _emit(bool loading) {
    if (!_disposed) onState(loading, List.unmodifiable(_cached.where(_eligible)));
  }

  Future<void> dismiss(SystemNotice notice) async {
    if (notice.dismissPolicy == 'once') {
      _dismissed.add(notice.id);
      try {
        await _prefs.setStringList('$_key.dismissed', _dismissed.toList());
      } catch (_) {
        // Save failure does not prevent closing the current banner.
      }
    } else {
      _repeatHidden.add(notice.id);
    }
    _emit(_inFlight);
  }

  Future<void> syncNow() async {
    if (!_active || _disposed || _inFlight) return;
    _inFlight = true;
    _lastCheckedAt = DateTime.now();
    _emit(true);
    try {
      await _loadCache();
      try {
        _installedVersion = (await PackageInfo.fromPlatform()).version;
      } catch (_) {
        // Version plugin failure must not block license/module checks.
      }
      _emit(true);
      final session = await sessionProvider();
      final token = session.accessToken;
      if (token == null || token.isEmpty ||
          session.deviceUid != initialSession.deviceUid ||
          session.branchUid != initialSession.branchUid ||
          session.tenantUid != initialSession.tenantUid) {
        throw StateError('System Sync identity mismatch');
      }
      final args = <String, String>{'app_version': _installedVersion};
      // The server catalog digest also covers this branch's device/user
      // roster. A missing local roster forces a complete re-fetch even when
      // the older catalog revision was previously cached.
      if (_catalogRevision != null &&
          await database.hasSystemCatalog() &&
          await database.hasSystemRoster()) {
        args['catalog_revision'] = _catalogRevision!;
      }
      if (_noticesRevision != null) {
        args['notices_revision'] = _noticesRevision!;
      }
      final endpoint = Uri.parse(const String.fromEnvironment(
          'KALLAH_API_BASE_URL', defaultValue: 'https://api.kallah.in'))
          .resolve(_path).replace(queryParameters: args);
      final reply = await _client.get(endpoint, headers: {
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
      }).timeout(_timeout);
      if (reply.statusCode == 401 || reply.statusCode == 403) {
        if (_active && !_disposed) onSessionRejected();
        return;
      }
      if (reply.statusCode < 200 || reply.statusCode >= 300) {
        throw StateError('System Sync HTTP ${reply.statusCode}');
      }
      final body = jsonDecode(reply.body);
      if (body is! Map || body['success'] != true || body['data'] is! Map) {
        throw const FormatException('Invalid system sync response');
      }
      final data = Map<String, dynamic>.from(body['data'] as Map);
      if (data['contract'] != 1 || data['activated'] != true ||
          data['tenant_id'].toString() != session.tenantUid ||
          data['branch_id'].toString() != session.branchUid ||
          data['device_id'].toString() != session.deviceUid) {
        throw StateError('System Sync scope mismatch');
      }
      if (!_active || _disposed) return;
      if (data['catalog_changed'] == true) {
        final modules = data['modules'], features = data['features'];
        final devices = data['branch_devices'], users = data['branch_users'];
        if (modules is! List || features is! List ||
            devices is! List || users is! List) {
          throw const FormatException('System catalog or branch roster missing');
        }
        // Both branch lists are committed together in one SQLite transaction,
        // scoped to the currently activated tenant/branch. No PUSH is emitted.
        await database.applySystemRoster(
          devices: devices.map((v) =>
              Map<String, dynamic>.from(v as Map)).toList(),
          users: users.map((v) =>
              Map<String, dynamic>.from(v as Map)).toList(),
        );
        // JSON is only a one-time metadata seed for new SQLite module rows;
        // it must never determine the activated device's menu.
        final assets = await provider.readModuleSeedMetadata();
        await database.applySystemCatalog(
          modules: modules.map((v) => Map<String, dynamic>.from(v as Map)).toList(),
          features: features.map((v) => Map<String, dynamic>.from(v as Map)).toList(),
          assetModules: assets,
        );
        await onCatalogChanged();
        _catalogRevision = data['catalog_revision'] as String;
        await _prefs.setString('$_key.catalog', _catalogRevision!);
      }
      // Plans/limits ride the existing hourly response. No business action
      // makes a separate API call. Old API responses can omit these fields.
      final rawPlan = data['plan'];
      final rawLimits = data['plan_limits'];
      if (rawPlan != null || rawLimits != null) {
        if ((rawPlan != null && rawPlan is! Map) ||
            (rawLimits != null && rawLimits is! Map)) {
          throw const FormatException('Invalid plan sync payload');
        }
        await database.applySystemPlan(
          plan: rawPlan == null ? null :
              Map<String, dynamic>.from(rawPlan as Map),
          limits: rawLimits == null ? null :
              Map<String, dynamic>.from(rawLimits as Map),
        );
      }
      if (data['notices_changed'] == true) {
        final rawNotices = data['notices'];
        if (rawNotices is! List || rawNotices.length > 60) {
          throw const FormatException('Invalid system notices snapshot');
        }
        final extensions = _cached
            .where((n) => n.kind == 'license_extended').toList();
        _cached = [
          ...extensions,
          ...rawNotices.map((v) =>
              SystemNotice.fromJson(Map<String, dynamic>.from(v as Map))),
        ];
        _noticesRevision = data['notices_revision'] as String;
        _repeatHidden.clear();
        await _prefs.setString('$_key.notices_rev', _noticesRevision!);
      }
      final expiryRaw = data['license_expires_at'];
      final current = expiryRaw is String
          ? DateTime.tryParse(expiryRaw)?.toUtc() : null;
      if (current == null) {
        throw const FormatException('System Sync license expiry missing');
      }
      final previous = DateTime.tryParse(_lastExpiry ?? '')?.toUtc();
      if (previous != null && current.isAfter(previous)) {
        _cached.removeWhere((n) => n.kind == 'license_extended');
        _cached.insert(0, SystemNotice(
          id: 'license-extended:${current.millisecondsSinceEpoch}',
          kind: 'license_extended',
          title: 'License Extended',
          message: 'Your KALLAH license has been renewed until '
              '${current.day}/${current.month}/${current.year}.',
          dismissPolicy: 'once',
          condition: {'license_expires_at': current.toIso8601String()},
        ));
      }
      // A repeat notice may return at the next successful hourly refresh,
      // even when its server revision remains unchanged.
      _repeatHidden.clear();
      _lastExpiry = current.toIso8601String();
      await _prefs.setString('$_key.expiry', _lastExpiry!);
      await _prefs.setString('$_key.notices',
          jsonEncode(_cached.map((n) => n.toJson()).toList()));
      _emit(true);
    } catch (error) {
      developer.log('System Sync skipped: $error',
          name: 'Kallah.SystemSync');
      // Offline, missing endpoint and optional notices never block billing.
    } finally {
      _inFlight = false;
      _emit(false);
    }
  }

  void dispose() {
    _disposed = true;
    _active = false;
    _timer?.cancel();
    if (_ownsClient) _client.close();
  }
}

// 3px theme-colored moving line only during an actual System Sync check.
class SystemSyncLoadingLine extends StatefulWidget {
  const SystemSyncLoadingLine({super.key, required this.active});
  final bool active;
  @override
  State<SystemSyncLoadingLine> createState() => _SystemSyncLoadingLineState();
}

class _SystemSyncLoadingLineState extends State<SystemSyncLoadingLine>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1000),
    );
    if (widget.active) _controller.repeat(reverse: true);
  }
  @override
  void didUpdateWidget(SystemSyncLoadingLine oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) {
      _controller.repeat(reverse: true);
    } else if (!widget.active && oldWidget.active) {
      _controller.stop();
    }
  }
  @override
  Widget build(BuildContext context) {
    if (!widget.active) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: 3,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) => Align(
          alignment: Alignment(-1 + 2 * _controller.value, 0),
          child: FractionallySizedBox(
            widthFactor: 0.42,
            child: DecoratedBox(
              decoration: BoxDecoration(gradient: LinearGradient(colors: [
                scheme.primary.withValues(alpha: 0),
                scheme.primary,
                scheme.secondary,
                scheme.primary.withValues(alpha: 0),
              ])),
            ),
          ),
        ),
      ),
    );
  }
  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}

// Visible between the common native header and each page's own content.
class SystemNoticeBar extends StatelessWidget {
  const SystemNoticeBar({
    super.key, required this.notices, required this.onDismiss,
  });
  final List<SystemNotice> notices;
  final void Function(SystemNotice) onDismiss;
  @override
  Widget build(BuildContext context) {
    if (notices.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: 70,
      child: PageView.builder(
        itemCount: notices.length,
        itemBuilder: (context, index) {
          final notice = notices[index];
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: scheme.primaryContainer.withValues(alpha: 0.50),
                borderRadius: BorderRadius.circular(9),
                border: Border.all(
                    color: scheme.primary.withValues(alpha: 0.20)),
              ),
              child: Row(children: [
                const SizedBox(width: 10),
                Icon(Icons.notifications_active_outlined,
                    size: 20, color: scheme.primary),
                const SizedBox(width: 9),
                Expanded(child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(notice.title, maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: scheme.onSurface)),
                    Text(notice.message, maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11,
                            color: scheme.onSurface)),
                    if (notices.length > 1)
                      Text('${index + 1} / ${notices.length} · Swipe',
                          style: TextStyle(
                              fontSize: 9, color: scheme.primary)),
                  ],
                )),
                IconButton(
                  key: ValueKey('system-notice-dismiss-${notice.id}'),
                  tooltip: 'Close notice',
                  icon: Icon(Icons.close, size: 17, color: scheme.onSurface),
                  onPressed: () => onDismiss(notice),
                ),
              ]),
            ),
          );
        },
      ),
    );
  }
}
