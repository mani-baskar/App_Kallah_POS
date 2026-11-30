import 'dart:io';
import 'dart:typed_data';
import 'package:printing/printing.dart';
import 'print_engine.dart';
import 'printer_models.dart';
import 'printer_usb_android.dart';

/// Bounded monochrome raster output preserves locally rendered Tamil glyphs.
/// No automatic cut, drawer pulse or retry.
abstract final class PrinterEscPosAdapter {
  static Uint8List rasterCommands({
    required Uint8List rgba, required int width,
    required int height, required int dots,
  }) {
    if (width <= 0 || height <= 0 || width > 4096 || height > 30000 ||
        rgba.length != width * height * 4 ||
        dots < 128 || dots > 1024 || dots % 8 != 0) {
      throw ArgumentError('Invalid receipt raster');
    }
    final scaledHeight = (height * dots / width).ceil();
    if (scaledHeight > 30000) throw ArgumentError('Receipt too long');
    final stride = dots ~/ 8;
    final packed = Uint8List(stride * scaledHeight);
    var lastInk = -1;
    for (var y = 0; y < scaledHeight; y++) {
      final sourceY = y * height ~/ scaledHeight;
      for (var x = 0; x < dots; x++) {
        final i = (sourceY * width + x * width ~/ dots) * 4;
        final l = (299 * rgba[i] + 587 * rgba[i + 1] + 114 * rgba[i + 2]) ~/ 1000;
        final gray = (l * rgba[i + 3] + 255 * (255 - rgba[i + 3])) ~/ 255;
        if (gray < 160) {
          packed[y * stride + x ~/ 8] |= 0x80 >> (x % 8);
          lastInk = y;
        }
      }
    }
    if (lastInk < 0) return Uint8List(0);
    final rows = (lastInk + 9).clamp(1, scaledHeight).toInt();
    final output = BytesBuilder(copy: false);
    for (var y = 0; y < rows; y += 128) {
      final count = (rows - y).clamp(1, 128).toInt();
      output.add([0x1d, 0x76, 0x30, 0, stride & 255, stride >> 8,
          count & 255, count >> 8]);
      output.add(Uint8List.sublistView(packed, y * stride, (y + count) * stride));
    }
    return output.takeBytes();
  }

  static Future<Uint8List> encodePdf(Uint8List pdf, int dots) async {
    PrintEngine.validatePdf(pdf);
    final output = BytesBuilder(copy: false)..add([0x1b, 0x40]);
    var pages = 0;
    await for (final page in Printing.raster(pdf, dpi: 203)
        .timeout(const Duration(seconds: 20))) {
      if (++pages > 30) throw ArgumentError('Too many receipt pages');
      output.add(rasterCommands(rgba: page.pixels, width: page.width,
          height: page.height, dots: dots));
      if (output.length > 4 * 1024 * 1024) throw ArgumentError('Receipt exceeds 4 MB');
    }
    if (pages == 0 || output.length == 2) throw StateError('No printable content');
    output.add([0x0a, 0x0a, 0x0a]);
    return output.takeBytes();
  }

  static Future<void> sendNetwork({
    required PrinterProfile profile, required Uint8List pdf,
    required OutputAuthorization authorize,
  }) async {
    profile.validate();
    if (profile.transport != PrinterTransport.escposNetwork) {
      throw ArgumentError('Not an ESC/POS network profile');
    }
    await authorize();
    final bytes = await encodePdf(pdf, profile.dots);
    await authorize();
    final socket = await Socket.connect(profile.endpoint, profile.port,
        timeout: const Duration(seconds: 5));
    try {
      socket.add(bytes);
      await socket.flush().timeout(const Duration(seconds: 20));
      await socket.close().timeout(const Duration(seconds: 5));
    } finally {
      socket.destroy();
    }
    // Submission does not prove physical printing.
  }

  static Future<void> sendUsb({
    required PrinterProfile profile,
    required Uint8List pdf,
    required OutputAuthorization authorize,
  }) async {
    profile.validate();
    if (profile.transport != PrinterTransport.escposUsb) {
      throw ArgumentError('Not an ESC/POS USB profile');
    }
    await authorize();
    final granted = await AndroidUsbPrinter.requestPermission(profile.endpoint);
    if (!granted) {
      throw StateError(
        'USB printer permission denied or printer disconnected. Reconnect OTG cable and allow USB access.',
      );
    }
    final bytes = await encodePdf(pdf, profile.dots);
    await authorize();
    await AndroidUsbPrinter.writeBytes(
      endpoint: profile.endpoint,
      bytes: bytes,
    );
  }
}
