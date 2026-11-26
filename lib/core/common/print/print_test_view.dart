import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import 'print_engine.dart';

/// Interactive printer test console for both Mobile (Android/iOS) and
/// Desktop (Windows/macOS/Linux). Lets the user choose between Thermal POS
/// printers and Color / Canon printers, preview PDFs, and run live test prints.
class PrintTestView extends StatefulWidget {
  const PrintTestView({
    super.key,
    this.loadCapabilities = PrintEngine.capabilities,
    this.loadPrinters = PrintEngine.listPrinters,
  });

  final Future<PrintingInfo> Function() loadCapabilities;
  final Future<List<DiscoveredPrinter>> Function() loadPrinters;

  @override
  State<PrintTestView> createState() => _PrintTestViewState();
}

class _PrintTestViewState extends State<PrintTestView> {
  PrintingInfo _info = PrintingInfo.unavailable;
  List<DiscoveredPrinter> _printers = const [];
  DiscoveredPrinter? _selectedPrinter;
  PrintPaperPreset _preset = PrintPaperPreset.thermal80;
  bool _includeTamil = true;
  bool _includeColorStrip = true;
  bool _loadingPrinters = true;
  bool _busy = false;
  String? _statusMessage;
  bool _statusIsError = false;

  @override
  void initState() {
    super.initState();
    _refreshPrinters();
  }

  Future<void> _authorizeTestPrint() async {}

  Future<void> _refreshPrinters() async {
    setState(() {
      _loadingPrinters = true;
      _statusMessage = null;
      _statusIsError = false;
    });
    try {
      final info = await widget.loadCapabilities();
      final printers = await widget.loadPrinters();
      if (!mounted) return;
      DiscoveredPrinter? nextSelected = _selectedPrinter;
      if (nextSelected != null) {
        final match = printers.where((p) => p.url == nextSelected!.url);
        nextSelected = match.isNotEmpty ? match.first : null;
      }
      nextSelected ??= printers.isNotEmpty ? printers.first : null;

      setState(() {
        _info = info;
        _printers = printers;
        _selectedPrinter = nextSelected;
        if (nextSelected != null && _loadingPrinters) {
          _preset = nextSelected.suggestedPreset;
        }
        _loadingPrinters = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadingPrinters = false;
        _statusMessage = 'Could not inspect printers: $error';
        _statusIsError = true;
      });
    }
  }

  void _selectPrinter(DiscoveredPrinter printer) {
    setState(() {
      _selectedPrinter = printer;
      _preset = printer.suggestedPreset;
      _statusMessage =
          'Selected "${printer.name}" (${printer.category.badgeLabel}) · Suggested: ${printer.suggestedPreset.title}';
      _statusIsError = false;
    });
  }

  Future<Uint8List> _generatePdf() {
    return PrintEngine.buildTestDocument(
      preset: _preset,
      includeTamil: _includeTamil,
      includeColorStrip: _includeColorStrip,
      targetPrinterName: _selectedPrinter?.name,
    );
  }

  Future<void> _runPrint({bool forceSystemDialog = false}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _statusMessage = 'Generating ${_preset.title} test print...';
      _statusIsError = false;
    });
    final sw = Stopwatch()..start();
    try {
      final bytes = await _generatePdf();
      final ok = await PrintEngine.printToPrinter(
        bytes: bytes,
        name: 'KALLAH_Print_Test_${_preset.name}',
        authorize: _authorizeTestPrint,
        printer: forceSystemDialog ? null : _selectedPrinter?.printer,
        format: _preset.pageFormat,
        forceSystemDialog: forceSystemDialog,
      );
      sw.stop();
      if (!mounted) return;
      final targetLabel = (!forceSystemDialog &&
              _selectedPrinter != null &&
              _info.directPrint)
          ? _selectedPrinter!.name
          : 'System Print Dialog';
      setState(() {
        _busy = false;
        _statusIsError = !ok;
        _statusMessage = ok
            ? 'Sent ${_preset.title} test print to $targetLabel (${sw.elapsedMilliseconds} ms).'
            : 'Print job was cancelled or did not complete.';
      });
    } catch (error) {
      sw.stop();
      if (!mounted) return;
      setState(() {
        _busy = false;
        _statusIsError = true;
        _statusMessage = 'Print failed: $error';
      });
    }
  }

  Future<void> _runPreview() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _statusMessage = 'Preparing ${_preset.title} preview...';
      _statusIsError = false;
    });
    try {
      final bytes = await _generatePdf();
      if (!mounted) return;
      setState(() {
        _busy = false;
        _statusMessage = null;
      });
      await PrintEngine.preview(
        context: context,
        bytes: bytes,
        name: 'Print Test · ${_preset.title}',
        authorize: _authorizeTestPrint,
        format: _preset.pageFormat,
        targetPrinter: _selectedPrinter?.printer,
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _statusIsError = true;
        _statusMessage = 'Preview failed: $error';
      });
    }
  }

  Future<void> _runSavePdf() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _statusMessage = 'Saving ${_preset.title} PDF...';
      _statusIsError = false;
    });
    try {
      final bytes = await _generatePdf();
      final saved = await PrintEngine.savePdf(
        bytes: bytes,
        name: 'KALLAH_Print_Test_${_preset.name}',
        authorize: _authorizeTestPrint,
      );
      if (!mounted) return;
      setState(() {
        _busy = false;
        _statusIsError = false;
        _statusMessage = saved
            ? 'Saved ${_preset.title} test PDF.'
            : 'Save cancelled.';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _statusIsError = true;
        _statusMessage = 'Save failed: $error';
      });
    }
  }

  IconData _categoryIcon(PrinterCategory category) => switch (category) {
    PrinterCategory.thermal => Icons.receipt_long_outlined,
    PrinterCategory.colorOrStandard => Icons.print_outlined,
    PrinterCategory.virtualPdf => Icons.picture_as_pdf_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final platformName = defaultTargetPlatform.name.toUpperCase();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 920),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header & Platform Capabilities
              Card(
                elevation: 0,
                color: colors.surfaceContainerLow,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: colors.outlineVariant),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.print_rounded, color: colors.primary),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'KALLAH Print Engine Test',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: _loadingPrinters || _busy
                                ? null
                                : _refreshPrinters,
                            icon: const Icon(Icons.refresh, size: 18),
                            label: const Text('Refresh Printers'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _CapabilityChip(
                            label: 'Platform: $platformName',
                            active: true,
                          ),
                          _CapabilityChip(
                            label: 'Printer List',
                            active: _info.canListPrinters,
                          ),
                          _CapabilityChip(
                            label: 'Direct Print',
                            active: _info.directPrint,
                          ),
                          _CapabilityChip(
                            label: 'System Dialog',
                            active: _info.canPrint,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Step 1: Connected Printers Selector
              Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: colors.outlineVariant),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '1. Choose Target Printer (Thermal / Canon Color / PDF)',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (_loadingPrinters)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 16),
                          child: Center(child: CircularProgressIndicator()),
                        )
                      else if (_info.canListPrinters) ...[
                        if (_printers.isEmpty)
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: colors.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Text(
                              'No installed printers detected on this device. Connect your Thermal or Canon printer and tap Refresh Printers, or use System Print Dialog.',
                            ),
                          )
                        else
                          Column(
                            children: [
                              for (final p in _printers)
                                _PrinterTile(
                                  printer: p,
                                  selected: _selectedPrinter?.url == p.url,
                                  icon: _categoryIcon(p.category),
                                  onTap: () => _selectPrinter(p),
                                ),
                            ],
                          ),
                      ] else
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: colors.secondaryContainer.withValues(
                              alpha: 0.45,
                            ),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.smartphone_outlined,
                                color: colors.secondary,
                              ),
                              const SizedBox(width: 10),
                              const Expanded(
                                child: Text(
                                  'Mobile mode: Tap "Print Now" below to open the Android / iOS Print Picker. From there you can choose your Canon Wi-Fi Color Printer, Bluetooth/USB Thermal Print Service, or Save as PDF.',
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Step 2: Paper & Layout Mode
              Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: colors.outlineVariant),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '2. Select Paper & Layout Format',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          for (final preset in PrintPaperPreset.values)
                            ChoiceChip(
                              key: ValueKey('print-preset-${preset.name}'),
                              selected: _preset == preset,
                              avatar: Icon(
                                preset.isThermal
                                    ? Icons.receipt_long_outlined
                                    : Icons.palette_outlined,
                                size: 18,
                              ),
                              label: Text(
                                '${preset.title} · ${preset.subtitle}',
                              ),
                              onSelected: _busy
                                  ? null
                                  : (_) => setState(() => _preset = preset),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 16,
                        runSpacing: 4,
                        children: [
                          FilterChip(
                            label: const Text('Include Tamil + ₹ Text'),
                            selected: _includeTamil,
                            onSelected: _busy
                                ? null
                                : (v) => setState(() => _includeTamil = v),
                          ),
                          if (!_preset.isThermal)
                            FilterChip(
                              label: const Text('Color Calibration Strip'),
                              selected: _includeColorStrip,
                              onSelected: _busy
                                  ? null
                                  : (v) =>
                                      setState(() => _includeColorStrip = v),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Step 3: Action Buttons
              Card(
                elevation: 0,
                color: colors.surfaceContainerLow,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: colors.outlineVariant),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          FilledButton.icon(
                            key: const ValueKey('print-test-primary-button'),
                            onPressed: _busy ? null : () => _runPrint(),
                            icon: _busy
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.print),
                            label: Text(
                              _selectedPrinter != null && _info.directPrint
                                  ? 'Print to ${_selectedPrinter!.name}'
                                  : 'Print Now (${_preset.title})',
                            ),
                          ),
                          if (_info.canListPrinters)
                            OutlinedButton.icon(
                              key: const ValueKey('print-test-dialog-button'),
                              onPressed: _busy
                                  ? null
                                  : () => _runPrint(forceSystemDialog: true),
                              icon: const Icon(Icons.tune_outlined, size: 18),
                              label: const Text('System Print Dialog'),
                            ),
                          OutlinedButton.icon(
                            key: const ValueKey('print-test-preview-button'),
                            onPressed: _busy ? null : _runPreview,
                            icon: const Icon(
                              Icons.visibility_outlined,
                              size: 18,
                            ),
                            label: const Text('Preview PDF'),
                          ),
                          OutlinedButton.icon(
                            key: const ValueKey('print-test-save-button'),
                            onPressed: _busy ? null : _runSavePdf,
                            icon: const Icon(
                              Icons.download_outlined,
                              size: 18,
                            ),
                            label: const Text('Save PDF'),
                          ),
                        ],
                      ),
                      if (_statusMessage != null) ...[
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: _statusIsError
                                ? colors.errorContainer
                                : colors.primaryContainer.withValues(
                                    alpha: 0.55,
                                  ),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            _statusMessage!,
                            style: TextStyle(
                              color: _statusIsError
                                  ? colors.onErrorContainer
                                  : colors.onPrimaryContainer,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CapabilityChip extends StatelessWidget {
  const _CapabilityChip({required this.label, required this.active});

  final String label;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: active
            ? colors.primaryContainer.withValues(alpha: 0.6)
            : colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            active ? Icons.check_circle_outline : Icons.info_outline,
            size: 14,
            color: active ? colors.primary : colors.onSurfaceVariant,
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: active ? colors.onPrimaryContainer : colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _PrinterTile extends StatelessWidget {
  const _PrinterTile({
    required this.printer,
    required this.selected,
    required this.icon,
    required this.onTap,
  });

  final DiscoveredPrinter printer;
  final bool selected;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: selected
                ? colors.primaryContainer.withValues(alpha: 0.45)
                : colors.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? colors.primary : colors.outlineVariant,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(
                selected
                    ? Icons.radio_button_checked
                    : Icons.radio_button_unchecked,
                color: selected ? colors.primary : colors.onSurfaceVariant,
                size: 20,
              ),
              const SizedBox(width: 10),
              Icon(icon, color: colors.primary, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      printer.name,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    if (printer.model != null && printer.model!.isNotEmpty)
                      Text(
                        printer.model!,
                        style: TextStyle(
                          fontSize: 12,
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
              Wrap(
                spacing: 6,
                children: [
                  _MiniTag(
                    label: printer.category.badgeLabel,
                    bg: colors.secondaryContainer,
                    fg: colors.onSecondaryContainer,
                  ),
                  if (printer.isDefault)
                    _MiniTag(
                      label: 'Default',
                      bg: colors.primaryContainer,
                      fg: colors.onPrimaryContainer,
                    ),
                  if (!printer.isAvailable)
                    _MiniTag(
                      label: 'Offline',
                      bg: colors.errorContainer,
                      fg: colors.onErrorContainer,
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

class _MiniTag extends StatelessWidget {
  const _MiniTag({required this.label, required this.bg, required this.fg});

  final String label;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: fg),
      ),
    );
  }
}
