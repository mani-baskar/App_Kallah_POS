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
    line([data.company, if (data.showBranch) data.branch]);
    line([data.title, 'INR']);
    line([data.name, data.period]);
    for (final (label, amount) in data.summary) {
      sheet.appendRow([xls.TextCellValue(label), money(amount)]);
    }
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
      sheet.setColumnWidth(
        i,
        i == 1
            ? 48
            : i == 0
            ? 32
            : 18,
      );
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
    final doc = pw.Document(title: data.title, author: data.company);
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
    final ink = small ? PdfColors.black : PdfColor.fromHex('#142D42');
    final accent = small ? PdfColors.black : PdfColor.fromHex('#076B61');
    final muted = small ? PdfColors.black : PdfColor.fromHex('#52697A');
    final company = await PrintEngine.localText(
      data.company,
      size: small ? 12 : 21,
      bold: true,
      color: ink,
      maxWidth: small ? width : width * .62,
    );
    final branch = data.showBranch
        ? await PrintEngine.localText(
            'Branch  /  ${data.branch}',
            size: small ? 8 : 11,
            color: accent,
            bold: true,
            maxWidth: small ? width : width * .62,
          )
        : null;
    final name = await PrintEngine.localText(
      data.name,
      size: small ? 9 : 13,
      bold: true,
      color: ink,
      maxWidth: small ? width : width * .55,
    );
    pw.TextStyle fontStyle(double size, PdfColor color, {bool bold = false}) =>
        pw.TextStyle(
          fontSize: size,
          color: color,
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
        );
    final today = statementDate(DateTime.now());
    final summary = data.summary;
    final top = pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        company,
        if (branch != null) ...[pw.SizedBox(height: 3), branch],
      ],
    );
    final compact = pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        top,
        pw.Divider(),
        pw.Text(data.title, style: fontStyle(10, ink, bold: true)),
        name,
        pw.Text(data.period, style: fontStyle(8, ink)),
        pw.SizedBox(height: 5),
        for (final (label, amount) in summary)
          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(vertical: 1),
            child: pw.Row(
              children: [
                pw.Expanded(
                  child: pw.Text(
                    label,
                    style: fontStyle(7, ink, bold: label == data.dueLabel),
                  ),
                ),
                pw.Flexible(
                  child: pw.Text(
                    statementAmount(amount),
                    style: fontStyle(8, ink, bold: true),
                    textAlign: pw.TextAlign.right,
                  ),
                ),
              ],
            ),
          ),
        pw.SizedBox(height: 6),
      ],
    );
    pw.Widget letterhead(bool first) => pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        pw.Container(height: 3, color: accent),
        pw.SizedBox(height: 14),
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(flex: 64, child: top),
            pw.Expanded(
              flex: 36,
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text(
                    'ACCOUNT STATEMENT',
                    style: fontStyle(13, ink, bold: true),
                  ),
                  pw.SizedBox(height: 4),
                  pw.Text('Issued  $today', style: fontStyle(9, muted)),
                ],
              ),
            ),
          ],
        ),
        pw.SizedBox(height: 14),
        pw.Divider(height: 1, color: PdfColors.blueGrey100),
        pw.SizedBox(height: 12),
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(
              flex: 56,
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    data.party.title.toUpperCase(),
                    style: fontStyle(8, muted, bold: true),
                  ),
                  pw.SizedBox(height: 4),
                  name,
                ],
              ),
            ),
            pw.Expanded(
              flex: 44,
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text(
                    'STATEMENT PERIOD',
                    style: fontStyle(8, muted, bold: true),
                  ),
                  pw.SizedBox(height: 4),
                  pw.Text(data.period, style: fontStyle(11, ink, bold: true)),
                ],
              ),
            ),
          ],
        ),
        if (first) ...[
          pw.SizedBox(height: 16),
          pw.Row(
            children: [
              for (final (label, amount) in summary)
                pw.Expanded(
                  child: pw.Container(
                    height: 58,
                    padding: const pw.EdgeInsets.all(10),
                    color: label == data.dueLabel
                        ? accent
                        : PdfColors.blueGrey50,
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          label,
                          style: fontStyle(
                            9,
                            label == data.dueLabel ? PdfColors.white : muted,
                            bold: true,
                          ),
                        ),
                        pw.SizedBox(height: 6),
                        pw.FittedBox(
                          fit: pw.BoxFit.scaleDown,
                          child: pw.Text(
                            'INR ${statementAmount(amount)}',
                            style: fontStyle(
                              14,
                              label == data.dueLabel ? PdfColors.white : ink,
                              bold: true,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
        pw.SizedBox(height: 14),
      ],
    );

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
            color: header && !small
                ? ink
                : emphasized
                ? PdfColors.blueGrey100
                : table.length.isEven
                ? PdfColors.grey100
                : PdfColors.white,
          ),
          children: [
            for (var i = 0; i < cells.length; i++)
              pw.Padding(
                padding: pw.EdgeInsets.symmetric(
                  horizontal: small ? 2 : 5,
                  vertical: small ? 2 : 7,
                ),
                child: pw.Align(
                  alignment: i < (small ? 1 : 2)
                      ? pw.Alignment.centerLeft
                      : pw.Alignment.centerRight,
                  child: header && !small
                      ? pw.Text(
                          cells[i],
                          style: fontStyle(9, PdfColors.white, bold: true),
                        )
                      : await local(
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
        header: (ctx) => small ? compact : letterhead(ctx.pageNumber == 1),
        footer: (ctx) => pw.Column(
          children: [
            pw.Divider(color: PdfColors.blueGrey200),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  small
                      ? 'INR'
                      : '${data.entries.length} entries   /   All amounts in INR',
                  style: fontStyle(8, muted),
                ),
                pw.Text(
                  'Page ${ctx.pageNumber} of ${ctx.pagesCount}',
                  style: fontStyle(8, muted),
                ),
              ],
            ),
          ],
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
