import '../../core/common/regional_name_service.dart';

import 'package:flutter/material.dart';

import '../../core/common/app_data_provider.dart';
import '../../core/common/document_share/document_share_engine.dart';
import '../../core/common/module_foundation/module_foundation.dart';
import '../../core/common/print/bill_printer_config.dart';
import '../../core/common/print/print_engine.dart';
import '../../ui_kit/ui_kit.dart';
import 'sales_filter.dart';
import 'sales_service.dart';

enum _InvoiceAction { save, print, whatsApp, share, receiptImage, instagram }

class SalesHistoryPage extends StatefulWidget {
  const SalesHistoryPage({
    super.key,
    required this.service,
    required this.snapshot,
    this.onChanged,
    this.onRepeatSale,
    this.onEditSale,
  });

  final SalesService service;
  final SalesSnapshot snapshot;
  final VoidCallback? onChanged;
  final ValueChanged<int>? onRepeatSale;
  final ValueChanged<int>? onEditSale;

  @override
  State<SalesHistoryPage> createState() => _SalesHistoryPageState();
}

class _SalesHistoryPageState extends State<SalesHistoryPage> {
  final _query = TextEditingController();
  String _statusFilter = 'all'; // 'all' | 'paid' | 'pending' | 'due'
  bool _compact = false;
  bool _local = true;
  bool _busy = false;
  AnalyticsFilterSelection _filter = const AnalyticsFilterSelection(
    datePreset: AnalyticsDatePreset.allTime,
  );
  List<Map<String, Object?>>? _filteredBills;
  bool _filterLoading = false;
  String? _filterError;
  int _filterRequest = 0;

  @override
  void initState() {
    super.initState();
    // The dashboard snapshot is capped. A busy peer must not crowd a
    // terminal's older bills out of either history tab.
    if (widget.snapshot.bills.length >= SalesService.snapshotBillLimit) {
      _reloadFilteredBills();
    }
  }

  @override
  void didUpdateWidget(covariant SalesHistoryPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.snapshot, widget.snapshot) &&
        (widget.snapshot.bills.length >= SalesService.snapshotBillLimit ||
            _filteredBills != null || _filterLoading || _filterError != null)) {
      _reloadFilteredBills();
    }
  }

  Future<void> _openFilters() async {
    final updated = await Navigator.of(context).push<AnalyticsFilterSelection>(
      MaterialPageRoute(
        builder: (_) => SalesFilterPage(
          service: widget.service,
          title: 'Bill History Filters',
          initial: _filter,
          defaultDatePreset: AnalyticsDatePreset.allTime,
        ),
      ),
    );
    if (!mounted || updated == null) return;
    setState(() => _filter = updated);
    await _reloadFilteredBills();
  }

  Future<void> _reloadFilteredBills() async {
    final request = ++_filterRequest;
    setState(() {
      _filterLoading = true;
      _filterError = null;
    });
    try {
      Set<int> ids(String key) =>
          _filter.selectedFor(key).map(int.parse).toSet();
      final bounds = _filter.datePreset.bounds();
      final result = await widget.service.queryOverviewAnalytics(
        historyOnly: true,
        fromMs: bounds.fromMs,
        toMs: bounds.toMs,
        itemIds: ids('product'),
        categoryIds: ids('category'),
        customerIds: ids('customer'),
        paymentModes: _filter.selectedFor('payment'),
      );
      if (!mounted || request != _filterRequest) return;
      setState(() {
        _filteredBills = result.matchingBills;
        _filterLoading = false;
      });
    } catch (_) {
      if (!mounted || request != _filterRequest) return;
      setState(() {
        _filterLoading = false;
        _filterError = 'Could not load matching bills. Please retry.';
      });
    }
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  String _formatTime(int ms) {
    if (ms <= 0) return '';
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.day)}/${two(d.month)} ${two(d.hour)}:${two(d.minute)}';
  }

  Future<void> _output(Map<String, Object?> bill, _InvoiceAction action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final image =
          action == _InvoiceAction.receiptImage ||
          action == _InvoiceAction.instagram;
      final key = image
          ? SalesFunctionKeys.shareReceipt
          : SalesFunctionKeys.sharePdf;
      Future<void> authorize() => widget.service.authorizeOutput(key);
      final snapshot = await widget.service.invoiceForOutput(
        SalesService.integer(bill['sale_id']),
        key,
      );
      final sale = snapshot.sale;
      final shortCode = SalesService.shortBillCode(sale);
      String money(Object? value) {
        final paise = SalesService.integer(value);
        return '${paise ~/ 100}.${(paise.abs() % 100).toString().padLeft(2, '0')}';
      }

      final header = await BillPrinterConfig.resolveBusinessHeader(
        widget.service.database,
        fallbackBranchName: widget.snapshot.policy.branchName,
        fallbackBranchCode: widget.snapshot.policy.branchCode,
      );
      final safeBiz = header.businessName
          .replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_')
          .replaceAll(RegExp(r'^_+|_+$'), '');
      final name = '${safeBiz.isEmpty ? 'Invoice' : safeBiz}_$shortCode';

      if (action == _InvoiceAction.print) {
        final payments = await widget.service.billPayments(
          SalesService.integer(bill['sale_id']),
        );
        final modeLabel = payments.isEmpty
            ? 'CREDIT'
            : payments
                  .map((p) => '${p['method'] ?? ''}'.trim().toUpperCase())
                  .where((m) => m.isNotEmpty)
                  .toSet()
                  .join(' / ');
        final outcome = await BillPrinterConfig.printBill(
          database: widget.service.database,
          fallbackBranchName: widget.snapshot.policy.branchName,
          fallbackBranchCode: widget.snapshot.policy.branchCode,
          request: BillPrintRequest(
            billCode: shortCode,
            paymentModeLabel: modeLabel.isEmpty ? 'PAID' : modeLabel,
            timestampMs: SalesService.integer(sale['posted_at_ms']),
            items: [
              for (final row in snapshot.lines)
                ReceiptLineItem(
                  name: row['item_name_snapshot'].toString(),
                  regionalNamesSnapshot: row['regional_names_snapshot_json'] as String?,
                  qty: SalesService.qty(SalesService.integer(row['qty_milli'])),
                  rate: '${header.currencySymbol}${money(row['unit_price_paise'])}',
                  amount: '${header.currencySymbol}${money(row['line_total_paise'])}',
                ),
            ],
            subtotalPaise: SalesService.integer(sale['sub_total_paise']),
            discountPaise: SalesService.integer(sale['discount_paise']),
            taxPaise: SalesService.integer(sale['tax_paise']),
            totalPaise: SalesService.integer(sale['total_paise']),
            customerName: snapshot.customer.name,
            customerDetails: snapshot.customer.details,
          ),
          authorize: authorize,
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                outcome.submitted
                    ? 'Bill $shortCode sent to ${outcome.printerName}.'
                    : 'Print failed: ${outcome.error ?? 'cancelled'}',
              ),
            ),
          );
        }
        return;
      }

      final bytes = await PrintEngine.tablePdf(
        branding: header.branding,
        title: '${header.businessName} · INVOICE $shortCode',
        details: [
          if (header.subtitle != null) header.subtitle!,
          if (snapshot.customer.name case final name?) 'Customer: $name',
          ...snapshot.customer.details,
          'Total ${header.currencySymbol}${money(sale['total_paise'])}',
          'Discount ${header.currencySymbol}${money(sale['discount_paise'])} · Tax ${header.currencySymbol}${money(sale['tax_paise'])}',
        ],
        headers: const ['Product', 'Quantity', 'Rate', 'Amount'],
        rows: [
          for (final row in snapshot.lines)
            [
              RegionalNameService.snapshotDisplay(row['item_name_snapshot'].toString(), row['regional_names_snapshot_json'] as String?, header.branding?.language ?? RegionalLanguage.tamil, header.branding?.nameMode ?? NameDisplayMode.english),
              SalesService.qty(SalesService.integer(row['qty_milli'])),
              money(row['unit_price_paise']),
              money(row['line_total_paise']),
            ],
        ],
      );
      switch (action) {
        case _InvoiceAction.save:
          await PrintEngine.savePdf(
            bytes: bytes,
            name: name,
            authorize: authorize,
          );
        case _InvoiceAction.print:
          break;
        case _InvoiceAction.whatsApp:
        case _InvoiceAction.share:
        case _InvoiceAction.receiptImage:
        case _InvoiceAction.instagram:
          final output = image
              ? await DocumentShareEngine.receiptImage(bytes)
              : bytes;
          await DocumentShareEngine.share(
            bytes: output,
            name: name,
            mimeType: image ? 'image/png' : 'application/pdf',
            destination: switch (action) {
              _InvoiceAction.whatsApp ||
              _InvoiceAction.receiptImage => ShareDestination.whatsApp,
              _InvoiceAction.instagram => ShareDestination.instagramPost,
              _ => ShareDestination.system,
            },
            authorize: authorize,
            caption: 'Invoice $shortCode · INR ${money(sale['total_paise'])}',
          );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.toString())));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmDeleteBill(Map<String, Object?> bill) async {
    if (_busy) return;
    final saleId = SalesService.integer(bill['sale_id']);
    final shortCode = SalesService.shortBillCode(bill);
    final total = SalesService.money(SalesService.integer(bill['total_paise']));
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete Bill $shortCode?'),
        content: Text(
          'This will change bill $shortCode ($total) status to VOID and hide it from active sales history, KPIs, and outstanding dues. The record stays safely preserved in the database.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await widget.service.voidPostedBill(saleId, reason: 'Deleted from Sales History');
      if (!mounted) return;
      widget.onChanged?.call();
      AppDataProvider.shared.notifyCatalogChanged();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Bill $shortCode deleted (marked VOID).')),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Delete failed: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _preview(Map<String, Object?> sale) {
    final policy = widget.snapshot.policy;
    final shortCode = SalesService.shortBillCode(sale);
    final uid = sale['sale_uid'] as String?;
    final billing = PartyBillingDetails.fromParty({
      'party_name': sale['customer_name'],
      'address_json': sale['customer_address_json'],
    });
    final customer = billing.displayLabel;
    final subPaise = SalesService.integer(sale['sub_total_paise']);
    final discPaise = SalesService.integer(sale['discount_paise']);
    final taxPaise = SalesService.integer(sale['tax_paise']);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
          child: SizedBox(
            height: MediaQuery.sizeOf(sheet).height * 0.70,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Theme.of(sheet).colorScheme.primaryContainer,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        shortCode,
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          color: Theme.of(sheet).colorScheme.onPrimaryContainer,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        customer.isEmpty ? 'Walk-in Customer' : customer,
                        style: Theme.of(sheet).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Text(
                      SalesService.money(
                        SalesService.integer(sale['total_paise']),
                      ),
                      style: Theme.of(sheet).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w900,
                        color: Colors.green.shade800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: FutureBuilder<List<Map<String, Object?>>>(
                    future: widget.service.billLines(
                      SalesService.integer(sale['sale_id']),
                    ),
                    builder: (_, result) {
                      if (result.hasError) return Text(result.error.toString());
                      if (!result.hasData) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      return ListView(
                        children: [
                          for (final row in result.requireData)
                            ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                row['item_name_snapshot'].toString(),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              subtitle: Text(
                                '${SalesService.qty(SalesService.integer(row['qty_milli']))} × ${SalesService.money(SalesService.integer(row['unit_price_paise']))}',
                              ),
                              trailing: Text(
                                SalesService.money(
                                  SalesService.integer(row['line_total_paise']),
                                ),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ),
                const SizedBox(height: 6),
                if (discPaise > 0 || taxPaise > 0)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text(
                      'Subtotal ${SalesService.money(subPaise)}'
                      '${discPaise > 0 ? ' · Discount -${SalesService.money(discPaise)}' : ''}'
                      '${taxPaise > 0 ? ' · Tax ${SalesService.money(taxPaise)}' : ''}',
                      style: Theme.of(sheet).textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: discPaise > 0
                            ? Colors.deepOrange.shade800
                            : Theme.of(sheet).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                const Divider(),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (policy.can(SalesFunctionKeys.billingDiscount))
                      OutlinedButton.icon(
                        key: ValueKey('preview-edit-discount-$shortCode'),
                        icon: const Icon(Icons.discount_outlined, size: 16),
                        label: Text(
                          discPaise > 0 ? 'Edit Discount' : 'Add Discount',
                        ),
                        onPressed: () async {
                          final saleId = SalesService.integer(sale['sale_id']);
                          final lines = await widget.service.billLines(saleId);
                          final itemDisc = lines.fold<int>(
                            0,
                            (s, l) => s + SalesService.integer(l['discount_paise']),
                          );
                          final currentBillDisc = (discPaise - itemDisc).clamp(
                            0,
                            subPaise - itemDisc,
                          );
                          if (!mounted) return;
                          final picked = await showOverallBillDiscountDialog(
                            context,
                            title: 'Overall Discount · $shortCode',
                            subtotalPaise: subPaise - itemDisc,
                            currentDiscountPaise: currentBillDisc,
                            taxPaise: taxPaise,
                          );
                          if (picked == null || !mounted) return;
                          final navigator = Navigator.of(sheet);
                          final messenger = ScaffoldMessenger.of(context);
                          try {
                            await widget.service.updatePostedBillDiscount(
                              saleId,
                              billDiscountPaise: picked,
                            );
                            if (navigator.canPop()) navigator.pop();
                            widget.onChanged?.call();
                            messenger.showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Discount updated on $shortCode (New Total: ${SalesService.money(subPaise - itemDisc - picked + taxPaise)}).',
                                ),
                              ),
                            );
                          } catch (e) {
                            messenger.showSnackBar(
                              SnackBar(content: Text('Discount update failed: $e')),
                            );
                          }
                        },
                      ),
                    if (widget.onEditSale != null &&
                        '${sale['status']}' == 'POSTED' &&
                        policy.can(SalesFunctionKeys.billingOpen))
                      FilledButton.tonalIcon(
                        key: ValueKey('preview-edit-$shortCode'),
                        icon: const Icon(Icons.edit_outlined, size: 16),
                        label: const Text('Edit Bill'),
                        onPressed: () {
                          Navigator.pop(sheet);
                          widget.onEditSale!(
                            SalesService.integer(sale['sale_id']),
                          );
                        },
                      ),
                    if (widget.onRepeatSale != null &&
                        policy.can(SalesFunctionKeys.billingOpen))
                      FilledButton.tonalIcon(
                        key: ValueKey('preview-repeat-$shortCode'),
                        icon: const Icon(Icons.replay_outlined, size: 16),
                        label: const Text('Repeat Sale'),
                        onPressed: () {
                          Navigator.pop(sheet);
                          widget.onRepeatSale!(
                            SalesService.integer(sale['sale_id']),
                          );
                        },
                      ),
                    if (policy.can(SalesFunctionKeys.historyOpenReturns))
                      OutlinedButton.icon(
                        icon: const Icon(Icons.assignment_return_outlined, size: 16),
                        label: const Text('Returns Handoff'),
                        onPressed: () async {
                          final navigator = Navigator.of(sheet);
                          final messenger = ScaffoldMessenger.of(context);
                          try {
                            final handoff = await widget.service
                                .returnsHandoffForInvoice(
                                  SalesService.integer(sale['sale_id']),
                                );
                            navigator.pop();
                            messenger.showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Returns handoff ready for ${SalesService.shortBillCode(handoff.sale)} (${handoff.lines.length} line(s)). Open Returns module to process.',
                                ),
                              ),
                            );
                          } catch (e) {
                            messenger.showSnackBar(
                              SnackBar(content: Text('$e')),
                            );
                          }
                        },
                      ),
                    if (uid != null && widget.service.controller != null)
                      RecordSyncButton(
                        sync: () => widget.service.syncBill(uid),
                        previewRepair: widget.service.controller?.canPreviewRecordRepair == true
                            ? () => widget.service.previewBillRepair(uid)
                            : null,
                        onSendError: (msg) => widget.service.reportBillSyncIssue(
                          uid,
                          label: shortCode,
                          message: msg,
                        ),
                      ),
                    for (final action in _InvoiceAction.values)
                      if (policy.can(
                        action == _InvoiceAction.receiptImage ||
                                action == _InvoiceAction.instagram
                            ? SalesFunctionKeys.shareReceipt
                            : SalesFunctionKeys.sharePdf,
                      ))
                        OutlinedButton.icon(
                          icon: Icon(
                            action == _InvoiceAction.print
                                ? Icons.print_outlined
                                : Icons.share_outlined,
                            size: 16,
                          ),
                          label: Text(switch (action) {
                            _InvoiceAction.save => 'Save PDF',
                            _InvoiceAction.print => 'Print',
                            _InvoiceAction.whatsApp => 'WhatsApp PDF',
                            _InvoiceAction.share => 'Share PDF',
                            _InvoiceAction.receiptImage => 'WhatsApp Image',
                            _InvoiceAction.instagram => 'Instagram',
                          }),
                          onPressed: () {
                            Navigator.pop(sheet);
                            _output(sale, action);
                          },
                        ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _action(
    String key,
    IconData icon,
    String label,
    VoidCallback action, {
    String? hint,
    Color? color,
  }) {
    return Expanded(
      child: Tooltip(
        message: hint ?? label,
        child: TextButton(
          key: ValueKey(key),
          style: TextButton.styleFrom(
            foregroundColor: color,
            padding: const EdgeInsets.symmetric(horizontal: 2),
          ),
          onPressed: _busy ? null : action,
          child: FittedBox(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 17),
                const SizedBox(width: 4),
                Text(label),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final query = _query.text.trim().toLowerCase();

    final bills = (_filteredBills ?? widget.snapshot.posted).where((r) {
      if (widget.snapshot.isLocalBill(r) != _local) return false;
      final total = SalesService.integer(r['total_paise']);
      final paid = SalesService.integer(r['paid_paise']);
      final pending = SalesService.integer(r['pending_paise']);
      final isPaid = paid >= total && total > 0;
      if (_statusFilter == 'paid' && !isPaid) return false;
      if (_statusFilter == 'pending' && pending <= 0) return false;
      if (_statusFilter == 'due' && (total - paid - pending) <= 0) return false;
      if (query.isEmpty) return true;
      final shortCode = SalesService.shortBillCode(r).toLowerCase();
      final customer = (r['customer_name']?.toString() ?? '').toLowerCase();
      return shortCode.contains(query) ||
          customer.contains(query) ||
          r['sale_no'].toString().toLowerCase().contains(query);
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
          child: Column(
            children: [
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<bool>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: true, label: Text('This Device')),
                    ButtonSegment(value: false, label: Text('Other Devices')),
                  ],
                  selected: {_local},
                  onSelectionChanged: (value) =>
                      setState(() => _local = value.single),
                ),
              ),
              const SizedBox(height: 6),
              SizedBox(
                height: 40,
                child: TextField(
                  controller: _query,
                  onChanged: (_) => setState(() {}),
                  style: theme.textTheme.bodyMedium,
                  decoration: InputDecoration(
                    prefixIcon: Icon(
                      Icons.search,
                      size: 19,
                      color: colors.primary,
                    ),
                    prefixIconConstraints: const BoxConstraints(minWidth: 36),
                    hintText: 'Search B0001 / customer / ref',
                    isDense: true,
                    filled: true,
                    fillColor: colors.surfaceContainerLow,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 10,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: colors.outlineVariant),
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),

              // Row 2: Payment Status Filter Chips + Frozen Compact/Expand Toggle
              SizedBox(
                height: 36,
                child: Row(
                  children: [
                    Expanded(
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: [
                          for (final opt in const [
                            ('all', 'All'),
                            ('paid', 'Paid'),
                            ('pending', 'Pending'),
                            ('due', 'Credit Due'),
                          ]) ...[
                            ChoiceChip(
                              visualDensity: VisualDensity.compact,
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                              label: Text(opt.$2),
                              labelStyle: theme.textTheme.labelMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              side: BorderSide(color: colors.outlineVariant),
                              selected: _statusFilter == opt.$1,
                              onSelected: (_) =>
                                  setState(() => _statusFilter = opt.$1),
                            ),
                            const SizedBox(width: 6),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    AnalyticsFilterButton(
                      key: const ValueKey('sales-history-filter-btn'),
                      selection: _filter,
                      defaultDatePreset: AnalyticsDatePreset.allTime,
                      onPressed: _filterLoading ? null : _openFilters,
                    ),
                    IconButton(
                      tooltip: _compact ? 'Expand cards' : 'Compact list',
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 34,
                        minHeight: 34,
                      ),
                      onPressed: () => setState(() => _compact = !_compact),
                      icon: Icon(
                        _compact ? Icons.unfold_more : Icons.unfold_less,
                        size: 21,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (_busy || _filterLoading)
          const LinearProgressIndicator(minHeight: 2),
        Expanded(
          child: _filterError != null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_filterError!),
                      TextButton(
                        onPressed: _reloadFilteredBills,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                )
              : _filterLoading
              ? const Center(child: CircularProgressIndicator())
              : bills.isEmpty
              ? Center(
                  child: SingleChildScrollView(
                    child: Container(
                      width: double.infinity,
                      margin: const EdgeInsets.all(14),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 22,
                        vertical: 28,
                      ),
                      decoration: BoxDecoration(
                        color: colors.primaryContainer.withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: colors.outlineVariant),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.receipt_long_outlined,
                            size: 42,
                            color: colors.primary,
                          ),
                          const SizedBox(height: 10),
                          const Text('No matching posted bills.'),
                        ],
                      ),
                    ),
                  ),
                )
              : ListView.separated(
                  key: ValueKey(_local),
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 92),
                  itemCount: bills.length,
                  separatorBuilder: (_, _) =>
                      SizedBox(height: _compact ? 6 : 8),
                  itemBuilder: (context, index) {
                    final bill = bills[index];
                    final shortCode = SalesService.shortBillCode(bill);
                    final total = SalesService.integer(bill['total_paise']);
                    final paid = SalesService.integer(bill['paid_paise']);
                    final pending = SalesService.integer(bill['pending_paise']);
                    final billing = PartyBillingDetails.fromParty({
                      'party_name': bill['customer_name'],
                      'address_json': bill['customer_address_json'],
                    });
                    final customer = billing.displayLabel;
                    final when = _formatTime(
                      SalesService.integer(
                        bill['posted_at_ms'] ?? bill['created_at_ms'],
                      ),
                    );
                    final isPaid = paid >= total && total > 0;
                    final statusLabel = isPaid
                        ? 'Paid'
                        : pending > 0
                        ? 'Pending'
                        : 'Due';
                    final statusColor = isPaid
                        ? const Color(0xFF2E7D32)
                        : pending > 0
                        ? const Color(0xFF245A9C)
                        : Colors.orange.shade800;

                    return Card(
                      margin: EdgeInsets.zero,
                      elevation: _compact ? 0 : 0.8,
                      color: _compact
                          ? colors.surfaceContainerLow
                          : colors.surface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(_compact ? 12 : 14),
                        side: BorderSide(
                          color: colors.outlineVariant.withValues(alpha: 0.85),
                        ),
                      ),
                      key: ValueKey(bill['sale_uid'] ?? bill['sale_id']),
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        children: [
                          InkWell(
                            onTap: _busy ? null : () => _preview(bill),
                            child: Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: _compact ? 7 : 12,
                              ),
                              child: Column(
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        flex: 3,
                                        child: FittedBox(
                                          alignment: Alignment.centerLeft,
                                          fit: BoxFit.scaleDown,
                                          child: Text(
                                            shortCode,
                                            style: theme.textTheme.titleSmall
                                                ?.copyWith(
                                                  fontWeight: FontWeight.w800,
                                                ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        flex: 5,
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          alignment: Alignment.centerLeft,
                                          child: Text(
                                            when,
                                            style: theme.textTheme.bodySmall,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        flex: 4,
                                        child: Align(
                                          alignment: Alignment.centerRight,
                                          child: FittedBox(
                                            fit: BoxFit.scaleDown,
                                            child: Text(
                                              SalesService.money(total),
                                              style: theme.textTheme.titleMedium
                                                  ?.copyWith(
                                                    fontWeight: FontWeight.w800,
                                                  ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (!_compact) ...[
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            customer.isEmpty
                                                ? 'Walk-in Customer'
                                                : customer,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: theme.textTheme.bodySmall,
                                          ),
                                        ),
                                        Text(
                                          statusLabel,
                                          style: theme.textTheme.labelMedium
                                              ?.copyWith(color: statusColor),
                                        ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                          const Divider(height: 1),
                          Row(
                            children: [
                              if (widget.onEditSale != null &&
                                  bill['status'] == 'POSTED' &&
                                  widget.snapshot.policy.can(
                                    SalesFunctionKeys.billingOpen,
                                  ))
                                _action(
                                  'history-edit-$shortCode',
                                  Icons.edit_outlined,
                                  'Edit',
                                  () => widget.onEditSale!(
                                    SalesService.integer(bill['sale_id']),
                                  ),
                                ),
                              if (widget.onRepeatSale != null &&
                                  widget.snapshot.policy.can(
                                    SalesFunctionKeys.billingOpen,
                                  ))
                                _action(
                                  'history-repeat-$shortCode',
                                  Icons.replay,
                                  'Reload',
                                  () => widget.onRepeatSale!(
                                    SalesService.integer(bill['sale_id']),
                                  ),
                                  hint: 'Repeat this sale as a new bill',
                                ),
                              if (widget.snapshot.policy.can(
                                SalesFunctionKeys.billingCreate,
                              ))
                                _action(
                                  'history-delete-$shortCode',
                                  Icons.delete_outline,
                                  'Delete',
                                  () => _confirmDeleteBill(bill),
                                  color: colors.error,
                                ),
                              if (bill['sale_uid'] is String &&
                                  widget.service.controller != null)
                                Expanded(
                                  child: RecordSyncButton(
                                    shortLabel: true,
                                    sync: () => widget.service.syncBill(
                                      bill['sale_uid'] as String,
                                    ),
                                    previewRepair:
                                        widget
                                                .service
                                                .controller
                                                ?.canPreviewRecordRepair ==
                                            true
                                        ? () =>
                                              widget.service.previewBillRepair(
                                                bill['sale_uid'] as String,
                                              )
                                        : null,
                                    onSendError: (msg) =>
                                        widget.service.reportBillSyncIssue(
                                          bill['sale_uid'] as String,
                                          label: shortCode,
                                          message: msg,
                                        ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
