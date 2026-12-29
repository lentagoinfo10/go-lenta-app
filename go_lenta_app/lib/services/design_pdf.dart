import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../data/catalog.dart';
import '../app_state.dart';
import '../widgets/ribbon_preview.dart';

String _original(String value) => value;

class DesignPdfInfo {
  const DesignPdfInfo({
    required this.design,
    required this.ribbon,
    required this.customerName,
    required this.city,
    required this.phone,
    required this.comment,
    required this.quantity,
    required this.price,
    this.shipping = 0,
    this.translate = _original,
  });

  final RibbonDesign design;
  final Uint8List? ribbon;
  final String customerName;
  final String city;
  final String phone;
  final String comment;
  final int quantity;
  final int price;
  final int shipping;
  int get total => price * quantity + shipping;
  final String Function(String) translate;
}

const _cobalt = PdfColor.fromInt(0xFF124DDE);
const _muted = PdfColor.fromInt(0xFF565B66);
const _line = PdfColor.fromInt(0xFFDDE1E9);

pw.Widget _section(String title) => pw.Padding(
  padding: const pw.EdgeInsets.only(top: 16, bottom: 8),
  child: pw.Text(
    title,
    style: pw.TextStyle(
      fontSize: 14,
      fontWeight: pw.FontWeight.bold,
      color: _cobalt,
    ),
  ),
);

pw.Widget _details(List<(String, String)> rows) {
  return pw.Table(
    border: const pw.TableBorder(
      horizontalInside: pw.BorderSide(color: _line, width: 0.5),
    ),
    columnWidths: const {0: pw.FlexColumnWidth(1), 1: pw.FlexColumnWidth(1.8)},
    children: [
      for (final (label, value) in rows)
        pw.TableRow(
          children: [
            pw.Padding(
              padding: const pw.EdgeInsets.fromLTRB(0, 4, 8, 4),
              child: pw.Text(
                label,
                style: const pw.TextStyle(fontSize: 10, color: _muted),
              ),
            ),
            pw.Padding(
              padding: const pw.EdgeInsets.symmetric(vertical: 4),
              child: pw.Text(
                value,
                style: pw.TextStyle(
                  fontSize: 11,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
    ],
  );
}

/// Сводка заказа на листе A4, затем макет в натуральную величину.
Future<Uint8List> buildDesignPdfBytes(DesignPdfInfo info) async {
  final base = pw.Font.ttf(
    await rootBundle.load('assets/fonts/PT_Sans-Web-Regular.ttf'),
  );
  final bold = pw.Font.ttf(
    await rootBundle.load('assets/fonts/PT_Sans-Web-Bold.ttf'),
  );
  final t = info.translate;
  final ribbon = info.ribbon == null ? null : pw.MemoryImage(info.ribbon!);
  // В PT Sans нет символа тенге.
  String amount(int value) => tenge(value).replaceAll('₸', t('тг'));
  final contacts = <(String, String)>[
    if (info.customerName.isNotEmpty) (t('Заказчик'), info.customerName),
    if (info.city.isNotEmpty) (t('Город'), info.city),
    if (info.phone.isNotEmpty) ('WhatsApp', info.phone),
    if (info.comment.isNotEmpty)
      (t('Комментарий'), info.comment.replaceAll(RegExp(r'[\r\n]+'), ' ')),
  ];

  final doc = pw.Document(
    title: 'GO LENTA — ${t('Макет ленты')}',
    author: 'GO LENTA',
  );
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(40),
      theme: pw.ThemeData.withFont(base: base, bold: bold),
      build: (_) => [
        pw.Text(
          'GO LENTA',
          style: pw.TextStyle(
            fontSize: 11,
            fontWeight: pw.FontWeight.bold,
            letterSpacing: 2,
            color: _cobalt,
          ),
        ),
        pw.SizedBox(height: 8),
        pw.Text(
          t('Макет ленты'),
          style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold),
        ),
        if (ribbon != null) ...[
          pw.SizedBox(height: 16),
          pw.Image(
            ribbon,
            width: PdfPageFormat.a4.width - 80,
            fit: pw.BoxFit.contain,
          ),
        ],
        if (info.design.kind == RibbonKind.flat) ...[
          pw.SizedBox(height: 8),
          pw.Text(
            "${t('Лента')} 900 × 100 ${t('мм')}     ·     ${t('Область печати')} 880 × 95 ${t('мм')}",
            style: const pw.TextStyle(fontSize: 10, color: _muted),
          ),
        ],
        _section(t('Параметры дизайна')),
        _details(info.design.visible.detailsFor(t)),
        if (contacts.isNotEmpty) ...[
          _section(t('Контакты')),
          _details(contacts),
        ],
        pw.SizedBox(height: 16),
        _details([
          (t('Количество'), info.quantity.toString()),
          if (info.shipping > 0) (t('Доставка'), amount(info.shipping)),
          if (info.price > 0) (t('Итого'), amount(info.total)),
        ]),
        pw.SizedBox(height: 16),
        pw.Text(
          "${t('Макет согласуем в WhatsApp')} ${AppState.instance.store.phone}",
          style: const pw.TextStyle(fontSize: 10, color: _muted),
        ),
      ],
    ),
  );

  if (ribbon != null) {
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat(
          info.design.previewSize.width * PdfPageFormat.mm,
          info.design.previewSize.height * PdfPageFormat.mm,
          marginAll: 0,
        ),
        build: (_) => pw.Image(ribbon, fit: pw.BoxFit.contain),
      ),
    );
  }
  return doc.save();
}

String _fileName() {
  final stamp = DateTime.now().toIso8601String().replaceAll(':', '-');
  return 'GO-LENTA-$stamp.pdf';
}

/// Создаём отдельный файл для каждого сохранённого варианта.
Future<File> buildDesignPdf(DesignPdfInfo info) async {
  final bytes = await buildDesignPdfBytes(info);
  final docs = await getApplicationDocumentsDirectory();
  final dir = await Directory('${docs.path}/GOLENTA').create(recursive: true);
  final file = await File('${dir.path}/${_fileName()}').create(exclusive: true);
  return file.writeAsBytes(bytes, flush: true);
}

/// Передаём PDF системному меню без постоянной копии в документах приложения.
/// В браузерах без системного меню share_plus предложит скачать файл.
Future<void> shareDesignPdf(DesignPdfInfo info, {Rect? origin}) async {
  final bytes = await buildDesignPdfBytes(info);
  await SharePlus.instance.share(
    ShareParams(
      files: [XFile.fromData(bytes, mimeType: 'application/pdf')],
      fileNameOverrides: [_fileName()],
      subject: 'GO LENTA — ${info.translate('Макет ленты')}',
      sharePositionOrigin: origin,
    ),
  );
}
