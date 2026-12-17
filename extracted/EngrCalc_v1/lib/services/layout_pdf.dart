import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../core/designer.dart';

Future<Uint8List> layoutPdf(RoomPlan plan) async {
  final base =
      pw.Font.ttf(await rootBundle.load('assets/fonts/NotoSans-Regular.ttf'));
  final bold =
      pw.Font.ttf(await rootBundle.load('assets/fonts/OpenSans-Bold.ttf'));
  final doc = pw.Document(theme: pw.ThemeData.withFont(base: base, bold: bold));
  final navy = PdfColor.fromHex('#14334B'),
      gold = PdfColor.fromHex('#FFD7A2'),
      blue = PdfColor.fromHex('#D8E9EF');
  pw.Widget text(String value, {double size = 10, bool strong = false}) =>
      pw.Text(value,
          style: pw.TextStyle(
              color: navy,
              fontSize: size,
              fontWeight: strong ? pw.FontWeight.bold : pw.FontWeight.normal));
  for (final s in plan.surfaces.values) {
    final floor = s.face == 'Floor', g = s.grid;
    final width = g.l + 2 * s.gap, height = g.w + 2 * s.gap;
    final scale = 500 / width < 435 / height ? 500 / width : 435 / height;
    final name = floor ? 'Floor' : 'Wall ${s.face}';
    final anchor =
        floor ? 'Front left looking toward A' : 'Lower left facing the wall';
    pw.Widget heading(String section) =>
        pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          text(
              'ENGRCALC    /    TILE STUDIO                                        INCHES    /    DO NOT SCALE',
              strong: true),
          pw.Divider(color: navy),
          text('$name   /   $section', size: 19, strong: true),
          text(
              '${cutMeasure(width)} × ${cutMeasure(height)} in    •    Tile ${cutMeasure(g.x)} × ${cutMeasure(g.y)}    •    Joint ${cutMeasure(g.g)}    •    Edge gap ${cutMeasure(s.gap)}'),
          text('$anchor. Rows go up, columns go right. IDs use row-column.'),
          pw.SizedBox(height: 12)
        ]);
    pw.Widget foot() => text(
        'Verify actual tile size, openings, corner allowances and site measurements before cutting. Flat faces only. No allowance for saw kerf, sloped pans, returns or trim. ${plan.data['example'] == true ? "SAMPLE DIMENSIONS." : ""}',
        size: 9);
    doc.addPage(pw.Page(
        pageFormat: PdfPageFormat.letter,
        margin: const pw.EdgeInsets.all(36),
        build: (_) => pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  heading('Layout'),
                  text(
                      '${s.tiles.length} positions    /    ${s.cuts} cut (amber)    /    ${s.tiles.length - s.cuts} full (blue)',
                      strong: true),
                  pw.SizedBox(height: 18),
                  pw.Center(
                      child: pw.SizedBox(
                          width: width * scale,
                          height: height * scale,
                          child: pw.Stack(children: [
                            pw.Positioned(
                                left: 0,
                                bottom: 0,
                                child: pw.Container(
                                    width: width * scale,
                                    height: height * scale,
                                    decoration: pw.BoxDecoration(
                                        border: pw.Border.all(color: navy)))),
                            for (final t in s.tiles) ...[
                              pw.Positioned(
                                  left: t.stock.left * scale,
                                  bottom: t.stock.top * scale,
                                  child: pw.Container(
                                      width: t.stock.width * scale,
                                      height: t.stock.height * scale,
                                      alignment: pw.Alignment.center,
                                      decoration: pw.BoxDecoration(
                                          color: t.cut ? gold : blue,
                                          border: pw.Border.all(
                                              width: .35, color: navy)),
                                      child: t.stock.width * scale > 34 &&
                                              t.stock.height * scale > 12
                                          ? text(t.id, size: 7, strong: true)
                                          : null)),
                              for (final r in t.voids)
                                pw.Positioned(
                                    left: r.left * scale,
                                    bottom: r.top * scale,
                                    child: pw.Container(
                                        width: r.width * scale,
                                        height: r.height * scale,
                                        color: PdfColors.white))
                            ]
                          ]))),
                  pw.SizedBox(height: 16),
                  text(
                      'Origin at lower left   •   Narrow pieces and openings can obscure labels. Use the schedule for dimensions.'),
                  pw.Spacer(),
                  foot()
                ])));
    if (s.cuts == 0) continue;
    doc.addPage(pw.MultiPage(
        pageFormat: PdfPageFormat.letter,
        margin: const pw.EdgeInsets.all(36),
        maxPages: 1000,
        header: (ctx) => pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  heading('Cut schedule'),
                  text(
                      'First trim to W × H. For each removal, measure X and Y from the trimmed blank’s lower left. All dimensions are finished sizes in inches.'),
                  pw.SizedBox(height: 8),
                  pw.Row(children: [
                    pw.SizedBox(
                        width: 90, child: text('Tile ID', strong: true)),
                    pw.SizedBox(
                        width: 185,
                        child: text('Trimmed width × height', strong: true)),
                    text('Position X, Y on surface', strong: true)
                  ]),
                  pw.Divider()
                ]),
        footer: (ctx) => foot(),
        build: (_) => [
              for (final t in s.tiles.where((t) => t.cut)) ...[
                pw.Padding(
                    padding: const pw.EdgeInsets.symmetric(vertical: 3),
                    child: pw.Row(children: [
                      pw.SizedBox(width: 90, child: text(t.id, strong: true)),
                      pw.SizedBox(width: 185, child: text(t.size)),
                      text(t.position)
                    ])),
                for (final cut in t.removals)
                  text('${t.id}   •   Remove $cut', size: 9, strong: true)
              ]
            ]));
  }
  return doc.save();
}
