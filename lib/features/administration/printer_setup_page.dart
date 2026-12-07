import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../../activation/activation_service.dart';
import '../../core/common/app_data_provider.dart';
import '../../core/common/controlling/controlling_engine.dart';
import '../../core/common/image_process/image_process_engine.dart';
import '../../core/common/print/bill_printer_config.dart';
import '../../core/common/print/print_engine.dart';
import '../../core/common/print/print_test_view.dart';
import '../../core/common/print/printer_models.dart';
import '../../core/database/app_database.dart';
import 'data_import_service.dart';

class PrinterSetupPage extends StatefulWidget {
  const PrinterSetupPage({
    super.key,
    required this.database,
    this.api,
    this.controller,
  });
  final AppDatabase database;
  final ActivationService? api;
  final ControllingEngine? controller;

  @override
  State<PrinterSetupPage> createState() => _PrinterSetupPageState();
}

class _PrinterSetupPageState extends State<PrinterSetupPage> {
  late final _service = AdministrationService(
    widget.database,
    api: widget.api,
    controller: widget.controller,
  );
  final _name = TextEditingController();
  final _subtitle = TextEditingController();
  final _footer = TextEditingController();
  ReceiptDesign _design = ReceiptDesign.classicClean;
  String? _logoUid, _logoHash, _error, _message;
  Uint8List? _logo;
  bool _loading = true, _busy = false, _canEdit = false, _dirty = false;
  Map<ReceiptDesign, Future<Uint8List>> _previews = {};
  Timer? _debounce;
  StreamSubscription<void>? _changes;

  @override
  void initState() {
    super.initState();
    _load();
    _changes = AppDataProvider.shared.catalogChanges.listen((_) {
      if (!_dirty && !_busy) _load();
    });
    ImageProcessEngine.instance.version.addListener(_mediaChanged);
  }

  @override
  void dispose() {
    _changes?.cancel();
    _debounce?.cancel();
    ImageProcessEngine.instance.version.removeListener(_mediaChanged);
    _name.dispose();
    _subtitle.dispose();
    _footer.dispose();
    super.dispose();
  }

  void _mediaChanged() {
    if (!_dirty && !_busy) _load();
  }

  Future<void> _load() async {
    try {
      await _service.authorizePrinterSetup();
      var canEdit = true;
      try {
        await _service.authorizeReceiptDesign();
      } catch (_) {
        canEdit = false;
      }
      final header = await BillPrinterConfig.resolveBusinessHeader(
        widget.database,
      );
      final raw = await BillPrinterConfig.readReceiptTemplate(widget.database);
      final brand = raw['branding'] == null
          ? ReceiptBranding(
              design: ReceiptDesign.classicClean,
              businessName: header.businessName,
              subtitle: header.subtitle ?? '',
              footer: header.footerNote ?? 'Thank You!',
            )
          : ReceiptBranding.fromTemplate(raw);
      final logo = await BillPrinterConfig.loadReceiptLogo(
        widget.database,
        brand,
      );
      if (!mounted || _dirty || _busy) return;
      _name.text = brand.businessName;
      _subtitle.text = brand.subtitle;
      _footer.text = brand.footer;
      setState(() {
        _design = brand.design;
        _logoUid = brand.logoUid;
        _logoHash = brand.logoSha256;
        _logo = logo;
        _canEdit = canEdit;
        _loading = false;
        _error = null;
        _message = brand.logoUid != null && logo == null
            ? 'Logo is downloading. Printing keeps the last complete design.'
            : null;
        _refreshPreviews();
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = '$error';
        });
      }
    }
  }

  ReceiptBranding _brand([ReceiptDesign? design]) => ReceiptBranding(
    design: design ?? _design,
    businessName: _name.text.trim(),
    subtitle: _subtitle.text.trim(),
    footer: _footer.text.trim(),
    logoUid: _logoUid,
    logoSha256: _logoHash,
    logoBytes: _logo,
  );

  Future<Uint8List> _preview(ReceiptBranding brand) async {
    final pdf = await BillPrinterConfig.buildBillPdf(
      layout: PrinterLayout.thermal80,
      header: BillBusinessHeader(
        businessName: brand.businessName,
        branding: brand,
      ),
      request: const BillPrintRequest(
        billCode: 'PREVIEW-001',
        paymentModeLabel: 'CASH',
        timestampMs: 1796620800000,
        items: [
          ReceiptLineItem(
            name: 'Butter Bun',
            qty: '2',
            rate: '12.00',
            amount: '24.00',
          ),
          ReceiptLineItem(
            name: 'Masala Tea',
            qty: '2',
            rate: '15.00',
            amount: '30.00',
          ),
          ReceiptLineItem(
            name: 'Ghee Biscuit',
            qty: '1',
            rate: '40.00',
            amount: '40.00',
          ),
        ],
        subtotalPaise: 9400,
        discountPaise: 0,
        taxPaise: 0,
        totalPaise: 9400,
      ),
    );
    return (await Printing.raster(pdf, pages: [0], dpi: 96).first).toPng();
  }

  void _refreshPreviews() {
    final name = _name.text.trim();
    final footer = _footer.text.trim();
    _previews = {
      for (final design in ReceiptDesign.values)
        design: _preview(
          ReceiptBranding(
            design: design,
            businessName: name.isEmpty ? 'My Bakery' : name,
            subtitle: _subtitle.text.trim(),
            footer: footer.isEmpty ? 'Thank You!' : footer,
            logoBytes: _logo,
          ),
        ),
    };
  }

  void _edited() {
    _dirty = true;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      if (mounted) setState(_refreshPreviews);
    });
  }

  Future<void> _pickLogo() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final brand = await _service.pickReceiptLogo(_brand());
      if (mounted && brand != null) {
        setState(() {
          _logoUid = brand.logoUid;
          _logoHash = brand.logoSha256;
          _logo = brand.logoBytes;
          _dirty = true;
          _refreshPreviews();
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
      _message = null;
    });
    try {
      await _service.saveReceiptBranding(_brand());
      // Prime the complete local design before another device's media update.
      await BillPrinterConfig.resolveReceiptBranding(widget.database);
      if (mounted) {
        setState(() {
          _dirty = false;
          _message =
              'Saved for this branch. Other devices receive it through sync.';
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openConnection() async {
    final header = await BillPrinterConfig.resolveBusinessHeader(
      widget.database,
    );
    if (!mounted) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(title: const Text('Printer Connection & Test')),
          body: PrintTestView(
            loadProfiles: _service.loadPrinterProfiles,
            saveProfile: (layout, profile) async {
              await _service.savePrinterProfile(layout, profile);
              await BillPrinterConfig.saveProfile(
                layout,
                profile,
                database: widget.database,
              );
            },
            authorize: _service.authorizePrinterSetup,
            businessName: header.businessName,
            branding: header.branding,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    if (_loading) return const Center(child: CircularProgressIndicator());
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        FilledButton.tonalIcon(
          onPressed: _busy
              ? null
              : () async {
                  try {
                    await _openConnection();
                  } catch (error) {
                    if (mounted) setState(() => _error = '$error');
                  }
                },
          icon: const Icon(Icons.print_outlined),
          label: const Text('Printer Connection & Test'),
        ),
        const SizedBox(height: 20),
        Text(
          'Branch receipt design',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 6),
        const Text(
          'Choose a header and footer for sales, purchases and other documents. '
          'The same branch design is used on every synced device.',
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 1000
                ? 4
                : constraints.maxWidth >= 550
                ? 2
                : 1;
            final width = (constraints.maxWidth - 12 * (columns - 1)) / columns;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final design in ReceiptDesign.values)
                  SizedBox(
                    width: width,
                    child: Semantics(
                      selected: _design == design,
                      button: true,
                      child: Card(
                        clipBehavior: Clip.antiAlias,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(
                            color: _design == design
                                ? colors.primary
                                : colors.outlineVariant,
                            width: _design == design ? 2 : 1,
                          ),
                        ),
                        child: InkWell(
                          onTap: !_canEdit || _busy
                              ? null
                              : () => setState(() {
                                  _design = design;
                                  _dirty = true;
                                }),
                          child: Column(
                            children: [
                              Container(
                                height: 275,
                                color: Colors.white,
                                width: double.infinity,
                                padding: const EdgeInsets.all(8),
                                child: FutureBuilder<Uint8List>(
                                  future: _previews[design],
                                  builder: (context, snapshot) {
                                    if (snapshot.hasError) {
                                      return const Center(
                                        child: Text(
                                          'Preview unavailable',
                                          style: TextStyle(color: Colors.black),
                                        ),
                                      );
                                    }
                                    if (!snapshot.hasData) {
                                      return const Center(
                                        child: CircularProgressIndicator(),
                                      );
                                    }
                                    return Image.memory(
                                      snapshot.data!,
                                      fit: BoxFit.contain,
                                      semanticLabel:
                                          '${design.title} receipt preview',
                                    );
                                  },
                                ),
                              ),
                              ListTile(
                                dense: true,
                                title: Text(design.title),
                                trailing: Icon(
                                  _design == design
                                      ? Icons.check_circle
                                      : Icons.radio_button_unchecked,
                                  color: _design == design
                                      ? colors.primary
                                      : colors.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 20),
        Text(
          'Customize ${_design.title}',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _name,
          enabled: _canEdit && !_busy,
          maxLength: 140,
          onChanged: (_) => _edited(),
          decoration: const InputDecoration(
            labelText: 'Business name on print',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _subtitle,
          enabled: _canEdit && !_busy,
          maxLength: 160,
          onChanged: (_) => _edited(),
          decoration: const InputDecoration(
            labelText: 'Subtitle (optional)',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 12,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (_logo != null)
              Image.memory(_logo!, width: 64, height: 64, fit: BoxFit.contain),
            OutlinedButton.icon(
              onPressed: !_canEdit || _busy ? null : _pickLogo,
              icon: const Icon(Icons.add_photo_alternate_outlined),
              label: Text(_logoUid == null ? 'Upload logo' : 'Replace logo'),
            ),
            if (_logoUid != null)
              TextButton(
                onPressed: !_canEdit || _busy
                    ? null
                    : () => setState(() {
                        _logo = null;
                        _logoUid = null;
                        _logoHash = null;
                        _dirty = true;
                        _refreshPreviews();
                      }),
                child: const Text('Remove logo'),
              ),
          ],
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _footer,
          enabled: _canEdit && !_busy,
          maxLength: 240,
          maxLines: 2,
          onChanged: (_) => _edited(),
          decoration: const InputDecoration(
            labelText: 'Thank-you / footer message',
            border: OutlineInputBorder(),
          ),
        ),
        if (!_canEdit)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Text(
              'An owner or manager with receipt settings access can change this design.',
            ),
          ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(_error!, style: TextStyle(color: colors.error)),
          ),
        if (_message != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(_message!),
          ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.icon(
            onPressed: !_canEdit || _busy ? null : _save,
            icon: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.save_outlined),
            label: const Text('Save for this Branch'),
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}
