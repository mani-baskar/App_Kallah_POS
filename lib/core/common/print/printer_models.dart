import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'print_engine.dart';

enum ReceiptDesign {
  classicClean('Classic Clean'),
  cafeCurve('Café Curve'),
  minimalRibbon('Minimal Ribbon'),
  chefFrame('Chef Frame');

  const ReceiptDesign(this.title);
  final String title;
}

/// Branch-shared print decoration. Printer addresses and paper stay device local.
class ReceiptBranding {
  const ReceiptBranding({
    required this.design,
    required this.businessName,
    this.subtitle = '',
    this.footer = 'Thank You!',
    this.logoUid,
    this.logoSha256,
    this.logoBytes,
  });

  final ReceiptDesign design;
  final String businessName;
  final String subtitle;
  final String footer;
  final String? logoUid;
  final String? logoSha256;
  final Uint8List? logoBytes;

  void validate() {
    if (businessName.trim().isEmpty ||
        businessName.length > 140 ||
        subtitle.length > 160 ||
        footer.trim().isEmpty ||
        footer.length > 240 ||
        ((logoUid == null) != (logoSha256 == null)) ||
        (logoUid != null &&
            (logoUid!.length > 256 ||
                !RegExp(r'^[a-zA-Z0-9:_-]+$').hasMatch(logoUid!))) ||
        (logoSha256 != null &&
            !RegExp(r'^[a-f0-9]{64}$').hasMatch(logoSha256!))) {
      throw const FormatException(
        'Enter a business name, valid logo and footer.',
      );
    }
  }

  Map<String, Object?> toTemplatePatch() => {
    'branding': {
      'version': 1,
      'design': design.name,
      'print_name': businessName.trim(),
      'logo_uid': logoUid,
      'logo_sha256': logoSha256,
    },
    'header_note': subtitle.trim(),
    'footer_note': footer.trim(),
    'show_logo': true,
  };

  factory ReceiptBranding.fromTemplate(Map<String, Object?> value) {
    final raw = value['branding'];
    if (raw is! Map || raw['version'] != 1) {
      throw const FormatException('Unsupported receipt design settings.');
    }
    final result = ReceiptBranding(
      design: ReceiptDesign.values.byName(raw['design'] as String),
      businessName: raw['print_name'] as String,
      subtitle: (value['header_note'] as String?) ?? '',
      footer: (value['footer_note'] as String?) ?? 'Thank You!',
      logoUid: value['show_logo'] == false ? null : raw['logo_uid'] as String?,
      logoSha256: value['show_logo'] == false
          ? null
          : raw['logo_sha256'] as String?,
    );
    result.validate();
    return result;
  }

  ReceiptBranding withLogoBytes(Uint8List? bytes) => ReceiptBranding(
    design: design,
    businessName: businessName,
    subtitle: subtitle,
    footer: footer,
    logoUid: logoUid,
    logoSha256: logoSha256,
    logoBytes: bytes,
  );
}

enum PrinterLayout {
  thermal58, thermal80, thermal102, a4Color, a5Color;

  bool get isThermal => this == thermal58 || this == thermal80 || this == thermal102;
  String get title => switch (this) {
    thermal58 => 'Thermal 58mm',
    thermal80 => 'Thermal 80mm',
    thermal102 => 'Thermal 102mm (4-inch)',
    a4Color => 'A4 Color',
    a5Color => 'A5 Color',
  };
  PrintPaperPreset? get legacyPreset => switch (this) {
    thermal58 => PrintPaperPreset.thermal58,
    thermal80 => PrintPaperPreset.thermal80,
    thermal102 => null,
    a4Color => PrintPaperPreset.a4Color,
    a5Color => PrintPaperPreset.a5Color,
  };
  PdfPageFormat get format => legacyPreset?.pageFormat ??
      const PdfPageFormat(102 * PdfPageFormat.mm, double.infinity,
          marginAll: 4 * PdfPageFormat.mm);

  // Typical 203 dpi printable widths; confirm with actual printer specifications.
  int get defaultDots => switch (this) {
    thermal58 => 384, thermal80 => 576, thermal102 => 832,
    _ => throw StateError('Sheet paper has no ESC/POS dot width'),
  };
  bool matches(DiscoveredPrinter device) => isThermal
      ? device.category == PrinterCategory.thermal
      : device.category == PrinterCategory.colorOrStandard;
}

enum PrinterTransport {
  systemDialog,
  systemQueue,
  escposNetwork,
  escposUsb,
  escposBluetooth,
}

class PrinterProfile {
  const PrinterProfile({
    required this.layout, required this.transport, required this.name,
    this.endpoint = '', this.port = 9100, this.printableDots,
    this.autoCut = true,
  });
  final PrinterLayout layout;
  final PrinterTransport transport;
  final String name;
  final String endpoint;
  final int port;
  final int? printableDots;
  final bool autoCut;
  int get dots => printableDots ?? layout.defaultDots;

  PrinterProfile copyWith({bool? autoCut, int? printableDots}) => PrinterProfile(
    layout: layout,
    transport: transport,
    name: name,
    endpoint: endpoint,
    port: port,
    printableDots: printableDots ?? this.printableDots,
    autoCut: autoCut ?? this.autoCut,
  );

  factory PrinterProfile.dialog(PrinterLayout layout) => PrinterProfile(
      layout: layout, transport: PrinterTransport.systemDialog,
      name: 'System Print Dialog');

  factory PrinterProfile.queue(PrinterLayout layout, DiscoveredPrinter device) {
    if (!layout.matches(device)) throw ArgumentError('Printer layout mismatch');
    return PrinterProfile(layout: layout, transport: PrinterTransport.systemQueue,
        name: device.name, endpoint: device.url);
  }

  factory PrinterProfile.usb({
    required PrinterLayout layout,
    required String name,
    required String endpoint,
    int? printableDots,
    bool autoCut = true,
  }) => PrinterProfile(
    layout: layout,
    transport: PrinterTransport.escposUsb,
    name: name,
    endpoint: endpoint.trim().toLowerCase(),
    printableDots: printableDots ?? (layout.isThermal ? layout.defaultDots : null),
    autoCut: autoCut,
  );

  factory PrinterProfile.bluetooth({
    required PrinterLayout layout,
    required String name,
    required String address,
    int? printableDots,
    bool autoCut = true,
  }) => PrinterProfile(
    layout: layout,
    transport: PrinterTransport.escposBluetooth,
    name: name,
    endpoint: address.trim().toUpperCase(),
    printableDots: printableDots ?? (layout.isThermal ? layout.defaultDots : null),
    autoCut: autoCut,
  );

  static bool isUsbEndpoint(String value) =>
      RegExp(r'^[0-9a-fA-F]{4}:[0-9a-fA-F]{4}$').hasMatch(value.trim());

  static bool isBluetoothMac(String value) =>
      RegExp(r'^([0-9a-fA-F]{2}:){5}[0-9a-fA-F]{2}$').hasMatch(value.trim());

  static bool isPrivateIpv4(String address) {
    final parts = address.split('.');
    if (parts.length != 4) return false;
    final n = parts.map(int.tryParse).toList();
    if (n.any((v) => v == null || v < 0 || v > 255)) return false;
    final a = n[0]!, b = n[1]!;
    return a == 10 || (a == 172 && b >= 16 && b <= 31) ||
        (a == 192 && b == 168) || (a == 169 && b == 254);
  }

  void validate() {
    if (name.trim().isEmpty || name.length > 160 || endpoint.length > 1024) {
      throw ArgumentError('Invalid printer identity');
    }
    if (transport == PrinterTransport.systemQueue && endpoint.isEmpty) {
      throw ArgumentError('Select an installed printer');
    }
    if (transport == PrinterTransport.escposNetwork &&
        (!layout.isThermal || !isPrivateIpv4(endpoint) ||
        port < 1 || port > 65535 || dots < 128 || dots > 1024 || dots % 8 != 0)) {
      throw ArgumentError('Enter a local IPv4 ESC/POS printer and valid dot width');
    }
    if (transport == PrinterTransport.escposUsb &&
        (!layout.isThermal || !isUsbEndpoint(endpoint) ||
        dots < 128 || dots > 1024 || dots % 8 != 0)) {
      throw ArgumentError('Select a connected USB thermal printer and valid dot width');
    }
    if (transport == PrinterTransport.escposBluetooth &&
        (!layout.isThermal || !isBluetoothMac(endpoint) ||
        dots < 128 || dots > 1024 || dots % 8 != 0)) {
      throw ArgumentError('Select a paired Bluetooth thermal printer and valid dot width');
    }
  }

  Map<String, Object?> toJson() => {
    'layout': layout.name, 'transport': transport.name, 'name': name,
    'endpoint': endpoint, 'port': port,
    if (printableDots != null) 'printable_dots': printableDots,
    'auto_cut': autoCut,
  };
  factory PrinterProfile.fromJson(Map<String, dynamic> json) {
    final profile = PrinterProfile(
      layout: PrinterLayout.values.byName(json['layout'] as String),
      transport: PrinterTransport.values.byName(json['transport'] as String),
      name: json['name'] as String,
      endpoint: (json['endpoint'] as String?) ?? '',
      port: (json['port'] as int?) ?? 9100,
      printableDots: json['printable_dots'] as int?,
      autoCut: (json['auto_cut'] as bool?) ?? true,
    );
    profile.validate();
    return profile;
  }
}

class PrintColumn {
  const PrintColumn(this.key, this.label, {this.weight = 1, this.right = false});
  final String key;
  final String label;
  final double weight;
  final bool right;
}

class PrintTemplate {
  const PrintTemplate({required this.title, required this.columns,
      this.headerFields = const {}, this.footerFields = const {}});
  final String title;
  final List<PrintColumn> columns;
  // Field key -> printed label, in presentation order.
  final Map<String, String> headerFields;
  final Map<String, String> footerFields;
}

class PrintDocumentData {
  const PrintDocumentData({required this.fields, required this.rows});
  final Map<String, String> fields;
  final List<Map<String, String>> rows;
}

class LanNetworkDevice {
  const LanNetworkDevice({
    required this.ip,
    this.hostname,
    this.openPrinterPort,
    this.openWebPort = false,
    this.latencyMs,
  });

  final String ip;
  final String? hostname;
  final int? openPrinterPort;
  final bool openWebPort;
  final int? latencyMs;

  bool get isEscPosReady =>
      openPrinterPort != null &&
      openPrinterPort != 631 &&
      openPrinterPort != 515;

  bool get isPrinterCandidate => openPrinterPort != null;

  String get displayTitle {
    final cleanHost = hostname?.trim();
    if (cleanHost != null && cleanHost.isNotEmpty && cleanHost != ip) {
      return '$cleanHost ($ip)';
    }
    if (isEscPosReady) return 'Wi-Fi Thermal Printer ($ip)';
    if (openPrinterPort == 631 || openPrinterPort == 515) {
      return 'Network Printer ($ip)';
    }
    if (ip.endsWith('.1')) return 'Wi-Fi Router / Gateway ($ip)';
    return 'Wi-Fi Device ($ip)';
  }

  String get statusSubtitle {
    final parts = <String>[];
    if (isEscPosReady) {
      parts.add('ESC/POS Port $openPrinterPort Ready');
    } else if (openPrinterPort != null) {
      parts.add('Printer Port $openPrinterPort Open');
    } else if (openWebPort) {
      parts.add('Active on Wi-Fi (HTTP)');
    } else {
      parts.add('Connected on Wi-Fi');
    }
    if (latencyMs != null) parts.add('${latencyMs}ms');
    return parts.join(' · ');
  }
}
