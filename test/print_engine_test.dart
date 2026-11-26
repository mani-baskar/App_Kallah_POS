import 'package:app_kallah_pos/core/common/print/print_engine.dart';
import 'package:app_kallah_pos/core/common/print/print_test_view.dart';
import 'package:app_kallah_pos/core/common/test_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('PrintEngine classifies Thermal, Canon Color, and Virtual PDF printers', () {
    expect(
      PrintEngine.classifyPrinter(
        const Printer(url: 'p1', name: 'POS-80 Thermal Receipt Printer'),
      ),
      PrinterCategory.thermal,
    );
    expect(
      PrintEngine.classifyPrinter(
        const Printer(url: 'p2', name: 'Canon G3010 Series Color'),
      ),
      PrinterCategory.colorOrStandard,
    );
    expect(
      PrintEngine.classifyPrinter(
        const Printer(url: 'p3', name: 'Microsoft Print to PDF'),
      ),
      PrinterCategory.virtualPdf,
    );
  });

  test('PrintEngine builds valid Thermal 58mm, Thermal 80mm, A4 and A5 Color PDFs', () async {
    for (final preset in PrintPaperPreset.values) {
      final bytes = await PrintEngine.buildTestDocument(
        preset: preset,
        includeTamil: true,
        includeColorStrip: !preset.isThermal,
        targetPrinterName: preset.isThermal ? 'Thermal 80mm' : 'Canon Color',
      );
      PrintEngine.validatePdf(bytes);
    }
  });

  test('PrintEngine.tablePdf handles infinite thermal roll page format safely', () async {
    final bytes = await PrintEngine.tablePdf(
      title: 'Thermal Roll Table',
      headers: const ['Item', 'Qty', 'Amt'],
      rows: const [
        ['தேநீர்', '2', '₹20.00'],
      ],
      format: PdfPageFormat.roll57,
    );
    PrintEngine.validatePdf(bytes);
  });

  testWidgets('TestPage exposes Print Test button and renders PrintTestView', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: TestPage()));
    await tester.pump();

    final printBtn = find.byKey(const ValueKey('test-template-button-4'));
    expect(printBtn, findsOneWidget);
    expect(find.text('Print Test'), findsOneWidget);

    await tester.ensureVisible(printBtn);
    await tester.tap(printBtn);
    await tester.pump();
    // Advance past capabilities/listPrinters fallback timeouts in widget test.
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(seconds: 7));
    await tester.pumpAndSettle();

    expect(find.byType(PrintTestView), findsOneWidget);
    expect(find.byKey(const ValueKey('print-preset-thermal58')), findsOneWidget);
    expect(find.byKey(const ValueKey('print-preset-thermal80')), findsOneWidget);
    expect(find.byKey(const ValueKey('print-preset-a4Color')), findsOneWidget);
    expect(find.byKey(const ValueKey('print-preset-a5Color')), findsOneWidget);
    expect(find.byKey(const ValueKey('print-test-primary-button')), findsOneWidget);
  });

  testWidgets('PrintTestView lets user switch between Thermal and Canon Color printers', (tester) async {
    final printers = [
      const DiscoveredPrinter(
        printer: Printer(
          url: 'thermal-1',
          name: 'POS-80 Thermal',
          isDefault: true,
          isAvailable: true,
        ),
        category: PrinterCategory.thermal,
      ),
      const DiscoveredPrinter(
        printer: Printer(
          url: 'canon-1',
          name: 'Canon G3010 Color',
          isDefault: false,
          isAvailable: true,
        ),
        category: PrinterCategory.colorOrStandard,
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PrintTestView(
            loadCapabilities: () async => const PrintingInfo(
              directPrint: true,
              canListPrinters: true,
              canPrint: true,
            ),
            loadPrinters: () async => printers,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('POS-80 Thermal'), findsOneWidget);
    expect(find.text('Canon G3010 Color'), findsOneWidget);
    expect(find.text('Print to POS-80 Thermal'), findsOneWidget);

    await tester.tap(find.text('Canon G3010 Color'));
    await tester.pumpAndSettle();

    expect(find.text('Print to Canon G3010 Color'), findsOneWidget);
  });
}
