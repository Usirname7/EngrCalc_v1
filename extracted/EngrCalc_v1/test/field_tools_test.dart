import 'dart:io';
import 'package:engr_calc_v1/services/local_data.dart';
import 'package:engr_calc_v1/core/field_math.dart';
import 'package:engr_calc_v1/screens/field_tools.dart';
import 'package:engr_calc_v1/services/projects.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final group in units.entries) {
    test('${group.key} round trips every unit pair', () {
      for (final a in group.value.keys) {
        for (final b in group.value.keys) {
          expect(convert(group.key, convert(group.key, 55, a, b), b, a),
              closeTo(55, 1e-8),
              reason: '$a • $b');
        }
      }
    });
  }
  test('fixed conversions and explicit marks', () {
    expect(convert('Temperature', 32, '°F', '°C'), 0);
    expect(convert('Temperature', -459.67, '°F', 'K'), 0);
    expect(() => convert('Temperature', -1, 'K', '°C'), throwsFormatException);
    expect(convert('Pressure', 1, 'psi', 'kPa'), closeTo(6.894757, 1e-6));
    expect(convert('Area', 1, 'acre', 'ft²'), closeTo(43560, 1e-8));
    expect(convert('Volume', 1, 'US gal', 'in³'), closeTo(231, 1e-9));
    expect(convert('Power', 1, 'hp (mech)', 'W'), closeTo(745.69987, 1e-4));
    expect(readNumber('5′ 3 1/2″', 'ft'), closeTo(63.5 / 12, 1e-9));
    expect(readNumber('1/2', 'mm'), .5);
    expect(() => readNumber('4′', 'V'), throwsFormatException);
    expect(() => readNumber('1/0', 'ft'), throwsFormatException);
    expect(() => readNumber('1e400', 'ft'), throwsFormatException);
  });
  test('kerf, exact ends, impossible cuts and partial boards', () {
    expect(cuts([96, 24, .125, 4])['Stock needed'], '2 pcs');
    expect(cuts([96, 24, 0, 4])['Stock needed'], '1 pc');
    expect(cuts([48.125, 24, .125, 2])['Pieces per full stock'], '2');
    expect(cuts([96, 96, .125, 1])['Last offcut'], '0 in');
    expect(() => cuts([96, 97, .125, 1]), throwsFormatException);
    expect(() => qty.parse('1.5', 'pcs'), throwsFormatException);
  });
  test('all worksheets have a known result', () {
    final fixtures = <String, (List<double>, String)>{
      'Cut list': ([8, 24, .125, 4], '2 pcs'),
      'Square up': ([3, 4], '5 ft'),
      'Concrete volume': ([9, 9, 4, 10], '1.1 yd³'),
      'Board feet': ([2, 6, 8, 2], '16 bd ft'),
      'Even spacing': ([48, 3], '12 in'),
      'Stair layout': ([100, 7.5, 10], '14'),
      'Slope & pitch': ([-1, 4], '-25%'),
      'Cylinder volume': ([2, 1], '37.69911184 in³'),
      'Pipe fall': ([20, .25], '5 in'),
      'Fillet weld volume': ([.25, 1, 2], '0.75 in³'),
      'Ohm voltage': ([2, 6], '12 V'),
      'Ohm current': ([12, 6], '2 A'),
      'Ohm resistance': ([12, 2], '6 Ω'),
      'Electrical power': ([12, 2], '24 W'),
      'Single-phase power': ([120, 10, .8], '0.96 kW'),
      'Three-phase power': ([480, 10, 1], '8.313843876 kW'),
    };
    for (final t in tools) {
      final (values, expected) = fixtures[t.title]!;
      expect(
          t
              .run(values.map((v) => v.toString()).toList(),
                  t.fields.map((e) => e.unit).toList())
              .values
              .first,
          expected,
          reason: t.title);
    }
    expect(
        tools.first
            .run(['2438.4', '24', '1/8', '4'], ['mm', 'in', 'in', 'pcs'])
            .values
            .first,
        '2 pcs');
    expect(() => tools.last.solve([120, 10, 1.2]), throwsFormatException);
    expect(
        weightTool({'name': 'Plate', 'rate': 3.5, 'linear': false})
            .solve([3, 4, 2])
            .values
            .first,
        '84 lb');
  });
  test('SQLite preserves independent snapshots across close and reopen',
      () async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final dir = await Directory.systemTemp.createTemp('field-test');
    await databaseFactory.setDatabasesPath(dir.path);
    addTearDown(() async {
      await (await Projects.open()).close();
      await dir.delete(recursive: true);
    });
    await Projects.save('Shop', {
      'values': ['1/8', '2'],
      'units': ['in', 'ft']
    });
    await Projects.save('Shop', {
      'values': ['3']
    });
    await (await Projects.open()).close();
    final rows = await Projects.list();
    expect(rows.length, 2);
    expect(rows.last['values'], ['1/8', '2']);
    await Projects.remove(rows.first['id']);
    expect((await Projects.list()).single['project'], 'Shop');
  });
  testWidgets(
      'narrow phone searches tools, enters cuts and clears stale output',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 740);
    addTearDown(tester.view.reset);
    await tester
        .pumpWidget(const MaterialApp(home: Scaffold(body: ToolsPage())));
    await tester.enterText(find.byType(TextField), 'cut');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cut list'));
    await tester.pumpAndSettle();
    for (final (i, s) in ['8', '24', '1/8', '4'].indexed) {
      await tester.enterText(find.byType(TextField).at(i), s);
      await tester.pump();
    }
    expect(find.text('2 pcs'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, '0');
    await tester.pump();
    expect(find.text('2 pcs'), findsNothing);
    expect(find.text('Stock length must be positive'), findsOneWidget);
  });
  testWidgets('search mm to in and swap', (tester) async {
    await tester
        .pumpWidget(const MaterialApp(home: Scaffold(body: ToolsPage())));
    await tester.enterText(find.byType(TextField), 'mm to in');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Convert length'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '25.4');
    await tester.pump();
    expect(find.text('1 in'), findsOneWidget);
    await tester.tap(find.byTooltip('Swap units'));
    await tester.pumpAndSettle();
    expect(find.text('645.16 mm'), findsOneWidget);
  });
  testWidgets('catalog lookup opens a live estimator', (tester) async {
    final bundle = await tester.runAsync(LocalData.materials);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: DataPage(loader: () async => bundle))));
    await tester.pumpAndSettle();
    expect(find.text('4771 materials with weight data'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '4140 1/4');
    await tester.pumpAndSettle();
    await tester.tap(find.byType(ListTile).first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '10');
    await tester.pump();
    expect(find.text('1.67 lb'), findsOneWidget);
  });

  testWidgets('reopened cut list keeps raw fractions and mixed units',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Worksheet(tools.first, draft: const {
      'project': 'Workshop',
      'units': ['mm', 'in', 'in', 'pcs'],
      'values': ['2438.4', '24', '1/8', '4']
    }))));
    await tester.pumpAndSettle();
    expect(find.text('1/8'), findsOneWidget);
    expect(find.text('2438.4'), findsOneWidget);
    expect(find.text('2 pcs'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(2), '0');
    await tester.pump();
    expect(find.text('1 pc'), findsOneWidget);
  });
  testWidgets('reopened conversion restores rounding and unit choices',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
            body: ConvertPage(draft: {
      'kind': 'Length',
      'from': 'in',
      'to': 'mm',
      'value': '3 1/8',
      'precision': 32
    }))));
    await tester.pumpAndSettle();
    expect(find.text('79.375 mm'), findsOneWidget);
    expect(find.textContaining('(1/32 in)'), findsOneWidget);
  });
}
