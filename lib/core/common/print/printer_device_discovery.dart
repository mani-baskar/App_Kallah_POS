import 'dart:io';
import 'print_engine.dart';
import 'printer_models.dart';

abstract final class PrinterDeviceDiscovery {
  static Future<List<DiscoveredPrinter>> installedPrinters() =>
      PrintEngine.listPrinters();

  /// Reachability does not prove ESC/POS compatibility.
  static Future<void> probe(PrinterProfile profile) async {
    profile.validate();
    if (profile.transport != PrinterTransport.escposNetwork) {
      throw ArgumentError('Select a direct network profile');
    }
    final socket = await Socket.connect(profile.endpoint, profile.port,
        timeout: const Duration(seconds: 4));
    socket.destroy();
  }
}
