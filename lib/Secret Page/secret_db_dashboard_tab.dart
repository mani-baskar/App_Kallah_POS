import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'secret_db_editor_tab.dart';
import 'secret_db_export_tab.dart';
import 'secret_db_service.dart';
import 'secret_db_tables_tab.dart';

/// Mount only after the existing Admin OTP verification has succeeded.
class SecretDbConsole extends StatefulWidget {
  const SecretDbConsole({
    super.key, required this.service, required this.onExit, this.now,
  });
  final SecretDbService service;
  final VoidCallback onExit;
  @visibleForTesting
  final DateTime Function()? now;

  @override
  State<SecretDbConsole> createState() => _SecretDbConsoleState();
}

class _SecretDbConsoleState extends State<SecretDbConsole>
    with WidgetsBindingObserver {
  static const idleDuration = Duration(seconds: 30);
  late DateTime lastAction;
  DateTime? lastBack;
  Timer? timer;
  int tab = 0;
  int seconds = 30;
  int backs = 0;
  bool closed = false;
  SecretTable? editingTable;
  Map<String, Object?>? editingRow;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    lastAction = widget.now?.call() ?? DateTime.now();
    timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  void _activity() {
    if (closed) return;
    lastAction = widget.now?.call() ?? DateTime.now();
    if (seconds != 30 && mounted) setState(() => seconds = 30);
  }

  void _tick() {
    if (!mounted || closed) return;
    final left = 30 - (widget.now?.call() ?? DateTime.now()).difference(lastAction).inSeconds;
    if (left <= 0) {
      _exit();
    } else if (left != seconds) {
      setState(() => seconds = left);
    }
  }

  void _back() {
    if (closed) return;
    _activity();
    final now = widget.now?.call() ?? DateTime.now();
    if (lastBack == null || now.difference(lastBack!) > const Duration(seconds: 5)) {
      backs = 0;
    }
    lastBack = now;
    backs += 1;
    if (backs >= 3) {
      _exit();
    } else {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        duration: const Duration(seconds: 1),
        content: Text('Secret Page: ${3 - backs} more Back presses to exit'),
      ));
    }
  }

  void _exit() {
    if (closed || !mounted) return;
    closed = true;
    timer?.cancel();
    editingTable = null;
    editingRow = null;
    widget.onExit(); // revoke in-memory session before any route transition
    // removeRoute bypasses PopScope's required 3-back protection only here.
    final navigator = Navigator.of(context);
    final route = ModalRoute.of(context);
    if (route != null) navigator.removeRoute(route);
    // Also close an open Add/Delete/Export confirmation dialog.
    navigator.popUntil((item) => item.isFirst);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _exit();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    timer?.cancel();
    super.dispose();
  }

  void _openEditor(SecretTable table, Map<String, Object?>? row) {
    _activity();
    setState(() {
      editingTable = table;
      editingRow = row == null ? null : Map<String, Object?>.from(row);
      tab = 2;
    });
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      SecretDbDashboardTab(
        service: widget.service,
        onTables: () => setState(() => tab = 1),
        onExport: () => setState(() => tab = 3),
      ),
      SecretDbTablesTab(service: widget.service, onEdit: _openEditor),
      SecretDbEditorTab(
        service: widget.service,
        table: editingTable,
        originalRow: editingRow,
        onSaved: () => setState(() => tab = 1),
      ),
      SecretDbExportTab(service: widget.service),
    ];
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) { if (!didPop) _back(); },
      child: Focus(
        autofocus: true,
        onKeyEvent: (_, _) { _activity(); return KeyEventResult.ignored; },
        child: Listener(
          behavior: HitTestBehavior.translucent,
          onPointerDown: (_) => _activity(),
          child: NotificationListener<ScrollNotification>(
            onNotification: (_) { _activity(); return false; },
            child: Scaffold(
              key: const ValueKey('secret-page'),
              appBar: AppBar(
                automaticallyImplyLeading: false,
                title: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Secret DB Console'),
                    Text('Local SQLCipher • Admin OTP verified',
                        style: TextStyle(fontSize: 12)),
                  ],
                ),
                actions: [
                  Center(child: Padding(
                    padding: const EdgeInsets.only(right: 16),
                    child: Chip(
                      avatar: const Icon(Icons.timer_outlined, size: 17),
                      label: Text('00:${seconds.toString().padLeft(2, '0')}'),
                    ),
                  )),
                ],
              ),
              body: Column(children: [
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(
                    '3 consecutive Back presses to exit • 30 seconds idle auto-close',
                    style: Theme.of(context).textTheme.bodySmall,
                    textAlign: TextAlign.center,
                  ),
                ),
                Expanded(child: pages[tab]),
              ]),
              bottomNavigationBar: NavigationBar(
                selectedIndex: tab,
                onDestinationSelected: (index) {
                  _activity();
                  setState(() => tab = index);
                },
                destinations: const [
                  NavigationDestination(icon: Icon(Icons.dashboard_outlined), label: 'Dashboard'),
                  NavigationDestination(icon: Icon(Icons.table_rows_outlined), label: 'Tables'),
                  NavigationDestination(icon: Icon(Icons.edit_note_outlined), label: 'Editor'),
                  NavigationDestination(icon: Icon(Icons.download_outlined), label: 'Export'),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class SecretDbDashboardTab extends StatefulWidget {
  const SecretDbDashboardTab({
    super.key, required this.service,
    required this.onTables, required this.onExport,
  });
  final SecretDbService service;
  final VoidCallback onTables;
  final VoidCallback onExport;
  @override
  State<SecretDbDashboardTab> createState() => _SecretDbDashboardTabState();
}

class _SecretDbDashboardTabState extends State<SecretDbDashboardTab> {
  late Future<List<SecretTable>> summary;
  @override
  void initState() {
    super.initState();
    summary = widget.service.summary();
  }

  void _refresh() => setState(() => summary = widget.service.summary());

  @override
  Widget build(BuildContext context) => FutureBuilder<List<SecretTable>>(
    future: summary,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return Center(child: Text('Database read failed: ${snapshot.error}'));
      }
      if (!snapshot.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      final data = snapshot.requireData;
      final populated = data.where((t) => t.count > 0).length;
      final total = data.fold<int>(0, (sum, t) => sum + t.count);
      Widget metric(String label, String count, IconData icon) => Card(
        child: Padding(
          padding: const EdgeInsets.all(13),
          child: Row(children: [
            Icon(icon, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 8),
            Expanded(child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(count, style: Theme.of(context).textTheme.titleLarge),
                Text(label, style: Theme.of(context).textTheme.bodySmall),
              ],
            )),
          ]),
        ),
      );
      return ListView(padding: const EdgeInsets.all(14), children: [
        Row(children: [
          Expanded(child: Text('Database Overview',
              style: Theme.of(context).textTheme.titleLarge)),
          IconButton(onPressed: _refresh, icon: const Icon(Icons.refresh),
              tooltip: 'Refresh table counts'),
        ]),
        Row(children: [
          Expanded(child: metric('Tables', '${data.length}', Icons.table_chart_outlined)),
          Expanded(child: metric('With Data', '$populated', Icons.fact_check_outlined)),
        ]),
        Row(children: [
          Expanded(child: metric('Empty', '${data.length - populated}', Icons.inbox_outlined)),
          Expanded(child: metric('Records', '$total', Icons.storage_outlined)),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: FilledButton.icon(
            onPressed: widget.onTables,
            icon: const Icon(Icons.table_rows),
            label: const Text('Browse Tables'),
          )),
          const SizedBox(width: 8),
          Expanded(child: OutlinedButton.icon(
            onPressed: widget.onExport,
            icon: const Icon(Icons.file_download_outlined),
            label: const Text('Export CSV'),
          )),
        ]),
        const SizedBox(height: 16),
        Text('Records per Table', style: Theme.of(context).textTheme.titleMedium),
        for (final table in data)
          ListTile(
            dense: true,
            leading: Icon(table.count > 0 ? Icons.table_rows_outlined : Icons.table_chart_outlined),
            title: Text(table.name),
            trailing: Text('${table.count}'),
            subtitle: Text(table.canEdit ? 'Editable master table' : 'Read only / protected'),
          ),
      ]);
    },
  );
}
