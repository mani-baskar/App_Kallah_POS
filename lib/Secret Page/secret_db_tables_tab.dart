import 'package:flutter/material.dart';

import 'secret_db_service.dart';

class SecretDbTablesTab extends StatefulWidget {
  const SecretDbTablesTab({super.key, required this.service, required this.onEdit});
  final SecretDbService service;
  final void Function(SecretTable, Map<String, Object?>?) onEdit;
  @override
  State<SecretDbTablesTab> createState() => _SecretDbTablesTabState();
}

class _SecretDbTablesTabState extends State<SecretDbTablesTab> {
  late final Future<List<String>> tableList;
  final search = TextEditingController();
  String? selected;
  SecretTable? current;
  SecretPageRows? result;
  String? error;
  int page = 0;
  bool loading = false;

  @override
  void initState() {
    super.initState();
    tableList = widget.service.tableNames();
  }

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  Future<void> _load({bool reset = false}) async {
    final table = selected;
    if (table == null || loading) return;
    if (reset) page = 0;
    setState(() { loading = true; error = null; });
    try {
      final info = await widget.service.table(table);
      final rows = await widget.service.browse(
        table, page: page, search: search.text, limit: 40,
      );
      if (!mounted || selected != table) return;
      setState(() { current = info; result = rows; });
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _delete(Map<String, Object?> row) async {
    final table = current;
    if (table == null || !table.canEdit) return;
    final approved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Soft-delete local record?'),
        content: Text('Table: ${table.name}\n'
            'This will mark deleted_at_ms and queue the record for sync. '
            'Linked data may be affected. Continue?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true),
              child: const Text('Delete')),
        ],
      ),
    );
    if (approved != true) return;
    try {
      await widget.service.delete(table.name, row);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Row soft-deleted and audited')),
      );
      await _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Delete denied: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<String>>(
    future: tableList,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return Center(child: Text('Unable to read table names: ${snapshot.error}'));
      }
      if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
      final names = snapshot.requireData;
      return Padding(
        padding: const EdgeInsets.all(12),
        child: Column(children: [
          Row(children: [
            Expanded(child: Text('Table Explorer',
                style: Theme.of(context).textTheme.titleLarge)),
            if (selected != null) IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: loading ? null : () => _load(),
              tooltip: 'Reload records',
            ),
          ]),
          DropdownButtonFormField<String>(
            key: ValueKey(selected),
            initialValue: selected,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Select SQLite Table', border: OutlineInputBorder(),
            ),
            items: names.map((name) => DropdownMenuItem(
              value: name, child: Text(name, overflow: TextOverflow.ellipsis),
            )).toList(),
            onChanged: loading ? null : (name) {
              if (name == null) return;
              setState(() {
                selected = name; current = null; result = null; page = 0;
                search.clear(); error = null;
              });
              _load();
            },
          ),
          const SizedBox(height: 9),
          TextField(
            controller: search,
            enabled: selected != null,
            onSubmitted: (_) => _load(reset: true),
            decoration: InputDecoration(
              labelText: 'Search records',
              border: const OutlineInputBorder(),
              prefixIcon: const Icon(Icons.search),
              suffixIcon: IconButton(
                icon: const Icon(Icons.arrow_forward),
                onPressed: selected == null || loading ? null : () => _load(reset: true),
              ),
            ),
          ),
          if (loading) const LinearProgressIndicator(),
          if (error != null) Text(error!, style: TextStyle(
              color: Theme.of(context).colorScheme.error)),
          if (result != null && current != null) ...[
            Row(children: [
              Expanded(child: Text('${result!.total} records • Page ${page+1}')),
              if (current!.canEdit) FilledButton.tonalIcon(
                onPressed: () => widget.onEdit(current!, null),
                icon: const Icon(Icons.add),
                label: const Text('Add'),
              ) else const Text('Protected / read-only'),
            ]),
            Expanded(child: ListView.builder(
              itemCount: result!.rows.length,
              itemBuilder: (context, index) {
                final row = result!.rows[index];
                final preview = current!.columns.take(5).map((column) =>
                  '${column.name}: ${SecretDbService.display(row[column.name])}').join(' • ');
                return Card(
                  child: ListTile(
                    title: Text('Row ${page * 40 + index + 1}'),
                    subtitle: Text(preview, maxLines: 3, overflow: TextOverflow.ellipsis),
                    onTap: () => widget.onEdit(current!, row),
                    trailing: current!.canEdit
                        ? SizedBox(width: 92, child: Row(children: [
                            IconButton(
                              icon: const Icon(Icons.edit_outlined),
                              tooltip: 'Edit',
                              onPressed: () => widget.onEdit(current!, row),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline),
                              tooltip: 'Soft-delete',
                              onPressed: () => _delete(row),
                            ),
                          ]))
                        : const Icon(Icons.lock_outline, size: 19),
                  ),
                );
              },
            )),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              TextButton(
                onPressed: page > 0 && !loading ? () { page--; _load(); } : null,
                child: const Text('Previous'),
              ),
              TextButton(
                onPressed: result!.hasNext && !loading
                    ? () { page++; _load(); } : null,
                child: const Text('Next'),
              ),
            ]),
          ] else const Expanded(
            child: Center(child: Text('Select a table to view its records')),
          ),
        ]),
      );
    },
  );
}
