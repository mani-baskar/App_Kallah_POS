import 'package:flutter/material.dart';

import '../../ui_kit/analytics_filter.dart';
import 'sales_service.dart';

/// Sales supplies relationships. The shared filter page owns selection and UI.
class SalesFilterData {
  static const groupKeys = {'product', 'category', 'customer', 'payment'};

  static AnalyticsFilterData fromRows(
    List<Map<String, Object?>> rows, {
    Set<String> visibleGroups = groupKeys,
  }) {
    final options = {
      for (final key in groupKeys) key: <String, AnalyticsFilterOption>{},
    };
    final records = <AnalyticsFilterRecord>[];
    for (final row in rows) {
      final item = SalesService.integer(row['item_id']);
      final category = SalesService.integer(row['category_id']);
      final customer = SalesService.integer(row['customer_id']);
      final methods = '${row['payment_methods'] ?? ''}'
          .split(',')
          .map((s) => s.trim().toUpperCase())
          .where((s) => s.isNotEmpty)
          .toSet();
      if (methods.isEmpty ||
          SalesService.integer(row['total_paise']) >
              SalesService.integer(row['paid_paise']) +
                  SalesService.integer(row['pending_paise'])) {
        methods.add('CREDIT');
      }
      if (item > 0) {
        options['product']!['$item'] = AnalyticsFilterOption(
          id: '$item',
          label: '${row['item_name'] ?? 'Product $item'}',
          subtitle: '${row['category_name'] ?? 'Uncategorized'}',
        );
        options['category']!['$category'] = AnalyticsFilterOption(
          id: '$category',
          label: '${row['category_name'] ?? 'Uncategorized'}',
        );
      }
      options['customer']!['$customer'] = AnalyticsFilterOption(
        id: '$customer',
        label: customer == 0
            ? 'Walk-in Customer'
            : '${row['customer_name'] ?? 'Customer $customer'}',
        subtitle: row['customer_phone']?.toString(),
      );
      for (final method in methods) {
        options['payment']![method] = AnalyticsFilterOption(
          id: method,
          label: method == 'CREDIT' ? 'Credit' : method,
        );
      }
      records.add(
        AnalyticsFilterRecord(
          timestampMs: SalesService.integer(row['bill_time_ms']),
          values: {
            'product': {if (item > 0) '$item'},
            'category': {if (item > 0) '$category'},
            'customer': {'$customer'},
            'payment': methods,
          },
        ),
      );
    }
    List<AnalyticsFilterOption> sorted(String key) =>
        options[key]!.values.toList()..sort(
          (a, b) => a.label.toLowerCase().compareTo(b.label.toLowerCase()),
        );

    return AnalyticsFilterData(
      groups: [
        if (visibleGroups.contains('product'))
          AnalyticsFilterGroup(
            key: 'product',
            label: 'Products',
            icon: Icons.inventory_2_outlined,
            options: sorted('product'),
            dependsOn: const {'customer', 'category'},
          ),
        if (visibleGroups.contains('category'))
          AnalyticsFilterGroup(
            key: 'category',
            label: 'Categories',
            icon: Icons.category_outlined,
            options: sorted('category'),
            dependsOn: const {'customer'},
          ),
        if (visibleGroups.contains('customer'))
          AnalyticsFilterGroup(
            key: 'customer',
            label: 'Customers',
            icon: Icons.person_outline,
            options: sorted('customer'),
          ),
        if (visibleGroups.contains('payment'))
          AnalyticsFilterGroup(
            key: 'payment',
            label: 'Payment Mode',
            icon: Icons.payments_outlined,
            options: sorted('payment'),
            dependsOn: const {'customer', 'category', 'product'},
          ),
      ],
      records: records,
    );
  }
}

class SalesFilterPage extends StatefulWidget {
  const SalesFilterPage({
    super.key,
    required this.service,
    required this.title,
    required this.initial,
    this.visibleGroups = SalesFilterData.groupKeys,
    this.defaultDatePreset = AnalyticsDatePreset.today,
    this.showDatePresets = true,
  });

  final SalesService service;
  final String title;
  final AnalyticsFilterSelection initial;
  final Set<String> visibleGroups;
  final AnalyticsDatePreset defaultDatePreset;
  final bool showDatePresets;

  @override
  State<SalesFilterPage> createState() => _SalesFilterPageState();
}

class _SalesFilterPageState extends State<SalesFilterPage> {
  late Future<List<Map<String, Object?>>> _rows = widget.service
      .loadSalesFilterRows();

  @override
  Widget build(BuildContext context) =>
      FutureBuilder<List<Map<String, Object?>>>(
        future: _rows,
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return Scaffold(
              appBar: AppBar(title: Text(widget.title)),
              body: Center(
                child: snapshot.hasError
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            'Could not load filters. Please try again.',
                          ),
                          TextButton(
                            onPressed: () => setState(() {
                              _rows = widget.service.loadSalesFilterRows();
                            }),
                            child: const Text('Retry'),
                          ),
                        ],
                      )
                    : const CircularProgressIndicator(),
              ),
            );
          }
          final data = SalesFilterData.fromRows(
            snapshot.data!,
            visibleGroups: widget.visibleGroups,
          );
          return AnalyticsFilterPage(
            title: widget.title,
            groups: data.groups,
            records: data.records,
            initial: widget.initial,
            defaultDatePreset: widget.defaultDatePreset,
            showDatePresets: widget.showDatePresets,
          );
        },
      );
}
