import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'projects.dart';
import '../core/field_math.dart';

String money(int cents) =>
    '\$${cents ~/ 100}.${(cents % 100).toString().padLeft(2, "0")}';

int parsePrice(String input) {
  final s = input.trim();
  if (!RegExp(r'^\d{1,8}(\.\d{1,2})?$').hasMatch(s)) {
    throw const FormatException('Enter a USD price, such as 12.50');
  }
  final parts = s.split('.');
  return int.parse(parts.first) * 100 +
      (parts.length == 1 ? 0 : int.parse(parts.last.padRight(2, '0')));
}

int subtotal(Draft line) {
  final amount = (line['amount'] as num).toDouble();
  final cents = line['cents'] as int;
  if (!amount.isFinite ||
      amount <= 0 ||
      amount > 1e9 ||
      cents < 0 ||
      amount * cents > 1e14) {
    throw const FormatException('Check quantity and cost');
  }
  return (amount * cents + 1e-8).round();
}

class Estimate {
  final String name;
  final List<Draft> entries;
  Estimate(this.name, this.entries);
  List<Draft> get lines => entries.where((e) => e['line'] == true).toList();
  List<Draft> get calculations =>
      entries.where((e) => e['line'] != true).toList();
  int total(bool labor) => lines
      .where((e) => e['labor'] == labor)
      .fold(0, (n, e) => n + subtotal(e));
  int get cost => total(false) + total(true);
  int get missing => lines.where((l) => l['unpriced'] == true).length;
  String get label => missing == 0 ? 'Estimated total' : 'Priced subtotal';
}

String filename(String name) {
  final stem = name.replaceAll(RegExp(r'[^a-zA-Z0-9_-]+'), '-');
  return 'EngrCalc-$stem.pdf';
}

Future<Uint8List> estimatePdf(Estimate job) async {
  final base =
      pw.Font.ttf(await rootBundle.load('assets/fonts/NotoSans-Regular.ttf'));
  final bold =
      pw.Font.ttf(await rootBundle.load('assets/fonts/OpenSans-Bold.ttf'));
  final doc = pw.Document(
      title: job.name,
      author: 'EngrCalc',
      theme: pw.ThemeData.withFont(base: base, bold: bold));
  final blue = PdfColor.fromHex('#174664');
  final muted = PdfColor.fromHex('#476273');
  final date = DateTime.now().toLocal().toIso8601String().substring(0, 10);
  pw.Widget text(String s,
          {double size = 10, bool heavy = false, PdfColor? color}) =>
      pw.Text(s,
          style: pw.TextStyle(
              fontSize: size,
              color: color ?? blue,
              fontWeight: heavy ? pw.FontWeight.bold : pw.FontWeight.normal));
  pw.Widget row(String left, String right, {bool heavy = false}) => pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 4),
      child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Expanded(child: text(left, heavy: heavy)),
        pw.SizedBox(width: 10),
        text(right, heavy: heavy)
      ]));
  pw.Widget heading(String s) => pw.Padding(
      padding: const pw.EdgeInsets.only(top: 15, bottom: 6),
      child: text(s, size: 14, heavy: true));
  final lines = job.lines;
  final calculations = job.calculations;
  doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.letter,
      margin: const pw.EdgeInsets.all(40),
      maxPages: 500,
      header: (c) => pw.Column(children: [
            row('ENGRCALC    /    PROJECT ESTIMATE', date, heavy: true),
            pw.Divider(color: blue)
          ]),
      footer: (c) => row(
          'Planning quantities only • USD • Tax and fees excluded',
          '${c.pageNumber} / ${c.pagesCount}'),
      build: (c) => [
            text(job.name, size: 22, heavy: true),
            row('Materials', money(job.total(false))),
            row('Labor', money(job.total(true))),
            pw.Container(
                color: PdfColor.fromHex('#E4F1F7'),
                padding:
                    const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                child: row(job.label, money(job.cost), heavy: true)),
            if (job.missing > 0)
              text(
                  '${job.missing} unpriced item${job.missing == 1 ? '' : 's'} excluded from subtotal.'),
            for (final labor in [false, true])
              if (lines.any((l) => l['labor'] == labor)) ...[
                heading(labor ? 'Labor' : 'Shopping list'),
                for (final l in lines.where((l) => l['labor'] == labor))
                  pw.Container(
                      padding: const pw.EdgeInsets.only(bottom: 6),
                      child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            row(
                                '${labor ? "" : l["done"] ? "[x]  " : "[  ]  "}${l["title"]}',
                                l['unpriced'] ? 'Unpriced' : money(subtotal(l)),
                                heavy: true),
                            text(
                                '${fmt(l["amount"])} ${l["unit"]}  ×  ${l["unpriced"] ? "price pending" : money(l["cents"])}',
                                color: muted)
                          ]))
              ],
            if (calculations.isNotEmpty) heading('Field calculations'),
            for (final d in calculations) ...[
              row(d['title'], '', heavy: true),
              if (d['inputs'] != null) text(d['inputs'], color: muted),
              for (final line in (d['summary'] as String).split('\n'))
                text(line),
              if (d['plan'] != null)
                for (final line in List<String>.from(d['plan']))
                  text(line, size: 9),
              pw.Divider(color: PdfColors.grey300)
            ],
            text(
                'Verify site dimensions and product yields. Structural and electrical quantities do not establish safe capacity or code compliance.',
                size: 9,
                color: muted),
          ]));
  return doc.save();
}
