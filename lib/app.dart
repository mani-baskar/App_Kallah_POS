import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'features/home/dashboard_page.dart';

// இந்தப் பக்கத்தில் UI / navigation மட்டுமே உள்ளது.
// Module JSON-ஐ SQLite-ல் inject செய்யவோ, business tables உருவாக்கவோ மாட்டோம்.
const _modulesFolder = 'lib/core/database/Data Inject/Modules/';
const _businessFile = 'lib/core/database/Data Inject/business.json';
const _logo = 'assets/Kallah Logo.png';
const _groups = <String>[
  'YOUR SHOP',
  'DAILY OPERATIONS',
  'PEOPLE & PARTNERS',
  'BUSINESS MANAGEMENT',
];
const _defaultShortcuts = <String>['dashboard', 'inventory', 'sales', 'people'];
const _themeStorageKey = 'kallah.ui.theme.v1';
const _shortcutsStorageKey = 'kallah.ui.shortcuts.v1';

enum _ThemePreset { coral, sunrise, ocean, orchid }

extension _PresetInfo on _ThemePreset {
  String get title => switch (this) {
    _ThemePreset.coral => 'Coral Red',
    _ThemePreset.sunrise => 'Sunrise Orange',
    _ThemePreset.ocean => 'Ocean Blue',
    _ThemePreset.orchid => 'Royal Purple',
  };

  String get description => switch (this) {
    _ThemePreset.coral => 'Clean white · red highlights',
    _ThemePreset.sunrise => 'Soft cream · warm orange',
    _ThemePreset.ocean => 'Bright white · deep blue',
    _ThemePreset.orchid => 'Pearl white · purple',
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
    ),
    _ThemePreset.sunrise => const _Colors(
      primary: Color(0xFFC45113),
      secondary: Color(0xFFE08B18),
      ink: Color(0xFF302318),
      muted: Color(0xFF746457),
      background: Color(0xFFFFFBF4),
      sidebar: Color(0xFFFFF4E5),
      selected: Color(0xFFFFEED6),
    ),
    _ThemePreset.ocean => const _Colors(
      primary: Color(0xFF225DBC),
      secondary: Color(0xFF0684AF),
      ink: Color(0xFF192941),
      muted: Color(0xFF657284),
      background: Color(0xFFF9FBFF),
      sidebar: Color(0xFFF0F5FD),
      selected: Color(0xFFE7F0FF),
    ),
    _ThemePreset.orchid => const _Colors(
      primary: Color(0xFF7938B1),
      secondary: Color(0xFFB24981),
      ink: Color(0xFF30253C),
      muted: Color(0xFF75687D),
      background: Color(0xFFFDFAFF),
      sidebar: Color(0xFFF8F2FE),
      selected: Color(0xFFF4EAFC),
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
  });

  final Color primary;
  final Color secondary;
  final Color ink;
  final Color muted;
  final Color background;
  final Color sidebar;
  final Color selected;
}

ThemeData _buildTheme(_ThemePreset preset) {
  final p = preset.palette;
  final scheme = ColorScheme.fromSeed(
    seedColor: p.primary,
    primary: p.primary,
    secondary: p.secondary,
    surface: p.background,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: p.background,
    appBarTheme: AppBarTheme(
      backgroundColor: p.background,
      foregroundColor: p.ink,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
    ),
    drawerTheme: DrawerThemeData(backgroundColor: p.sidebar),
    textTheme: Typography.material2021().black.apply(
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

// AssetManifest-லிருந்து JSON files-ஐ கண்டுபிடிக்கிறோம்.
// புதிய module JSON சேர்க்கும்போது Dart-ல் 15 filenames எழுதத் தேவையில்லை.
Future<List<_Module>> _readModuleAssets() async {
  final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
  final files = manifest.listAssets()
      .where((file) =>
          file.startsWith(_modulesFolder) &&
          file.endsWith('.json') &&
          !file.substring(_modulesFolder.length).contains('/'))
      .toList()..sort();

  if (files.isEmpty) {
    throw StateError('Modules JSON assets இல்லை. pubspec.yaml பார்க்கவும்.');
  }

  final modules = <_Module>[];
  final seen = <String>{};
  for (final file in files) {
    final parsed = jsonDecode(await rootBundle.loadString(file));
    if (parsed is! Map<String, dynamic>) {
      throw FormatException('JSON object தேவை: $file');
    }
    final module = _Module.fromJson(parsed, file);
    if (!seen.add(module.id)) {
      throw FormatException('Duplicate module id: ${module.id}');
    }
    modules.add(module);
  }
  modules.sort((a, b) => a.order.compareTo(b.order));
  return modules;
}

class KallahApp extends StatefulWidget {
  const KallahApp({super.key});

  @override
  State<KallahApp> createState() => _KallahAppState();
}

class _KallahAppState extends State<KallahApp> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  DateTime? _lastBackPressedAt;
  final _navigatorKey = GlobalKey<NavigatorState>();
  final SharedPreferencesAsync _prefs = SharedPreferencesAsync();
  List<_Module> _modules = <_Module>[];
  List<String> _shortcuts = List<String>.of(_defaultShortcuts);
  _ThemePreset _theme = _ThemePreset.coral;
  String _businessName = 'Your business';
  String _selectedId = 'dashboard';
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  // Module status assets-லிருந்து; theme மற்றும் icon order device preferences-லிருந்து.
  Future<void> _initialize() async {
    try {
      final modules = await _readModuleAssets();
      final business = jsonDecode(await rootBundle.loadString(_businessFile));
      final name = business is Map ? business['name'] : null;
      if (name is! String || name.trim().isEmpty) {
        throw const FormatException('business.json-ல் name தேவை');
      }

      String? storedTheme;
      String? storedShortcuts;
      try {
        storedTheme = await _prefs.getString(_themeStorageKey);
        storedShortcuts = await _prefs.getString(_shortcutsStorageKey);
      } catch (_) {
        // Preferences-ஐ படிக்க முடியாவிட்டாலும் app navigation ஓடட்டும்.
      }

      final preset = _ThemePreset.values.where(
        (value) => value.name == storedTheme,
      );
      var shortcuts = List<String>.of(_defaultShortcuts);
      if (storedShortcuts != null) {
        try {
          final decoded = jsonDecode(storedShortcuts);
          if (decoded is List &&
              decoded.length >= 2 &&
              decoded.length <= 5 &&
              decoded.every((e) => e is String) &&
              decoded.toSet().length == decoded.length &&
              decoded.every((e) =>
                  e == 'people' || modules.any((m) => m.id == e))) {
            shortcuts = decoded.cast<String>();
          }
        } catch (_) {
          // பழைய/invalid preference என்றால் default shortcut order போதும்.
        }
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
    _lastBackPressedAt = null;
    setState(() => _selectedId = id);
  }

  Future<bool> _chooseTheme(_ThemePreset next) async {
    setState(() => _theme = next);
    try {
      await _prefs.setString(_themeStorageKey, next.name);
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
      await _prefs.setString(_shortcutsStorageKey, jsonEncode(next));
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

  Widget _menu() {
    final p = _theme.palette;
    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 17, 9, 8),
            child: Row(
              children: [
                _brand(size: 33),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'KALLAH',
                        style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1.2),
                      ),
                      Text(
                        _businessName,
                        overflow: TextOverflow.ellipsis,
                        maxLines: 2,
                        style: TextStyle(fontSize: 10, color: p.muted),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Close menu',
                  onPressed: () => _scaffoldKey.currentState?.closeDrawer(),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                for (final group in _groups)
                  if (_enabledModules.any((m) => m.group == group)) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(13, 17, 8, 8),
                      child: Text(
                        group,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.0,
                          color: p.primary,
                        ),
                      ),
                    ),
                    for (final module in _enabledModules.where((m) => m.group == group))
                      ListTile(
                        key: ValueKey('module-${module.id}'),
                        dense: true,
                        minTileHeight: 46,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(9),
                        ),
                        leading: Icon(module.icon, size: 20),
                        title: Text(module.title, style: const TextStyle(fontSize: 13)),
                        selected: _selectedId == module.id,
                        selectedColor: p.primary,
                        selectedTileColor: p.selected,
                        onTap: () {
                          _scaffoldKey.currentState?.closeDrawer();
                          _navigate(module.id);
                        },
                      ),
                  ],
              ],
            ),
          ),
          const Divider(height: 1),
          ListTile(
            key: const ValueKey('menu-layout'),
            leading: Icon(Icons.palette_outlined, color: p.primary),
            title: const Text('Layout', style: TextStyle(fontWeight: FontWeight.w700)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              _scaffoldKey.currentState?.closeDrawer();
              _openLayout();
            },
          ),
          ListTile(
            key: const ValueKey('menu-exit'),
            leading: const Icon(Icons.exit_to_app_outlined),
            title: const Text('Exit'),
            onTap: () {
              _scaffoldKey.currentState?.closeDrawer();
              _exitApp();
            },
          ),
          const SizedBox(height: 10),
        ],
      ),
    );
  }

  Widget _bottomButton(String id, {bool more = false}) {
    final p = _theme.palette;
    final selected = !more && _selectedId == id;
    return Expanded(
      child: InkWell(
        key: ValueKey(more ? 'hub-more' : 'hub-$id'),
        onTap: more
            ? () => _scaffoldKey.currentState?.openDrawer()
            : () => _navigate(id),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                more ? Icons.apps_outlined : _shortcutIcon(id),
                color: selected ? p.primary : p.muted,
                size: 21,
              ),
              const SizedBox(height: 3),
              Text(
                more ? 'More' : _shortcutTitle(id),
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                  color: selected ? p.primary : p.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bottomNavigation() {
    final p = _theme.palette;
    return Container(
      decoration: BoxDecoration(
        color: p.background,
        border: Border(top: BorderSide(color: p.primary.withValues(alpha: 0.23))),
      ),
      child: SafeArea(
        top: false,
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
        return Scaffold(
          key: _scaffoldKey,
          drawer: Drawer(
            width: 300,
            backgroundColor: p.sidebar,
            child: _menu(),
          ),
          appBar: AppBar(
            toolbarHeight: mobile ? 66 : 64,
            leading: IconButton(
              key: const ValueKey('open-drawer'),
              icon: const Icon(Icons.menu),
              onPressed: () => _scaffoldKey.currentState?.openDrawer(),
            ),
            titleSpacing: 0,
            title: Row(
              children: [
                _brand(size: 29),
                const SizedBox(width: 7),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                      ),
                      Text(
                        'KALLAH · $_businessName',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 10, color: p.muted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: 'Alerts',
                icon: Icon(Icons.warning_amber_outlined, color: p.primary),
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
          body: _selectedId == 'dashboard'
              ? const DashboardPage()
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
          bottomNavigationBar: mobile ? _bottomNavigation() : null,
        );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'KALLAH POS',
    navigatorKey: _navigatorKey,
    debugShowCheckedModeBanner: false,
    theme: _buildTheme(_theme),
    home: _loading
        ? const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          )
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

// Drawer-ன் Layout page: 4 preset cards + icon rearrange.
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
    if (newIndex > oldIndex) newIndex -= 1;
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
            onReorder: _reorder,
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
