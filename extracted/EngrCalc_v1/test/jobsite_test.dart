import 'dart:io';
import 'package:engr_calc_v1/core/trades.dart';
import 'package:engr_calc_v1/screens/field_tools.dart';
import 'package:engr_calc_v1/services/projects.dart';
import 'package:engr_calc_v1/services/estimate.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final fixtures = <String, (List<double>, String)>{
    'Common rafter': ([12, 5, 0, 1], '156 in'),
    'Tile layout': ([10, 8, 12, 12, 0, 10], '88 tiles'),
    'Flooring': ([12, 10, 20, 10], '7 cartons'),
    'Paint': ([20, 10, 25, 2, 350, 0], '1 US gal'),
    'Drywall': ([16, 8, 0, 4, 8, 0], '4 sheets'),
    'Block & mortar': ([16, 8, 0, 16, 8, 12, 0], '144 blocks'),
    'Rebar grid': ([10, 10, 12, 0], '220 ft'),
    'Pipe offset': ([12, 30, 1], '22 in'),
    'Pipe bore': ([60, 1], '4.950743503 in'),
    'Two-wire voltage drop': ([120, 10, 100, 1], '2 V'),
    'Three-phase voltage drop': ([480, 10, 100, 1], '1.732050808 V'),
    'Conduit fill': ([1, .05, 4, 40], '20 %'),
    'Home load': ([240, 100, 200, 300, 400], '1 kVA'),
    'Commercial load': ([480, 1000, 2000, 3000, 4000], '10 kVA'),
    'Weld consumables': ([.25, 1, 2, .28, 70, 5, 0], '0.3 lb'),
    'Simple beam': ([10, 100, 1000, 29000, 100, 20], '1000 lbf'),
  };
  for (final t in trades) {
    test(t.title, () {
      final (a, expected) = fixtures[t.title]!;
      final r = t.run(a.map((e) => e.toString()).toList(),
          t.fields.map((e) => e.unit).toList());
      expect(r.values.first, expected);
    });
  }
  test('invalid geometry and dangerous assumptions do not produce estimates',
      () {
    expect(() => net([10, 8, 100]), throwsFormatException);
    expect(
        () => allTools
            .firstWhere((t) => t.title == 'Pipe offset')
            .solve([2, 45, 3]),
        throwsFormatException);
    expect(
        () => allTools
            .firstWhere((t) => t.title == 'Conduit fill')
            .solve([2, 1, 1, 110]),
        throwsFormatException);
    expect(() => pack(96, .125, [(97, 1)]), throwsFormatException);
    expect(() => pack(96, .125, [(10, 2001)]), throwsFormatException);
  });
  test('mixed cut plans conserve requested pieces and blade clearance', () {
    final sticks = pack(96, .125, [(48, 2), (24, 2), (23.75, 2)]);
    expect(sticks.length, 2);
    expect(sticks.first.remaining, 0);
    for (int l = 4; l <= 54; l++) {
      final result = pack(96, .125, [(l.toDouble(), 7), (12, 8)]);
      expect(result.expand((s) => s.parts).length, 15);
      for (final b in result) {
        final used = b.parts.reduce((a, b) => a + b);
        final cuts = b.parts.length;
        expect(used + (cuts - 1) * .125, lessThanOrEqualTo(96));
        expect(b.remaining, greaterThanOrEqualTo(0));
      }
    }
  });
  test('steel table fields and simple beam response', () async {
    final data = await steelCatalog();
    expect(data.length, 2299);
    final w = data.singleWhere((r) => r['label'] == 'W12X26');
    expect(w['AM'], '204');
    expect(w['E'], '26');
    expect(
        beamTool(w).solve([10, 0, 1000, 29000])['Peak moment'], '2500 ft·lbf');
    expect(beam([10, 0, 1000, 29000, 100, 20])['Midspan deflection'],
        '0.0124137931 in');
    expect(beam([10, 100, 0, 29000, 100, 20])['Peak moment'], '1250 ft·lbf');
  });
  final lines = <Draft>[
    {
      'line': true,
      'title': 'Porcelain floor tile',
      'amount': 88.0,
      'unit': 'tiles',
      'labor': false,
      'done': true,
      'unpriced': false,
      'cents': 249
    },
    {
      'line': true,
      'title': 'Tile setting',
      'amount': 6.5,
      'unit': 'hr',
      'labor': true,
      'done': false,
      'unpriced': false,
      'cents': 4250
    },
    {
      'line': true,
      'title': 'Grout',
      'amount': 1.0,
      'unit': 'bag',
      'labor': false,
      'done': false,
      'unpriced': true,
      'cents': 0
    },
    {
      'title': 'Tile layout',
      'inputs': '10 ft × 8 ft • 12 in tile • 0 in joint • 10% extra',
      'summary': 'Tiles to buy: 88 tiles\nGrid: 10 × 8\nFloor: 80 ft²'
    }
  ];
  final job = Estimate('Workshop • example only', lines);
  test('costs use cents and flag unpriced material', () {
    expect(parsePrice('12.5'), 1250);
    expect(() => parsePrice('-2'), throwsFormatException);
    expect(() => parsePrice('3.456'), throwsFormatException);
    expect(job.total(false), 21912);
    expect(job.total(true), 27625);
    expect(job.missing, 1);
    expect(money(job.cost), r'$495.37');
  });
  test('PDF includes a printable project and paginates', () async {
    final bytes = await estimatePdf(job);
    expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    final long = await estimatePdf(
        Estimate('Multi-page', [for (int i = 0; i < 80; i++) ...lines]));
    expect(long.length, greaterThan(bytes.length));
    final example = Platform.environment['ENGRCALC_EXAMPLE'];
    if (example != null) await File(example).writeAsBytes(bytes);
  });
  test('shopping check marks survive SQLite reopen without losing calculations',
      () async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final dir = await Directory.systemTemp.createTemp('project');
    await databaseFactory.setDatabasesPath(dir.path);
    addTearDown(() async {
      await (await Projects.open()).close();
      await dir.delete(recursive: true);
    });
    for (final line in lines) {
      await Projects.save('House', line);
    }
    final row = (await Projects.list()).last;
    await Projects.change(row['id'], {...row, 'done': false});
    await (await Projects.open()).close();
    final stored = Estimate('House', await Projects.list());
    expect(stored.cost, job.cost);
    expect(stored.lines.last['done'], false);
    expect(stored.calculations.single['title'], 'Tile layout');
  });
  testWidgets('project totals and shopping transfer on phone', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 760);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: JobPage('Shop',
                load: () async => [
                      for (final l in lines) {...l, 'project': 'Shop'}
                    ]))));
    await tester.pumpAndSettle();
    expect(find.text(r'$495.37'), findsOneWidget);
    expect(find.text('Priced subtotal'), findsOneWidget);
    final add = find.text('Use result in shopping list');
    await tester.scrollUntilVisible(add, 300,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(add);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tiles to buy: 88 tiles'));
    await tester.pumpAndSettle();
    expect(find.text('88'), findsOneWidget);
    expect(find.text('tiles'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);
  });
  testWidgets('mixed lengths reopen with matching cut plan', (tester) async {
    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
            body: MixedCuts(draft: {
      'cuts': [
        ['48', '2'],
        ['23', '4']
      ]
    }))));
    await tester.pumpAndSettle();
    expect(find.text('2 pcs'), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, -420));
    await tester.pumpAndSettle();
    expect(find.textContaining('Stock 1 (in)'), findsOneWidget);
  });
  testWidgets('trade diagrams render at phone width', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 740);
    addTearDown(tester.view.reset);
    for (final t in trades) {
      final a = fixtures[t.title]!.$1;
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: Worksheet(t,
                  key: ValueKey(t.title),
                  draft: {'values': a.map((e) => e.toString()).toList()}))));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: t.title);
    }
  });
}
