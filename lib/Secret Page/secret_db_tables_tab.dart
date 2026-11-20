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
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Delete denied: $e')),
        );
      }
    }
  }

  Widget _emptyState(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final hasTable = selected != null;
    final searching = search.text.trim().isNotEmpty;
    final canAdd = current?.canEdit ?? false;
    final heading = !hasTable
        ? 'Choose a table'
        : searching
            ? 'No matching records'
            : 'No records found';
    final description = !hasTable
        ? 'Select a SQLite table above to browse its local records.'
        : searching
            ? 'No rows match your search. Try another keyword.'
            : 'The table "${selected!}" is empty.\n'
                'Add a new record to get started.';

    return Center(
      child: SingleChildScrollView(
        child: Container(
          key: const ValueKey('secret-tables-empty-state'),
          width: double.infinity,
          margin: const EdgeInsets.symmetric(vertical: 12),
          padding: const EdgeInsets.fromLTRB(20, 25, 20, 25),
          decoration: BoxDecoration(
            color: Color.lerp(colors.surface, colors.primary, 0.035),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: Color.lerp(
                  colors.outlineVariant, colors.primary, 0.12)!,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 91,
                height: 91,
                decoration: BoxDecoration(
                  color: Color.lerp(colors.surface, colors.primary, 0.09),
                  borderRadius: BorderRadius.circular(25),
                ),
                child: Icon(
                  hasTable
                      ? Icons.folder_open_outlined
                      : Icons.table_chart_outlined,
                  size: 54,
                  color: Color.lerp(
                      colors.surface, colors.primary, 0.52),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                heading,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 7),
              Text(
                description,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                  height: 1.5,
                ),
              ),
              if (canAdd && !searching) ...[
                const SizedBox(height: 18),
                FilledButton.icon(
                  onPressed: () => widget.onEdit(current!, null),
                  icon: const Icon(Icons.add),
                  label: const Text('Add Record'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<String>>(
        future: tableList,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Text('Unable to read table names: ${snapshot.error}'),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final theme = Theme.of(context);
          final colors = theme.colorScheme;
          final names = snapshot.requireData;
          final rows = result?.rows;
          final hasRows = rows != null && rows.isNotEmpty;

          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Column(
              children: [
                Row(
                  children: [
                    Icon(Icons.table_chart_outlined,
                        size: 23, color: colors.primary),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        'Table Explorer',
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.refresh),
                      onPressed: selected == null || loading
                          ? null
                          : () => _load(),
                      tooltip: 'Reload records',
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  key: ValueKey(selected),
                  initialValue: selected,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: 'Select SQLite Table',
                    filled: true,
                    fillColor: colors.surface,
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 15, vertical: 13),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                  ),
                  items: names
                      .map(
                        (name) => DropdownMenuItem(
                          value: name,
                          child: Text(
                            name,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontWeight: FontWeight.w600),
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: loading
                      ? null
                      : (name) {
                          if (name == null) return;
                          setState(() {
                            selected = name;
                            current = null;
                            result = null;
                            page = 0;
                            search.clear();
                            error = null;
                          });
                          _load();
                        },
                ),
                const SizedBox(height: 11),
                TextField(
                  controller: search,
                  enabled: selected != null,
                  onSubmitted: (_) => _load(reset: true),
                  decoration: InputDecoration(
                    hintText: 'Search records',
                    filled: true,
                    fillColor: colors.surface,
                    prefixIcon: const Icon(Icons.search),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 13),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.arrow_forward),
                      tooltip: 'Search',
                      onPressed: selected == null || loading
                          ? null
                          : () => _load(reset: true),
                    ),
                  ),
                ),
                if (loading) ...[
                  const SizedBox(height: 8),
                  const LinearProgressIndicator(),
                ],
                if (error != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    error!,
                    style: TextStyle(color: colors.error),
                  ),
                ],
                if (selected != null) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${result?.total ?? 0} records • Page ${page + 1}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (current?.canEdit ?? false)
                        FilledButton.tonalIcon(
                          onPressed: loading
                              ? null
                              : () => widget.onEdit(current!, null),
                          style: FilledButton.styleFrom(
                            backgroundColor: Color.lerp(
                                colors.surface, colors.primary, 0.13),
                            foregroundColor: colors.primary,
                            visualDensity: VisualDensity.compact,
                          ),
                          icon: const Icon(Icons.add, size: 19),
                          label: const Text('Add'),
                        )
                      else if (current != null)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.lock_outline,
                                size: 15, color: colors.onSurfaceVariant),
                            const SizedBox(width: 4),
                            Text(
                              'Read only',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 8),
                Expanded(
                  child: hasRows
                      ? ListView.builder(
                          key: const ValueKey('secret-table-record-list'),
                          itemCount: result!.rows.length,
                          itemBuilder: (context, index) {
                            final row = result!.rows[index];
                            final info = current!;
                            final preview = info.columns
                                .take(5)
                                .map(
                                  (column) =>
                                      '${column.name}: ${SecretDbService.display(row[column.name])}',
                                )
                                .join(' • ');
                            return Container(
                              margin: const EdgeInsets.only(bottom: 9),
                              decoration: BoxDecoration(
                                color: colors.surface,
                                border: Border.all(
                                    color: colors.outlineVariant),
                                borderRadius: BorderRadius.circular(15),
                              ),
                              child: ListTile(
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(15),
                                ),
                                title: Text(
                                  'Record ${page * 40 + index + 1}',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700),
                                ),
                                subtitle: Text(
                                  preview,
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                onTap: () => widget.onEdit(info, row),
                                trailing: info.canEdit
                                    ? SizedBox(
                                        width: 92,
                                        child: Row(
                                          children: [
                                            IconButton(
                                              icon: const Icon(
                                                  Icons.edit_outlined),
                                              tooltip: 'Edit',
                                              onPressed: () =>
                                                  widget.onEdit(info, row),
                                            ),
                                            IconButton(
                                              icon: const Icon(
                                                  Icons.delete_outline),
                                              tooltip: 'Soft-delete',
                                              onPressed: () => _delete(row),
                                            ),
                                          ],
                                        ),
                                      )
                                    : Icon(Icons.lock_outline,
                                        color: colors.onSurfaceVariant,
                                        size: 19),
                              ),
                            );
                          },
                        )
                      : _emptyState(context),
                ),
                if (hasRows)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: page > 0 && !loading
                            ? () {
                                page--;
                                _load();
                              }
                            : null,
                        child: const Text('Previous'),
                      ),
                      TextButton(
                        onPressed: result!.hasNext && !loading
                            ? () {
                                page++;
                                _load();
                              }
                            : null,
                        child: const Text('Next'),
                      ),
                    ],
                  ),
              ],
            ),
          );
        },
      );
}
