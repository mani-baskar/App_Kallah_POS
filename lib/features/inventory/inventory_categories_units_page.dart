import 'package:flutter/material.dart';

import '../administration/data_import_service.dart';
import 'inventory_service.dart';

class InventoryCategoriesUnitsPage extends StatelessWidget {
  const InventoryCategoriesUnitsPage({
    super.key, required this.snapshot, required this.service,
    required this.onSaved,
  });

  final InventorySnapshot snapshot;
  final InventoryService service;
  final VoidCallback onSaved;

  Future<void> _edit(
    BuildContext context, ImportType type, {
    String code = '',
    String name = '',
  }) async {
    final codeField = TextEditingController(text: code);
    final nameField = TextEditingController(text: name);
    final isCategory = type == ImportType.categories;
    String? error;
    var saving = false;
    try {
      await showDialog<void>(context: context, builder: (dialog) =>
        StatefulBuilder(builder: (dialog, update) => AlertDialog(
          title: Text('${code.isEmpty ? 'Add' : 'Edit'} ${isCategory ? 'category' : 'unit'}'),
          content: SizedBox(width: 380, child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: codeField, readOnly: code.isNotEmpty,
                decoration: const InputDecoration(labelText: 'Code *')),
              TextField(controller: nameField,
                decoration: const InputDecoration(labelText: 'Name *')),
              if (error != null) Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(error!, style: TextStyle(
                  color: Theme.of(dialog).colorScheme.error,
                )),
              ),
            ],
          )),
          actions: [
            TextButton(onPressed: saving ? null : () => Navigator.pop(dialog),
              child: const Text('Cancel')),
            FilledButton(
              onPressed: saving ? null : () async {
                update(() { saving = true; error = null; });
                try {
                  await service.saveMaster(type, isCategory
                    ? {
                        'category_code': codeField.text.trim(),
                        'category_name': nameField.text.trim(),
                      }
                    : {
                        'unit_code': codeField.text.trim(),
                        'unit_name': nameField.text.trim(),
                      });
                  if (dialog.mounted) Navigator.pop(dialog);
                  onSaved();
                } catch (e) {
                  if (dialog.mounted) update(() => error = e.toString());
                } finally {
                  if (dialog.mounted) update(() => saving = false);
                }
              },
              child: Text(saving ? 'Saving...' : 'Save'),
            ),
          ],
        )),
      );
    } finally {
      codeField.dispose(); nameField.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(padding: const EdgeInsets.all(14), children: [
      Row(children: [
        Expanded(child: Text('Categories',
          style: theme.textTheme.titleMedium)),
        FilledButton.tonalIcon(
          onPressed: () => _edit(context, ImportType.categories),
          icon: const Icon(Icons.add), label: const Text('Category'),
        ),
      ]),
      const SizedBox(height: 5),
      if (snapshot.categories.isEmpty)
        const ListTile(title: Text('No categories yet'))
      else
        for (final category in snapshot.categories)
          Card(child: ListTile(
            leading: const Icon(Icons.category_outlined),
            title: Text('${category['name']}'),
            subtitle: Text('${category['category_code']}'),
            trailing: IconButton(
              icon: const Icon(Icons.edit_outlined),
              tooltip: 'Edit category',
              onPressed: () => _edit(context, ImportType.categories,
                code: '${category['category_code']}',
                name: '${category['name']}'),
            ),
          )),
      const SizedBox(height: 18),
      Row(children: [
        Expanded(child: Text('Units',
          style: theme.textTheme.titleMedium)),
        FilledButton.tonalIcon(
          onPressed: () => _edit(context, ImportType.units),
          icon: const Icon(Icons.add), label: const Text('Unit'),
        ),
      ]),
      const SizedBox(height: 5),
      if (snapshot.units.isEmpty)
        const ListTile(title: Text('No units yet'))
      else
        for (final unit in snapshot.units)
          Card(child: ListTile(
            leading: const Icon(Icons.straighten_outlined),
            title: Text('${unit['unit_name']}'),
            subtitle: Text('${unit['unit_code']} · up to ${unit['decimal_precision']} decimals'),
            trailing: IconButton(
              tooltip: 'Edit unit name',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => _edit(context, ImportType.units,
                code: '${unit['unit_code']}',
                name: '${unit['unit_name']}'),
            ),
          )),
      const SizedBox(height: 12),
      Text('Category hierarchy and unit precision are read from the existing '
          'schema. Adding nested categories or changing precision is not '
          'part of this approved single-record import workflow.',
          style: theme.textTheme.bodySmall),
    ]);
  }
}
