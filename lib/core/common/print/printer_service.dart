import 'dart:io';
import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../feature_json_store.dart';
import 'print_engine.dart';
import 'printer_device_discovery.dart';
import 'printer_escpos_adapter.dart';
import 'printer_layout_renderer.dart';
import 'printer_models.dart';

abstract final class PrinterService {
  // Windows renders PDFs at physical size. The SR588 uses 58 mm stock but
  // exposes a 48 mm print head. Fit the whole receipt, including the amount.
  static Future<({Uint8List bytes, PdfPageFormat format})> fitWindows58(
    Stream<PdfRaster> pages, int? feedLines,
  ) async {
    const width = 48.0 * PdfPageFormat.mm;
    final feed = (ThermalMarginConfig.boundedFeed(feedLines) ?? 0) * 12.0;
    final doc = pw.Document();
    final strips = <pw.Widget>[];
    var totalHeight = 0.0;
    var count = 0;
    var pixels = 0;
    await for (final page in pages.timeout(const Duration(seconds: 25))) {
      pixels += page.width * page.height;
      if (++count > 30 || page.width <= 0 || page.height <= 0 ||
          pixels > 16000000 || page.pixels.length != page.width * page.height * 4) {
        throw StateError('Invalid or oversized thermal receipt');
      }
      final data = page.pixels;
      var last = data.length - 4;
      for (; last >= 0; last -= 4) {
        if (data[last + 3] > 16 &&
            (data[last] < 245 || data[last + 1] < 245 || data[last + 2] < 245)) {
          break;
        }
      }
      if (last < 0) continue;
      final rows = last ~/ (4 * page.width) + 1;
      final height = width * rows / page.width;
      final image = pw.RawImage(
        bytes: Uint8List.sublistView(data, 0, rows * page.width * 4),
        width: page.width,
        height: rows,
      );
      strips.add(pw.Image(image, width: width, height: height));
      totalHeight += height;
    }
    if (strips.isEmpty) throw StateError('No printable receipt content');
    // One finite Windows form, one bottom feed, even for a multi-page PDF.
    final format = PdfPageFormat(width, totalHeight + PdfPageFormat.mm + feed);
    if (format.height > 3276 * PdfPageFormat.mm) {
      throw StateError('Receipt exceeds the Windows roll length. Use the system dialog.');
    }
    doc.addPage(pw.Page(
      pageFormat: format,
      build: (_) => pw.Column(children: strips),
    ));
    return (bytes: await doc.save(), format: format);
  }

  /// Saved preference first; otherwise a matching OS queue.
  /// An unavailable saved queue fails instead of silently rerouting.
  static PrinterProfile resolve({
    required PrinterLayout layout,
    required Map<PrinterLayout, PrinterProfile> defaults,
    required List<DiscoveredPrinter> installed,
  }) {
    final saved = defaults[layout];
    if (saved != null) {
      saved.validate();
      if (saved.layout != layout) throw StateError('Saved layout mismatch');
      return saved;
    }
    for (final device in installed) {
      if (layout.isThermal && device.isAvailable && layout.matches(device) &&
          PrintEngine.knownRoll(device.printer) != null) {
        return PrinterProfile.queue(layout, device);
      }
    }
    for (final device in installed) {
      if (device.isAvailable && layout.matches(device)) {
        return PrinterProfile.queue(layout, device);
      }
    }
    return PrinterProfile.dialog(layout);
  }

  static Future<bool> submit({
    required PrinterLayout layout, required PrinterProfile profile,
    required Uint8List bytes, required String name,
    required OutputAuthorization authorize,
  }) async {
    profile.validate();
    if (profile.layout != layout) throw ArgumentError('Printer layout mismatch');
    PrintEngine.validatePdf(bytes);
    await authorize();
    switch (profile.transport) {
      case PrinterTransport.escposNetwork:
        await PrinterEscPosAdapter.sendNetwork(
            profile: profile, pdf: bytes, authorize: authorize);
        return true;
      case PrinterTransport.escposUsb:
        await PrinterEscPosAdapter.sendUsb(
            profile: profile, pdf: bytes, authorize: authorize);
        return true;
      case PrinterTransport.escposBluetooth:
        await PrinterEscPosAdapter.sendBluetooth(
            profile: profile, pdf: bytes, authorize: authorize);
        return true;
      case PrinterTransport.systemDialog:
        return PrintEngine.printPdf(bytes: bytes, name: name,
            authorize: authorize, format: layout.format);
      case PrinterTransport.systemQueue:
        final devices = await PrinterDeviceDiscovery.installedPrinters();
        final matches = devices.where((d) =>
            d.url == profile.endpoint && d.isAvailable && layout.matches(d));
        if (matches.isEmpty || !(await PrintEngine.capabilities()).directPrint) {
          throw StateError('Saved printer unavailable; select another printer');
        }
        final printer = matches.first.printer;
        if (Platform.isWindows && layout == PrinterLayout.thermal58 &&
            PrintEngine.knownRoll(printer) == PrintPaperPreset.thermal58) {
          final margins = await ThermalMarginStore.load();
          final fitted = await fitWindows58(
            Printing.raster(bytes, dpi: PrinterEscPosAdapter.targetDpiForDots(384)),
            margins.feedLines,
          );
          return PrintEngine.printToPrinter(bytes: fitted.bytes, name: name,
              authorize: authorize, printer: printer, format: fitted.format);
        }
        return PrintEngine.printToPrinter(bytes: bytes, name: name,
            authorize: authorize, printer: printer, format: layout.format);
    }
  }

  static Future<bool> printDocument({
    required PrinterLayout layout, required PrintTemplate template,
    required PrintDocumentData data,
    required Map<PrinterLayout, PrinterProfile> defaults,
    required String name, required OutputAuthorization authorize,
    ReceiptBranding? branding,
  }) async {
    await authorize();
    final profile = resolve(layout: layout, defaults: defaults,
        installed: await PrinterDeviceDiscovery.installedPrinters());
    final bytes = await PrinterLayoutRenderer.render(
        layout: layout, template: template, data: data, branding: branding);
    return submit(layout: layout, profile: profile, bytes: bytes,
        name: name, authorize: authorize);
  }
}
