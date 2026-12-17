import 'dart:convert';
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

Future<Uint8List> estimatePdf(Estimate job, {Draft? details}) async {
  final named = details != null;
  String get(String key) => details?[key]?.toString().trim() ?? '';
  final title = named ? job.name : 'Project estimate';
  final logo =
      get('logo').isEmpty ? null : pw.MemoryImage(base64Decode(get('logo')));
  final base =
      pw.Font.ttf(await rootBundle.load('assets/fonts/NotoSans-Regular.ttf'));
  final bold =
      pw.Font.ttf(await rootBundle.load('assets/fonts/OpenSans-Bold.ttf'));
  final doc = pw.Document(
      title: title,
      author: 'EngrCalc',
      theme: pw.ThemeData.withFont(base: base, bold: bold));
  final blue = PdfColor.fromHex('#174664');
  final muted = PdfColor.fromHex('#476273');
  final date = DateTime.now().toLocal().toIso8601String().substring(0, 10);
  pw.Widget text(String s,
          {double size = 9.5, bool heavy = false, PdfColor? color}) =>
      pw.Text(s,
          style: pw.TextStyle(
              fontSize: size,
              color: color ?? blue,
              fontWeight: heavy ? pw.FontWeight.bold : pw.FontWeight.normal));
  pw.Widget row(String left, String right, {bool heavy = false}) => pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 1),
      child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Expanded(child: text(left, heavy: heavy)),
        pw.SizedBox(width: 10),
        text(right, heavy: heavy)
      ]));
  pw.Widget heading(String s) => pw.Padding(
      padding: const pw.EdgeInsets.only(top: 6, bottom: 2),
      child: text(s, size: 12, heavy: true));
  pw.Widget person(String label, String key) => pw.Expanded(
          child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
            text(label, size: 8, color: muted, heavy: true),
            text(get(key), size: 12, heavy: true),
            for (final field in ['Address', 'Phone', 'Email'])
              if (get(key + field).isNotEmpty) text(get(key + field), size: 9),
          ]));
  pw.Widget receipt() =>
      pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Divider(color: blue),
        row('Estimate receipt', '${money(job.cost)} • ${job.label}',
            heavy: true),
        text(
            'Signatures acknowledge receipt of this estimate only. A separate agreement is required to authorize work or purchases.',
            size: 9),
        pw.SizedBox(height: 18),
        pw.Row(children: [
          for (final role in ['Prepared by', 'Customer']) ...[
            if (role == 'Customer') pw.SizedBox(width: 22),
            pw.Expanded(
                child: pw.Row(children: [
              pw.Expanded(
                  child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                    pw.Divider(color: blue, height: 4),
                    text('$role signature', size: 8)
                  ])),
              pw.SizedBox(width: 10),
              pw.SizedBox(
                  width: 68,
                  child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Divider(color: blue, height: 4),
                        text('Date', size: 8)
                      ]))
            ]))
          ]
        ])
      ]);
  final lines = job.lines;
  final calculations = job.calculations;
  doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.letter,
      margin: const pw.EdgeInsets.all(32),
      maxPages: 500,
      header: (c) => pw.Column(children: [
            row('ENGRCALC    /    PROJECT ESTIMATE', date, heavy: true),
            pw.Divider(color: blue)
          ]),
      footer: (c) => pw.Column(children: [
            if (named)
              pw.SizedBox(
                  height: 96,
                  child: c.pageNumber == c.pagesCount ? receipt() : null),
            row('Estimate only • USD • Tax and fees excluded',
                '${c.pageNumber} / ${c.pagesCount}')
          ]),
      build: (c) => [
            if (named)
              pw.Container(
                  padding: const pw.EdgeInsets.symmetric(vertical: 4),
                  child: pw.Row(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        if (logo != null) ...[
                          pw.Image(logo,
                              width: 48, height: 48, fit: pw.BoxFit.contain),
                          pw.SizedBox(width: 12)
                        ],
                        person('PREPARED BY', 'company'),
                        pw.SizedBox(width: 18),
                        person('CUSTOMER', 'customer')
                      ])),
            text(title, size: 16, heavy: true),
            if (get('site').isNotEmpty) text('Job site • ${get('site')}'),
            if (get('ref').isNotEmpty) text('Estimate #${get('ref')}'),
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
                      padding: const pw.EdgeInsets.only(bottom: 2),
                      child: pw.Row(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Expanded(
                                flex: 5,
                                child: text(
                                    '${labor ? "" : l["done"] ? "[x]  " : "[  ]  "}${l["title"]}',
                                    heavy: true)),
                            pw.Expanded(
                                flex: 4,
                                child: text(
                                    '${fmt(l["amount"])} ${l["unit"]}  ×  ${l["unpriced"] ? "price pending" : money(l["cents"])}',
                                    color: muted)),
                            pw.SizedBox(
                                width: 92,
                                child: pw.Align(
                                    alignment: pw.Alignment.centerRight,
                                    child: text(
                                        l['unpriced']
                                            ? 'Unpriced'
                                            : money(subtotal(l)),
                                        heavy: true)))
                          ]))
              ],
            if (calculations.isNotEmpty) heading('Field calculations'),
            for (final d in calculations) ...[
              row(!named && d['design'] != null ? 'Room layout' : d['title'],
                  '',
                  heavy: true),
              if (d['inputs'] != null) text(d['inputs'], size: 9, color: muted),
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
