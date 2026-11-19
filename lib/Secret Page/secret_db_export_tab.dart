import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import 'secret_db_export_service.dart';
import 'secret_db_service.dart';

class SecretDbExportTab extends StatefulWidget {
  const SecretDbExportTab({super.key, required this.service});
  final SecretDbService service;
  @override
  State<SecretDbExportTab> createState() => _SecretDbExportTabState();
}

class _SecretDbExportTabState extends State<SecretDbExportTab> {
  late final Future<List<String>> names;
  final exported = <String>[];
  String? selected;
  String? message;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    names = widget.service.tableNames();
  }

  Future<void> _export({required bool all}) async {
    if (busy || (!all && selected == null)) return;
    final approved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(all ? 'Export ALL SQLite tables?' : 'Export this SQLite table?'),
        content: const Text(
          'CSV and ZIP exports are NOT encrypted and may contain customer, '
          'financial and internal data. Only export to a trusted device. Continue?',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Export')),
        ],
      ),
    );
    if (approved != true) return;
    setState(() { busy = true; message = null; });
    File? temporary;
    try {
      final exporter = SecretDbExportService(widget.service);
      final directory = await getTemporaryDirectory();
      temporary = all
          ? await exporter.allTablesZip(directory)
          : await exporter.selectedCsv(selected!, directory);
      // Do not silently claim public Downloads saved if the OS denies access.
      final downloads = await getDownloadsDirectory();
      if (downloads == null) throw StateError(
        'Downloads location is unavailable. Saving needs Android file-picker support.',
      );
      if (!await downloads.exists()) await downloads.create(recursive: true);
      final base = temporary.uri.pathSegments.last;
      final stamp = DateTime.now().millisecondsSinceEpoch;
      final filename = '${stamp}_$base';
      final saved = await temporary.copy('${downloads.path}/$filename');
      if (!mounted) return;
      setState(() {
        message = 'Saved to ${saved.path}';
        exported.insert(0, saved.path);
      });
    } catch (e) {
      if (mounted) {
        setState(() => message =
            'Could not write to Downloads: $e. No download is claimed.');
      }
    } finally {
      try { if (temporary != null && await temporary.exists()) await temporary.delete(); }
      catch (_) { /* best-effort removal of plaintext temporary export */ }
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<String>>(
    future: names,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return Center(child: Text('Cannot list tables: ${snapshot.error}'));
      }
      if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
      final tables = snapshot.requireData;
      return ListView(padding: const EdgeInsets.all(16), children: [
        Text('Export & Insights', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        Text('${tables.length} SQLite tables available for export'),
        const SizedBox(height: 14),
        DropdownButtonFormField<String>(
          key: ValueKey(selected),
          initialValue: selected,
          isExpanded: true,
          decoration: const InputDecoration(
            border: OutlineInputBorder(), labelText: 'Select a table',
          ),
          items: tables.map((name) => DropdownMenuItem(
            value: name, child: Text(name, overflow: TextOverflow.ellipsis),
          )).toList(),
          onChanged: busy ? null : (name) => setState(() => selected = name),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: busy || selected == null ? null : () => _export(all: false),
          icon: const Icon(Icons.description_outlined),
          label: const Text('Export Selected CSV'),
        ),
        const SizedBox(height: 8),
        FilledButton.tonalIcon(
          onPressed: busy || tables.isEmpty ? null : () => _export(all: true),
          icon: const Icon(Icons.archive_outlined),
          label: const Text('Export All CSV in ZIP'),
        ),
        const SizedBox(height: 10),
        if (busy) const LinearProgressIndicator(),
        if (message != null)
          Card(child: Padding(
            padding: const EdgeInsets.all(12),
            child: SelectableText(message!),
          )),
        const SizedBox(height: 12),
        Text('Exports in this session', style: Theme.of(context).textTheme.titleMedium),
        if (exported.isEmpty) const Text('No exports saved yet'),
        for (final entry in exported)
          ListTile(
            leading: const Icon(Icons.file_present_outlined),
            title: Text(entry.split(Platform.pathSeparator).last),
            subtitle: Text(entry, maxLines: 2, overflow: TextOverflow.ellipsis),
          ),
        const SizedBox(height: 20),
        const Text(
          'Export All creates one ZIP containing a CSV for each SQLite table. '
          'SQLCipher keys and the database file are never included. '
          'On Android, saving in public Downloads depends on scoped-storage access.',
          style: TextStyle(fontSize: 12),
        ),
      ]);
    },
  );
}
