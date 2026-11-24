import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

typedef OutputAuthorization = Future<void> Function();

/// Rendering and OS output share a permission callback owned by the module.
/// This engine never posts a transaction or marks a document delivered.
abstract final class PrintEngine {
  static Future<Uint8List> tablePdf({
    required String title,
    required List<String> headers,
    required List<List<String>> rows,
    List<String> details = const [],
    PdfPageFormat format = PdfPageFormat.a4,
  }) async {
    if (headers.isEmpty ||
        headers.length > 12 ||
        title.length > 160 ||
        details.length > 20 ||
        rows.length > 2000 ||
        rows.any((row) => row.length != headers.length)) {
      throw ArgumentError('Invalid or oversized document table');
    }
    final width = format.availableWidth;
    final heading = await localText(title, size: 16, maxWidth: width);
    final description = [
      for (final line in details) await localText(line, maxWidth: width),
    ];
    final table = <pw.TableRow>[];
    for (final row in [headers, ...rows]) {
      table.add(
        pw.TableRow(
          repeat: table.isEmpty,
          children: [
            for (final cell in row)
              pw.Padding(
                padding: const pw.EdgeInsets.all(4),
                child: await localText(
                  cell,
                  maxWidth: width / headers.length - 8,
                ),
              ),
          ],
        ),
      );
    }
    final document = pw.Document(title: title, author: 'KALLAH POS');
    document.addPage(
      pw.MultiPage(
        pageFormat: format,
        maxPages: 200,
        header: (_) => heading,
        footer: (context) => pw.Text(
          '${context.pageNumber} / ${context.pagesCount}',
          style: const pw.TextStyle(fontSize: 8),
        ),
        build: (_) => [
          ...description,
          pw.SizedBox(height: 12),
          pw.Table(
            border: pw.TableBorder.all(),
            defaultColumnWidth: const pw.FlexColumnWidth(),
            children: table,
          ),
        ],
      ),
    );
    return document.save();
  }

  /// Native Flutter shaping supplies local Tamil and other script glyphs.
  /// Complex text is embedded as a bounded image, so offline output does not
  /// depend on fetching fonts while the user prints an invoice.
  static Future<pw.Widget> localText(
    String value, {
    double size = 10,
    double maxWidth = 140,
  }) async {
    if (value.length > 2000 || !maxWidth.isFinite || maxWidth < 10) {
      throw ArgumentError('Text exceeds print limits');
    }
    if (value.runes.every((r) => r >= 32 && r <= 126)) {
      return pw.Text(value, style: pw.TextStyle(fontSize: size));
    }
    const scale = 3.0;
    final painter = TextPainter(
      text: TextSpan(
        text: value,
        style: TextStyle(
          color: const Color(0xff000000),
          fontSize: size * scale,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: maxWidth * scale);
    if (painter.height > 6000) {
      painter.dispose();
      throw ArgumentError('Print text is too tall');
    }
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawColor(const Color(0xffffffff), BlendMode.src);
    painter.paint(canvas, Offset.zero);
    final picture = recorder.endRecording();
    ui.Image? image;
    try {
      image = await picture.toImage(
        painter.width.ceil().clamp(1, 4096),
        painter.height.ceil().clamp(1, 6000),
      );
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      if (bytes == null) throw StateError('Unable to render print text');
      return pw.Image(
        pw.MemoryImage(bytes.buffer.asUint8List()),
        width: painter.width / scale,
        height: painter.height / scale,
      );
    } finally {
      image?.dispose();
      picture.dispose();
      painter.dispose();
    }
  }

  static void validatePdf(Uint8List bytes) {
    if (bytes.length < 5 ||
        bytes.length > 20 * 1024 * 1024 ||
        String.fromCharCodes(bytes.take(5)) != '%PDF-') {
      throw const FormatException('Invalid or oversized PDF');
    }
  }

  static String filename(String value, String extension) {
    final base = value.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    final bounded = base.length > 64 ? base.substring(0, 64) : base;
    return '${bounded.isEmpty ? 'KALLAH' : bounded}.$extension';
  }

  static Future<bool> printPdf({
    required Uint8List bytes,
    required String name,
    required OutputAuthorization authorize,
    PdfPageFormat format = PdfPageFormat.a4,
  }) async {
    validatePdf(bytes);
    await authorize();
    return Printing.layoutPdf(
      name: filename(name, 'pdf'),
      format: format,
      dynamicLayout: false,
      onLayout: (_) async {
        await authorize();
        return bytes;
      },
    );
  }

  static Future<bool> savePdf({
    required Uint8List bytes,
    required String name,
    required OutputAuthorization authorize,
  }) async {
    validatePdf(bytes);
    await authorize();
    return await FilePicker.saveFile(
          dialogTitle: 'Save PDF',
          fileName: filename(name, 'pdf'),
          bytes: bytes,
        ) !=
        null;
  }

  static Future<void> preview({
    required BuildContext context,
    required Uint8List bytes,
    required String name,
    required OutputAuthorization authorize,
    PdfPageFormat format = PdfPageFormat.a4,
  }) async {
    validatePdf(bytes);
    await authorize();
    if (!context.mounted) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(title: Text(name)),
          body: PdfPreview(
            initialPageFormat: format,
            canChangePageFormat: false,
            canChangeOrientation: false,
            allowSharing: false,
            allowPrinting: false,
            build: (_) async {
              await authorize();
              return bytes;
            },
            actions: [
              IconButton(
                tooltip: 'Save PDF',
                icon: const Icon(Icons.download_outlined),
                onPressed: () async {
                  try {
                    await savePdf(
                      bytes: bytes,
                      name: name,
                      authorize: authorize,
                    );
                  } catch (error) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Save failed: $error')),
                      );
                    }
                  }
                },
              ),
              IconButton(
                tooltip: 'Print',
                icon: const Icon(Icons.print_outlined),
                onPressed: () async {
                  try {
                    await printPdf(
                      bytes: bytes,
                      name: name,
                      authorize: authorize,
                      format: format,
                    );
                  } catch (error) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Printing failed: $error')),
                      );
                    }
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
