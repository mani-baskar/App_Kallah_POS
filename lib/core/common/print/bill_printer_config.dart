import 'dart:convert';
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

import '../../database/app_database.dart';
import 'print_engine.dart';
import 'printer_device_discovery.dart';
import 'printer_models.dart';
import 'printer_service.dart';

/// Device-local billing printer preferences persisted on this POS terminal.
class BillPrinterSettings {
  const BillPrinterSettings({
    this.autoPrintOnSave = false,
    this.activeLayout = PrinterLayout.thermal80,
    this.profiles = const {},
  });

  final bool autoPrintOnSave;
  final PrinterLayout activeLayout;
  final Map<PrinterLayout, PrinterProfile> profiles;

  PrinterProfile? get activeProfile => profiles[activeLayout];

  String get activePrinterSummary {
    final p = activeProfile;
    if (p == null) return 'System Print Dialog · ${activeLayout.title}';
    return '${p.name} · ${activeLayout.title}';
  }

  BillPrinterSettings copyWith({
    bool? autoPrintOnSave,
    PrinterLayout? activeLayout,
    Map<PrinterLayout, PrinterProfile>? profiles,
  }) => BillPrinterSettings(
    autoPrintOnSave: autoPrintOnSave ?? this.autoPrintOnSave,
    activeLayout: activeLayout ?? this.activeLayout,
    profiles: profiles ?? this.profiles,
  );
}

class BillBusinessHeader {
  const BillBusinessHeader({
    required this.businessName,
    this.subtitle,
    this.footerNote,
    this.currencySymbol = '₹',
  });

  final String businessName;
  final String? subtitle;
  final String? footerNote;
  final String currencySymbol;
}

class BillPrintRequest {
  const BillPrintRequest({
    required this.billCode,
    required this.paymentModeLabel,
    required this.timestampMs,
    required this.items,
    required this.subtotalPaise,
    required this.discountPaise,
    required this.taxPaise,
    required this.totalPaise,
    this.customerName,
  });

  final String billCode;
  final String paymentModeLabel;
  final int timestampMs;
  final List<ReceiptLineItem> items;
  final int subtotalPaise;
  final int discountPaise;
  final int taxPaise;
  final int totalPaise;
  final String? customerName;
}

class BillPrintOutcome {
  const BillPrintOutcome({
    required this.submitted,
    required this.printerName,
    this.error,
  });

  final bool submitted;
  final String printerName;
  final String? error;
}

/// Manages device-local bill printer setup, auto-print toggle, business-branded
/// receipt/invoice rendering, and direct submission on Cash / UPI / Credit save.
abstract final class BillPrinterConfig {
  static const _prefsKey = 'kallah.pos.bill_printer.config.v1';

  static Future<BillPrinterSettings> load({AppDatabase? database}) async {
    bool autoPrint = false;
    PrinterLayout activeLayout = PrinterLayout.thermal80;
    final profiles = <PrinterLayout, PrinterProfile>{};

    // 1. Read any profiles saved in Administration -> Printer Setup (device-local).
    if (database != null && database.deviceId != null) {
      try {
        final db = await database.open();
        final rows = await db.query(
          'app_settings',
          columns: ['value_json'],
          where:
              "scope_type='APP' AND scope_uid=? AND setting_key='device.printer.layouts' "
              'AND deleted_at_ms IS NULL',
          whereArgs: ['device:${database.deviceId}'],
          limit: 1,
        );
        if (rows.isNotEmpty) {
          final decoded = jsonDecode('${rows.single['value_json']}');
          if (decoded is Map) {
            for (final entry in decoded.entries) {
              if (entry.value is! Map) continue;
              try {
                final p = PrinterProfile.fromJson(
                  Map<String, dynamic>.from(entry.value as Map),
                );
                profiles[p.layout] = p;
              } catch (_) {}
            }
          }
        }
      } catch (_) {}
    }

    // 2. Overlay device-local billing preferences (auto-print toggle, layout, profiles).
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          if (decoded['auto_print'] is bool) {
            autoPrint = decoded['auto_print'] as bool;
          }
          final layoutRaw = decoded['active_layout']?.toString();
          if (layoutRaw != null) {
            for (final l in PrinterLayout.values) {
              if (l.name == layoutRaw) {
                activeLayout = l;
                break;
              }
            }
          }
          final savedProfiles = decoded['profiles'];
          if (savedProfiles is Map) {
            for (final entry in savedProfiles.entries) {
              if (entry.value is! Map) continue;
              try {
                final p = PrinterProfile.fromJson(
                  Map<String, dynamic>.from(entry.value as Map),
                );
                profiles[p.layout] = p;
              } catch (_) {}
            }
          }
        }
      }
    } catch (_) {}

    return BillPrinterSettings(
      autoPrintOnSave: autoPrint,
      activeLayout: activeLayout,
      profiles: profiles,
    );
  }

  static Future<void> save(BillPrinterSettings settings) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final payload = jsonEncode({
        'auto_print': settings.autoPrintOnSave,
        'active_layout': settings.activeLayout.name,
        'profiles': {
          for (final entry in settings.profiles.entries)
            entry.key.name: entry.value.toJson(),
        },
      });
      await prefs.setString(_prefsKey, payload);
    } catch (_) {}
  }

  static Future<BillPrinterSettings> saveProfile(
    PrinterLayout layout,
    PrinterProfile? profile, {
    AppDatabase? database,
  }) async {
    final current = await load(database: database);
    final nextProfiles = Map<PrinterLayout, PrinterProfile>.of(
      current.profiles,
    );
    if (profile == null) {
      nextProfiles.remove(layout);
    } else {
      profile.validate();
      nextProfiles[layout] = profile;
    }
    final updated = current.copyWith(
      activeLayout: layout,
      profiles: nextProfiles,
    );
    await save(updated);
    return updated;
  }

  static Future<BillPrinterSettings> setAutoPrint(
    bool enabled, {
    PrinterLayout? activeLayout,
    PrinterProfile? activeProfile,
    AppDatabase? database,
  }) async {
    final current = await load(database: database);
    final nextProfiles = Map<PrinterLayout, PrinterProfile>.of(
      current.profiles,
    );
    final layout = activeLayout ?? current.activeLayout;
    if (activeProfile != null) {
      activeProfile.validate();
      nextProfiles[layout] = activeProfile;
    }
    final updated = current.copyWith(
      autoPrintOnSave: enabled,
      activeLayout: layout,
      profiles: nextProfiles,
    );
    await save(updated);
    return updated;
  }

  /// Resolves the active tenant/business name, branch subtitle, and receipt
  /// footer from SQLite. Never injects "KALLAH" brand text on customer bills.
  static Future<BillBusinessHeader> resolveBusinessHeader(
    AppDatabase database, {
    String? fallbackBranchName,
    String? fallbackBranchCode,
  }) async {
    String? bizName;
    String? branchName = fallbackBranchName?.trim();
    String? headerNote;
    String? footerNote;
    String currencySymbol = '₹';

    try {
      bizName = (await database.readSystemBusinessName())?.trim();
    } catch (_) {}

    try {
      final db = await database.open();
      final branchUid = database.branchUid;
      if ((branchName == null || branchName.isEmpty) &&
          branchUid != null &&
          branchUid.isNotEmpty) {
        final bRows = await db.query(
          'org_branches',
          columns: ['branch_name', 'branch_code'],
          where: 'branch_uid=? AND is_active=1',
          whereArgs: [branchUid],
          limit: 1,
        );
        if (bRows.isNotEmpty) {
          branchName = '${bRows.single['branch_name'] ?? ''}'.trim();
        }
      }

      if (branchUid != null && branchUid.isNotEmpty) {
        final rcptRows = await db.query(
          'app_settings',
          columns: ['value_json'],
          where:
              "scope_type='BRANCH' AND scope_uid=? AND setting_key='receipt.template' "
              'AND deleted_at_ms IS NULL',
          whereArgs: [branchUid],
          limit: 1,
        );
        if (rcptRows.isNotEmpty) {
          final decoded = jsonDecode('${rcptRows.single['value_json']}');
          if (decoded is Map) {
            final h = '${decoded['header_note'] ?? ''}'.trim();
            final f = '${decoded['footer_note'] ?? ''}'.trim();
            if (h.isNotEmpty) headerNote = h;
            if (f.isNotEmpty) footerNote = f;
          }
        }
        final taxRows = await db.query(
          'app_settings',
          columns: ['value_json'],
          where:
              "scope_type='BRANCH' AND scope_uid=? AND setting_key='tax.defaults' "
              'AND deleted_at_ms IS NULL',
          whereArgs: [branchUid],
          limit: 1,
        );
        if (taxRows.isNotEmpty) {
          final decoded = jsonDecode('${taxRows.single['value_json']}');
          if (decoded is Map) {
            final sym = '${decoded['currency_symbol'] ?? ''}'.trim();
            if (sym.isNotEmpty) currencySymbol = sym;
          }
        }
      }
    } catch (_) {}

    final resolvedName = (bizName != null && bizName.isNotEmpty)
        ? bizName
        : ((branchName != null && branchName.isNotEmpty)
              ? branchName
              : 'My Business');

    final subtitleParts = <String>[];
    if (branchName != null &&
        branchName.isNotEmpty &&
        branchName.toLowerCase() != resolvedName.toLowerCase()) {
      subtitleParts.add(branchName);
    }
    if (headerNote != null && headerNote.isNotEmpty) {
      subtitleParts.add(headerNote);
    }

    final resolvedFooter = (footerNote != null && footerNote.isNotEmpty)
        ? footerNote
        : 'Thank you! Visit again.';

    return BillBusinessHeader(
      businessName: resolvedName,
      subtitle: subtitleParts.isEmpty ? null : subtitleParts.join(' · '),
      footerNote: resolvedFooter,
      currencySymbol: currencySymbol,
    );
  }

  static String _formatMoney(int paise, String symbol) {
    final neg = paise < 0;
    final abs = paise.abs();
    final formatted =
        '${abs ~/ 100}.${(abs % 100).toString().padLeft(2, '0')}';
    return neg ? '-$symbol$formatted' : '$symbol$formatted';
  }

  static String _formatTimestamp(int ms) {
    final dt = DateTime.fromMillisecondsSinceEpoch(
      ms > 0 ? ms : DateTime.now().millisecondsSinceEpoch,
    );
    String pad2(int n) => n.toString().padLeft(2, '0');
    return '${pad2(dt.day)}-${pad2(dt.month)}-${dt.year} '
        '${pad2(dt.hour)}:${pad2(dt.minute)}';
  }

  static Future<Uint8List> buildBillPdf({
    required PrinterLayout layout,
    required BillBusinessHeader header,
    required BillPrintRequest request,
  }) {
    final sym = header.currencySymbol;
    final dateText = _formatTimestamp(request.timestampMs);
    final subtotalText = _formatMoney(request.subtotalPaise, sym);
    final discountText = request.discountPaise > 0
        ? '-${_formatMoney(request.discountPaise, sym)}'
        : null;
    final taxText = request.taxPaise > 0
        ? _formatMoney(request.taxPaise, sym)
        : '';
    final grandTotalText = _formatMoney(request.totalPaise, sym);

    if (layout.isThermal) {
      return PrintEngine.receiptPdf(
        shopName: header.businessName,
        subtitle: header.subtitle,
        invoiceNo: request.billCode,
        dateTimeText: dateText,
        customerName: request.customerName,
        paymentMode: request.paymentModeLabel,
        items: request.items,
        subtotalText: subtotalText,
        discountText: discountText,
        taxText: taxText,
        grandTotalText: grandTotalText,
        footerNote: header.footerNote,
        preset: layout.legacyPreset ?? PrintPaperPreset.thermal80,
        customFormat: layout == PrinterLayout.thermal102 ? layout.format : null,
      );
    }

    return PrintEngine.colorInvoicePdf(
      shopName: header.businessName,
      subtitle: header.subtitle,
      invoiceNo: request.billCode,
      dateTimeText: dateText,
      customerName: (request.customerName ?? '').trim().isNotEmpty
          ? request.customerName!.trim()
          : 'Walk-in Customer',
      paymentMode: request.paymentModeLabel,
      items: request.items,
      subtotalText: subtotalText,
      discountText: discountText,
      taxText: taxText,
      grandTotalText: grandTotalText,
      footerNote: header.footerNote,
      badgeLabel: 'INVOICE',
      includeColorCalibrationBar: false,
      preset: layout.legacyPreset ?? PrintPaperPreset.a4Color,
    );
  }

  /// Prints a saved bill using the configured device-local printer profile.
  static Future<BillPrintOutcome> printBill({
    required AppDatabase database,
    required BillPrintRequest request,
    required OutputAuthorization authorize,
    String? fallbackBranchName,
    String? fallbackBranchCode,
  }) async {
    final settings = await load(database: database);
    final layout = settings.activeLayout;
    final installed = await PrinterDeviceDiscovery.installedPrinters();
    final profile = PrinterService.resolve(
      layout: layout,
      defaults: settings.profiles,
      installed: installed,
    );
    try {
      final header = await resolveBusinessHeader(
        database,
        fallbackBranchName: fallbackBranchName,
        fallbackBranchCode: fallbackBranchCode,
      );
      final bytes = await buildBillPdf(
        layout: layout,
        header: header,
        request: request,
      );
      final safeBiz = header.businessName
          .replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_')
          .replaceAll(RegExp(r'^_+|_+$'), '');
      final jobPrefix = safeBiz.isEmpty ? 'Bill' : safeBiz;
      final ok = await PrinterService.submit(
        layout: layout,
        profile: profile,
        bytes: bytes,
        name: '${jobPrefix}_${request.billCode}',
        authorize: authorize,
      );
      return BillPrintOutcome(submitted: ok, printerName: profile.name);
    } catch (error) {
      return BillPrintOutcome(
        submitted: false,
        printerName: profile.name,
        error: error is StateError ? error.message.toString() : '$error',
      );
    }
  }
}
