import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:sqflite_ffi/sqflite_ffi.dart' show sqfliteDatabaseFactoryFfi;

import 'activation/Page.dart';
import 'Secret Page/secret_page.dart';
import 'Secret Page/secret_db_service.dart';
import 'activation/activation_service.dart';
import 'activation/secure_device_store.dart';
import 'core/common/app_data_provider.dart';
import 'core/config/release_channel.dart';
import 'core/common/feedback/in_app_feedback_recorder.dart';
import 'core/common/test_page.dart';
import 'core/common/notification/notification_engine.dart';
import 'core/common/notification/notification_native_adapter.dart';
import 'core/common/whatsapp_share.dart';
import 'core/common/instagram_share.dart';
import 'core/common/controlling/controlling_engine.dart';
import 'core/common/device_data_access/device_data_request_engine.dart';
import 'core/common/sync/business_transaction/business_transaction_engine.dart';
import 'core/common/sync/infrastructure/infrastructure_engine.dart';
import 'core/common/sync/sync_center_sheet.dart';
import 'core/common/sync/sync_policy.dart';
import 'core/common/sync/system_sync/system_sync_engine.dart';
import 'core/database/app_database.dart';
import 'core/database/database_tables.dart';
import 'features/administration/administration_page.dart';
import 'features/assets/assets_page.dart';
import 'features/branches/branches_page.dart';
import 'features/cash/cash_page.dart';
import 'features/credit_dues/credit_dues_page.dart';
import 'features/customers/customers_page.dart';
import 'features/dashboard/dashboard_page.dart';
import 'features/employees/employees_page.dart';
import 'features/expenses/expenses_page.dart';
import 'features/inventory/inventory_page.dart';
import 'features/orders/orders_page.dart';
import 'features/purchase/purchase_page.dart';
import 'features/reports/reports_page.dart';
import 'features/returns/returns_page.dart';
import 'features/sales/sales_page.dart';
import 'features/suppliers/suppliers_page.dart';
import 'menu/menu_drawer.dart';
import 'menu/menu_style.dart';
import 'menu/menu_style_preview.dart';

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

// Adapter: both drawer styles reuse the selected application colour theme.
MenuPalette _asMenuPalette(_Colors p) => MenuPalette(
  primary: p.primary,
  secondary: p.secondary,
  ink: p.ink,
  muted: p.muted,
  background: p.background,
  sidebar: p.sidebar,
  selected: p.selected,
  card: p.card,
  onPrimary: p.onPrimary,
  brightness: p.brightness,
);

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
    textTheme:
        (p.brightness == Brightness.dark
                ? Typography.material2021().white
                : Typography.material2021().black)
            .apply(bodyColor: p.ink, displayColor: p.ink),
  );
}

// After device activation, module title/icon/group/order/visibility all come
// from app_modules SQLite. JSON serves only pre-activation previews or seeds.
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
// Active navigation never reads the module JSON files directly.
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
  // Match the Android launcher label in Recents before activation as well.
  static const appTitle = releaseChannel == 'dev'
      ? 'KALLAH POS DEV'
      : releaseChannel == 'tst'
          ? 'KALLAH POS TST'
          : 'KALLAH POS';

  // A minimized Windows process can continue syncing. Dashboard privacy
  // still locks independently, and detaching always stops the controller.
  static bool keepsSyncRunning(
    AppLifecycleState state,
    TargetPlatform platform,
  ) =>
      state == AppLifecycleState.resumed ||
      (!kIsWeb &&
          platform == TargetPlatform.windows &&
          (state == AppLifecycleState.inactive || state == AppLifecycleState.hidden));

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

class _KallahAppState extends State<KallahApp>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  final _scaffoldMessengerKey = GlobalKey<ScaffoldMessengerState>();
  final _feedbackCaptureKey = GlobalKey();
  late final FeedbackRecordingController _feedbackRecorder;
  bool _feedbackWasActive = false;
  DateTime? _lastBackPressedAt;
  final _navigatorKey = GlobalKey<NavigatorState>();
  final AppDataProvider _provider = AppDataProvider.shared;
  final ActivationService _activationService = ActivationService();
  final LocalAuthentication _localAuthentication = LocalAuthentication();
  bool _desktopSidebarExpanded =
      !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;
  bool _workspaceFullscreen = false;
  String? _pendingCashAction;
  static const MethodChannel _windowThemeChannel = MethodChannel(
    'kallah/window_theme',
  );
  Timer? _dashboardPrivacyIdleTimer;
  bool _dashboardPrivacyUnlocked = false;
  bool _dashboardPrivacyAuthenticating = false;
  ActivationSession? _activationSession;
  AppDatabase? _database;
  ControllingEngine? _controller;
  bool _systemSyncLoading = false;
  bool _manualSyncInProgress = false;
  late final AnimationController _syncRotationController;
  bool _stockShareBusy = false;
  final TextEditingController _stockWhatsappNumber = TextEditingController();
  final TextEditingController _instagramMetaAppId = TextEditingController();
  List<SystemNotice> _systemNotices = [];
  NotificationEngine? _notifications;
  PlatformNotificationNativeAdapter? _nativeNotificationAdapter;
  StreamSubscription<NotificationEntry>? _nativeTapSubscription;
  bool _pendingNativeDrawer = false;
  StreamSubscription<List<NotificationEntry>>? _notificationSubscription;
  StreamSubscription<NotificationEntry>? _popupSubscription;
  List<NotificationEntry> _notificationEntries = const [];
  List<NotificationEntry> get _localNotifications =>
      _notificationEntries.where((n) => !n.isSystemNotice).toList();
  int get _notificationUnread =>
      _localNotifications.where((n) => !n.read).length +
      _systemNotices
          .where(
            (n) => !_notificationEntries.any(
              (e) => e.isSystemNotice && e.eventKey == n.id && e.read,
            ),
          )
          .length;
  Timer? _activationExpiryTimer;
  Timer? _secretAccessTapResetTimer;
  int _secretAccessTapCount = 0;
  bool _requestingSecretAccess = false;
  bool _checkingActivation = true;
  String? _activationError;
  Timer? _deviceRetryTimer;
  bool _awaitingDeviceCheck = false;
  List<_Module> _modules = <_Module>[];
  List<String> _shortcuts = List<String>.of(_defaultShortcuts);
  _ThemePreset _theme = _ThemePreset.coral;
  KallahMenuStyle _menuStyle = KallahMenuStyle.premiumCurve;
  String _businessName = 'Your business';
  String? _currentUserRoleCode;
  String _appVersion = 'Unavailable';

  String get _currentUserRoleLabel =>
      switch (_currentUserRoleCode?.toUpperCase()) {
        'OWNER' => 'Owner',
        'MANAGER' => 'Manager',
        'SENIOR_EMPLOYEE' => 'Senior Employee',
        'EMPLOYEE' => 'Employee',
        _ => 'Not assigned',
      };
  String _selectedId = 'dashboard';
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _syncRotationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _feedbackRecorder = FeedbackRecordingController(
      skipPlatformChannels: widget._skipActivation,
    )..addListener(_onFeedbackRecorderChanged);
    WidgetsBinding.instance.addObserver(this);
    unawaited(_syncWindowsTitleBar());
    unawaited(_loadAppVersion());
    if (widget._skipActivation) {
      _checkingActivation = false;
      _initialize();
    } else {
      _restoreActivation();
    }
  }

  // Windows 11 native caption follows the active Flutter theme.
  // Unsupported systems keep the OS appearance without affecting the app.
  Future<void> _syncWindowsTitleBar() async {
    if (kIsWeb || !Platform.isWindows) return;
    final p = _theme.palette;
    try {
      await _windowThemeChannel.invokeMethod<bool>(
        'setTitleBarColors',
        <String, int>{
          'background': p.primary.toARGB32() & 0x00FFFFFF,
          'foreground': p.onPrimary.toARGB32() & 0x00FFFFFF,
        },
      );
    } catch (_) {
      // Native title decoration is optional.
    }
  }

  Future<void> _loadAppVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (mounted) {
        setState(
          () => _appVersion = info.version.replaceFirst(RegExp(r'\.0$'), ''),
        );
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
    if (state != AppLifecycleState.resumed &&
        !_dashboardPrivacyAuthenticating) {
      _lockDashboardPrivacy();
    }
    if (KallahApp.keepsSyncRunning(state, defaultTargetPlatform)) {
      _controller?.resume();
    } else {
      _controller?.pause();
    }
    if (state == AppLifecycleState.resumed && _awaitingDeviceCheck) {
      _retryDeviceCheck();
      return;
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

  Future<bool> _requestDashboardPrivacyUnlock() async {
    if (_dashboardPrivacyUnlocked) return true;
    if (_dashboardPrivacyAuthenticating) return false;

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
    } on LocalAuthException catch (error) {
      // local_auth_windows maps Windows Hello NotConfiguredForUser to
      // noBiometricsEnrolled. Keep cancellation, policy and device errors locked.
      // Dashboard role and plan access remain enforced by DashboardPage.
      authenticated = !kIsWeb &&
          defaultTargetPlatform == TargetPlatform.windows &&
          error.code == LocalAuthExceptionCode.noBiometricsEnrolled;
    } catch (_) {
      authenticated = false;
    }

    if (!mounted) return false;
    setState(() {
      _dashboardPrivacyAuthenticating = false;
      _dashboardPrivacyUnlocked = authenticated && _selectedId == 'dashboard';
    });
    if (_dashboardPrivacyUnlocked) _recordDashboardActivity();
    return _dashboardPrivacyUnlocked;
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
      userId: session.userId,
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
        hostedTenantName: hosted.tenantName,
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

  Future<void> _reloadSystemModules() async {
    final loaded = await _readModuleAssets(_provider);
    String? refreshedBusinessName;
    String? refreshedUserRole;
    var userRoleRead = false;
    try {
      final business = await _provider.read('business');
      final name = business is Map ? business['name'] : null;
      if (name is String && name.trim().isNotEmpty) {
        refreshedBusinessName = name.trim();
      }
    } catch (_) {
      // Keep existing business label if read fails transiently.
    }
    try {
      final database = _database;
      if (database != null) {
        refreshedUserRole = await database.readCurrentUserRole();
        userRoleRead = true;
      }
    } catch (_) {
      // Keep the last verified device role if the roster is temporarily unreadable.
    }
    if (!mounted) return;
    _provider.notifyCatalogChanged();
    setState(() {
      _modules = loaded;
      if (refreshedBusinessName != null) {
        _businessName = refreshedBusinessName;
      }
      if (userRoleRead) _currentUserRoleCode = refreshedUserRole;
      if ((_selectedId == 'people' && !_peopleEnabled) ||
          (_selectedId != 'people' &&
              !_enabledModules.any((m) => m.id == _selectedId))) {
        _selectedId = _enabledModules.any((m) => m.id == 'dashboard')
            ? 'dashboard'
            : (_enabledModules.isEmpty ? '' : _enabledModules.first.id);
      }
    });
    _controller?.selectPage(_selectedId);
    final engine = _notifications;
    if (engine != null) unawaited(engine.refresh().catchError((Object _) {}));
  }

  BackendTransport? _v2Transport;

  void _startController(
    AppDatabase database,
    ActivationSession session, {
    required String installationUid,
  }) {
    _provider.bindDatabase(database);
    final verifier = SignedEnvelopeVerifier.forEnvironment(session.environment);
    final transport = verifier.configured
        ? BackendTransport(
            sessionProvider: _activationService.sessionForSync,
            refreshSession: _activationService.refreshSessionAfterRejection,
          )
        : null;
    _v2Transport = transport;
    final writeLeases = verifier.configured
        ? WriteLeaseAuthority.pinned(
            installation: installationUid,
            verifier: verifier,
          )
        : null;
    final replica = transport != null
        ? HttpBusinessReplica.customerPilot(
            transport: transport,
            installation: installationUid,
            verifier: verifier,
          )
        : null;
    final commandChannel = transport != null
        ? HttpDeviceCommandChannel.pinned(
            transport: transport,
            proof: HttpBusinessReplica.installationProof(installationUid),
            installation: installationUid,
            database: database,
            verifier: verifier,
          )
        : null;
    NotificationEngine? notificationEngine;
    if (database.userId != null &&
        database.deviceId != null &&
        database.tenantUid?.isNotEmpty == true &&
        database.branchUid?.isNotEmpty == true) {
      final nativeAdapter =
          !kIsWeb && (Platform.isAndroid || Platform.isWindows)
          ? (_nativeNotificationAdapter ??= PlatformNotificationNativeAdapter())
          : null;
      final engine = NotificationEngine.forSession(
        database,
        nativeAdapter: nativeAdapter,
      );
      notificationEngine = engine;
      _notifications = engine;
      engine.attach();
      engine.registerAction('notification.test', (_) async {
        if (!mounted || !identical(_notifications, engine)) return false;
        _scaffoldMessengerKey.currentState?.showSnackBar(
          const SnackBar(content: Text('Notification test action executed')),
        );
        return true;
      });
      engine.registerAction('sync.open_center', (_) async {
        final ctrl = _controller;
        if (!mounted || ctrl == null) return false;
        if (_scaffoldKey.currentState?.isEndDrawerOpen == true) {
          Navigator.of(context).pop();
        }
        unawaited(
          showSyncCenterSheet(
            context,
            controller: ctrl,
            triggerSyncOnOpen: false,
          ),
        );
        return true;
      });
      _notificationSubscription = engine.watchNotifications().listen((entries) {
        if (mounted && identical(_notifications, engine)) {
          setState(() => _notificationEntries = entries);
        }
      });
      _nativeTapSubscription = engine.nativeTaps.listen((entry) {
        if (!mounted || !identical(_notifications, engine)) return;
        // A validated native tap opens the drawer, never a business action.
        _pendingNativeDrawer = true;
        _showPendingNativeDrawer();
      });
      _popupSubscription = engine.popups.listen((entry) {
        if (!mounted || !identical(_notifications, engine)) return;
        _scaffoldMessengerKey.currentState?.showSnackBar(
          SnackBar(content: Text(entry.title)),
        );
        if (engine.preferences.sound)
          unawaited(
            SystemSound.play(SystemSoundType.click).catchError((Object _) {}),
          );
        if (engine.preferences.vibration)
          unawaited(HapticFeedback.lightImpact().catchError((Object _) {}));
      });
    }
    final worker = ControllingEngine(
      notifications: notificationEngine,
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
      replica: replica,
      writeLeases: writeLeases,
      commandChannel: commandChannel,
      infrastructureTransport: transport,
    );
    _controller = worker;
    worker.selectPage(_selectedId);
    final state = WidgetsBinding.instance.lifecycleState;
    if (state == null || KallahApp.keepsSyncRunning(state, defaultTargetPlatform)) {
      worker.resume();
    }
  }

  void _showPendingNativeDrawer() {
    if (!_pendingNativeDrawer ||
        !mounted ||
        _loading ||
        _activationSession == null)
      return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_pendingNativeDrawer || _activationSession == null)
        return;
      if (_workspaceFullscreen) {
        setState(() => _workspaceFullscreen = false);
        _showPendingNativeDrawer();
        return;
      }
      final scaffold = _scaffoldKey.currentState;
      if (scaffold == null) return;
      _pendingNativeDrawer = false;
      scaffold.openEndDrawer();
    });
  }

  Future<void> _cancelUnscopedNativeNotifications() async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      final adapter = _nativeNotificationAdapter ??=
          PlatformNotificationNativeAdapter();
      await adapter.initialize((_) {});
      await adapter.cancelAll();
    } catch (_) {
      // OS cancellation can fail; native notifications contain only generic text.
    }
  }

  Future<void> _stopController({bool revokeNative = false}) async {
    final worker = _controller;
    final notifications = _notifications;
    _controller = null;
    _notifications = null;
    _pendingNativeDrawer = false;
    await _nativeTapSubscription?.cancel();
    _nativeTapSubscription = null;
    if (revokeNative) {
      if (notifications != null) {
        await notifications.revokeNativeNotifications();
      } else {
        await _cancelUnscopedNativeNotifications();
      }
    }
    await _notificationSubscription?.cancel();
    await _popupSubscription?.cancel();
    _notificationSubscription = null;
    _popupSubscription = null;
    _notificationEntries = const [];
    final transport = _v2Transport;
    _v2Transport = null;
    _provider.bindDatabase(null);
    _systemSyncLoading = false;
    _systemNotices = [];
    await worker?.dispose();
    transport?.close();
  }

  void _retryDeviceCheck() {
    if (!mounted || _checkingActivation || !_awaitingDeviceCheck) return;
    _deviceRetryTimer?.cancel();
    setState(() {
      _awaitingDeviceCheck = false;
      _checkingActivation = true;
    });
    unawaited(_restoreActivation());
  }

  void _showDeviceCheckError(Object error) {
    _deviceRetryTimer?.cancel();
    setState(() {
      _checkingActivation = false;
      _activationError = error.toString();
      _awaitingDeviceCheck = error is ActivationException && error.retryDeviceCheck;
    });
    if (_awaitingDeviceCheck) {
      _deviceRetryTimer = Timer(const Duration(seconds: 30), () {
        if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
          _retryDeviceCheck();
        }
      });
    }
  }

  Widget _deviceCheckPage() => Scaffold(
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off_outlined, size: 36),
              const SizedBox(height: 12),
              const Text('Connect to verify this device'),
              const SizedBox(height: 8),
              const Text(
                'Checking your saved sign-in again in 30 seconds.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _retryDeviceCheck,
                icon: const Icon(Icons.refresh),
                label: const Text('Retry now'),
              ),
              TextButton(
                onPressed: () {
                  _deviceRetryTimer?.cancel();
                  setState(() => _awaitingDeviceCheck = false);
                },
                child: const Text('Use activation details'),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Future<void> _restoreActivation() async {
    AppDatabase? database;
    try {
      final storedSession = await _activationService.restoreSession();
      ActivationSession? session;
      String? installationUid;
      if (storedSession != null) {
        session = await _activationService.validateDeviceSession(storedSession);
        installationUid = await _activationService.installationInstanceId();
        database = await _openEncryptedDatabase(session);
        await _ensureHostedBranch(database, session);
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
      if (session != null && database != null && installationUid != null) {
        _startController(database, session, installationUid: installationUid);
        _scheduleActivationExpiryCheck();
        _initialize();
      } else {
        await _cancelUnscopedNativeNotifications();
      }
    } catch (error) {
      await _cancelUnscopedNativeNotifications();
      await database?.close();
      if (!mounted) return;
      _showDeviceCheckError(error);
    }
  }

  Future<void> _completeActivation(ActivationSession session) async {
    // Activation success-க்கு பிறகு current device/license status-ஐ hosting-ல் உறுதி செய்.
    // Fresh activation session-ஐ பழைய stored (revoked/expired) session override செய்யக் கூடாது.
    final verifiedSession = await _activationService.validateDeviceSession(
      session,
      preferStoredSession: false,
    );
    final installationUid = await _activationService.installationInstanceId();
    final database = await _openEncryptedDatabase(verifiedSession);
    try {
      await _ensureHostedBranch(database, verifiedSession);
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
      _currentUserRoleCode = null;
      _checkingActivation = false;
      _activationError = null;
      _loading = true;
      _error = null;
    });
    _startController(
      database,
      verifiedSession,
      installationUid: installationUid,
    );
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
      final verified = await _activationService.validateDeviceSession(session);
      final database = _database;
      if (database == null) {
        throw StateError('Encrypted database is not open');
      }
      await _ensureHostedBranch(database, verified);
      if (!mounted) return;
      setState(() => _activationSession = verified);
    } catch (error) {
      if (error is! ActivationException || !error.requiresActivation) {
        if (mounted) {
          _scaffoldMessengerKey.currentState?.showSnackBar(
            SnackBar(content: Text('Device check could not finish. $error')),
          );
        }
        return;
      }
      _activationExpiryTimer?.cancel();
      await _stopController(revokeNative: true);
      final database = _database;
      _database = null;
      await database?.close();
      if (!mounted) return;
      _activationSession = null;
      _currentUserRoleCode = null;
      _loading = true;
      _showDeviceCheckError(error);
    } finally {
      _activationCheckInProgress = false;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _deviceRetryTimer?.cancel();
    _dashboardPrivacyIdleTimer?.cancel();
    _activationExpiryTimer?.cancel();
    _secretAccessTapResetTimer?.cancel();
    _feedbackRecorder.removeListener(_onFeedbackRecorderChanged);
    _feedbackRecorder.dispose();
    _syncRotationController.dispose();
    final database = _database;
    unawaited(_stopController().then((_) => database?.close()));
    _activationService.dispose();
    _stockWhatsappNumber.dispose();
    _instagramMetaAppId.dispose();
    super.dispose();
  }

  // Activated menu is sourced exclusively from local SQLite app_modules.
  Future<void> _initialize() async {
    try {
      final modules = await _readModuleAssets(_provider);
      final business = await _provider.read('business');
      final name = business is Map ? business['name'] : null;
      if (name is! String || name.trim().isEmpty) {
        throw const FormatException('business.json-ல் name தேவை');
      }

      String? storedTheme;
      String? storedMenuStyle;
      List<String>? storedShortcuts;
      try {
        final savedTheme = await _provider.read('ui.theme');
        final savedMenuStyle = await _provider.read('ui.menu_style');
        final savedShortcuts = await _provider.read('ui.shortcuts');
        if (savedTheme is String) storedTheme = savedTheme;
        if (savedMenuStyle is String) storedMenuStyle = savedMenuStyle;
        if (savedShortcuts is List<String>) storedShortcuts = savedShortcuts;
      } catch (_) {
        // Preferences-ஐ படிக்க முடியாவிட்டாலும் app navigation ஓடட்டும்.
      }

      String? currentUserRoleCode;
      try {
        currentUserRoleCode = await _database?.readCurrentUserRole();
      } catch (_) {
        // Role is optional until the first complete branch roster sync.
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
        _menuStyle = KallahMenuStyle.fromStorage(storedMenuStyle);
        _shortcuts = shortcuts;
        _businessName = name.trim();
        _currentUserRoleCode = currentUserRoleCode;
        _selectedId = _enabledModules.any((m) => m.id == 'dashboard')
            ? 'dashboard'
            : (_enabledModules.isEmpty ? '' : _enabledModules.first.id);
        _loading = false;
      });
      _controller?.selectPage(_selectedId);
      _showPendingNativeDrawer();
      unawaited(_syncWindowsTitleBar());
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

  bool get _peopleEnabled => _enabledModules.any(
    (m) => const {'customers', 'suppliers', 'employees'}.contains(m.id),
  );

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
    setState(() {
      _selectedId = id;
      _workspaceFullscreen = false;
    });
    _controller?.selectPage(id);
  }

  void _handleDashboardQuickAction(String moduleId, String actionId) {
    if (moduleId != 'people' && _module(moduleId) == null) return;
    if (actionId == 'cash.open_register') {
      setState(() => _pendingCashAction = 'open_register');
    }
    _navigate(moduleId);
  }

  Future<bool> _chooseTheme(_ThemePreset next) async {
    setState(() => _theme = next);
    unawaited(_syncWindowsTitleBar());
    try {
      await _provider.write('ui.theme', data: next.name);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> _chooseMenuStyle(KallahMenuStyle next) async {
    try {
      await _provider.write('ui.menu_style', data: next.id);
      if (!mounted) return true;
      setState(() => _menuStyle = next);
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

  // Temporary visual sandbox; the page itself contains no business logic.
  Future<void> _openTest() async {
    await _navigatorKey.currentState!.push<void>(
      MaterialPageRoute(
        builder: (_) => TestPage(
          shareTestBuilder: (_) => _stockShareTestPage(),
          notificationEngine: _notifications,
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
          initialMenuStyle: _menuStyle,
          onChooseMenuStyle: _chooseMenuStyle,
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
              if (!mounted ||
                  _activationSession == null ||
                  !identical(_database, activeDatabase)) {
                throw StateError('POS activation expired. Access denied.');
              }
              // Reuse the exact activation-bound SQLCipher connection.
              await activeDatabase.open();
              if (!mounted ||
                  _activationSession == null ||
                  !identical(_database, activeDatabase)) {
                throw StateError('Device session expired. Access denied.');
              }
              consoleActive = true;
              return SecretDbService(
                activeDatabase,
                controller: _controller,
                isActive: () =>
                    consoleActive &&
                    mounted &&
                    _activationSession != null &&
                    identical(_database, activeDatabase),
              );
            },
            onConsoleExit: () {
              consoleActive = false;
              if (!mounted) return;
              _lockDashboardPrivacy();
              _navigate('dashboard');
            },
          ),
        ),
      );
      // The verified local DB editor may change module title/visibility.
      // Refresh menus immediately on return; do not query hosting.
      if (mounted && _database != null) await _reloadSystemModules();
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
    if (_workspaceFullscreen) {
      setState(() => _workspaceFullscreen = false);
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
      errorBuilder: (_, _, _) =>
          Icon(Icons.currency_rupee, size: size, color: _theme.palette.primary),
    ),
  );

  // Menu visuals live under lib/menu; actions and enabled modules stay here.
  Widget _menu({
    required double topInset,
    bool compact = false,
    bool permanent = false,
  }) => MenuDrawer(
    style: _menuStyle,
    palette: _asMenuPalette(_theme.palette),
    groups: _groups,
    modules: [
      for (final module in _enabledModules)
        MenuModule(
          id: module.id,
          title: module.title,
          group: module.group,
          icon: module.icon,
        ),
    ],
    selectedId: _selectedId,
    businessName: _businessName,
    currentUserRole: _currentUserRoleLabel,
    logoAsset: _logo,
    topInset: topInset,
    compact: compact,
    onNavigate: (id) {
      _scaffoldKey.currentState?.closeDrawer();
      _navigate(id);
    },
    onLayout: () {
      _scaffoldKey.currentState?.closeDrawer();
      unawaited(_openLayout());
    },
    onExit: () {
      _scaffoldKey.currentState?.closeDrawer();
      unawaited(_exitApp());
    },
    onClose: permanent
        ? () =>
              setState(() => _desktopSidebarExpanded = !_desktopSidebarExpanded)
        : () => _scaffoldKey.currentState?.closeDrawer(),
    onSecretTap: _recordSecretAccessTap,
  );

  Future<void> _openAboutLink(Uri uri) async {
    try {
      if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
    } catch (_) {
      // A device may not have an email client or browser installed.
    }
    if (!mounted) return;
    final context = _navigatorKey.currentContext;
    if (context != null) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('No app available to open this link.')),
      );
    }
  }

  Widget _aboutLink({
    required String keyName,
    required String text,
    required Uri target,
  }) {
    return TextButton(
      key: ValueKey(keyName),
      style: TextButton.styleFrom(
        foregroundColor: _theme.palette.primary,
        padding: EdgeInsets.zero,
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      ),
      onPressed: () => unawaited(_openAboutLink(target)),
      child: Text(text),
    );
  }

  Widget _aboutInfoRow(String prefix, Widget value) => Padding(
    padding: const EdgeInsets.only(bottom: 5),
    child: Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 3,
      children: [
        Text(prefix, style: const TextStyle(fontSize: 14)),
        value,
      ],
    ),
  );

  void _showAbout() {
    showDialog<void>(
      context: _navigatorKey.currentContext!,
      builder: (dialog) => AlertDialog(
        title: const Text('About KALLAH POS'),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 350),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _aboutInfoRow(
                'Developed by',
                _aboutLink(
                  keyName: 'about-developer-link',
                  text: 'dnatechy',
                  target: Uri.parse('https://dnatechy.com'),
                ),
              ),
              _aboutInfoRow('Product:', const Text('KALLAH')),
              _aboutInfoRow('Version:', Text(_appVersion)),
              _aboutInfoRow(
                'Website:',
                _aboutLink(
                  keyName: 'about-website-link',
                  text: 'https://kallah.in',
                  target: Uri.parse('https://kallah.in'),
                ),
              ),
              _aboutInfoRow(
                'Support:',
                _aboutLink(
                  keyName: 'about-email-link',
                  text: 'support@dnatechy.com',
                  target: Uri(
                    scheme: 'mailto',
                    path: 'support@dnatechy.com',
                    queryParameters: const {'subject': 'KALLAH POS Support'},
                  ),
                ),
              ),
              _aboutInfoRow('Platforms:', const Text('Android / Windows')),
              const Text('© 2026 DNA Techy', style: TextStyle(fontSize: 14)),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _desktopSidebar() {
    final p = _theme.palette;
    final expanded = _desktopSidebarExpanded;
    final width = expanded ? 300.0 : 76.0;
    return AnimatedContainer(
      key: const ValueKey('desktop-sidebar'),
      duration: const Duration(milliseconds: 210),
      curve: Curves.easeInOutCubic,
      width: width,
      clipBehavior: Clip.hardEdge,
      decoration: BoxDecoration(
        color: p.sidebar,
        border: Border(
          right: BorderSide(color: p.primary.withValues(alpha: 0.16)),
        ),
      ),
      // Keep full menu content at its target width during the reveal animation.
      child: OverflowBox(
        alignment: Alignment.topLeft,
        minWidth: width - 1,
        maxWidth: width - 1,
        child: Column(
          children: [
            Expanded(
              child: _menu(topInset: 0, compact: !expanded, permanent: true),
            ),
            Material(
              color: p.sidebar,
              child: SafeArea(
                top: false,
                child: expanded
                    ? InkWell(
                        key: const ValueKey('menu-about'),
                        onTap: _showAbout,
                        onLongPress: () => unawaited(_openTest()),
                        child: SizedBox(
                          height: 40,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 13),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.info_outline,
                                  size: 20,
                                  color: p.primary,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'About KALLAH POS',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: p.ink,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                Icon(
                                  Icons.chevron_right,
                                  size: 18,
                                  color: p.muted,
                                ),
                              ],
                            ),
                          ),
                        ),
                      )
                    : Tooltip(
                        message: 'About KALLAH POS',
                        child: InkWell(
                          key: const ValueKey('menu-about'),
                          onTap: _showAbout,
                          onLongPress: () => unawaited(_openTest()),
                          child: SizedBox(
                            height: 40,
                            width: double.infinity,
                            child: Icon(
                              Icons.info_outline,
                              size: 20,
                              color: p.primary,
                            ),
                          ),
                        ),
                      ),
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

  // Stock module-only smoke test. No sales rows or customer details are used.
  Future<Uint8List> _stockDemoPdf() async {
    final document = pw.Document();
    document.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        build: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              'KALLAH POS',
              style: pw.TextStyle(fontSize: 26, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 8),
            pw.Text('DUMMY INVOICE - NOT A REAL SALE'),
            pw.Divider(),
            pw.Text('Invoice: DEMO-001'),
            pw.Text('Item: Sample product'),
            pw.Text('Quantity: 2'),
            pw.Text('Unit price: INR 100.00'),
            pw.SizedBox(height: 12),
            pw.Text(
              'Total: INR 200.00',
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 24),
            pw.Text('KALLAH POS WhatsApp PDF sharing test only.'),
          ],
        ),
      ),
    );
    return document.save();
  }

  Future<void> _shareStockTest({required bool pdf}) async {
    if (_stockShareBusy) return;
    final entered = _stockWhatsappNumber.text.trim();
    final recipient = entered.isEmpty ? null : entered;
    setState(() => _stockShareBusy = true);
    try {
      final Uint8List bytes;
      if (pdf) {
        bytes = await _stockDemoPdf();
      } else {
        final image = await rootBundle.load(_logo);
        bytes = image.buffer.asUint8List(
          image.offsetInBytes,
          image.lengthInBytes,
        );
      }
      if (!mounted) return;
      await WhatsAppShare.shareAttachment(
        bytes: bytes,
        filename: pdf ? 'kallah_demo_invoice.pdf' : 'kallah_demo_image.png',
        mimeType: pdf ? 'application/pdf' : 'image/png',
        caption: pdf
            ? 'KALLAH POS test invoice DEMO-001. Dummy total INR 200.'
            : 'KALLAH POS image sharing test. This is a dummy image.',
        contact: recipient,
      );
    } catch (error) {
      if (!mounted) return;
      _scaffoldMessengerKey.currentState?.showSnackBar(
        SnackBar(content: Text('WhatsApp sharing could not start: $error')),
      );
    } finally {
      if (mounted) setState(() => _stockShareBusy = false);
    }
  }

  Future<void> _shareInstagramTest({required bool story}) async {
    if (_stockShareBusy) return;
    setState(() => _stockShareBusy = true);
    try {
      final image = await rootBundle.load(_logo);
      final bytes = image.buffer.asUint8List(
        image.offsetInBytes,
        image.lengthInBytes,
      );
      if (!mounted) return;

      const caption =
          'KALLAH POS Instagram sharing test. '
          'This is a dummy image; no real sale or customer information.';
      if (story) {
        await InstagramShare.shareStory(
          bytes: bytes,
          filename: 'kallah_demo_story.png',
          mimeType: 'image/png',
          caption: caption,
          metaAppId: _instagramMetaAppId.text,
        );
      } else {
        await InstagramShare.sharePost(
          bytes: bytes,
          filename: 'kallah_demo_post.png',
          mimeType: 'image/png',
          caption: caption,
        );
      }
    } catch (error) {
      if (!mounted) return;
      _scaffoldMessengerKey.currentState?.showSnackBar(
        SnackBar(content: Text('Instagram sharing could not start: $error')),
      );
    } finally {
      if (mounted) setState(() => _stockShareBusy = false);
    }
  }

  Widget _stockShareTestPage() => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.share_outlined,
            size: 42,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(height: 12),
          Text(
            'WhatsApp Share Test',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: 280,
            child: TextField(
              key: const ValueKey('stock-whatsapp-number'),
              controller: _stockWhatsappNumber,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(
                labelText: 'WhatsApp number (optional)',
                hintText: '98765 43210',
                helperText: 'For Indian numbers, +91 is added automatically',
                helperMaxLines: 2,
                prefixIcon: Icon(Icons.phone_outlined),
                border: OutlineInputBorder(),
              ),
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: 260,
            child: FilledButton.icon(
              key: const ValueKey('stock-whatsapp-image'),
              onPressed: _stockShareBusy
                  ? null
                  : () => _shareStockTest(pdf: false),
              icon: const Icon(Icons.image_outlined),
              label: const Text('1. Image + Caption'),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: 260,
            child: OutlinedButton.icon(
              key: const ValueKey('stock-whatsapp-pdf'),
              onPressed: _stockShareBusy
                  ? null
                  : () => _shareStockTest(pdf: true),
              icon: const Icon(Icons.picture_as_pdf_outlined),
              label: const Text('2. PDF + Caption'),
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Opens WhatsApp directly (Android). Image captions work as before. '
            'For PDFs, WhatsApp may omit the caption: it is copied so you '
            'can Paste it into WhatsApp before pressing Send.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 26),
          Text(
            'Instagram Share Test',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: 280,
            child: TextField(
              key: const ValueKey('instagram-meta-app-id'),
              controller: _instagramMetaAppId,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Meta App ID (Stories)',
                helperText:
                    'Registered Meta App ID required for Story. '
                    'Leave blank if configured at build time.',
                helperMaxLines: 3,
                prefixIcon: Icon(Icons.key_outlined),
                border: OutlineInputBorder(),
              ),
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: 260,
            child: FilledButton.icon(
              key: const ValueKey('instagram-share-post'),
              onPressed: _stockShareBusy
                  ? null
                  : () => _shareInstagramTest(story: false),
              icon: const Icon(Icons.grid_on_outlined),
              label: const Text('3. Instagram Image Post'),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: 260,
            child: OutlinedButton.icon(
              key: const ValueKey('instagram-share-story'),
              onPressed: _stockShareBusy
                  ? null
                  : () => _shareInstagramTest(story: true),
              icon: const Icon(Icons.auto_stories_outlined),
              label: const Text('4. Instagram Image Story'),
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Opens Instagram directly on Android. The image is prepared '
            'for the Post or Story editor; you choose whether to publish '
            'or save a draft in Instagram. Caption is copied for pasting. '
            'Instagram and a valid Meta App ID (for Stories) are required.',
            textAlign: TextAlign.center,
          ),
        ],
      ),
    ),
  );

  void _onFeedbackRecorderChanged() {
    final active = _feedbackRecorder.isRecording || _feedbackRecorder.isUploading;
    if (active != _feedbackWasActive) {
      _feedbackWasActive = active;
      if (mounted) setState(() {});
    }
  }

  Future<void> _toggleFeedbackRecording() async {
    if (_feedbackRecorder.isRecording) {
      await _feedbackRecorder.stop();
      return;
    }
    await _feedbackRecorder.start(
      captureKey: _feedbackCaptureKey,
      screen: _selectedId,
      appVersion: _appVersion,
      sessionProvider: _activationSession == null
          ? null
          : _activationService.sessionForSync,
      refreshSession: _activationService.refreshSessionAfterRejection,
      notificationEngine: _notifications,
      onCompleted: (result) {
        if (!mounted) return;
        _scaffoldMessengerKey.currentState?.showSnackBar(
          SnackBar(content: Text(result.message)),
        );
      },
    );
  }

  Future<void> _runManualSync() async {
    final worker = _controller;
    if (worker == null || _manualSyncInProgress) return;
    setState(() => _manualSyncInProgress = true);
    _syncRotationController.repeat();
    var completed = false;
    try {
      completed = await worker.retryAllFailedNow();
    } catch (_) {
      completed = false;
    } finally {
      if (mounted) {
        _syncRotationController.stop();
        _syncRotationController.reset();
        setState(() => _manualSyncInProgress = false);
      }
    }
    if (!completed && mounted) {
      _scaffoldMessengerKey.currentState?.showSnackBar(
        SnackBar(
          content: Text(worker.syncStatusMessage),
          action: SnackBarAction(
            label: 'Details',
            onPressed: () => showSyncCenterSheet(
              context,
              controller: worker,
              triggerSyncOnOpen: false,
            ),
          ),
        ),
      );
    }
  }

  Future<void> _clearAllNotifications() async {
    try {
      await _notifications?.clearAll();
    } catch (_) {}
    final worker = _controller;
    if (worker == null) {
      if (mounted) setState(() => _systemNotices = []);
      return;
    }
    await worker.dismissAll();
  }

  Widget _notificationTile(SystemNotice notice, _Colors p) {
    final mandatory = notice.isForceUpdate;
    final icon = switch (notice.kind) {
      'app_update' => Icons.system_update_alt_rounded,
      'license_renewal' => Icons.workspace_premium_outlined,
      'license_extended' => Icons.verified_outlined,
      _ => Icons.notifications_none_rounded,
    };
    final category = switch (notice.kind) {
      'app_update' => 'APP UPDATE',
      'license_renewal' => 'LICENSE RENEWAL',
      'license_extended' => 'LICENSE EXTENDED',
      _ => 'NOTIFICATION',
    };
    return Container(
      key: ValueKey('notification-${notice.id}'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.card ?? p.sidebar,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: p.primary.withValues(alpha: 0.13)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: p.selected,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, color: p.primary, size: 21),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  category,
                  style: TextStyle(
                    color: p.primary,
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        notice.title,
                        style: TextStyle(
                          color: p.ink,
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (mandatory) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: p.primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'REQUIRED',
                          style: TextStyle(
                            color: p.primary,
                            fontSize: 8,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  notice.message,
                  style: TextStyle(color: p.muted, fontSize: 11.5, height: 1.4),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _localNotificationTile(NotificationEntry entry, _Colors p) {
    final icon = switch (entry.priority) {
      NotificationPriority.info => Icons.info_outline,
      NotificationPriority.success => Icons.check_circle_outline,
      NotificationPriority.warning => Icons.warning_amber_rounded,
      NotificationPriority.critical => Icons.error_outline,
    };
    return ListTile(
      key: ValueKey(entry.uid),
      tileColor: p.card ?? p.sidebar,
      leading: Icon(icon, color: p.primary),
      title: Text(
        entry.title,
        style: TextStyle(
          color: p.ink,
          fontWeight: entry.read ? FontWeight.normal : FontWeight.bold,
        ),
      ),
      subtitle: Text(entry.message, style: TextStyle(color: p.muted)),
      onTap: () async {
        final engine = _notifications;
        if (engine == null) return;
        await engine.markAsRead(entry.uid);
        if (entry.actionKey != null) await engine.executeAction(entry.uid);
      },
      trailing: entry.dismissible
          ? IconButton(
              tooltip: 'Clear',
              icon: Icon(Icons.close, color: p.muted),
              onPressed: () async {
                await _notifications?.clear(entry.uid);
              },
            )
          : null,
    );
  }

  Widget _notificationsDrawer(_Colors p) {
    final notices = _systemNotices;
    final local = _localNotifications;
    final total = notices.length + local.length;
    final width = MediaQuery.sizeOf(context).width;
    final hasMandatory = notices.any((notice) => notice.isForceUpdate);
    return Drawer(
      key: const ValueKey('notifications-drawer'),
      width: width < 600 ? (width - 24).clamp(260.0, 300.0).toDouble() : 360,
      backgroundColor: p.sidebar,
      elevation: 16,
      shadowColor: p.primary.withValues(alpha: 0.22),
      clipBehavior: Clip.antiAlias,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(26),
          bottomLeft: Radius.circular(26),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            Container(
              key: const ValueKey('notifications-header'),
              padding: EdgeInsets.fromLTRB(
                18,
                MediaQuery.paddingOf(context).top + 15,
                12,
                15,
              ),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    p.primary,
                    Color.lerp(p.primary, p.secondary, 0.65)!,
                  ],
                ),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(26),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: p.onPrimary.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Icon(
                      Icons.notifications_none_rounded,
                      color: p.onPrimary,
                      size: 23,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Notifications',
                          style: TextStyle(
                            color: p.onPrimary,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '$total notifications · $_notificationUnread unread',
                          style: TextStyle(
                            color: p.onPrimary.withValues(alpha: 0.88),
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('notifications-close'),
                    tooltip: 'Close notifications',
                    onPressed: () =>
                        _scaffoldKey.currentState?.closeEndDrawer(),
                    icon: Icon(Icons.close_rounded, color: p.onPrimary),
                  ),
                ],
              ),
            ),
            Expanded(
              child: total == 0
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(28),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.notifications_off_outlined,
                              size: 42,
                              color: p.muted,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'No notifications',
                              style: TextStyle(
                                color: p.ink,
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              "You're all caught up.",
                              textAlign: TextAlign.center,
                              style: TextStyle(color: p.muted, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView.separated(
                      key: const ValueKey('notifications-list'),
                      padding: const EdgeInsets.all(14),
                      itemCount: total,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        if (index >= notices.length)
                          return _localNotificationTile(
                            local[index - notices.length],
                            p,
                          );
                        final notice = notices[index];
                        return GestureDetector(
                          onTap: () async {
                            for (final entry in _notificationEntries) {
                              if (entry.isSystemNotice &&
                                  entry.eventKey == notice.id) {
                                await _notifications?.markAsRead(entry.uid);
                                break;
                              }
                            }
                          },
                          child: _notificationTile(notice, p),
                        );
                      },
                    ),
            ),
            if (_notificationUnread > 0 && _notifications != null)
              TextButton(
                onPressed: () async {
                  await _notifications?.markAllAsRead();
                },
                child: const Text('Mark All as Read'),
              ),
            if (hasMandatory)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Text(
                  'Required updates cannot be cleared until installed.',
                  style: TextStyle(color: p.muted, fontSize: 10, height: 1.3),
                ),
              ),
            Divider(height: 1, color: p.primary.withValues(alpha: 0.12)),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  key: const ValueKey('notifications-clear-all'),
                  onPressed:
                      !local.any((n) => n.dismissible) &&
                          notices.every((notice) => notice.isForceUpdate)
                      ? null
                      : _clearAllNotifications,
                  icon: const Icon(Icons.delete_sweep_outlined),
                  label: const Text('Clear All'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: p.primary,
                    side: BorderSide(color: p.primary.withValues(alpha: 0.35)),
                    minimumSize: const Size.fromHeight(46),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _triggerAppUpdate(SystemNotice notice) async {
    final worker = _controller;
    if (worker == null || worker.updating) return;
    // This State owns MaterialApp, so its context is above the messenger and
    // navigator. Reuse the app keys for update feedback and confirmation.
    if (!kIsWeb && Platform.isWindows) {
      final dialogContext = _navigatorKey.currentContext;
      if (dialogContext == null) return;
      final confirmed = await showDialog<bool>(
        context: dialogContext,
        barrierDismissible: !notice.isForceUpdate,
        builder: (ctx) => AlertDialog(
          title: Text('Install update (${notice.title})'),
          content: const Text(
            'KALLAH POS will download the verified Windows installer, close '
            'to apply the update. Reopen it from the Windows Start menu when setup finishes.\n\n'
            'Your encrypted database and device activation will remain intact.',
          ),
          actions: [
            if (!notice.isForceUpdate)
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Later'),
              ),
            FilledButton.icon(
              onPressed: () => Navigator.of(ctx).pop(true),
              icon: const Icon(Icons.system_update_alt_rounded, size: 18),
              label: const Text('Install update'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    final ok = await worker.installUpdate(notice);
    if (!ok && mounted && worker.updateError != null) {
      _scaffoldMessengerKey.currentState?.showSnackBar(
        SnackBar(content: Text(worker.updateError!)),
      );
    }
  }

  Widget _workspace() {
    final current = _module(_selectedId);
    final title = _selectedId == 'people'
        ? 'People'
        : current?.title ?? 'KALLAH';
    final icon = _selectedId == 'people'
        ? Icons.groups_outlined
        : current?.icon ?? Icons.apps;
    final p = _theme.palette;
    return PopScope<void>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleRootBack();
      },
      child: LayoutBuilder(
        builder: (context, layout) {
          // Tablet-width screens and all Windows window sizes keep a sidebar.
          final mobile =
              layout.maxWidth < 600 &&
              (kIsWeb || defaultTargetPlatform != TargetPlatform.windows);
          return Listener(
            onPointerDown: (_) => _recordDashboardActivity(),
            onPointerMove: (_) => _recordDashboardActivity(),
            child: Scaffold(
              key: _scaffoldKey,
              drawerScrimColor: Colors.black.withValues(alpha: 0.58),
              drawer: !_workspaceFullscreen && mobile
                  ? Drawer(
                      key: const ValueKey('menu-drawer'),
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
                      child: Column(
                        children: [
                          Expanded(
                            child: _menu(
                              topInset: MediaQuery.paddingOf(context).top,
                            ),
                          ),
                          Material(
                            color: p.sidebar,
                            child: SafeArea(
                              top: false,
                              child: InkWell(
                                key: const ValueKey('menu-about'),
                                onTap: () {
                                  _scaffoldKey.currentState?.closeDrawer();
                                  _showAbout();
                                },
                                onLongPress: () {
                                  _scaffoldKey.currentState?.closeDrawer();
                                  unawaited(_openTest());
                                },
                                child: SizedBox(
                                  height: 40,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 13,
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          Icons.info_outline,
                                          size: 20,
                                          color: p.primary,
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Text(
                                            'About KALLAH POS',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 13,
                                              color: p.ink,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                        Icon(
                                          Icons.chevron_right,
                                          size: 18,
                                          color: p.muted,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  : null,
              endDrawer: _workspaceFullscreen ? null : _notificationsDrawer(p),
              appBar: _workspaceFullscreen
                  ? null
                  : AppBar(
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
                      automaticallyImplyLeading: false,
                      leading: mobile
                          ? IconButton(
                              key: const ValueKey('open-drawer'),
                              tooltip: 'Open menu',
                              icon: const Icon(Icons.menu),
                              onPressed: () =>
                                  _scaffoldKey.currentState?.openDrawer(),
                            )
                          : null,
                      titleSpacing: mobile ? 0 : 18,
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
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                    color: p.onPrimary,
                                  ),
                                ),
                                Text(
                                  'KALLAH · $_businessName',
                                  key: const ValueKey('kallah-header-subtitle'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    color: p.onPrimary.withValues(alpha: 0.92),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      actions: [
                        IconButton(
                          key: const ValueKey('feedback-record-button'),
                          tooltip: _feedbackRecorder.isRecording
                              ? 'Stop feedback recording'
                              : 'Record issue & voice feedback (1 min max)',
                          icon: Icon(
                            _feedbackRecorder.isRecording
                                ? Icons.stop_circle_outlined
                                : Icons.support_agent_outlined,
                            color: p.onPrimary,
                          ),
                          onPressed: _feedbackRecorder.isUploading
                              ? null
                              : () => unawaited(_toggleFeedbackRecording()),
                        ),
                        if (_controller != null)
                          ValueListenableBuilder<SyncHealthSnapshot>(
                            valueListenable: _controller!.syncHealth,
                            builder: (context, snap, _) {
                              final showBadge =
                                  snap.hasAttention || snap.totalUnsynced > 0;
                              final badgeColor = snap.hasAttention
                                  ? Colors.red.shade700
                                  : Colors.amber.shade700;
                              final badgeText = snap.hasAttention
                                  ? (snap.heldCount > 9
                                        ? '!'
                                        : '${snap.heldCount}')
                                  : (snap.totalUnsynced > 99
                                        ? '99+'
                                        : '${snap.totalUnsynced}');
                              final iconData = snap.hasAttention
                                  ? Icons.sync_problem_rounded
                                  : (!snap.isOnline && snap.totalUnsynced > 0)
                                  ? Icons.cloud_off_outlined
                                  : Icons.sync;
                              return Tooltip(
                                message: snap.headline,
                                // Leave long press to the sync details sheet.
                                triggerMode: TooltipTriggerMode.manual,
                                child: GestureDetector(
                                  onLongPress: () => showSyncCenterSheet(
                                    context,
                                    controller: _controller!,
                                    triggerSyncOnOpen: false,
                                  ),
                                  child: IconButton(
                                    key: const ValueKey('sync-button'),
                                    icon: Badge(
                                      isLabelVisible: showBadge,
                                      backgroundColor: badgeColor,
                                      textColor: Colors.white,
                                      label: Text(badgeText),
                                      child: RotationTransition(
                                        turns: _syncRotationController,
                                        child: Icon(iconData, color: p.onPrimary),
                                      ),
                                    ),
                                    onPressed: _manualSyncInProgress
                                        ? null
                                        : () {
                                            if (snap.hasAttention ||
                                                snap.totalUnsynced > 0) {
                                              showSyncCenterSheet(
                                                context,
                                                controller: _controller!,
                                                triggerSyncOnOpen: true,
                                              );
                                            } else {
                                              _runManualSync();
                                            }
                                          },
                                  ),
                                ),
                              );
                            },
                          ),
                        IconButton(
                          key: const ValueKey('notifications-button'),
                          tooltip: 'Notifications',
                          icon: Badge(
                            isLabelVisible: _notificationUnread > 0,
                            label: Text(
                              _notificationUnread > 99
                                  ? '99+'
                                  : '$_notificationUnread',
                            ),
                            child: Icon(
                              Icons.notifications_none_rounded,
                              color: p.onPrimary,
                            ),
                          ),
                          onPressed: () =>
                              _scaffoldKey.currentState?.openEndDrawer(),
                        ),
                      ],
                    ),
              // Dashboard மட்டும் JSON-ல் உள்ள KPI/chart data-வை render செய்யும்.
              // மற்ற 14 modules தொடர்ந்து placeholder-ஆகவே இருக்கும்.
              body: SafeArea(
                top: _workspaceFullscreen,
                bottom: _workspaceFullscreen,
                child: Row(
                  children: [
                    if (!mobile && !_workspaceFullscreen) _desktopSidebar(),
                    Expanded(
                      child: Column(
                        children: [
                          SystemSyncLoadingLine(active: _systemSyncLoading),
                          if (_systemNotices.isNotEmpty)
                            SystemNoticeBar(
                              notices: _systemNotices,
                              updating: _controller?.updating ?? false,
                              updateProgress: _controller?.updateProgress,
                              updateStatus: _controller?.updateStatus,
                              onUpdate: (notice) =>
                                  unawaited(_triggerAppUpdate(notice)),
                              onDismiss: (notice) {
                                final worker = _controller;
                                if (worker != null)
                                  unawaited(worker.dismiss(notice));
                              },
                            ),
                          Expanded(
                            child: _selectedId == 'dashboard'
                                ? (widget._skipActivation && _database == null
                                      ? DashboardPage.testing(
                                          privacyUnlocked:
                                              _dashboardPrivacyUnlocked,
                                          privacyAuthenticating:
                                              _dashboardPrivacyAuthenticating,
                                          onPrivacyRequest:
                                              _requestDashboardPrivacyUnlock,
                                          onPrivacyLock: _lockDashboardPrivacy,
                                          onQuickAction:
                                              _handleDashboardQuickAction,
                                        )
                                      : DashboardPage(
                                          database: _database,
                                          controller: _controller,
                                          privacyUnlocked:
                                              _dashboardPrivacyUnlocked,
                                          privacyAuthenticating:
                                              _dashboardPrivacyAuthenticating,
                                          onPrivacyRequest:
                                              _requestDashboardPrivacyUnlock,
                                          onPrivacyLock: _lockDashboardPrivacy,
                                          onQuickAction:
                                              _handleDashboardQuickAction,
                                        ))
                                : _selectedId == 'administration' &&
                                      _database != null
                                ? AdministrationPage(
                                    database: _database!,
                                    api: _activationService,
                                    controller: _controller,
                                    notices: _systemNotices,
                                    appVersion: _appVersion,
                                    onRequestRecovery: _requestSecretAccess,
                                    onInstallUpdate: _triggerAppUpdate,
                                  )
                                : _selectedId == 'inventory' &&
                                      _database != null
                                ? InventoryPage(
                                    database: _database!,
                                    controller: _controller,
                                  )
                                : _selectedId == 'sales' && _database != null
                                ? SalesPage(
                                    database: _database!,
                                    controller: _controller,
                                    isFullscreen: _workspaceFullscreen,
                                    onFullscreenChanged: (fs) {
                                      if (_workspaceFullscreen != fs &&
                                          mounted) {
                                        setState(
                                          () => _workspaceFullscreen = fs,
                                        );
                                      }
                                    },
                                  )
                                : _selectedId == 'orders' && _database != null
                                ? OrdersPage(
                                    database: _database!,
                                    controller: _controller,
                                  )
                                : (_selectedId == 'customers' ||
                                          _selectedId == 'people') &&
                                      _database != null
                                ? CustomersPage(
                                    database: _database!,
                                    controller: _controller,
                                  )
                                : _selectedId == 'suppliers' &&
                                      _database != null
                                ? SuppliersPage(
                                    database: _database!,
                                    controller: _controller,
                                  )
                                : _selectedId == 'purchase' && _database != null
                                ? PurchasePage(
                                    database: _database!,
                                    controller: _controller,
                                  )
                                : _selectedId == 'returns' && _database != null
                                ? ReturnsPage(
                                    database: _database!,
                                    controller: _controller,
                                  )
                                : _selectedId == 'cash' && _database != null
                                ? CashPage(
                                    database: _database!,
                                    controller: _controller,
                                    initialAction: _pendingCashAction,
                                    onInitialActionHandled: () {
                                      if (mounted &&
                                          _pendingCashAction != null) {
                                        setState(
                                          () => _pendingCashAction = null,
                                        );
                                      }
                                    },
                                  )
                                : (_selectedId == 'credit_dues' ||
                                          _selectedId == 'credit') &&
                                      _database != null
                                ? CreditDuesPage(
                                    database: _database!,
                                    controller: _controller,
                                  )
                                : _selectedId == 'expenses' && _database != null
                                ? ExpensesPage(
                                    database: _database!,
                                    controller: _controller,
                                  )
                                : _selectedId == 'employees' &&
                                      _database != null
                                ? EmployeesPage(
                                    database: _database!,
                                    controller: _controller,
                                  )
                                : _selectedId == 'branches' && _database != null
                                ? BranchesPage(
                                    database: _database!,
                                    controller: _controller,
                                  )
                                : _selectedId == 'assets' && _database != null
                                ? AssetsPage(
                                    database: _database!,
                                    controller: _controller,
                                  )
                                : _selectedId == 'reports' && _database != null
                                ? ReportsPage(
                                    database: _database!,
                                    controller: _controller,
                                  )
                                : Center(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(icon, color: p.primary, size: 42),
                                        const SizedBox(height: 12),
                                        Text(
                                          title,
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleLarge,
                                        ),
                                        const SizedBox(height: 5),
                                        Text(
                                          'Module screen placeholder · functionality later',
                                          style: TextStyle(
                                            color: p.muted,
                                            fontSize: 12,
                                          ),
                                          textAlign: TextAlign.center,
                                        ),
                                      ],
                                    ),
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              bottomNavigationBar: !_workspaceFullscreen && mobile
                  ? _bottomNavigation()
                  : null,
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
            KallahApp.appTitle,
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
    title: KallahApp.appTitle,
    navigatorKey: _navigatorKey,
    scaffoldMessengerKey: _scaffoldMessengerKey,
    debugShowCheckedModeBanner: false,
    theme: _buildTheme(_theme),
    builder: (context, child) => FeedbackRecordingOverlay(
      captureKey: _feedbackCaptureKey,
      controller: _feedbackRecorder,
      child: child ?? const SizedBox.shrink(),
    ),
    home: widget._skipActivation
        ? (_loading
              ? _startupSplash()
              : _error != null
              ? Scaffold(
                  body: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: SelectableText(
                        'KALLAH modules load ஆகவில்லை: $_error',
                      ),
                    ),
                  ),
                )
              : _workspace())
        : _checkingActivation
        ? _startupSplash()
        : _awaitingDeviceCheck
        ? _deviceCheckPage()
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
    required this.initialMenuStyle,
    required this.onChooseMenuStyle,
    required this.onRearrange,
  });

  final String businessName;
  final _ThemePreset initialTheme;
  final Future<bool> Function(_ThemePreset) onChooseTheme;
  final KallahMenuStyle initialMenuStyle;
  final Future<bool> Function(KallahMenuStyle) onChooseMenuStyle;
  final Future<void> Function() onRearrange;

  @override
  State<_LayoutPage> createState() => _LayoutPageState();
}

class _LayoutPageState extends State<_LayoutPage> {
  late _ThemePreset _selected;
  late KallahMenuStyle _selectedMenuStyle;
  bool _saving = false;
  bool _savingMenuStyle = false;

  @override
  void initState() {
    super.initState();
    _selected = widget.initialTheme;
    _selectedMenuStyle = widget.initialMenuStyle;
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

  Future<void> _chooseMenuStyle(KallahMenuStyle style) async {
    if (_savingMenuStyle || style == _selectedMenuStyle) return;
    setState(() => _savingMenuStyle = true);
    final saved = await widget.onChooseMenuStyle(style);
    if (!mounted) return;
    setState(() {
      if (saved) _selectedMenuStyle = style;
      _savingMenuStyle = false;
    });
    if (!saved) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Menu style could not be saved.')),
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
          Text(
            'Choose your theme',
            style: Theme.of(context).textTheme.titleLarge,
          ),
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
          Text('Menu style', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 7),
          const Text(
            'Choose the navigation menu design independently of app colours.',
          ),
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
                  for (final style in KallahMenuStyle.values)
                    SizedBox(
                      width: width,
                      child: MenuStylePreview(
                        style: style,
                        palette: _asMenuPalette(p),
                        selected: _selectedMenuStyle == style,
                        onTap: _savingMenuStyle
                            ? null
                            : () => _chooseMenuStyle(style),
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          Text(
            'Selected menu: ${_selectedMenuStyle.title}',
            key: const ValueKey('selected-menu-style'),
            style: TextStyle(color: p.primary, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          const Text('Classic and Premium Curve are available on all plans.'),
          const SizedBox(height: 25),
          const Divider(),
          const SizedBox(height: 10),
          Text(
            'Bottom navigation',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 9),
          Card(
            child: ListTile(
              key: const ValueKey('layout-icon-rearrange'),
              leading: Icon(Icons.drag_indicator, color: p.primary),
              title: const Text('Icon rearrange'),
              subtitle: const Text(
                'Add, remove or drag shortcuts · 3–6 icons · More fixed',
              ),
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
                  for (final color in <Color>[
                    p.background,
                    p.ink,
                    p.primary,
                    p.secondary,
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 5),
                      child: CircleAvatar(radius: 8, backgroundColor: color),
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
        const SnackBar(
          content: Text('Save ஆகவில்லை. 2–5 enabled shortcuts தேவை.'),
        ),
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
          Text(
            '${_selected.length + 1} icons including More · long-press drag to reorder',
          ),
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
                          onPressed: () =>
                              setState(() => _selected.removeAt(index)),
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
          Text(
            'Add another shortcut',
            style: Theme.of(context).textTheme.titleLarge,
          ),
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
