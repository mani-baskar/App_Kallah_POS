import 'dart:async';

import 'package:flutter/material.dart';

import '../core/common/feature_json_store.dart';
import '../core/common/print/bill_printer_config.dart';
import '../core/common/print/print_engine.dart';
import '../core/common/print/printer_device_discovery.dart';
import '../core/common/print/printer_models.dart';
import '../core/common/print/printer_service.dart';
import 'secret_db_service.dart';

/// Interactive thermal receipt margin calibration inside Secret Console.
///
/// Lets an operator drag left/right margin handles on a live 58mm / 80mm
/// receipt preview, print a test slip immediately, and save & sync the
/// calibrated margins to every device in the branch via `branch_settings`
/// (`ext.feature_config.thermal_layout_margins`).
class SecretPrintLayoutTab extends StatefulWidget {
  const SecretPrintLayoutTab({
    super.key,
    required this.service,
    this.onActivity,
  });

  final SecretDbService service;
  final VoidCallback? onActivity;

  @override
  State<SecretPrintLayoutTab> createState() => _SecretPrintLayoutTabState();
}

class _SecretPrintLayoutTabState extends State<SecretPrintLayoutTab> {
  ThermalMarginConfig _config = const ThermalMarginConfig();
  PrinterLayout _selectedLayout = PrinterLayout.thermal58;
  bool _loading = true;
  bool _saving = false;
  bool _printing = false;
  String? _statusMessage;
  bool _statusIsError = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final loaded = await ThermalMarginStore.load(widget.service.database);
      final printerSettings = await BillPrinterConfig.load(
        database: widget.service.database,
      );
      if (!mounted) return;
      setState(() {
        _config = loaded;
        _selectedLayout =
            printerSettings.activeLayout == PrinterLayout.thermal80
                ? PrinterLayout.thermal80
                : PrinterLayout.thermal58;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _statusMessage = 'Failed to load print layout: $error';
        _statusIsError = true;
      });
    }
  }

  bool get _is58 => _selectedLayout == PrinterLayout.thermal58;
  double get _paperWidthMm => _is58 ? 58.0 : 80.0;
  double get _maxMarginMm =>
      _is58 ? ThermalMarginConfig.maxMarginMm58 : ThermalMarginConfig.maxMarginMm80;
  double get _leftMm => _is58 ? _config.leftMm58 : _config.leftMm80;
  double get _rightMm => _is58 ? _config.rightMm58 : _config.rightMm80;

  double _snapHalf(double v) => (v * 2).round() / 2.0;

  void _updateMargins({double? left, double? right}) {
    widget.onActivity?.call();
    final minPrintable = _is58 ? 28.0 : 40.0;
    var nextLeft = left != null ? _snapHalf(left) : _leftMm;
    var nextRight = right != null ? _snapHalf(right) : _rightMm;
    nextLeft = nextLeft.clamp(0.0, _maxMarginMm);
    nextRight = nextRight.clamp(0.0, _maxMarginMm);
    if (_paperWidthMm - nextLeft - nextRight < minPrintable) {
      if (left != null) {
        nextLeft = (_paperWidthMm - nextRight - minPrintable)
            .clamp(0.0, _maxMarginMm);
      } else if (right != null) {
        nextRight = (_paperWidthMm - nextLeft - minPrintable)
            .clamp(0.0, _maxMarginMm);
      }
    }
    setState(() {
      _config = _is58
          ? _config.copyWith(leftMm58: nextLeft, rightMm58: nextRight)
          : _config.copyWith(leftMm80: nextLeft, rightMm80: nextRight);
      _statusMessage = null;
    });
  }

  void _resetCurrent() {
    _updateMargins(
      left: _is58 ? 2.0 : 2.5,
      right: _is58 ? 2.0 : 2.5,
    );
  }

  Future<void> _saveAndSync() async {
    widget.onActivity?.call();
    if (_saving) return;
    setState(() {
      _saving = true;
      _statusMessage = null;
    });
    try {
      await ThermalMarginStore.save(
        widget.service.database,
        _config,
        controller: widget.service.controller,
      );
      final ctrl = widget.service.controller;
      if (ctrl != null) {
        unawaited(ctrl.refreshAll());
      }
      if (!mounted) return;
      setState(() {
        _statusMessage =
            'Saved & queued for branch sync (${_is58 ? '58mm' : '80mm'}: L ${_leftMm.toStringAsFixed(1)}mm · R ${_rightMm.toStringAsFixed(1)}mm).';
        _statusIsError = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _statusMessage = 'Save failed: $error';
        _statusIsError = true;
      });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _printTest() async {
    widget.onActivity?.call();
    if (_printing) return;
    setState(() {
      _printing = true;
      _statusMessage = null;
    });
    try {
      final db = widget.service.database;
      final settings = await BillPrinterConfig.load(database: db);
      final installed = await PrinterDeviceDiscovery.installedPrinters();
      final profile = PrinterService.resolve(
        layout: _selectedLayout,
        defaults: settings.profiles,
        installed: installed,
      );
      final header = await BillPrinterConfig.resolveBusinessHeader(db);
      final bytes = await BillPrinterConfig.buildBillPdf(
        layout: _selectedLayout,
        header: header,
        thermalMargins: _config,
        request: BillPrintRequest(
          billCode: 'TEST-LYT',
          timestampMs: DateTime.now().millisecondsSinceEpoch,
          paymentModeLabel:
              'L:${_leftMm.toStringAsFixed(1)}mm R:${_rightMm.toStringAsFixed(1)}mm',
          customerName: 'Margin Calibration',
          items: const [
            ReceiptLineItem(
              name: 'Filter Coffee',
              qty: '2',
              rate: '25.00',
              amount: '50.00',
            ),
            ReceiptLineItem(
              name: 'Masala Dosa',
              qty: '1',
              rate: '80.00',
              amount: '80.00',
            ),
          ],
          subtotalPaise: 13000,
          discountPaise: 0,
          taxPaise: 0,
          totalPaise: 13000,
        ),
      );
      final ok = await PrinterService.submit(
        layout: _selectedLayout,
        profile: profile,
        bytes: bytes,
        name: 'LayoutTest_${_is58 ? '58mm' : '80mm'}',
        authorize: () async {},
      );
      if (!mounted) return;
      setState(() {
        _statusMessage = ok
            ? 'Test receipt sent to ${profile.name} (L ${_leftMm.toStringAsFixed(1)}mm · R ${_rightMm.toStringAsFixed(1)}mm).'
            : 'Print cancelled or printer did not accept job.';
        _statusIsError = !ok;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _statusMessage = 'Print test failed: $error';
        _statusIsError = true;
      });
    } finally {
      if (mounted) setState(() => _printing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    final printableMm = (_paperWidthMm - _leftMm - _rightMm).clamp(0.0, _paperWidthMm);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(Icons.tune_rounded, color: colors.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Thermal Print Layout (Branch-Synced)',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            'Drag the left/right edges on the receipt below or use sliders, test print, then Save to sync to all devices in this branch.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SegmentedButton<PrinterLayout>(
                  segments: const [
                    ButtonSegment(
                      value: PrinterLayout.thermal58,
                      label: Text('Thermal 58mm'),
                      icon: Icon(Icons.receipt_outlined, size: 18),
                    ),
                    ButtonSegment(
                      value: PrinterLayout.thermal80,
                      label: Text('Thermal 80mm'),
                      icon: Icon(Icons.receipt_long_outlined, size: 18),
                    ),
                  ],
                  selected: {_selectedLayout},
                  onSelectionChanged: (next) {
                    widget.onActivity?.call();
                    setState(() {
                      _selectedLayout = next.first;
                      _statusMessage = null;
                    });
                  },
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        // Interactive draggable paper preview
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                Text(
                  'Paper: ${_paperWidthMm.toStringAsFixed(0)} mm  •  Left: ${_leftMm.toStringAsFixed(1)} mm  •  Print: ${printableMm.toStringAsFixed(1)} mm  •  Right: ${_rightMm.toStringAsFixed(1)} mm',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colors.primary,
                  ),
                ),
                const SizedBox(height: 10),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final paperPx =
                        (constraints.maxWidth.clamp(220.0, 340.0)).toDouble();
                    final pxPerMm = paperPx / _paperWidthMm;
                    final leftPx = _leftMm * pxPerMm;
                    final rightPx = _rightMm * pxPerMm;

                    return Center(
                      child: Container(
                        width: paperPx,
                        height: 230,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: colors.outlineVariant,
                            width: 1.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.08),
                              blurRadius: 10,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Stack(
                          children: [
                            // Left shaded margin zone
                            Positioned(
                              left: 0,
                              top: 0,
                              bottom: 0,
                              width: leftPx,
                              child: Container(
                                color: colors.primary.withValues(alpha: 0.14),
                              ),
                            ),
                            // Right shaded margin zone
                            Positioned(
                              right: 0,
                              top: 0,
                              bottom: 0,
                              width: rightPx,
                              child: Container(
                                color: colors.tertiary.withValues(alpha: 0.16),
                              ),
                            ),
                            // Sample receipt content inside calibrated area
                            Positioned(
                              left: leftPx,
                              right: rightPx,
                              top: 10,
                              bottom: 10,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  border: Border.symmetric(
                                    vertical: BorderSide(
                                      color: colors.primary.withValues(alpha: 0.4),
                                      width: 1,
                                    ),
                                  ),
                                ),
                                child: const Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    Text(
                                      'KPS Bakery',
                                      textAlign: TextAlign.center,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: Colors.black87,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 13,
                                      ),
                                    ),
                                    Text(
                                      'Bill: BB0013  •  UPI',
                                      textAlign: TextAlign.center,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: Colors.black54,
                                        fontSize: 10,
                                      ),
                                    ),
                                    Divider(height: 12, color: Colors.black26),
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text('ITEM',
                                            style: TextStyle(
                                                color: Colors.black87,
                                                fontSize: 10,
                                                fontWeight: FontWeight.w700)),
                                        Text('AMOUNT',
                                            style: TextStyle(
                                                color: Colors.black87,
                                                fontSize: 10,
                                                fontWeight: FontWeight.w700)),
                                      ],
                                    ),
                                    SizedBox(height: 6),
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: Text('Filter Coffee x2',
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                  color: Colors.black87,
                                                  fontSize: 10)),
                                        ),
                                        Text('50.00',
                                            style: TextStyle(
                                                color: Colors.black87,
                                                fontSize: 10)),
                                      ],
                                    ),
                                    SizedBox(height: 4),
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: Text('Masala Dosa x1',
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                  color: Colors.black87,
                                                  fontSize: 10)),
                                        ),
                                        Text('80.00',
                                            style: TextStyle(
                                                color: Colors.black87,
                                                fontSize: 10)),
                                      ],
                                    ),
                                    Divider(height: 14, color: Colors.black26),
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text('TOTAL',
                                            style: TextStyle(
                                                color: Colors.black,
                                                fontSize: 12,
                                                fontWeight: FontWeight.w800)),
                                        Text('130.00',
                                            style: TextStyle(
                                                color: Colors.black,
                                                fontSize: 12,
                                                fontWeight: FontWeight.w800)),
                                      ],
                                    ),
                                    Spacer(),
                                    Text(
                                      'Thank you! Visit again.',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: Colors.black54,
                                        fontSize: 9,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            // Left draggable handle
                            Positioned(
                              left: (leftPx - 14).clamp(0.0, paperPx - 28),
                              top: 0,
                              bottom: 0,
                              width: 28,
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onHorizontalDragUpdate: (details) {
                                  _updateMargins(
                                    left: _leftMm + details.delta.dx / pxPerMm,
                                  );
                                },
                                child: Center(
                                  child: Container(
                                    width: 14,
                                    height: 52,
                                    decoration: BoxDecoration(
                                      color: colors.primary,
                                      borderRadius: BorderRadius.circular(7),
                                    ),
                                    child: Icon(
                                      Icons.drag_indicator,
                                      size: 12,
                                      color: colors.onPrimary,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            // Right draggable handle
                            Positioned(
                              right: (rightPx - 14).clamp(0.0, paperPx - 28),
                              top: 0,
                              bottom: 0,
                              width: 28,
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onHorizontalDragUpdate: (details) {
                                  _updateMargins(
                                    right: _rightMm - details.delta.dx / pxPerMm,
                                  );
                                },
                                child: Center(
                                  child: Container(
                                    width: 14,
                                    height: 52,
                                    decoration: BoxDecoration(
                                      color: colors.tertiary,
                                      borderRadius: BorderRadius.circular(7),
                                    ),
                                    child: Icon(
                                      Icons.drag_indicator,
                                      size: 12,
                                      color: colors.onTertiary,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 14),
                _MarginSliderRow(
                  label: 'Left Space',
                  valueMm: _leftMm,
                  maxMm: _maxMarginMm,
                  color: colors.primary,
                  onChanged: (v) => _updateMargins(left: v),
                ),
                const SizedBox(height: 8),
                _MarginSliderRow(
                  label: 'Right Space',
                  valueMm: _rightMm,
                  maxMm: _maxMarginMm,
                  color: colors.tertiary,
                  onChanged: (v) => _updateMargins(right: v),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: _resetCurrent,
                    icon: const Icon(Icons.restart_alt, size: 18),
                    label: const Text('Reset Default'),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (_statusMessage != null) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _statusIsError
                  ? colors.errorContainer
                  : colors.primaryContainer.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              _statusMessage!,
              style: TextStyle(
                color: _statusIsError
                    ? colors.onErrorContainer
                    : colors.onSurface,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                key: const ValueKey('secret-print-layout-test'),
                onPressed: _printing ? null : _printTest,
                icon: _printing
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.print_outlined),
                label: const Text('Print Test'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.icon(
                key: const ValueKey('secret-print-layout-save'),
                onPressed: _saving ? null : _saveAndSync,
                icon: _saving
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.cloud_upload_outlined),
                label: const Text('Save & Sync'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _MarginSliderRow extends StatelessWidget {
  const _MarginSliderRow({
    required this.label,
    required this.valueMm,
    required this.maxMm,
    required this.color,
    required this.onChanged,
  });

  final String label;
  final double valueMm;
  final double maxMm;
  final Color color;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Text(
              '$label: ${valueMm.toStringAsFixed(1)} mm',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const Spacer(),
            IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: valueMm > 0 ? () => onChanged(valueMm - 0.5) : null,
              icon: const Icon(Icons.remove_circle_outline, size: 20),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              onPressed:
                  valueMm < maxMm ? () => onChanged(valueMm + 0.5) : null,
              icon: const Icon(Icons.add_circle_outline, size: 20),
            ),
          ],
        ),
        Slider(
          value: valueMm.clamp(0.0, maxMm),
          min: 0.0,
          max: maxMm,
          divisions: (maxMm * 2).round(),
          activeColor: color,
          label: '${valueMm.toStringAsFixed(1)} mm',
          onChanged: onChanged,
        ),
      ],
    );
  }
}
