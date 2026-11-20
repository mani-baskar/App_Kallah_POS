import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_ffi/sqflite_ffi.dart' show sqfliteDatabaseFactoryFfi;

import 'activation/Page.dart';
import 'Secret Page/secret_page.dart';
import 'Secret Page/secret_db_service.dart';
import 'activation/activation_service.dart';
import 'activation/secure_device_store.dart';
import 'core/common/app_data_provider.dart';
import 'core/common/sync_engine.dart';
import 'core/system_sync/system_sync.dart';
import 'core/database/app_database.dart';
import 'core/database/database_tables.dart';
import 'features/home/dashboard_page.dart';

// இந்தப் பக்கத்தில் UI / navigation மட்டுமே உள்ளது.
// Module JSON-ஐ SQLite-ல் inject செய்யவோ, business tables உருவாக்கவோ மாட்டோம்.
const _logo = 'assets/Kallah Logo.png';
const _groups = <String>[
  'YOUR SHOP',
  'DAILY OPERATIONS',
  'PEOPLE & PARTNERS',
  'BUSINESS MANAGEMENT',
];
const _defaultShortcuts = <String>['dashboard', 'inventory', 'sales', 'people'];

enum _ThemePreset {
  coral,
  sunrise,
  ocean,
  orchid,
  midnightGold,
  mochaLatte,
  silverMist,
  sakuraRose,
}

extension _PresetInfo on _ThemePreset {
  String get title => switch (this) {
    _ThemePreset.coral => 'Coral Red',
    _ThemePreset.sunrise => 'Sunrise Orange',
    _ThemePreset.ocean => 'Ocean Blue',
    _ThemePreset.orchid => 'Royal Purple',
    _ThemePreset.midnightGold => 'Midnight Gold',
    _ThemePreset.mochaLatte => 'Mocha Latte',
    _ThemePreset.silverMist => 'Silver Mist',
    _ThemePreset.sakuraRose => 'Sakura Rose',
  };

  String get description => switch (this) {
    _ThemePreset.coral => 'Clean white · red highlights',
    _ThemePreset.sunrise => 'Soft cream · warm orange',
    _ThemePreset.ocean => 'Bright white · deep blue',
    _ThemePreset.orchid => 'Pearl white · purple',
    _ThemePreset.midnightGold => 'Dark · charcoal black · champagne gold',
    _ThemePreset.mochaLatte => 'Light · warm cream · coffee brown',
    _ThemePreset.silverMist => 'Light · pearl grey · slate blue',
    _ThemePreset.sakuraRose => 'Light · blush pink · dusty rose',
  };

  // நிறங்களை வேறு screen-களில் hardcode செய்யாமல் ஒரே இடத்தில் வைத்துள்ளோம்.
  _Colors get palette => switch (this) {
    _ThemePreset.coral => const _Colors(
      primary: Color(0xFFD83731),
      secondary: Color(0xFFF58A32),
      ink: Color(0xFF292125),
      muted: Color(0xFF75696B),
      background: Color(0xFFFFFAF8),
      sidebar: Color(0xFFFFF7F3),
      selected: Color(0xFFFFECE7),
      card: null,
      onPrimary: Colors.white,
      brightness: Brightness.light,
    ),
    _ThemePreset.sunrise => const _Colors(
      primary: Color(0xFFC45113),
      secondary: Color(0xFFE08B18),
      ink: Color(0xFF302318),
      muted: Color(0xFF746457),
      background: Color(0xFFFFFBF4),
      sidebar: Color(0xFFFFF4E5),
      selected: Color(0xFFFFEED6),
      card: null,
      onPrimary: Colors.white,
      brightness: Brightness.light,
    ),
    _ThemePreset.ocean => const _Colors(
      primary: Color(0xFF225DBC),
      secondary: Color(0xFF0684AF),
      ink: Color(0xFF192941),
      muted: Color(0xFF657284),
      background: Color(0xFFF9FBFF),
      sidebar: Color(0xFFF0F5FD),
      selected: Color(0xFFE7F0FF),
      card: null,
      onPrimary: Colors.white,
      brightness: Brightness.light,
    ),
    _ThemePreset.orchid => const _Colors(
      primary: Color(0xFF7938B1),
      secondary: Color(0xFFB24981),
      ink: Color(0xFF30253C),
      muted: Color(0xFF75687D),
      background: Color(0xFFFDFAFF),
      sidebar: Color(0xFFF8F2FE),
      selected: Color(0xFFF4EAFC),
      card: null,
      onPrimary: Colors.white,
      brightness: Brightness.light,
    ),
    _ThemePreset.midnightGold => const _Colors(
      primary: Color(0xFF8F6F34),
      secondary: Color(0xFF80602B),
      ink: Color(0xFFF4EFE5),
      muted: Color(0xFFB7AD9D),
      background: Color(0xFF171614),
      sidebar: Color(0xFF211F1A),
      selected: Color(0xFF3A3020),
      card: Color(0xFF2B2822),
      onPrimary: Colors.white,
      brightness: Brightness.dark,
    ),
    _ThemePreset.mochaLatte => const _Colors(
      primary: Color(0xFF76533A),
      secondary: Color(0xFF8D6748),
      ink: Color(0xFF34271F),
      muted: Color(0xFF78685D),
      background: Color(0xFFFBF6EF),
      sidebar: Color(0xFFF3EBDD),
      selected: Color(0xFFEADBC8),
      card: Color(0xFFFFFCF8),
      onPrimary: Colors.white,
      brightness: Brightness.light,
    ),
    _ThemePreset.silverMist => const _Colors(
      primary: Color(0xFF536D86),
      secondary: Color(0xFF405B73),
      ink: Color(0xFF293744),
      muted: Color(0xFF687987),
      background: Color(0xFFF4F6F8),
      sidebar: Color(0xFFE9EEF2),
      selected: Color(0xFFDCE5ED),
      card: Colors.white,
      onPrimary: Colors.white,
      brightness: Brightness.light,
    ),
    _ThemePreset.sakuraRose => const _Colors(
      primary: Color(0xFFB05272),
      secondary: Color(0xFF93405F),
      ink: Color(0xFF3E2932),
      muted: Color(0xFF826D76),
      background: Color(0xFFFFF6F8),
      sidebar: Color(0xFFFCECEF),
      selected: Color(0xFFF5DCE4),
      card: Color(0xFFFFFCFD),
      onPrimary: Colors.white,
      brightness: Brightness.light,
    ),
  };
}

class _Colors {
  const _Colors({
    required this.primary,
    required this.secondary,
    required this.ink,
    required this.muted,
    required this.background,
    required this.sidebar,
    required this.selected,
    this.card,
    required this.onPrimary,
    required this.brightness,
  });

  final Color primary;
  final Color secondary;
  final Color ink;
  final Color muted;
  final Color background;
  final Color sidebar;
  final Color selected;
  final Color? card;
  final Color onPrimary;
  final Brightness brightness;
}

ThemeData _buildTheme(_ThemePreset preset) {
  final p = preset.palette;
  final scheme = ColorScheme.fromSeed(
    seedColor: p.primary,
    brightness: p.brightness,
    primary: p.primary,
    onPrimary: p.onPrimary,
    secondary: p.secondary,
    surface: p.background,
    onSurface: preset.index >= 4 ? p.ink : null,
    onSurfaceVariant: preset.index >= 4 ? p.muted : null,
    surfaceContainerLowest: p.card,
    surfaceContainerLow: p.card,
    surfaceContainer: p.card,
    surfaceContainerHigh: p.card,
    surfaceContainerHighest: p.card,
    outline: preset.index >= 4 ? p.muted.withValues(alpha: 0.35) : null,
  );
  return ThemeData(
    useMaterial3: true,
    brightness: p.brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: p.background,
    cardColor: p.card,
    appBarTheme: AppBarTheme(
      backgroundColor: p.background,
      foregroundColor: p.ink,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
    ),
    drawerTheme: DrawerThemeData(backgroundColor: p.sidebar),
    textTheme: (p.brightness == Brightness.dark
        ? Typography.material2021().white
        : Typography.material2021().black).apply(
      bodyColor: p.ink,
      displayColor: p.ink,
    ),
  );
}

// ஒவ்வொரு JSON file-லும் இதே பெயர்கள் இருக்க வேண்டும்.
// status=disable என்ற module drawer, bottom bar இரண்டிலும் தெரியாது.
class _Module {
  const _Module({
    required this.id,
    required this.title,
    required this.group,
    required this.icon,
    required this.order,
    required this.enabled,
  });

  final String id;
  final String title;
  final String group;
  final IconData icon;
  final int order;
  final bool enabled;

  factory _Module.fromJson(Map<String, dynamic> data, String file) {
    final id = data['id'];
    final title = data['title'];
    final group = data['group'];
    final order = data['order'];
    final status = data['status'];
    final icon = data['icon'];
    if (id is! String ||
        id.isEmpty ||
        title is! String ||
        title.isEmpty ||
        group is! String ||
        !_groups.contains(group) ||
        order is! int ||
        icon is! String ||
        (status != 'enable' && status != 'disable')) {
      throw FormatException('Module JSON தவறு: $file');
    }
    return _Module(
      id: id,
      title: title,
      group: group,
      icon: _iconFor(icon),
      order: order,
      enabled: status == 'enable',
    );
  }
}

IconData _iconFor(String name) => switch (name) {
  'space_dashboard' => Icons.space_dashboard_outlined,
  'inventory' => Icons.inventory_2_outlined,
  'point_of_sale' => Icons.point_of_sale_outlined,
  'restaurant' => Icons.restaurant_menu_outlined,
  'shopping_bag' => Icons.shopping_bag_outlined,
  'assignment_return' => Icons.assignment_return_outlined,
  'account_balance_wallet' => Icons.account_balance_wallet_outlined,
  'receipt_long' => Icons.receipt_long_outlined,
  'groups' => Icons.groups_outlined,
  'local_shipping' => Icons.local_shipping_outlined,
  'badge' => Icons.badge_outlined,
  'storefront' => Icons.storefront_outlined,
  'handyman' => Icons.handyman_outlined,
  'admin_panel_settings' => Icons.admin_panel_settings_outlined,
  'bar_chart' => Icons.bar_chart_outlined,
  _ => Icons.widgets_outlined,
};

// Module data-வை common provider-லிருந்து பெற்று UI metadata-ஆக மாற்றுகிறோம்.
// Asset discovery, JSON decoding இரண்டும் core/common/json_loader.dart-ல்.
Future<List<_Module>> _readModuleAssets(AppDataProvider provider) async {
  final loaded = await provider.read('modules');
  if (loaded is! List<Map<String, dynamic>>) {
    throw const FormatException('Modules data must be a list of JSON objects');
  }
  final modules = <_Module>[];
  final seen = <String>{};
  for (final data in loaded) {
    final module = _Module.fromJson(data, 'modules');
    if (!seen.add(module.id)) {
      throw FormatException('Duplicate module id: ${module.id}');
    }
    modules.add(module);
  }
  modules.sort((a, b) => a.order.compareTo(b.order));
  return modules;
}

class KallahApp extends StatefulWidget {
  const KallahApp({super.key})
      : _skipActivation = false,
        authenticatePrivacy = null,
        onSecretAccessTriggered = null;

  // Existing UI regression tests intentionally bypass the production activation gate.
  @visibleForTesting
  const KallahApp.testing({
    super.key,
    this.authenticatePrivacy,
    this.onSecretAccessTriggered,
  }) : _skipActivation = true;

  final bool _skipActivation;
  @visibleForTesting
  final Future<bool> Function()? authenticatePrivacy;
  @visibleForTesting
  final VoidCallback? onSecretAccessTriggered;

  @override
  State<KallahApp> createState() => _KallahAppState();
}

class _KallahAppState extends State<KallahApp> with WidgetsBindingObserver {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  DateTime? _lastBackPressedAt;
  final _navigatorKey = GlobalKey<NavigatorState>();
  final AppDataProvider _provider = AppDataProvider.shared;
  final ActivationService _activationService = ActivationService();
  final LocalAuthentication _localAuthentication = LocalAuthentication();
  Timer? _dashboardPrivacyIdleTimer;
  bool _dashboardPrivacyUnlocked = false;
  bool _dashboardPrivacyAuthenticating = false;
  ActivationSession? _activationSession;
  AppDatabase? _database;
  SyncEngine? _syncEngine;
  SystemSync? _systemSync;
  bool _systemSyncLoading = false;
  List<SystemNotice> _systemNotices = [];
  Timer? _activationExpiryTimer;
  Timer? _secretAccessTapResetTimer;
  int _secretAccessTapCount = 0;
  bool _requestingSecretAccess = false;
  bool _checkingActivation = true;
  String? _activationError;
  List<_Module> _modules = <_Module>[];
  List<String> _shortcuts = List<String>.of(_defaultShortcuts);
  _ThemePreset _theme = _ThemePreset.coral;
  String _businessName = 'Your business';
  String _appVersion = 'Unavailable';
  String _selectedId = 'dashboard';
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_loadAppVersion());
    if (widget._skipActivation) {
      _checkingActivation = false;
      _initialize();
    } else {
      _restoreActivation();
    }
  }

  Future<void> _loadAppVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (mounted) {
        setState(() => _appVersion = info.version.replaceFirst(RegExp(r'\.0
      }
    } catch (_) {
      // Package information can be absent from widget tests.
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // A background/lock transition while already unlocked must hide values at once.
    // During the OS authentication prompt the dashboard is still locked; local_auth
    // returns failure when that prompt is interrupted by backgrounding.
    if (state != AppLifecycleState.resumed && !_dashboardPrivacyAuthenticating) {
      _lockDashboardPrivacy();
    }
    if (state == AppLifecycleState.resumed) {
      _syncEngine?.start();
      _systemSync?.resume();
    } else {
      _syncEngine?.stop();
      _systemSync?.pause();
    }
    if (state == AppLifecycleState.resumed &&
        !widget._skipActivation &&
        _activationSession != null) {
      unawaited(_checkActivationExpiry());
    }
  }

  void _lockDashboardPrivacy() {
    _dashboardPrivacyIdleTimer?.cancel();
    _dashboardPrivacyIdleTimer = null;
    if (_dashboardPrivacyUnlocked && mounted) {
      setState(() => _dashboardPrivacyUnlocked = false);
    }
  }

  void _recordDashboardActivity() {
    if (!_dashboardPrivacyUnlocked || _selectedId != 'dashboard') return;
    _dashboardPrivacyIdleTimer?.cancel();
    _dashboardPrivacyIdleTimer = Timer(
      const Duration(seconds: 30),
      _lockDashboardPrivacy,
    );
  }

  Future<void> _toggleDashboardPrivacy() async {
    if (_dashboardPrivacyUnlocked) {
      _lockDashboardPrivacy();
      return;
    }
    if (_dashboardPrivacyAuthenticating) return;

    setState(() => _dashboardPrivacyAuthenticating = true);
    var authenticated = false;
    try {
      final testAuthentication = widget.authenticatePrivacy;
      authenticated = testAuthentication != null
          ? await testAuthentication()
          : await _localAuthentication.authenticate(
              localizedReason:
                  'Authenticate to view dashboard financial details',
              // Android uses biometrics first and allows the device credential
              // (PIN, pattern or password) as its system-managed fallback.
              biometricOnly: false,
              // An interrupted prompt must fail closed instead of retrying later.
              persistAcrossBackgrounding: false,
            );
    } catch (_) {
      authenticated = false;
    }

    if (!mounted) return;
    setState(() {
      _dashboardPrivacyAuthenticating = false;
      _dashboardPrivacyUnlocked =
          authenticated && _selectedId == 'dashboard';
    });
    if (_dashboardPrivacyUnlocked) _recordDashboardActivity();
  }

  Future<AppDatabase> _openEncryptedDatabase(ActivationSession session) async {
    final supportDirectory = await getApplicationSupportDirectory();
    final database = AppDatabase(
      databaseFactory: sqfliteDatabaseFactoryFfi,
      databasePath: path.join(
        supportDirectory.path,
        DatabaseTables.suggestedFileName,
      ),
      databaseKey: session.databaseKey,
      deviceId: int.tryParse(session.deviceUid ?? ''),
      branchUid: session.branchUid,
      tenantUid: session.tenantUid,
    );
    await database.open();
    return database;
  }

  // Called after the authenticated hosting status response, before Home/sync.
  // Fresh online status inserts/updates the real branch row. Offline reopen
  // checks the previous encrypted row without modifying it.
  Future<void> _ensureHostedBranch(
    AppDatabase database,
    ActivationSession session,
  ) async {
    final hosted = _activationService.verifiedBranchDetails;
    if (hosted != null) {
      await database.upsertHostedBranch(
        hostedTenantUid: hosted.tenantUid,
        hostedBranchUid: hosted.branchUid,
        hostedBranchCode: hosted.branchCode,
        hostedBranchName: hosted.name,
        hostedBusinessType: hosted.businessType,
      );
      return;
    }
    final tenantUid = session.tenantUid;
    final branchUid = session.branchUid;
    if (tenantUid == null || branchUid == null) {
      throw StateError('Offline branch identity இல்லை.');
    }
    await database.requireHostedBranch(
      hostedTenantUid: tenantUid,
      hostedBranchUid: branchUid,
    );
  }

  void _startSyncWorker(AppDatabase database) {
    _syncEngine?.dispose();
    final engine = SyncEngine(
      database: database,
      sessionProvider: _activationService.sessionForSync,
    );
    _syncEngine = engine;
    engine.start();
  }

  void _stopSyncWorker() {
    _syncEngine?.dispose();
    _syncEngine = null;
  }

Future<void> _reloadSystemModules() async {
    final loaded = await _readModuleAssets(_provider);
    if (!mounted) return;
    setState(() {
      _modules = loaded;
      if (_selectedId != 'people' &&
          !_enabledModules.any((m) => m.id == _selectedId)) {
        _selectedId = _enabledModules.any((m) => m.id == 'dashboard')
            ? 'dashboard'
            : (_enabledModules.isEmpty ? '' : _enabledModules.first.id);
      }
    });
  }

  void _startSystemSync(AppDatabase database, ActivationSession session) {
    _systemSync?.dispose();
    _provider.bindDatabase(database);
    final worker = SystemSync(
      database: database,
      initialSession: session,
      sessionProvider: _activationService.sessionForSync,
      provider: _provider,
      onState: (loading, notices) {
        if (!mounted) return;
        setState(() {
          _systemSyncLoading = loading;
          _systemNotices = notices;
        });
      },
      onCatalogChanged: _reloadSystemModules,
      onSessionRejected: () {
        if (mounted) unawaited(_checkActivationExpiry());
      },
    );
    _systemSync = worker;
    worker.start();
  }

  void _stopSystemSync() {
    _systemSync?.dispose();
    _systemSync = null;
    _provider.bindDatabase(null);
    _systemSyncLoading = false;
    _systemNotices = [];
  }

  Future<void> _restoreActivation() async {
    AppDatabase? database;
    try {
      final storedSession = await _activationService.restoreSession();
      ActivationSession? session;
      if (storedSession != null) {
        session = await _activationService.validateDeviceSession(storedSession);
        database = await _openEncryptedDatabase(session);
        await _ensureHostedBranch(database, session);
        await _activationService.persistSession(session);
      }
      if (!mounted) {
        await database?.close();
        return;
      }
      setState(() {
        _activationSession = session;
        _database = database;
        _checkingActivation = false;
        _activationError = null;
      });
      if (session != null && database != null) {
        _startSyncWorker(database);
        _startSystemSync(database, session);
        _scheduleActivationExpiryCheck();
        _initialize();
      }
    } catch (error) {
      await database?.close();
      if (!mounted) return;
      setState(() {
        _checkingActivation = false;
        _activationError = error.toString();
      });
    }
  }

  Future<void> _completeActivation(ActivationSession session) async {
    // Activation success-க்கு பிறகு current device/license status-ஐ hosting-ல் உறுதி செய்.
    // Fresh activation session-ஐ பழைய stored (revoked/expired) session override செய்யக் கூடாது.
    final verifiedSession = await _activationService.validateDeviceSession(
      session,
      preferStoredSession: false,
    );
    final database = await _openEncryptedDatabase(verifiedSession);
    try {
      await _ensureHostedBranch(database, verifiedSession);
      // Existing SQLCipher key-ஐ மாற்றாமல் verified session-ஐ மட்டும் சேமி.
      await _activationService.persistSession(verifiedSession);
    } catch (_) {
      await database.close();
      rethrow;
    }
    if (!mounted) {
      await database.close();
      return;
    }
    setState(() {
      _activationSession = verifiedSession;
      _database = database;
      _checkingActivation = false;
      _activationError = null;
      _loading = true;
      _error = null;
    });
    _startSyncWorker(database);
    _startSystemSync(database, verifiedSession);
    _scheduleActivationExpiryCheck();
    _initialize();
  }

  bool _activationCheckInProgress = false;

  void _scheduleActivationExpiryCheck() {
    _activationExpiryTimer?.cancel();
    _activationExpiryTimer = Timer.periodic(
      const Duration(minutes: 10),
      (_) => _checkActivationExpiry(),
    );
  }

  Future<void> _checkActivationExpiry() async {
    if (_activationCheckInProgress) return;
    final session = _activationSession;
    if (session == null) return;

    _activationCheckInProgress = true;
    try {
      final verified =
          await _activationService.validateDeviceSession(session);
      final database = _database;
      if (database == null) {
        throw StateError('Encrypted database is not open');
      }
      await _ensureHostedBranch(database, verified);
      await _activationService.persistSession(verified);
      if (!mounted) return;
      setState(() => _activationSession = verified);
    } catch (error) {
      _activationExpiryTimer?.cancel();
      _stopSyncWorker();
      _stopSystemSync();
      final database = _database;
      _database = null;
      await database?.close();
      if (!mounted) return;
      setState(() {
        _activationSession = null;
        _activationError = error.toString();
        _checkingActivation = false;
        _loading = true;
      });
    } finally {
      _activationCheckInProgress = false;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _dashboardPrivacyIdleTimer?.cancel();
    _activationExpiryTimer?.cancel();
    _secretAccessTapResetTimer?.cancel();
    _stopSyncWorker();
    _stopSystemSync();
    _database?.close();
    _activationService.dispose();
    super.dispose();
  }

  // Module status assets-லிருந்து; theme மற்றும் icon order device preferences-லிருந்து.
  Future<void> _initialize() async {
    try {
      final modules = await _readModuleAssets(_provider);
      final business = await _provider.read('business');
      final name = business is Map ? business['name'] : null;
      if (name is! String || name.trim().isEmpty) {
        throw const FormatException('business.json-ல் name தேவை');
      }

      String? storedTheme;
      List<String>? storedShortcuts;
      try {
        final savedTheme = await _provider.read('ui.theme');
        final savedShortcuts = await _provider.read('ui.shortcuts');
        if (savedTheme is String) storedTheme = savedTheme;
        if (savedShortcuts is List<String>) storedShortcuts = savedShortcuts;
      } catch (_) {
        // Preferences-ஐ படிக்க முடியாவிட்டாலும் app navigation ஓடட்டும்.
      }

      final preset = _ThemePreset.values.where(
        (value) => value.name == storedTheme,
      );
      var shortcuts = List<String>.of(_defaultShortcuts);
      if (storedShortcuts != null &&
          storedShortcuts.length >= 2 &&
          storedShortcuts.length <= 5 &&
          storedShortcuts.toSet().length == storedShortcuts.length &&
          storedShortcuts.every(
            (id) => id == 'people' || modules.any((m) => m.id == id),
          )) {
        shortcuts = List<String>.of(storedShortcuts);
      }

      if (!mounted) return;
      setState(() {
        _modules = modules;
        _theme = preset.isEmpty ? _ThemePreset.coral : preset.first;
        _shortcuts = shortcuts;
        _businessName = name.trim();
        _selectedId = _enabledModules.any((m) => m.id == 'dashboard')
            ? 'dashboard'
            : (_enabledModules.isEmpty ? '' : _enabledModules.first.id);
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  List<_Module> get _enabledModules =>
      _modules.where((m) => m.enabled).toList(growable: false);

  _Module? _module(String id) {
    for (final module in _enabledModules) {
      if (module.id == id) return module;
    }
    return null;
  }

  bool get _peopleEnabled => _enabledModules.any((m) =>
      const {'customers', 'suppliers', 'employees'}.contains(m.id));

  // Disabled shortcuts-ஐ database-ல் நீக்காமல் UI-ல் மட்டும் skip செய்கிறோம்.
  bool _visibleShortcut(String id) =>
      id == 'people' ? _peopleEnabled : _module(id) != null;

  String _shortcutTitle(String id) => switch (id) {
    'dashboard' => 'Home',
    'inventory' => 'Stock',
    'sales' => 'Sales',
    'people' => 'People',
    _ => _module(id)?.title ?? id,
  };

  IconData _shortcutIcon(String id) => switch (id) {
    'dashboard' => Icons.home_outlined,
    'inventory' => Icons.inventory_2_outlined,
    'sales' => Icons.point_of_sale_outlined,
    'people' => Icons.groups_outlined,
    _ => _module(id)?.icon ?? Icons.widgets_outlined,
  };

  void _navigate(String id) {
    if (id != 'people' && _module(id) == null) return;
    if (id == 'people' && !_peopleEnabled) return;
    if (id != 'dashboard') _lockDashboardPrivacy();
    _lastBackPressedAt = null;
    setState(() => _selectedId = id);
  }

  Future<bool> _chooseTheme(_ThemePreset next) async {
    setState(() => _theme = next);
    try {
      await _provider.write('ui.theme', data: next.name);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> _saveShortcuts(List<String> next) async {
    final allowed = <String>{
      for (final module in _enabledModules) module.id,
      if (_peopleEnabled) 'people',
    };
    if (next.length < 2 ||
        next.length > 5 ||
        next.toSet().length != next.length ||
        !next.every(allowed.contains)) {
      return false;
    }
    try {
      await _provider.write('ui.shortcuts', data: next);
      if (!mounted) return true;
      setState(() => _shortcuts = List<String>.of(next));
      return true;
    } catch (_) {
      return false;
    }
  }

  // More -> Layout -> icon rearrange. More icon-ஐ move/remove செய்ய முடியாது.
  Future<void> _openIconArrangement() async {
    final options = <String>[
      for (final module in _enabledModules) module.id,
      if (_peopleEnabled) 'people',
    ];
    await _navigatorKey.currentState!.push<void>(
      MaterialPageRoute(
        builder: (_) => _IconArrangePage(
          businessName: _businessName,
          current: _shortcuts.where(_visibleShortcut).toList(),
          options: options,
          titleFor: _shortcutTitle,
          iconFor: _shortcutIcon,
          onSave: _saveShortcuts,
        ),
      ),
    );
  }

  Future<void> _openLayout() async {
    await _navigatorKey.currentState!.push<void>(
      MaterialPageRoute(
        builder: (_) => _LayoutPage(
          businessName: _businessName,
          initialTheme: _theme,
          onChooseTheme: _chooseTheme,
          onRearrange: _openIconArrangement,
        ),
      ),
    );
  }

  void _showInfo(String title, String message) {
    showDialog<void>(
      context: _navigatorKey.currentContext!,
      builder: (dialog) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  // More drawer-ல் KALLAH POS lockup-ஐ 4 seconds-க்குள் 10 முறை tap
  // செய்தால் மட்டுமே hosting API-க்கு Secret Access request அனுப்பப்படும்.
  void _recordSecretAccessTap() {
    if (_requestingSecretAccess) return;

    _secretAccessTapCount++;
    _secretAccessTapResetTimer?.cancel();
    _secretAccessTapResetTimer = Timer(const Duration(seconds: 4), () {
      _secretAccessTapCount = 0;
    });

    if (_secretAccessTapCount < 10) return;
    _secretAccessTapCount = 0;
    _secretAccessTapResetTimer?.cancel();

    final testHook = widget.onSecretAccessTriggered;
    if (testHook != null) {
      testHook();
      return;
    }
    unawaited(_requestSecretAccess());
  }

  Future<void> _requestSecretAccess() async {
    if (_requestingSecretAccess) return;
    if (_activationSession == null) {
      _showInfo(
        'Secret access unavailable',
        'இந்த POS device activate செய்யப்பட்ட பிறகே Secret Access request செய்ய முடியும்.',
      );
      return;
    }

    setState(() => _requestingSecretAccess = true);
    try {
      final challenge = await _activationService.requestSecretAccess();
      if (!mounted) return;

      _scaffoldKey.currentState?.closeDrawer();
      await Future<void>.delayed(const Duration(milliseconds: 260));
      if (!mounted) return;

      final activeDatabase = _database;
      if (activeDatabase == null) {
        throw StateError('Activated SQLCipher database is unavailable.');
      }
      var consoleActive = false;
      await _navigatorKey.currentState!.push<void>(
        MaterialPageRoute<void>(
          builder: (_) => SecretAccessPage(
            challenge: challenge,
            onVerify: (code) => _activationService.verifySecretAccess(
              requestId: challenge.requestId,
              code: code,
            ),
            openVerifiedConsole: () async {
              if (!mounted || _activationSession == null ||
                  !identical(_database, activeDatabase)) {
                throw StateError('POS activation expired. Access denied.');
              }
              // Reuse the exact activation-bound SQLCipher connection.
              await activeDatabase.open();
              if (!mounted || _activationSession == null ||
                  !identical(_database, activeDatabase)) {
                throw StateError('Device session expired. Access denied.');
              }
              consoleActive = true;
              return SecretDbService(
                activeDatabase,
                isActive: () => consoleActive && mounted &&
                    _activationSession != null &&
                    identical(_database, activeDatabase),
              );
            },
            onConsoleExit: () {
              consoleActive = false;
              if (!mounted) return;
              _lockDashboardPrivacy();
              setState(() => _selectedId = 'dashboard');
            },
          ),
        ),
      );
    } catch (error) {
      if (mounted) {
        _showInfo('Secret access unavailable', error.toString());
      }
    } finally {
      if (mounted) setState(() => _requestingSecretAccess = false);
    }
  }

  // Android Back: Drawer திறந்திருந்தால் முதலில் அதை மட்டும் மூடுகிறோம்.
  // Main screen-ல் 2 seconds-க்குள் இரண்டு முறை Back அழுத்தினால் app close.
  // Layout / Icon rearrange போன்ற subpages-ல் Back வழக்கம்போல் previous page.
  void _handleRootBack() {
    if (_scaffoldKey.currentState?.isDrawerOpen ?? false) {
      _scaffoldKey.currentState?.closeDrawer();
      _lastBackPressedAt = null;
      return;
    }

    final now = DateTime.now();
    final previous = _lastBackPressedAt;
    final scaffoldContext = _scaffoldKey.currentContext;
    if (scaffoldContext == null) return;

    final messenger = ScaffoldMessenger.maybeOf(scaffoldContext);
    if (previous != null &&
        now.difference(previous) < const Duration(seconds: 2)) {
      _lastBackPressedAt = null;
      messenger?.hideCurrentSnackBar();
      if (!kIsWeb && Platform.isWindows) {
        exit(0);
      } else if (!kIsWeb && Platform.isAndroid) {
        SystemNavigator.pop();
      }
      return;
    }

    _lastBackPressedAt = now;
    messenger?.hideCurrentSnackBar();
    messenger?.showSnackBar(
      const SnackBar(
        content: Text('Press back again to exit'),
        duration: Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _exitApp() async {
    final confirm = await showDialog<bool>(
      context: _navigatorKey.currentContext!,
      builder: (dialog) => AlertDialog(
        title: const Text('Exit KALLAH?'),
        content: const Text('Do you want to close the application?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialog).pop(true),
            child: const Text('Exit'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    if (!kIsWeb && Platform.isWindows) {
      exit(0);
    }
    await SystemNavigator.pop();
  }

  Widget _brand({double size = 33}) => ClipRRect(
    borderRadius: BorderRadius.circular(size / 4),
    child: Image.asset(
      _logo,
      width: size,
      height: size,
      fit: BoxFit.contain,
      errorBuilder: (_, _, _) => Icon(
        Icons.currency_rupee,
        size: size,
        color: _theme.palette.primary,
      ),
    ),
  );


  // One shared action tile keeps the fixed drawer footer easy to maintain.
  Widget _drawerAction({
    required String keyName,
    required IconData icon,
    required String title,
    required VoidCallback onTap,
  }) {
    final p = _theme.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Material(
        color: (p.card ?? Colors.white).withValues(alpha: 0.70),
        borderRadius: BorderRadius.circular(15),
        child: InkWell(
          key: ValueKey(keyName),
          borderRadius: BorderRadius.circular(15),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: p.primary.withValues(alpha: 0.11),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, size: 22, color: p.primary),
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      color: p.ink,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: p.primary, size: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _menu({required double topInset}) {
    final p = _theme.palette;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(p.sidebar, p.background, 0.65)!,
            p.sidebar,
            Color.lerp(p.sidebar, p.selected, 0.35)!,
          ],
        ),
      ),
      // The decorative header must paint behind the Android status-bar inset.
      // Keep bottom SafeArea handling, but do not leave a blank top strip.
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            SizedBox(
              height: 142 + topInset,
              child: Stack(
                clipBehavior: Clip.hardEdge,
                children: [
                  Positioned.fill(
                    child: DecoratedBox(
                      key: const ValueKey('drawer-header-gradient'),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            p.primary.withValues(alpha: 0.23),
                            p.selected.withValues(alpha: 0.65),
                            p.background,
                          ],
                        ),
                      ),
                    ),
                  ),
                  // Layered curves echo the approved reference without new assets.
                  Positioned(
                    left: -60,
                    right: -45,
                    top: -115,
                    child: Container(
                      height: 181,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            p.primary.withValues(alpha: 0.38),
                            p.secondary.withValues(alpha: 0.13),
                          ],
                        ),
                        borderRadius: const BorderRadius.only(
                          bottomLeft: Radius.elliptical(220, 93),
                          bottomRight: Radius.elliptical(190, 94),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: -50,
                    right: -55,
                    top: -122,
                    child: Container(
                      height: 165,
                      decoration: BoxDecoration(
                        color: p.background.withValues(alpha: 0.23),
                        borderRadius: const BorderRadius.only(
                          bottomLeft: Radius.elliptical(210, 78),
                          bottomRight: Radius.elliptical(190, 83),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 16,
                    right: 10,
                    bottom: 19,
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 24,
                          backgroundColor: Colors.white,
                          child: _brand(size: 39),
                        ),
                        const SizedBox(width: 10),
                        Container(
                          width: 2,
                          height: 42,
                          color: p.primary.withValues(alpha: 0.23),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: GestureDetector(
                                  key: const ValueKey(
                                    'drawer-secret-access-trigger',
                                  ),
                                  behavior: HitTestBehavior.opaque,
                                  onTap: _recordSecretAccessTap,
                                  child: Row(
                                    key: const ValueKey('drawer-brand-lockup'),
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        'KALLAH',
                                        maxLines: 1,
                                        style: TextStyle(
                                          color: p.ink,
                                          fontSize: 20,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 0.8,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        'POS',
                                        maxLines: 1,
                                        style: TextStyle(
                                          color: p.primary,
                                          fontSize: 20,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 0.8,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                _businessName,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: p.muted,
                                  fontSize: 11,
                                  height: 1.2,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 3),
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: p.selected,
                            shape: BoxShape.circle,
                          ),
                          child: IconButton(
                            tooltip: 'Close menu',
                            padding: EdgeInsets.zero,
                            iconSize: 23,
                            icon: Icon(Icons.close_rounded, color: p.primary),
                            onPressed: () => _scaffoldKey.currentState?.closeDrawer(),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(14, 2, 14, 8),
                children: [
                  for (final group in _groups)
                    if (_enabledModules.any((m) => m.group == group)) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(9, 13, 7, 15),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              group,
                              style: TextStyle(
                                color: p.primary,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.0,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Container(
                                  width: 41,
                                  height: 3,
                                  decoration: BoxDecoration(
                                    color: p.primary,
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                ),
                                Expanded(
                                  child: Container(
                                    height: 1,
                                    color: p.primary.withValues(alpha: 0.15),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      for (final module in _enabledModules.where((m) => m.group == group))
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Material(
                            color: Colors.transparent,
                            borderRadius: BorderRadius.circular(16),
                            child: Ink(
                              key: ValueKey('drawer-tile-${module.id}'),
                              decoration: BoxDecoration(
                                color: _selectedId == module.id
                                    ? null
                                    : (p.card ?? Colors.white).withValues(alpha: 0.32),
                                gradient: _selectedId == module.id
                                    ? LinearGradient(
                                        begin: Alignment.centerLeft,
                                        end: Alignment.centerRight,
                                        colors: [
                                          p.selected,
                                          Color.lerp(p.selected, p.primary, 0.13)!,
                                        ],
                                      )
                                    : null,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: _selectedId == module.id
                                      ? p.primary.withValues(alpha: 0.25)
                                      : Colors.transparent,
                                ),
                                boxShadow: _selectedId == module.id
                                    ? [
                                        BoxShadow(
                                          color: p.primary.withValues(alpha: 0.11),
                                          blurRadius: 13,
                                          offset: const Offset(0, 4),
                                        ),
                                      ]
                                    : null,
                              ),
                              child: InkWell(
                                key: ValueKey('module-${module.id}'),
                                borderRadius: BorderRadius.circular(16),
                                onTap: () {
                                  _scaffoldKey.currentState?.closeDrawer();
                                  _navigate(module.id);
                                },
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 11,
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 4,
                                        height: 40,
                                        decoration: BoxDecoration(
                                          color: _selectedId == module.id
                                              ? p.primary
                                              : Colors.transparent,
                                          borderRadius: BorderRadius.circular(3),
                                        ),
                                      ),
                                      const SizedBox(width: 9),
                                      Container(
                                        width: 40,
                                        height: 40,
                                        decoration: BoxDecoration(
                                          color: _selectedId == module.id
                                              ? null
                                              : p.primary.withValues(alpha: 0.10),
                                          gradient: _selectedId == module.id
                                              ? LinearGradient(
                                                  begin: Alignment.topLeft,
                                                  end: Alignment.bottomRight,
                                                  colors: [p.primary, p.secondary],
                                                )
                                              : null,
                                          borderRadius: BorderRadius.circular(12),
                                        ),
                                        child: Icon(
                                          module.icon,
                                          size: 22,
                                          color: _selectedId == module.id
                                              ? p.onPrimary
                                               : p.primary,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Text(
                                          module.title,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: _selectedId == module.id &&
                                                    p.brightness == Brightness.light
                                                ? p.primary
                                                : p.ink,
                                            fontSize: 14,
                                            fontWeight: _selectedId == module.id
                                                ? FontWeight.w800
                                                : FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 5),
              child: Column(
                children: [
                  Container(
                    height: 1,
                    color: p.primary.withValues(alpha: 0.21),
                  ),
                  const SizedBox(height: 12),
                  _drawerAction(
                    keyName: 'menu-layout',
                    icon: Icons.palette_outlined,
                    title: 'Layout',
                    onTap: () {
                      _scaffoldKey.currentState?.closeDrawer();
                      _openLayout();
                    },
                  ),
                  _drawerAction(
                    keyName: 'menu-exit',
                    icon: Icons.exit_to_app_outlined,
                    title: 'Exit',
                    onTap: () {
                      _scaffoldKey.currentState?.closeDrawer();
                      _exitApp();
                    },
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 16, 16),
                    child: Text(
                      'KALLAH POS · Version $_appVersion',
                      key: const ValueKey('kallah-app-version'),
                      style: TextStyle(fontSize: 11, color: p.muted),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Shared mobile navigation: keep the existing shortcuts and More behavior.
  // Only appearance changes; palette remains the single theme source.
  Widget _bottomButton(String id, {bool more = false}) {
    final p = _theme.palette;
    final selected = !more && _selectedId == id;
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            key: ValueKey(more ? 'hub-more' : 'hub-$id'),
            borderRadius: BorderRadius.circular(17),
            onTap: more
                ? () => _scaffoldKey.currentState?.openDrawer()
                : () => _navigate(id),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 170),
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 7),
              decoration: BoxDecoration(
                gradient: selected
                    ? LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [p.primary, p.secondary],
                      )
                    : null,
                borderRadius: BorderRadius.circular(17),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    more ? Icons.apps_rounded : _shortcutIcon(id),
                    color: selected ? p.onPrimary : p.muted,
                    size: 22,
                  ),
                  const SizedBox(height: 3),
                  Text(
                    more ? 'More' : _shortcutTitle(id),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                      color: selected ? p.onPrimary : p.muted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _bottomNavigation() {
    final p = _theme.palette;
    return SafeArea(
      top: false,
      child: Container(
        margin: const EdgeInsets.fromLTRB(10, 0, 10, 7),
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: p.primary.withValues(alpha: 0.12)),
          boxShadow: [
            BoxShadow(
              color: p.primary.withValues(alpha: 0.10),
              blurRadius: 18,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            for (final id in _shortcuts)
              if (_visibleShortcut(id)) _bottomButton(id),
            _bottomButton('more', more: true),
          ],
        ),
      ),
    );
  }

  Widget _workspace() {
    final current = _module(_selectedId);
    final title = _selectedId == 'people' ? 'People' : current?.title ?? 'KALLAH';
    final icon = _selectedId == 'people' ? Icons.groups_outlined : current?.icon ?? Icons.apps;
    final p = _theme.palette;
    return PopScope<void>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleRootBack();
      },
      child: LayoutBuilder(
        builder: (context, layout) {
        final mobile = layout.maxWidth < 620;
        return Listener(
          onPointerDown: (_) => _recordDashboardActivity(),
          onPointerMove: (_) => _recordDashboardActivity(),
          child: Scaffold(
          key: _scaffoldKey,
          drawerScrimColor: Colors.black.withValues(alpha: 0.58),
          drawer: Drawer(
            width: 300,
            backgroundColor: p.sidebar,
            elevation: 16,
            shadowColor: p.primary.withValues(alpha: 0.22),
            clipBehavior: Clip.antiAlias,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.only(
                topRight: Radius.circular(26),
                bottomRight: Radius.circular(26),
              ),
            ),
            child: _menu(topInset: MediaQuery.paddingOf(context).top),
          ),
          appBar: AppBar(
            // The AppBar paints behind its top system/status-bar inset.
            // Use the same palette gradient as the Overall Sales hero.
            backgroundColor: p.primary,
            foregroundColor: p.onPrimary,
            surfaceTintColor: Colors.transparent,
            scrolledUnderElevation: 0,
            systemOverlayStyle: const SystemUiOverlayStyle(
              statusBarColor: Colors.transparent,
              statusBarIconBrightness: Brightness.light,
              statusBarBrightness: Brightness.dark,
            ),
            flexibleSpace: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    p.primary,
                    Color.lerp(p.primary, p.secondary, 0.65)!,
                  ],
                ),
              ),
            ),
            toolbarHeight: mobile ? 72 : 68,
            leading: IconButton(
              key: const ValueKey('open-drawer'),
              icon: const Icon(Icons.menu),
              onPressed: () => _scaffoldKey.currentState?.openDrawer(),
            ),
            titleSpacing: 0,
            title: Row(
              children: [
                Container(
                  key: const ValueKey('kallah-header-logo'),
                  width: 42,
                  height: 42,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: _brand(size: 34),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: p.onPrimary),
                      ),
                      Text(
                        'KALLAH · $_businessName',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 10, color: p.onPrimary.withValues(alpha: 0.86)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: 'Alerts',
                icon: Icon(Icons.warning_amber_outlined, color: p.onPrimary),
                onPressed: () => _showInfo('Alerts', 'Alerts will be connected later.'),
              ),
              IconButton(
                tooltip: 'Help',
                icon: const Icon(Icons.help_outline),
                onPressed: () => _showInfo(
                  'KALLAH Navigation',
                  'Choose a module in the menu or bottom bar. '
                  'More → Layout changes the theme and shortcuts.',
                ),
              ),
            ],
          ),
          // Dashboard மட்டும் JSON-ல் உள்ள KPI/chart data-வை render செய்யும்.
          // மற்ற 14 modules தொடர்ந்து placeholder-ஆகவே இருக்கும்.
          body: Column(
            children: [
              SystemSyncLoadingLine(active: _systemSyncLoading),
              if (_systemNotices.isNotEmpty)
                SystemNoticeBar(
                  notices: _systemNotices,
                  onDismiss: (notice) {
                    final worker = _systemSync;
                    if (worker != null) unawaited(worker.dismiss(notice));
                  },
                ),
              Expanded(
                child: _selectedId == 'dashboard'
                    ? DashboardPage(
                  privacyUnlocked: _dashboardPrivacyUnlocked,
                  privacyAuthenticating: _dashboardPrivacyAuthenticating,
                  onPrivacyToggle: _toggleDashboardPrivacy,
                )
              : Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(icon, color: p.primary, size: 42),
                      const SizedBox(height: 12),
                      Text(title, style: Theme.of(context).textTheme.titleLarge),
                      const SizedBox(height: 5),
                      Text(
                        'Module screen placeholder · functionality later',
                        style: TextStyle(color: p.muted, fontSize: 12),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          bottomNavigationBar: mobile ? _bottomNavigation() : null,
          ),
        );
        },
      ),
    );
  }

  Widget _startupSplash() => Scaffold(
    backgroundColor: Colors.white,
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset(
            _logo,
            key: const ValueKey('kallah-splash-logo'),
            width: 116,
            height: 116,
            fit: BoxFit.contain,
          ),
          const SizedBox(height: 18),
          const Text(
            'KALLAH POS',
            style: TextStyle(
              color: Color(0xFF08265F),
              fontSize: 21,
              fontWeight: FontWeight.w800,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 24),
          const SizedBox(
            width: 23,
            height: 23,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              color: Color(0xFFFF7900),
            ),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'KALLAH POS',
    navigatorKey: _navigatorKey,
    debugShowCheckedModeBanner: false,
    theme: _buildTheme(_theme),
    home: widget._skipActivation
        ? (_loading
            ? _startupSplash()
            : _error != null
                ? Scaffold(
                    body: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: SelectableText('KALLAH modules load ஆகவில்லை: $_error'),
                      ),
                    ),
                  )
                : _workspace())
        : _checkingActivation
            ? _startupSplash()
            : _activationSession == null
                ? ActivationPage(
                    service: _activationService,
                    initialError: _activationError,
                    onActivated: _completeActivation,
                  )
                : _loading
                    ? _startupSplash()
                    : _error != null
                        ? Scaffold(
                            body: Center(
                              child: Padding(
                                padding: const EdgeInsets.all(20),
                                child: SelectableText('KALLAH modules load ஆகவில்லை: $_error'),
                              ),
                            ),
                          )
                        : _workspace(),
  );
}

// Drawer-ன் Layout page: 8 preset cards + icon rearrange.
class _LayoutPage extends StatefulWidget {
  const _LayoutPage({
    required this.businessName,
    required this.initialTheme,
    required this.onChooseTheme,
    required this.onRearrange,
  });

  final String businessName;
  final _ThemePreset initialTheme;
  final Future<bool> Function(_ThemePreset) onChooseTheme;
  final Future<void> Function() onRearrange;

  @override
  State<_LayoutPage> createState() => _LayoutPageState();
}

class _LayoutPageState extends State<_LayoutPage> {
  late _ThemePreset _selected;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _selected = widget.initialTheme;
  }

  Future<void> _choose(_ThemePreset preset) async {
    if (_saving) return;
    setState(() {
      _selected = preset;
      _saving = true;
    });
    final saved = await widget.onChooseTheme(preset);
    if (!mounted) return;
    setState(() => _saving = false);
    if (!saved) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Theme applied, but save failed.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = _selected.palette;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Layout'),
            Text(
              'KALLAH · ${widget.businessName}',
              style: TextStyle(fontSize: 11, color: p.muted),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Choose your theme', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 7),
          const Text('Tap a theme to apply and save it on this device.'),
          const SizedBox(height: 15),
          LayoutBuilder(
            builder: (context, size) {
              final cols = size.maxWidth > 760 ? 4 : 2;
              const spacing = 12.0;
              final width = (size.maxWidth - spacing * (cols - 1)) / cols;
              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: [
                  for (final preset in _ThemePreset.values)
                    SizedBox(
                      width: width,
                      child: _ThemePreview(
                        preset: preset,
                        selected: _selected == preset,
                        onTap: _saving ? null : () => _choose(preset),
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 14),
          Text(
            'Selected: ${_selected.title}',
            style: TextStyle(color: p.primary, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 25),
          const Divider(),
          const SizedBox(height: 10),
          Text('Bottom navigation', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 9),
          Card(
            child: ListTile(
              key: const ValueKey('layout-icon-rearrange'),
              leading: Icon(Icons.drag_indicator, color: p.primary),
              title: const Text('Icon rearrange'),
              subtitle: const Text('Add, remove or drag shortcuts · 3–6 icons · More fixed'),
              trailing: const Icon(Icons.chevron_right),
              onTap: widget.onRearrange,
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'Theme colors change the app background, text, selected menus, '
            'buttons and icons. The original logo colors stay the same.',
          ),
        ],
      ),
    );
  }
}

class _ThemePreview extends StatelessWidget {
  const _ThemePreview({
    required this.preset,
    required this.selected,
    required this.onTap,
  });
  final _ThemePreset preset;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = preset.palette;
    return Material(
      color: p.background,
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        key: ValueKey('theme-${preset.name}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(15),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(15),
            border: Border.all(
              color: selected ? p.primary : p.muted.withValues(alpha: 0.3),
              width: selected ? 2 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Image.asset(_logo, width: 28, height: 28),
                  const Spacer(),
                  Icon(
                    selected ? Icons.check_circle : Icons.circle_outlined,
                    size: 20,
                    color: p.primary,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(color: p.primary, height: 5, width: 35),
              const SizedBox(height: 11),
              Text(
                preset.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: p.ink,
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                preset.description,
                maxLines: 2,
                style: TextStyle(color: p.muted, fontSize: 10),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  for (final color in <Color>[p.background, p.ink, p.primary, p.secondary])
                    Padding(
                      padding: const EdgeInsets.only(right: 5),
                      child: CircleAvatar(
                        radius: 8,
                        backgroundColor: color,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Shortcuts: 2-5 user-selected; 'More' button always last and cannot be deleted.
class _IconArrangePage extends StatefulWidget {
  const _IconArrangePage({
    required this.businessName,
    required this.current,
    required this.options,
    required this.titleFor,
    required this.iconFor,
    required this.onSave,
  });

  final String businessName;
  final List<String> current;
  final List<String> options;
  final String Function(String) titleFor;
  final IconData Function(String) iconFor;
  final Future<bool> Function(List<String>) onSave;

  @override
  State<_IconArrangePage> createState() => _IconArrangePageState();
}

class _IconArrangePageState extends State<_IconArrangePage> {
  late List<String> _selected;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _selected = List<String>.of(widget.current);
  }

  void _reorder(int oldIndex, int newIndex) {
    setState(() {
      final id = _selected.removeAt(oldIndex);
      _selected.insert(newIndex, id);
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    final saved = await widget.onSave(List<String>.of(_selected));
    if (!mounted) return;
    setState(() => _saving = false);
    if (saved) {
      Navigator.of(context).pop();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Save ஆகவில்லை. 2–5 enabled shortcuts தேவை.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final available = widget.options.where((id) => !_selected.contains(id));
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Navigation layout'),
            Text(
              'KALLAH · ${widget.businessName}',
              maxLines: 1,
              style: const TextStyle(fontSize: 11),
            ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
        children: [
          Text('Your shortcuts', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 5),
          Text('${_selected.length + 1} icons including More · long-press drag to reorder'),
          const SizedBox(height: 14),
          ReorderableListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            itemCount: _selected.length,
            onReorderItem: _reorder,
            itemBuilder: (context, index) {
              final id = _selected[index];
              return Card(
                key: ValueKey('layout-item-$id'),
                child: ListTile(
                  leading: Icon(widget.iconFor(id)),
                  title: Text(widget.titleFor(id)),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_selected.length > 2)
                        IconButton(
                          tooltip: 'Remove $id',
                          onPressed: () => setState(() => _selected.removeAt(index)),
                          icon: const Icon(Icons.remove_circle_outline),
                        ),
                      ReorderableDragStartListener(
                        index: index,
                        child: const Icon(Icons.drag_handle),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          const Card(
            child: ListTile(
              leading: Icon(Icons.apps_outlined),
              title: Text('More'),
              subtitle: Text('Always last · cannot remove'),
              trailing: Icon(Icons.lock_outline),
            ),
          ),
          const SizedBox(height: 18),
          Text('Add another shortcut', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          for (final id in available)
            Card(
              child: ListTile(
                leading: Icon(widget.iconFor(id)),
                title: Text(widget.titleFor(id)),
                trailing: IconButton(
                  tooltip: 'Add $id',
                  icon: const Icon(Icons.add_circle_outline),
                  onPressed: _selected.length >= 5
                      ? null
                      : () => setState(() => _selected.add(id)),
                ),
                onTap: _selected.length >= 5
                    ? null
                    : () => setState(() => _selected.add(id)),
              ),
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
          child: Row(
            children: [
              OutlinedButton(
                onPressed: _saving
                    ? null
                    : () => setState(() {
                          _selected = _defaultShortcuts
                              .where(widget.options.contains)
                              .toList();
                        }),
                child: const Text('Reset'),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  key: const ValueKey('save-layout'),
                  onPressed: _saving ? null : _save,
                  icon: const Icon(Icons.check),
                  label: const Text('Save layout'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
), ''));
      }
    } catch (_) {
      // Package information can be absent from widget tests.
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // A background/lock transition while already unlocked must hide values at once.
    // During the OS authentication prompt the dashboard is still locked; local_auth
    // returns failure when that prompt is interrupted by backgrounding.
    if (state != AppLifecycleState.resumed && !_dashboardPrivacyAuthenticating) {
      _lockDashboardPrivacy();
    }
    if (state == AppLifecycleState.resumed) {
      _syncEngine?.start();
      _systemSync?.resume();
    } else {
      _syncEngine?.stop();
      _systemSync?.pause();
    }
    if (state == AppLifecycleState.resumed &&
        !widget._skipActivation &&
        _activationSession != null) {
      unawaited(_checkActivationExpiry());
    }
  }

  void _lockDashboardPrivacy() {
    _dashboardPrivacyIdleTimer?.cancel();
    _dashboardPrivacyIdleTimer = null;
    if (_dashboardPrivacyUnlocked && mounted) {
      setState(() => _dashboardPrivacyUnlocked = false);
    }
  }

  void _recordDashboardActivity() {
    if (!_dashboardPrivacyUnlocked || _selectedId != 'dashboard') return;
    _dashboardPrivacyIdleTimer?.cancel();
    _dashboardPrivacyIdleTimer = Timer(
      const Duration(seconds: 30),
      _lockDashboardPrivacy,
    );
  }

  Future<void> _toggleDashboardPrivacy() async {
    if (_dashboardPrivacyUnlocked) {
      _lockDashboardPrivacy();
      return;
    }
    if (_dashboardPrivacyAuthenticating) return;

    setState(() => _dashboardPrivacyAuthenticating = true);
    var authenticated = false;
    try {
      final testAuthentication = widget.authenticatePrivacy;
      authenticated = testAuthentication != null
          ? await testAuthentication()
          : await _localAuthentication.authenticate(
              localizedReason:
                  'Authenticate to view dashboard financial details',
              // Android uses biometrics first and allows the device credential
              // (PIN, pattern or password) as its system-managed fallback.
              biometricOnly: false,
              // An interrupted prompt must fail closed instead of retrying later.
              persistAcrossBackgrounding: false,
            );
    } catch (_) {
      authenticated = false;
    }

    if (!mounted) return;
    setState(() {
      _dashboardPrivacyAuthenticating = false;
      _dashboardPrivacyUnlocked =
          authenticated && _selectedId == 'dashboard';
    });
    if (_dashboardPrivacyUnlocked) _recordDashboardActivity();
  }

  Future<AppDatabase> _openEncryptedDatabase(ActivationSession session) async {
    final supportDirectory = await getApplicationSupportDirectory();
    final database = AppDatabase(
      databaseFactory: sqfliteDatabaseFactoryFfi,
      databasePath: path.join(
        supportDirectory.path,
        DatabaseTables.suggestedFileName,
      ),
      databaseKey: session.databaseKey,
      deviceId: int.tryParse(session.deviceUid ?? ''),
      branchUid: session.branchUid,
      tenantUid: session.tenantUid,
    );
    await database.open();
    return database;
  }

  // Called after the authenticated hosting status response, before Home/sync.
  // Fresh online status inserts/updates the real branch row. Offline reopen
  // checks the previous encrypted row without modifying it.
  Future<void> _ensureHostedBranch(
    AppDatabase database,
    ActivationSession session,
  ) async {
    final hosted = _activationService.verifiedBranchDetails;
    if (hosted != null) {
      await database.upsertHostedBranch(
        hostedTenantUid: hosted.tenantUid,
        hostedBranchUid: hosted.branchUid,
        hostedBranchCode: hosted.branchCode,
        hostedBranchName: hosted.name,
        hostedBusinessType: hosted.businessType,
      );
      return;
    }
    final tenantUid = session.tenantUid;
    final branchUid = session.branchUid;
    if (tenantUid == null || branchUid == null) {
      throw StateError('Offline branch identity இல்லை.');
    }
    await database.requireHostedBranch(
      hostedTenantUid: tenantUid,
      hostedBranchUid: branchUid,
    );
  }

  void _startSyncWorker(AppDatabase database) {
    _syncEngine?.dispose();
    final engine = SyncEngine(
      database: database,
      sessionProvider: _activationService.sessionForSync,
    );
    _syncEngine = engine;
    engine.start();
  }

  void _stopSyncWorker() {
    _syncEngine?.dispose();
    _syncEngine = null;
  }

Future<void> _reloadSystemModules() async {
    final loaded = await _readModuleAssets(_provider);
    if (!mounted) return;
    setState(() {
      _modules = loaded;
      if (_selectedId != 'people' &&
          !_enabledModules.any((m) => m.id == _selectedId)) {
        _selectedId = _enabledModules.any((m) => m.id == 'dashboard')
            ? 'dashboard'
            : (_enabledModules.isEmpty ? '' : _enabledModules.first.id);
      }
    });
  }

  void _startSystemSync(AppDatabase database, ActivationSession session) {
    _systemSync?.dispose();
    _provider.bindDatabase(database);
    final worker = SystemSync(
      database: database,
      initialSession: session,
      sessionProvider: _activationService.sessionForSync,
      provider: _provider,
      onState: (loading, notices) {
        if (!mounted) return;
        setState(() {
          _systemSyncLoading = loading;
          _systemNotices = notices;
        });
      },
      onCatalogChanged: _reloadSystemModules,
      onSessionRejected: () {
        if (mounted) unawaited(_checkActivationExpiry());
      },
    );
    _systemSync = worker;
    worker.start();
  }

  void _stopSystemSync() {
    _systemSync?.dispose();
    _systemSync = null;
    _provider.bindDatabase(null);
    _systemSyncLoading = false;
    _systemNotices = [];
  }

  Future<void> _restoreActivation() async {
    AppDatabase? database;
    try {
      final storedSession = await _activationService.restoreSession();
      ActivationSession? session;
      if (storedSession != null) {
        session = await _activationService.validateDeviceSession(storedSession);
        database = await _openEncryptedDatabase(session);
        await _ensureHostedBranch(database, session);
        await _activationService.persistSession(session);
      }
      if (!mounted) {
        await database?.close();
        return;
      }
      setState(() {
        _activationSession = session;
        _database = database;
        _checkingActivation = false;
        _activationError = null;
      });
      if (session != null && database != null) {
        _startSyncWorker(database);
        _startSystemSync(database, session);
        _scheduleActivationExpiryCheck();
        _initialize();
      }
    } catch (error) {
      await database?.close();
      if (!mounted) return;
      setState(() {
        _checkingActivation = false;
        _activationError = error.toString();
      });
    }
  }

  Future<void> _completeActivation(ActivationSession session) async {
    // Activation success-க்கு பிறகு current device/license status-ஐ hosting-ல் உறுதி செய்.
    // Fresh activation session-ஐ பழைய stored (revoked/expired) session override செய்யக் கூடாது.
    final verifiedSession = await _activationService.validateDeviceSession(
      session,
      preferStoredSession: false,
    );
    final database = await _openEncryptedDatabase(verifiedSession);
    try {
      await _ensureHostedBranch(database, verifiedSession);
      // Existing SQLCipher key-ஐ மாற்றாமல் verified session-ஐ மட்டும் சேமி.
      await _activationService.persistSession(verifiedSession);
    } catch (_) {
      await database.close();
      rethrow;
    }
    if (!mounted) {
      await database.close();
      return;
    }
    setState(() {
      _activationSession = verifiedSession;
      _database = database;
      _checkingActivation = false;
      _activationError = null;
      _loading = true;
      _error = null;
    });
    _startSyncWorker(database);
    _startSystemSync(database, verifiedSession);
    _scheduleActivationExpiryCheck();
    _initialize();
  }

  bool _activationCheckInProgress = false;

  void _scheduleActivationExpiryCheck() {
    _activationExpiryTimer?.cancel();
    _activationExpiryTimer = Timer.periodic(
      const Duration(minutes: 10),
      (_) => _checkActivationExpiry(),
    );
  }

  Future<void> _checkActivationExpiry() async {
    if (_activationCheckInProgress) return;
    final session = _activationSession;
    if (session == null) return;

    _activationCheckInProgress = true;
    try {
      final verified =
          await _activationService.validateDeviceSession(session);
      final database = _database;
      if (database == null) {
        throw StateError('Encrypted database is not open');
      }
      await _ensureHostedBranch(database, verified);
      await _activationService.persistSession(verified);
      if (!mounted) return;
      setState(() => _activationSession = verified);
    } catch (error) {
      _activationExpiryTimer?.cancel();
      _stopSyncWorker();
      _stopSystemSync();
      final database = _database;
      _database = null;
      await database?.close();
      if (!mounted) return;
      setState(() {
        _activationSession = null;
        _activationError = error.toString();
        _checkingActivation = false;
        _loading = true;
      });
    } finally {
      _activationCheckInProgress = false;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _dashboardPrivacyIdleTimer?.cancel();
    _activationExpiryTimer?.cancel();
    _secretAccessTapResetTimer?.cancel();
    _stopSyncWorker();
    _stopSystemSync();
    _database?.close();
    _activationService.dispose();
    super.dispose();
  }

  // Module status assets-லிருந்து; theme மற்றும் icon order device preferences-லிருந்து.
  Future<void> _initialize() async {
    try {
      final modules = await _readModuleAssets(_provider);
      final business = await _provider.read('business');
      final name = business is Map ? business['name'] : null;
      if (name is! String || name.trim().isEmpty) {
        throw const FormatException('business.json-ல் name தேவை');
      }

      String? storedTheme;
      List<String>? storedShortcuts;
      try {
        final savedTheme = await _provider.read('ui.theme');
        final savedShortcuts = await _provider.read('ui.shortcuts');
        if (savedTheme is String) storedTheme = savedTheme;
        if (savedShortcuts is List<String>) storedShortcuts = savedShortcuts;
      } catch (_) {
        // Preferences-ஐ படிக்க முடியாவிட்டாலும் app navigation ஓடட்டும்.
      }

      final preset = _ThemePreset.values.where(
        (value) => value.name == storedTheme,
      );
      var shortcuts = List<String>.of(_defaultShortcuts);
      if (storedShortcuts != null &&
          storedShortcuts.length >= 2 &&
          storedShortcuts.length <= 5 &&
          storedShortcuts.toSet().length == storedShortcuts.length &&
          storedShortcuts.every(
            (id) => id == 'people' || modules.any((m) => m.id == id),
          )) {
        shortcuts = List<String>.of(storedShortcuts);
      }

      if (!mounted) return;
      setState(() {
        _modules = modules;
        _theme = preset.isEmpty ? _ThemePreset.coral : preset.first;
        _shortcuts = shortcuts;
        _businessName = name.trim();
        _selectedId = _enabledModules.any((m) => m.id == 'dashboard')
            ? 'dashboard'
            : (_enabledModules.isEmpty ? '' : _enabledModules.first.id);
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  List<_Module> get _enabledModules =>
      _modules.where((m) => m.enabled).toList(growable: false);

  _Module? _module(String id) {
    for (final module in _enabledModules) {
      if (module.id == id) return module;
    }
    return null;
  }

  bool get _peopleEnabled => _enabledModules.any((m) =>
      const {'customers', 'suppliers', 'employees'}.contains(m.id));

  // Disabled shortcuts-ஐ database-ல் நீக்காமல் UI-ல் மட்டும் skip செய்கிறோம்.
  bool _visibleShortcut(String id) =>
      id == 'people' ? _peopleEnabled : _module(id) != null;

  String _shortcutTitle(String id) => switch (id) {
    'dashboard' => 'Home',
    'inventory' => 'Stock',
    'sales' => 'Sales',
    'people' => 'People',
    _ => _module(id)?.title ?? id,
  };

  IconData _shortcutIcon(String id) => switch (id) {
    'dashboard' => Icons.home_outlined,
    'inventory' => Icons.inventory_2_outlined,
    'sales' => Icons.point_of_sale_outlined,
    'people' => Icons.groups_outlined,
    _ => _module(id)?.icon ?? Icons.widgets_outlined,
  };

  void _navigate(String id) {
    if (id != 'people' && _module(id) == null) return;
    if (id == 'people' && !_peopleEnabled) return;
    if (id != 'dashboard') _lockDashboardPrivacy();
    _lastBackPressedAt = null;
    setState(() => _selectedId = id);
  }

  Future<bool> _chooseTheme(_ThemePreset next) async {
    setState(() => _theme = next);
    try {
      await _provider.write('ui.theme', data: next.name);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> _saveShortcuts(List<String> next) async {
    final allowed = <String>{
      for (final module in _enabledModules) module.id,
      if (_peopleEnabled) 'people',
    };
    if (next.length < 2 ||
        next.length > 5 ||
        next.toSet().length != next.length ||
        !next.every(allowed.contains)) {
      return false;
    }
    try {
      await _provider.write('ui.shortcuts', data: next);
      if (!mounted) return true;
      setState(() => _shortcuts = List<String>.of(next));
      return true;
    } catch (_) {
      return false;
    }
  }

  // More -> Layout -> icon rearrange. More icon-ஐ move/remove செய்ய முடியாது.
  Future<void> _openIconArrangement() async {
    final options = <String>[
      for (final module in _enabledModules) module.id,
      if (_peopleEnabled) 'people',
    ];
    await _navigatorKey.currentState!.push<void>(
      MaterialPageRoute(
        builder: (_) => _IconArrangePage(
          businessName: _businessName,
          current: _shortcuts.where(_visibleShortcut).toList(),
          options: options,
          titleFor: _shortcutTitle,
          iconFor: _shortcutIcon,
          onSave: _saveShortcuts,
        ),
      ),
    );
  }

  Future<void> _openLayout() async {
    await _navigatorKey.currentState!.push<void>(
      MaterialPageRoute(
        builder: (_) => _LayoutPage(
          businessName: _businessName,
          initialTheme: _theme,
          onChooseTheme: _chooseTheme,
          onRearrange: _openIconArrangement,
        ),
      ),
    );
  }

  void _showInfo(String title, String message) {
    showDialog<void>(
      context: _navigatorKey.currentContext!,
      builder: (dialog) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  // More drawer-ல் KALLAH POS lockup-ஐ 4 seconds-க்குள் 10 முறை tap
  // செய்தால் மட்டுமே hosting API-க்கு Secret Access request அனுப்பப்படும்.
  void _recordSecretAccessTap() {
    if (_requestingSecretAccess) return;

    _secretAccessTapCount++;
    _secretAccessTapResetTimer?.cancel();
    _secretAccessTapResetTimer = Timer(const Duration(seconds: 4), () {
      _secretAccessTapCount = 0;
    });

    if (_secretAccessTapCount < 10) return;
    _secretAccessTapCount = 0;
    _secretAccessTapResetTimer?.cancel();

    final testHook = widget.onSecretAccessTriggered;
    if (testHook != null) {
      testHook();
      return;
    }
    unawaited(_requestSecretAccess());
  }

  Future<void> _requestSecretAccess() async {
    if (_requestingSecretAccess) return;
    if (_activationSession == null) {
      _showInfo(
        'Secret access unavailable',
        'இந்த POS device activate செய்யப்பட்ட பிறகே Secret Access request செய்ய முடியும்.',
      );
      return;
    }

    setState(() => _requestingSecretAccess = true);
    try {
      final challenge = await _activationService.requestSecretAccess();
      if (!mounted) return;

      _scaffoldKey.currentState?.closeDrawer();
      await Future<void>.delayed(const Duration(milliseconds: 260));
      if (!mounted) return;

      final activeDatabase = _database;
      if (activeDatabase == null) {
        throw StateError('Activated SQLCipher database is unavailable.');
      }
      var consoleActive = false;
      await _navigatorKey.currentState!.push<void>(
        MaterialPageRoute<void>(
          builder: (_) => SecretAccessPage(
            challenge: challenge,
            onVerify: (code) => _activationService.verifySecretAccess(
              requestId: challenge.requestId,
              code: code,
            ),
            openVerifiedConsole: () async {
              if (!mounted || _activationSession == null ||
                  !identical(_database, activeDatabase)) {
                throw StateError('POS activation expired. Access denied.');
              }
              // Reuse the exact activation-bound SQLCipher connection.
              await activeDatabase.open();
              if (!mounted || _activationSession == null ||
                  !identical(_database, activeDatabase)) {
                throw StateError('Device session expired. Access denied.');
              }
              consoleActive = true;
              return SecretDbService(
                activeDatabase,
                isActive: () => consoleActive && mounted &&
                    _activationSession != null &&
                    identical(_database, activeDatabase),
              );
            },
            onConsoleExit: () {
              consoleActive = false;
              if (!mounted) return;
              _lockDashboardPrivacy();
              setState(() => _selectedId = 'dashboard');
            },
          ),
        ),
      );
    } catch (error) {
      if (mounted) {
        _showInfo('Secret access unavailable', error.toString());
      }
    } finally {
      if (mounted) setState(() => _requestingSecretAccess = false);
    }
  }

  // Android Back: Drawer திறந்திருந்தால் முதலில் அதை மட்டும் மூடுகிறோம்.
  // Main screen-ல் 2 seconds-க்குள் இரண்டு முறை Back அழுத்தினால் app close.
  // Layout / Icon rearrange போன்ற subpages-ல் Back வழக்கம்போல் previous page.
  void _handleRootBack() {
    if (_scaffoldKey.currentState?.isDrawerOpen ?? false) {
      _scaffoldKey.currentState?.closeDrawer();
      _lastBackPressedAt = null;
      return;
    }

    final now = DateTime.now();
    final previous = _lastBackPressedAt;
    final scaffoldContext = _scaffoldKey.currentContext;
    if (scaffoldContext == null) return;

    final messenger = ScaffoldMessenger.maybeOf(scaffoldContext);
    if (previous != null &&
        now.difference(previous) < const Duration(seconds: 2)) {
      _lastBackPressedAt = null;
      messenger?.hideCurrentSnackBar();
      if (!kIsWeb && Platform.isWindows) {
        exit(0);
      } else if (!kIsWeb && Platform.isAndroid) {
        SystemNavigator.pop();
      }
      return;
    }

    _lastBackPressedAt = now;
    messenger?.hideCurrentSnackBar();
    messenger?.showSnackBar(
      const SnackBar(
        content: Text('Press back again to exit'),
        duration: Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _exitApp() async {
    final confirm = await showDialog<bool>(
      context: _navigatorKey.currentContext!,
      builder: (dialog) => AlertDialog(
        title: const Text('Exit KALLAH?'),
        content: const Text('Do you want to close the application?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialog).pop(true),
            child: const Text('Exit'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    if (!kIsWeb && Platform.isWindows) {
      exit(0);
    }
    await SystemNavigator.pop();
  }

  Widget _brand({double size = 33}) => ClipRRect(
    borderRadius: BorderRadius.circular(size / 4),
    child: Image.asset(
      _logo,
      width: size,
      height: size,
      fit: BoxFit.contain,
      errorBuilder: (_, _, _) => Icon(
        Icons.currency_rupee,
        size: size,
        color: _theme.palette.primary,
      ),
    ),
  );


  // One shared action tile keeps the fixed drawer footer easy to maintain.
  Widget _drawerAction({
    required String keyName,
    required IconData icon,
    required String title,
    required VoidCallback onTap,
  }) {
    final p = _theme.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Material(
        color: (p.card ?? Colors.white).withValues(alpha: 0.70),
        borderRadius: BorderRadius.circular(15),
        child: InkWell(
          key: ValueKey(keyName),
          borderRadius: BorderRadius.circular(15),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: p.primary.withValues(alpha: 0.11),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, size: 22, color: p.primary),
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      color: p.ink,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: p.primary, size: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _menu({required double topInset}) {
    final p = _theme.palette;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(p.sidebar, p.background, 0.65)!,
            p.sidebar,
            Color.lerp(p.sidebar, p.selected, 0.35)!,
          ],
        ),
      ),
      // The decorative header must paint behind the Android status-bar inset.
      // Keep bottom SafeArea handling, but do not leave a blank top strip.
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            SizedBox(
              height: 142 + topInset,
              child: Stack(
                clipBehavior: Clip.hardEdge,
                children: [
                  Positioned.fill(
                    child: DecoratedBox(
                      key: const ValueKey('drawer-header-gradient'),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            p.primary.withValues(alpha: 0.23),
                            p.selected.withValues(alpha: 0.65),
                            p.background,
                          ],
                        ),
                      ),
                    ),
                  ),
                  // Layered curves echo the approved reference without new assets.
                  Positioned(
                    left: -60,
                    right: -45,
                    top: -115,
                    child: Container(
                      height: 181,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            p.primary.withValues(alpha: 0.38),
                            p.secondary.withValues(alpha: 0.13),
                          ],
                        ),
                        borderRadius: const BorderRadius.only(
                          bottomLeft: Radius.elliptical(220, 93),
                          bottomRight: Radius.elliptical(190, 94),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: -50,
                    right: -55,
                    top: -122,
                    child: Container(
                      height: 165,
                      decoration: BoxDecoration(
                        color: p.background.withValues(alpha: 0.23),
                        borderRadius: const BorderRadius.only(
                          bottomLeft: Radius.elliptical(210, 78),
                          bottomRight: Radius.elliptical(190, 83),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 16,
                    right: 10,
                    bottom: 19,
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 24,
                          backgroundColor: Colors.white,
                          child: _brand(size: 39),
                        ),
                        const SizedBox(width: 10),
                        Container(
                          width: 2,
                          height: 42,
                          color: p.primary.withValues(alpha: 0.23),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: GestureDetector(
                                  key: const ValueKey(
                                    'drawer-secret-access-trigger',
                                  ),
                                  behavior: HitTestBehavior.opaque,
                                  onTap: _recordSecretAccessTap,
                                  child: Row(
                                    key: const ValueKey('drawer-brand-lockup'),
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        'KALLAH',
                                        maxLines: 1,
                                        style: TextStyle(
                                          color: p.ink,
                                          fontSize: 20,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 0.8,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        'POS',
                                        maxLines: 1,
                                        style: TextStyle(
                                          color: p.primary,
                                          fontSize: 20,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 0.8,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                _businessName,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: p.muted,
                                  fontSize: 11,
                                  height: 1.2,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 3),
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: p.selected,
                            shape: BoxShape.circle,
                          ),
                          child: IconButton(
                            tooltip: 'Close menu',
                            padding: EdgeInsets.zero,
                            iconSize: 23,
                            icon: Icon(Icons.close_rounded, color: p.primary),
                            onPressed: () => _scaffoldKey.currentState?.closeDrawer(),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(14, 2, 14, 8),
                children: [
                  for (final group in _groups)
                    if (_enabledModules.any((m) => m.group == group)) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(9, 13, 7, 15),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              group,
                              style: TextStyle(
                                color: p.primary,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.0,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Container(
                                  width: 41,
                                  height: 3,
                                  decoration: BoxDecoration(
                                    color: p.primary,
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                ),
                                Expanded(
                                  child: Container(
                                    height: 1,
                                    color: p.primary.withValues(alpha: 0.15),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      for (final module in _enabledModules.where((m) => m.group == group))
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Material(
                            color: Colors.transparent,
                            borderRadius: BorderRadius.circular(16),
                            child: Ink(
                              key: ValueKey('drawer-tile-${module.id}'),
                              decoration: BoxDecoration(
                                color: _selectedId == module.id
                                    ? null
                                    : (p.card ?? Colors.white).withValues(alpha: 0.32),
                                gradient: _selectedId == module.id
                                    ? LinearGradient(
                                        begin: Alignment.centerLeft,
                                        end: Alignment.centerRight,
                                        colors: [
                                          p.selected,
                                          Color.lerp(p.selected, p.primary, 0.13)!,
                                        ],
                                      )
                                    : null,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: _selectedId == module.id
                                      ? p.primary.withValues(alpha: 0.25)
                                      : Colors.transparent,
                                ),
                                boxShadow: _selectedId == module.id
                                    ? [
                                        BoxShadow(
                                          color: p.primary.withValues(alpha: 0.11),
                                          blurRadius: 13,
                                          offset: const Offset(0, 4),
                                        ),
                                      ]
                                    : null,
                              ),
                              child: InkWell(
                                key: ValueKey('module-${module.id}'),
                                borderRadius: BorderRadius.circular(16),
                                onTap: () {
                                  _scaffoldKey.currentState?.closeDrawer();
                                  _navigate(module.id);
                                },
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 11,
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 4,
                                        height: 40,
                                        decoration: BoxDecoration(
                                          color: _selectedId == module.id
                                              ? p.primary
                                              : Colors.transparent,
                                          borderRadius: BorderRadius.circular(3),
                                        ),
                                      ),
                                      const SizedBox(width: 9),
                                      Container(
                                        width: 40,
                                        height: 40,
                                        decoration: BoxDecoration(
                                          color: _selectedId == module.id
                                              ? null
                                              : p.primary.withValues(alpha: 0.10),
                                          gradient: _selectedId == module.id
                                              ? LinearGradient(
                                                  begin: Alignment.topLeft,
                                                  end: Alignment.bottomRight,
                                                  colors: [p.primary, p.secondary],
                                                )
                                              : null,
                                          borderRadius: BorderRadius.circular(12),
                                        ),
                                        child: Icon(
                                          module.icon,
                                          size: 22,
                                          color: _selectedId == module.id
                                              ? p.onPrimary
                                               : p.primary,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Text(
                                          module.title,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: _selectedId == module.id &&
                                                    p.brightness == Brightness.light
                                                ? p.primary
                                                : p.ink,
                                            fontSize: 14,
                                            fontWeight: _selectedId == module.id
                                                ? FontWeight.w800
                                                : FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 5),
              child: Column(
                children: [
                  Container(
                    height: 1,
                    color: p.primary.withValues(alpha: 0.21),
                  ),
                  const SizedBox(height: 12),
                  _drawerAction(
                    keyName: 'menu-layout',
                    icon: Icons.palette_outlined,
                    title: 'Layout',
                    onTap: () {
                      _scaffoldKey.currentState?.closeDrawer();
                      _openLayout();
                    },
                  ),
                  _drawerAction(
                    keyName: 'menu-exit',
                    icon: Icons.exit_to_app_outlined,
                    title: 'Exit',
                    onTap: () {
                      _scaffoldKey.currentState?.closeDrawer();
                      _exitApp();
                    },
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 16, 16),
                    child: Text(
                      'KALLAH POS · Version $_appVersion',
                      key: const ValueKey('kallah-app-version'),
                      style: TextStyle(fontSize: 11, color: p.muted),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Shared mobile navigation: keep the existing shortcuts and More behavior.
  // Only appearance changes; palette remains the single theme source.
  Widget _bottomButton(String id, {bool more = false}) {
    final p = _theme.palette;
    final selected = !more && _selectedId == id;
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            key: ValueKey(more ? 'hub-more' : 'hub-$id'),
            borderRadius: BorderRadius.circular(17),
            onTap: more
                ? () => _scaffoldKey.currentState?.openDrawer()
                : () => _navigate(id),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 170),
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 7),
              decoration: BoxDecoration(
                gradient: selected
                    ? LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [p.primary, p.secondary],
                      )
                    : null,
                borderRadius: BorderRadius.circular(17),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    more ? Icons.apps_rounded : _shortcutIcon(id),
                    color: selected ? p.onPrimary : p.muted,
                    size: 22,
                  ),
                  const SizedBox(height: 3),
                  Text(
                    more ? 'More' : _shortcutTitle(id),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                      color: selected ? p.onPrimary : p.muted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _bottomNavigation() {
    final p = _theme.palette;
    return SafeArea(
      top: false,
      child: Container(
        margin: const EdgeInsets.fromLTRB(10, 0, 10, 7),
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: p.primary.withValues(alpha: 0.12)),
          boxShadow: [
            BoxShadow(
              color: p.primary.withValues(alpha: 0.10),
              blurRadius: 18,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            for (final id in _shortcuts)
              if (_visibleShortcut(id)) _bottomButton(id),
            _bottomButton('more', more: true),
          ],
        ),
      ),
    );
  }

  Widget _workspace() {
    final current = _module(_selectedId);
    final title = _selectedId == 'people' ? 'People' : current?.title ?? 'KALLAH';
    final icon = _selectedId == 'people' ? Icons.groups_outlined : current?.icon ?? Icons.apps;
    final p = _theme.palette;
    return PopScope<void>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleRootBack();
      },
      child: LayoutBuilder(
        builder: (context, layout) {
        final mobile = layout.maxWidth < 620;
        return Listener(
          onPointerDown: (_) => _recordDashboardActivity(),
          onPointerMove: (_) => _recordDashboardActivity(),
          child: Scaffold(
          key: _scaffoldKey,
          drawerScrimColor: Colors.black.withValues(alpha: 0.58),
          drawer: Drawer(
            width: 300,
            backgroundColor: p.sidebar,
            elevation: 16,
            shadowColor: p.primary.withValues(alpha: 0.22),
            clipBehavior: Clip.antiAlias,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.only(
                topRight: Radius.circular(26),
                bottomRight: Radius.circular(26),
              ),
            ),
            child: _menu(topInset: MediaQuery.paddingOf(context).top),
          ),
          appBar: AppBar(
            // The AppBar paints behind its top system/status-bar inset.
            // Use the same palette gradient as the Overall Sales hero.
            backgroundColor: p.primary,
            foregroundColor: p.onPrimary,
            surfaceTintColor: Colors.transparent,
            scrolledUnderElevation: 0,
            systemOverlayStyle: const SystemUiOverlayStyle(
              statusBarColor: Colors.transparent,
              statusBarIconBrightness: Brightness.light,
              statusBarBrightness: Brightness.dark,
            ),
            flexibleSpace: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    p.primary,
                    Color.lerp(p.primary, p.secondary, 0.65)!,
                  ],
                ),
              ),
            ),
            toolbarHeight: mobile ? 72 : 68,
            leading: IconButton(
              key: const ValueKey('open-drawer'),
              icon: const Icon(Icons.menu),
              onPressed: () => _scaffoldKey.currentState?.openDrawer(),
            ),
            titleSpacing: 0,
            title: Row(
              children: [
                Container(
                  key: const ValueKey('kallah-header-logo'),
                  width: 42,
                  height: 42,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: _brand(size: 34),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: p.onPrimary),
                      ),
                      Text(
                        'KALLAH · $_businessName',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 10, color: p.onPrimary.withValues(alpha: 0.86)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: 'Alerts',
                icon: Icon(Icons.warning_amber_outlined, color: p.onPrimary),
                onPressed: () => _showInfo('Alerts', 'Alerts will be connected later.'),
              ),
              IconButton(
                tooltip: 'Help',
                icon: const Icon(Icons.help_outline),
                onPressed: () => _showInfo(
                  'KALLAH Navigation',
                  'Choose a module in the menu or bottom bar. '
                  'More → Layout changes the theme and shortcuts.',
                ),
              ),
            ],
          ),
          // Dashboard மட்டும் JSON-ல் உள்ள KPI/chart data-வை render செய்யும்.
          // மற்ற 14 modules தொடர்ந்து placeholder-ஆகவே இருக்கும்.
          body: Column(
            children: [
              SystemSyncLoadingLine(active: _systemSyncLoading),
              if (_systemNotices.isNotEmpty)
                SystemNoticeBar(
                  notices: _systemNotices,
                  onDismiss: (notice) {
                    final worker = _systemSync;
                    if (worker != null) unawaited(worker.dismiss(notice));
                  },
                ),
              Expanded(
                child: _selectedId == 'dashboard'
                    ? DashboardPage(
                  privacyUnlocked: _dashboardPrivacyUnlocked,
                  privacyAuthenticating: _dashboardPrivacyAuthenticating,
                  onPrivacyToggle: _toggleDashboardPrivacy,
                )
              : Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(icon, color: p.primary, size: 42),
                      const SizedBox(height: 12),
                      Text(title, style: Theme.of(context).textTheme.titleLarge),
                      const SizedBox(height: 5),
                      Text(
                        'Module screen placeholder · functionality later',
                        style: TextStyle(color: p.muted, fontSize: 12),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          bottomNavigationBar: mobile ? _bottomNavigation() : null,
          ),
        );
        },
      ),
    );
  }

  Widget _startupSplash() => Scaffold(
    backgroundColor: Colors.white,
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset(
            _logo,
            key: const ValueKey('kallah-splash-logo'),
            width: 116,
            height: 116,
            fit: BoxFit.contain,
          ),
          const SizedBox(height: 18),
          const Text(
            'KALLAH POS',
            style: TextStyle(
              color: Color(0xFF08265F),
              fontSize: 21,
              fontWeight: FontWeight.w800,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 24),
          const SizedBox(
            width: 23,
            height: 23,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              color: Color(0xFFFF7900),
            ),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'KALLAH POS',
    navigatorKey: _navigatorKey,
    debugShowCheckedModeBanner: false,
    theme: _buildTheme(_theme),
    home: widget._skipActivation
        ? (_loading
            ? _startupSplash()
            : _error != null
                ? Scaffold(
                    body: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: SelectableText('KALLAH modules load ஆகவில்லை: $_error'),
                      ),
                    ),
                  )
                : _workspace())
        : _checkingActivation
            ? _startupSplash()
            : _activationSession == null
                ? ActivationPage(
                    service: _activationService,
                    initialError: _activationError,
                    onActivated: _completeActivation,
                  )
                : _loading
                    ? _startupSplash()
                    : _error != null
                        ? Scaffold(
                            body: Center(
                              child: Padding(
                                padding: const EdgeInsets.all(20),
                                child: SelectableText('KALLAH modules load ஆகவில்லை: $_error'),
                              ),
                            ),
                          )
                        : _workspace(),
  );
}

// Drawer-ன் Layout page: 8 preset cards + icon rearrange.
class _LayoutPage extends StatefulWidget {
  const _LayoutPage({
    required this.businessName,
    required this.initialTheme,
    required this.onChooseTheme,
    required this.onRearrange,
  });

  final String businessName;
  final _ThemePreset initialTheme;
  final Future<bool> Function(_ThemePreset) onChooseTheme;
  final Future<void> Function() onRearrange;

  @override
  State<_LayoutPage> createState() => _LayoutPageState();
}

class _LayoutPageState extends State<_LayoutPage> {
  late _ThemePreset _selected;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _selected = widget.initialTheme;
  }

  Future<void> _choose(_ThemePreset preset) async {
    if (_saving) return;
    setState(() {
      _selected = preset;
      _saving = true;
    });
    final saved = await widget.onChooseTheme(preset);
    if (!mounted) return;
    setState(() => _saving = false);
    if (!saved) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Theme applied, but save failed.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = _selected.palette;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Layout'),
            Text(
              'KALLAH · ${widget.businessName}',
              style: TextStyle(fontSize: 11, color: p.muted),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Choose your theme', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 7),
          const Text('Tap a theme to apply and save it on this device.'),
          const SizedBox(height: 15),
          LayoutBuilder(
            builder: (context, size) {
              final cols = size.maxWidth > 760 ? 4 : 2;
              const spacing = 12.0;
              final width = (size.maxWidth - spacing * (cols - 1)) / cols;
              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: [
                  for (final preset in _ThemePreset.values)
                    SizedBox(
                      width: width,
                      child: _ThemePreview(
                        preset: preset,
                        selected: _selected == preset,
                        onTap: _saving ? null : () => _choose(preset),
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 14),
          Text(
            'Selected: ${_selected.title}',
            style: TextStyle(color: p.primary, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 25),
          const Divider(),
          const SizedBox(height: 10),
          Text('Bottom navigation', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 9),
          Card(
            child: ListTile(
              key: const ValueKey('layout-icon-rearrange'),
              leading: Icon(Icons.drag_indicator, color: p.primary),
              title: const Text('Icon rearrange'),
              subtitle: const Text('Add, remove or drag shortcuts · 3–6 icons · More fixed'),
              trailing: const Icon(Icons.chevron_right),
              onTap: widget.onRearrange,
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'Theme colors change the app background, text, selected menus, '
            'buttons and icons. The original logo colors stay the same.',
          ),
        ],
      ),
    );
  }
}

class _ThemePreview extends StatelessWidget {
  const _ThemePreview({
    required this.preset,
    required this.selected,
    required this.onTap,
  });
  final _ThemePreset preset;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = preset.palette;
    return Material(
      color: p.background,
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        key: ValueKey('theme-${preset.name}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(15),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(15),
            border: Border.all(
              color: selected ? p.primary : p.muted.withValues(alpha: 0.3),
              width: selected ? 2 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Image.asset(_logo, width: 28, height: 28),
                  const Spacer(),
                  Icon(
                    selected ? Icons.check_circle : Icons.circle_outlined,
                    size: 20,
                    color: p.primary,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(color: p.primary, height: 5, width: 35),
              const SizedBox(height: 11),
              Text(
                preset.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: p.ink,
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                preset.description,
                maxLines: 2,
                style: TextStyle(color: p.muted, fontSize: 10),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  for (final color in <Color>[p.background, p.ink, p.primary, p.secondary])
                    Padding(
                      padding: const EdgeInsets.only(right: 5),
                      child: CircleAvatar(
                        radius: 8,
                        backgroundColor: color,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Shortcuts: 2-5 user-selected; 'More' button always last and cannot be deleted.
class _IconArrangePage extends StatefulWidget {
  const _IconArrangePage({
    required this.businessName,
    required this.current,
    required this.options,
    required this.titleFor,
    required this.iconFor,
    required this.onSave,
  });

  final String businessName;
  final List<String> current;
  final List<String> options;
  final String Function(String) titleFor;
  final IconData Function(String) iconFor;
  final Future<bool> Function(List<String>) onSave;

  @override
  State<_IconArrangePage> createState() => _IconArrangePageState();
}

class _IconArrangePageState extends State<_IconArrangePage> {
  late List<String> _selected;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _selected = List<String>.of(widget.current);
  }

  void _reorder(int oldIndex, int newIndex) {
    setState(() {
      final id = _selected.removeAt(oldIndex);
      _selected.insert(newIndex, id);
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    final saved = await widget.onSave(List<String>.of(_selected));
    if (!mounted) return;
    setState(() => _saving = false);
    if (saved) {
      Navigator.of(context).pop();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Save ஆகவில்லை. 2–5 enabled shortcuts தேவை.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final available = widget.options.where((id) => !_selected.contains(id));
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Navigation layout'),
            Text(
              'KALLAH · ${widget.businessName}',
              maxLines: 1,
              style: const TextStyle(fontSize: 11),
            ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
        children: [
          Text('Your shortcuts', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 5),
          Text('${_selected.length + 1} icons including More · long-press drag to reorder'),
          const SizedBox(height: 14),
          ReorderableListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            itemCount: _selected.length,
            onReorderItem: _reorder,
            itemBuilder: (context, index) {
              final id = _selected[index];
              return Card(
                key: ValueKey('layout-item-$id'),
                child: ListTile(
                  leading: Icon(widget.iconFor(id)),
                  title: Text(widget.titleFor(id)),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_selected.length > 2)
                        IconButton(
                          tooltip: 'Remove $id',
                          onPressed: () => setState(() => _selected.removeAt(index)),
                          icon: const Icon(Icons.remove_circle_outline),
                        ),
                      ReorderableDragStartListener(
                        index: index,
                        child: const Icon(Icons.drag_handle),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          const Card(
            child: ListTile(
              leading: Icon(Icons.apps_outlined),
              title: Text('More'),
              subtitle: Text('Always last · cannot remove'),
              trailing: Icon(Icons.lock_outline),
            ),
          ),
          const SizedBox(height: 18),
          Text('Add another shortcut', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          for (final id in available)
            Card(
              child: ListTile(
                leading: Icon(widget.iconFor(id)),
                title: Text(widget.titleFor(id)),
                trailing: IconButton(
                  tooltip: 'Add $id',
                  icon: const Icon(Icons.add_circle_outline),
                  onPressed: _selected.length >= 5
                      ? null
                      : () => setState(() => _selected.add(id)),
                ),
                onTap: _selected.length >= 5
                    ? null
                    : () => setState(() => _selected.add(id)),
              ),
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
          child: Row(
            children: [
              OutlinedButton(
                onPressed: _saving
                    ? null
                    : () => setState(() {
                          _selected = _defaultShortcuts
                              .where(widget.options.contains)
                              .toList();
                        }),
                child: const Text('Reset'),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  key: const ValueKey('save-layout'),
                  onPressed: _saving ? null : _save,
                  icon: const Icon(Icons.check),
                  label: const Text('Save layout'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
