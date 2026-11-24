import 'package:flutter/material.dart';

import '../../core/common/image_process/image_process_engine.dart';
import '../../core/common/scan/scan_engine.dart';
import 'sales_service.dart';

class SalesNewBillPage extends StatefulWidget {
  const SalesNewBillPage({
    super.key,
    required this.service,
    required this.snapshot,
    required this.onSaved,
    this.draftSaleId,
  });
  final SalesService service;
  final SalesSnapshot snapshot;
  final int? draftSaleId;
  final VoidCallback onSaved;

  @override
  State<SalesNewBillPage> createState() => _SalesNewBillPageState();
}

class _SalesNewBillPageState extends State<SalesNewBillPage> {
  final _search = TextEditingController();
  final _discount = TextEditingController(text: '0');
  final _cash = TextEditingController();
  final _upi = TextEditingController();
  final Map<int, int> _cart = {};
  late final Future<List<Map<String, Object?>>> _customers = widget.service
      .customers();
  int? _customerId;
  String _method = 'CASH';
  bool _busy = false;
  bool _restoring = false;

  @override
  void initState() {
    super.initState();
    if (widget.draftSaleId != null) {
      for (final sale in widget.snapshot.drafts) {
        if (sale['sale_id'] == widget.draftSaleId) {
          _customerId = sale['customer_id'] as int?;
          break;
        }
      }
      _restore();
    }
  }

  Future<void> _restore() async {
    setState(() => _restoring = true);
    try {
      final lines = await widget.service.billLines(widget.draftSaleId!);
      if (!mounted) return;
      final savedDiscount = lines.fold<int>(
        0,
        (sum, line) => sum + SalesService.integer(line['discount_paise']),
      );
      _discount.text = (savedDiscount / 100).toStringAsFixed(2);
      setState(() {
        for (final line in lines) {
          final id = SalesService.integer(line['item_id']);
          _cart.update(
            id,
            (qty) => qty + SalesService.integer(line['qty_milli']),
            ifAbsent: () => SalesService.integer(line['qty_milli']),
          );
        }
      });
    } catch (error) {
      _notice('Unable to resume draft: $error');
    } finally {
      if (mounted) setState(() => _restoring = false);
    }
  }

  @override
  void dispose() {
    _search.dispose();
    _discount.dispose();
    _cash.dispose();
    _upi.dispose();
    super.dispose();
  }

  Map<String, Object?>? _product(int id) {
    for (final row in widget.snapshot.products) {
      if (row['item_id'] == id) return row;
    }
    return null;
  }

  void _notice(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  void _change(int id, int delta) {
    final next = (_cart[id] ?? 0) + delta;
    if (next > 1000000000) {
      _notice('Maximum quantity exceeded.');
      return;
    }
    setState(() {
      if (next <= 0) {
        _cart.remove(id);
      } else {
        _cart[id] = next;
      }
    });
  }

  int get _subtotal => _cart.entries.fold(0, (int sum, entry) {
    final row = _product(entry.key);
    return sum +
        SalesService.lineBase(
          entry.value,
          SalesService.integer(row?['selling_price_paise']),
        );
  });

  Future<void> _scan([String? entered]) async {
    try {
      final code = entered == null
          ? await ScanEngine.scan(
              context: context,
              authorize: () =>
                  widget.service.authorizeOutput(SalesFunctionKeys.billingOpen),
            )
          : ScanEngine.normalize(entered);
      if (code == null || !mounted) return;
      await widget.service.authorizeOutput(SalesFunctionKeys.billingOpen);
      final matches = widget.snapshot.products
          .where(
            (row) =>
                row['barcode']?.toString() == code ||
                row['item_code']?.toString() == code,
          )
          .toList();
      if (matches.length != 1) {
        _notice(
          matches.isEmpty
              ? 'No sellable product matches $code'
              : 'Code matches multiple products. Review Inventory.',
        );
        return;
      }
      if (!mounted) return;
      _change(SalesService.integer(matches.single['item_id']), 1000);
      _search.clear();
    } catch (error) {
      _notice(error.toString());
    }
  }

  Future<void> _editQuantity(int id) async {
    final controller = TextEditingController(
      text: SalesService.qty(_cart[id] ?? 1000),
    );
    try {
      final input = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Edit quantity'),
          content: TextField(
            controller: controller,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Quantity (up to 3 decimals)',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, controller.text),
              child: const Text('Apply'),
            ),
          ],
        ),
      );
      if (input == null || !mounted) return;
      final value = SalesService.parseQty(input);
      if (value <= 0 || value > 1000000000) {
        throw StateError('Quantity must be greater than zero.');
      }
      setState(() => _cart[id] = value);
    } catch (error) {
      _notice(error.toString());
    } finally {
      controller.dispose();
    }
  }

  Future<void> _save(bool post) async {
    if (_busy || _restoring) return;
    setState(() => _busy = true);
    try {
      if (_cart.isEmpty || _cart.length > 500) {
        throw StateError('Add 1–500 different products.');
      }
      final discount = SalesService.parsePaise(_discount.text);
      if (discount > _subtotal) {
        throw StateError('Bill discount exceeds subtotal.');
      }
      var balance = discount;
      final lines = <SalesLineInput>[];
      for (final entry in _cart.entries) {
        final product = _product(entry.key);
        if (product == null) throw StateError('Selected product unavailable.');
        final base = SalesService.lineBase(
          entry.value,
          SalesService.integer(product['selling_price_paise']),
        );
        final taken = balance < base ? balance : base;
        balance -= taken;
        lines.add(
          SalesLineInput(
            itemId: entry.key,
            qtyMilli: entry.value,
            discountPaise: taken,
          ),
        );
      }
      final payments = <SalesPaymentInput>[];
      final total = _subtotal - discount;
      if (post && total > 0) {
        if (_method == 'CASH' || _method == 'UPI') {
          payments.add(SalesPaymentInput(method: _method, amountPaise: total));
        } else if (_method == 'SPLIT') {
          final cash = _cash.text.trim().isEmpty
              ? 0
              : SalesService.parsePaise(_cash.text);
          final upi = _upi.text.trim().isEmpty
              ? 0
              : SalesService.parsePaise(_upi.text);
          if (cash > 0) {
            payments.add(SalesPaymentInput(method: 'CASH', amountPaise: cash));
          }
          if (upi > 0) {
            payments.add(SalesPaymentInput(method: 'UPI', amountPaise: upi));
          }
        }
      }
      final id = await widget.service.saveBill(
        lines: lines,
        post: post,
        payments: payments,
        draftSaleId: widget.draftSaleId,
        customerId: _customerId,
      );
      if (!mounted) return;
      _notice(
        post
            ? 'Bill $id posted locally. Non-cash payments remain pending.'
            : 'Bill $id held locally.',
      );
      widget.onSaved();
    } catch (error) {
      _notice(error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final filter = _search.text.trim().toLowerCase();
    final products = widget.snapshot.products
        .where(
          (p) =>
              filter.isEmpty ||
              p['item_name'].toString().toLowerCase().contains(filter) ||
              p['item_code'].toString().toLowerCase().contains(filter) ||
              (p['barcode']?.toString().toLowerCase() ?? '').contains(filter),
        )
        .take(60)
        .toList();
    String payable;
    try {
      payable = SalesService.money(
        _subtotal - SalesService.parsePaise(_discount.text),
      );
    } catch (_) {
      payable = 'Invalid discount';
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          widget.draftSaleId == null ? 'New billing' : 'Resume held bill',
          style: theme.textTheme.titleLarge,
        ),
        const SizedBox(height: 7),
        const Text(
          'Branch product prices and local stock are verified before '
          'posting. Automated GST and override pricing require business settings.',
        ),
        const SizedBox(height: 13),
        TextField(
          controller: _search,
          decoration: InputDecoration(
            border: const OutlineInputBorder(),
            prefixIcon: const Icon(Icons.search),
            labelText: 'Search product name / code / barcode',
            suffixIcon: IconButton(
              tooltip: 'Scan barcode / QR',
              icon: const Icon(Icons.qr_code_scanner),
              onPressed: () => _scan(),
            ),
          ),
          onChanged: (_) => setState(() {}),
          onSubmitted: _scan,
        ),
        const SizedBox(height: 9),
        LayoutBuilder(
          builder: (context, box) => GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: products.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: (box.maxWidth / 170).floor().clamp(2, 6),
              childAspectRatio: 1.15,
              mainAxisSpacing: 7,
              crossAxisSpacing: 7,
            ),
            itemBuilder: (_, i) {
              final item = products[i];
              return Card(
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () =>
                      _change(SalesService.integer(item['item_id']), 1000),
                  child: Padding(
                    padding: const EdgeInsets.all(6),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        EntityImageAvatar(
                          entityKind: 'product',
                          entityUid: '${item['item_uid'] ?? ''}',
                          label:
                              '${item['item_name'] ?? ''} ${item['category_name'] ?? ''}',
                          size: 40,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          item['item_name'].toString(),
                          maxLines: 2,
                          textAlign: TextAlign.center,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 3),
                        Text(
                          SalesService.money(
                            SalesService.integer(item['selling_price_paise']),
                          ),
                          style: TextStyle(
                            color: theme.colorScheme.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        FutureBuilder<List<Map<String, Object?>>>(
          future: _customers,
          builder: (context, result) {
            if (result.hasError) {
              return Text(
                'Customer selection unavailable: ' + result.error.toString(),
              );
            }
            if (!result.hasData) return const LinearProgressIndicator();
            return DropdownButtonFormField<int?>(
              initialValue: _customerId,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Customer',
                border: OutlineInputBorder(),
              ),
              items: [
                const DropdownMenuItem<int?>(
                  value: null,
                  child: Text('Walk-in customer'),
                ),
                for (final customer in result.requireData)
                  DropdownMenuItem<int?>(
                    value: customer['party_id'] as int,
                    child: Text(
                      customer['party_name'].toString(),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: _busy
                  ? null
                  : (choice) => setState(() => _customerId = choice),
            );
          },
        ),
        const SizedBox(height: 15),
        Text(
          'Cart · ' + _cart.length.toString() + ' items',
          style: theme.textTheme.titleMedium,
        ),
        if (_cart.isEmpty)
          const Padding(
            padding: EdgeInsets.all(15),
            child: Text('Tap products to add them to the bill.'),
          ),
        for (final item in _cart.entries)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _product(item.key)?['item_name']?.toString() ??
                              'Unknown item',
                        ),
                        Text(
                          SalesService.money(
                                SalesService.integer(
                                  _product(item.key)?['selling_price_paise'],
                                ),
                              ) +
                              ' × ' +
                              SalesService.qty(item.value),
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: _busy ? null : () => _editQuantity(item.key),
                    icon: const Icon(Icons.edit_outlined),
                  ),
                  IconButton(
                    onPressed: _busy ? null : () => _change(item.key, -1000),
                    icon: const Icon(Icons.remove_circle_outline),
                  ),
                  Text(SalesService.qty(item.value)),
                  IconButton(
                    onPressed: _busy ? null : () => _change(item.key, 1000),
                    icon: const Icon(Icons.add_circle_outline),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 12),
        TextField(
          controller: _discount,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(
            labelText: 'Bill discount ₹',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        Text('Subtotal: ' + SalesService.money(_subtotal)),
        Text('Payable: ' + payable, style: theme.textTheme.titleLarge),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            for (final method in const ['CASH', 'UPI', 'SPLIT', 'CREDIT'])
              ChoiceChip(
                label: Text(
                  method == 'CREDIT'
                      ? 'Credit'
                      : method == 'SPLIT'
                      ? 'Split'
                      : method == 'CASH'
                      ? 'Cash'
                      : 'UPI',
                ),
                selected: _method == method,
                onSelected: _busy
                    ? null
                    : (_) => setState(() => _method = method),
              ),
          ],
        ),
        if (_method == 'SPLIT') ...[
          const SizedBox(height: 10),
          TextField(
            controller: _cash,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Cash amount ₹',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _upi,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'UPI amount ₹ (pending)',
              border: OutlineInputBorder(),
            ),
          ),
        ],
        const SizedBox(height: 12),
        Wrap(
          spacing: 9,
          runSpacing: 9,
          children: [
            FilledButton.icon(
              onPressed: _busy || _restoring ? null : () => _save(true),
              icon: const Icon(Icons.receipt_long_outlined),
              label: const Text('Post Bill'),
            ),
            OutlinedButton.icon(
              onPressed: _busy || _restoring ? null : () => _save(false),
              icon: const Icon(Icons.pause_circle_outline),
              label: const Text('Hold Bill'),
            ),
          ],
        ),
        if (_busy || _restoring) const LinearProgressIndicator(),
        const SizedBox(height: 15),
        const Text(
          'Only cash is immediately confirmed. UPI/Card/Bank '
          'payment collection must be verified separately.',
        ),
      ],
    );
  }
}
