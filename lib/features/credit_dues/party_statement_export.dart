import 'dart:typed_data';

import 'package:excel/excel.dart' as xls;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../core/common/print/print_engine.dart';
import 'party_statement_service.dart';

abstract final class PartyStatementExport {
  static const headers = [
    'Date',
    'Particulars',
    'Increase',
    'Decrease',
    'Balance',
  ];

  static Uint8List excel(PartyStatement data) {
    final book = xls.Excel.createExcel();
    final sheet = book[book.getDefaultSheet()!];
    void line(List<String> cells) =>
        sheet.appendRow(cells.map(xls.TextCellValue.new).toList());
    xls.DoubleCellValue money(int paise) => xls.DoubleCellValue(paise / 100);
    line([data.title, data.branch]);
    line([data.name, data.period]);
    line([data.dueLabel, 'INR']);
    line(headers);
    sheet.appendRow([
      null,
      xls.TextCellValue('Opening'),
      null,
      null,
      money(data.opening),
    ]);
    for (final row in data.entries) {
      sheet.appendRow([
        xls.TextCellValue(statementDate(row.when)),
        xls.TextCellValue(row.description),
        row.delta > 0 ? money(row.delta) : null,
        row.delta < 0 ? money(-row.delta) : null,
        money(row.balance),
      ]);
    }
    sheet.appendRow([
      null,
      xls.TextCellValue('Closing'),
      null,
      null,
      money(data.closing),
    ]);
    for (var i = 0; i < 5; i++) {
      sheet.setColumnWidth(i, i == 1 ? 48 : 18);
    }
    return Uint8List.fromList(book.encode()!);
  }

  static PdfPageFormat paper(int? mm) => mm == null
      ? PdfPageFormat.a4.copyWith(
          marginLeft: 30,
          marginRight: 30,
          marginTop: 30,
          marginBottom: 30,
        )
      : PdfPageFormat(
          mm * PdfPageFormat.mm,
          297 * PdfPageFormat.mm,
          marginAll: 4 * PdfPageFormat.mm,
        );

  static Future<Uint8List> pdf(PartyStatement data, {int? mm}) async {
    final format = paper(mm);
    final width = format.availableWidth;
    final small = mm != null;
    final font = small ? 8.0 : 10.0;
    final doc = pw.Document(title: data.title, author: data.branch);
    Future<pw.Widget> local(
      String text, {
      bool bold = false,
      double? maxWidth,
    }) => PrintEngine.localText(
      text,
      size: font,
      maxWidth: maxWidth ?? width,
      bold: bold,
    );
    final branch = await local(data.branch, bold: true);
    final name = await local(data.name, bold: true);
    final table = <pw.TableRow>[];
    Future<void> add(
      List<String> cells, {
      bool header = false,
      bool total = false,
    }) async {
      final emphasized = header || total;
      table.add(
        pw.TableRow(
          repeat: header,
          decoration: pw.BoxDecoration(
            color: emphasized
                ? PdfColors.blueGrey100
                : table.length.isEven
                ? PdfColors.grey100
                : PdfColors.white,
          ),
          children: [
            for (var i = 0; i < cells.length; i++)
              pw.Padding(
                padding: pw.EdgeInsets.all(small ? 2 : 4),
                child: pw.Align(
                  alignment: i < (small ? 1 : 2)
                      ? pw.Alignment.centerLeft
                      : pw.Alignment.centerRight,
                  child: await local(
                    cells[i],
                    bold: emphasized,
                    maxWidth:
                        width *
                            (small
                                ? (i == 0 ? .60 : .40)
                                : (i == 1 ? .37 : .15)) -
                        8,
                  ),
                ),
              ),
          ],
        ),
      );
    }

    await add(small ? ['Date / Details', 'Balance'] : headers, header: true);
    Future<void> balance(String label, int amount) => add([
      if (!small) '',
      label,
      if (!small) ...['', ''],
      statementAmount(amount),
    ], total: true);
    await balance('Opening', data.opening);
    for (final row in data.entries) {
      final date = statementDate(row.when);
      final amount = statementAmount(row.delta.abs());
      final running = statementAmount(row.balance);
      if (small) {
        final change = row.delta == 0
            ? ''
            : " ${row.delta > 0 ? '+' : '-'}$amount";
        await add(['$date\n${row.description}$change', running]);
      } else {
        await add([
          date,
          row.description,
          row.delta > 0 ? amount : '',
          row.delta < 0 ? amount : '',
          running,
        ]);
      }
    }
    await balance('Closing', data.closing);
    doc.addPage(
      pw.MultiPage(
        pageFormat: format,
        maxPages: table.length + 2,
        header: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            branch,
            pw.SizedBox(height: 3),
            pw.Text(
              data.title,
              style: pw.TextStyle(
                fontSize: small ? 11 : 16,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            name,
            pw.Text(data.period, style: pw.TextStyle(fontSize: font)),
            pw.Text(
              '${data.dueLabel} (INR)    ${data.entries.length} entries',
              style: pw.TextStyle(fontSize: font),
            ),
            pw.SizedBox(height: 6),
          ],
        ),
        footer: (ctx) => pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.Text(
            '${ctx.pageNumber} / ${ctx.pagesCount}',
            style: const pw.TextStyle(fontSize: 8),
          ),
        ),
        build: (_) => [
          pw.Table(
            columnWidths: {
              if (small)
                0: const pw.FlexColumnWidth(1.5)
              else
                1: const pw.FlexColumnWidth(2.5),
            },
            defaultColumnWidth: const pw.FlexColumnWidth(),
            children: table,
          ),
        ],
      ),
    );
    return doc.save();
  }
}
