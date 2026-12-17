import 'dart:convert';
import 'dart:io';
import 'package:engr_calc_v1/core/designer.dart';
import 'package:engr_calc_v1/screens/field_tools.dart';
import 'package:engr_calc_v1/services/estimate.dart';
import 'package:engr_calc_v1/services/projects.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Draft sample() => newRoom(example: true)
  ..addAll({
    'floorPrice': '29.95',
    'wallPrice': '38.25',
    'groutYield': '65',
    'groutPrice': '23.50',
    'mortarYield': '40',
    'mortarPrice': '19.95',
    'sealYield': '100',
    'sealPrice': '89',
    'boardYield': '15',
    'boardPrice': '14.75'
  });
Draft window() => {
      'type': 'Window',
      'wall': 'A',
      'width': '24',
      'height': '36',
      'offset': '18',
      'sill': '36'
    };
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('three-sided enclosure, pack rounding, coverage and waste', () {
    final p = RoomPlan(sample());
    expect(p.wallArea, 88);
    expect(p.floorArea, 15);
    expect(p.paintArea, 0);
    expect(p.lines.map((l) => l['amount']), [2, 7, 3, 2, 7, 2]);
    expect(p.cost, 71575);
    expect(p.pending, isEmpty);
  });
  test('partly tiled wall clips the opening by height', () {
    final d = sample()
      ..['tileHeight'] = '48'
      ..['openings'] = [window()];
    final p = RoomPlan(d);
    expect(p.wallArea, 42);
    expect(p.paintArea, 40);
    expect(p.pending, ['Wall paint']);
  });
  test('overlap, boundaries, zero yields and malformed measurements', () {
    for (final kv in <String, dynamic>{
      'openings': [window(), window()],
      'wallPack': '0',
      'groutYield': '0',
      'joint': '99',
      'length': '1/0',
      'tileHeight': '105',
      'waste': '-3'
    }.entries) {
      expect(
          () => RoomPlan(sample()..[kv.key] = kv.value), throwsFormatException,
          reason: kv.key);
    }
    expect(
        () => RoomPlan(sample()..['openings'] = [window()..['offset'] = '40']),
        throwsFormatException);
  });
  test('room units and best-fit rotation', () {
    final d = sample()
      ..addAll({
        'unit': 'ft',
        'length': '4',
        'width': '3',
        'height': '8',
        'tileX': '12',
        'tileY': '24',
        'joint': '0'
      });
    final p = RoomPlan(d);
    expect(p.grid!.count, 6);
    expect(p.alternate!.count, 8);
    expect(p.wallArea, closeTo(80, 1e-8));
  });
  test('updates atomically replace linked materials and preserve other rooms',
      () async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final dir = await Directory.systemTemp.createTemp('designer');
    await databaseFactory.setDatabasesPath(dir.path);
    addTearDown(() async {
      await (await Projects.open()).close();
      await dir.delete(recursive: true);
    });
    final p = RoomPlan(sample());
    await Projects.saveRoom('Shop', p.snapshot, p.lines);
    await Projects.putDetails(
        'Shop', {'company': 'Demo', 'customer': 'Sample'});
    final id = (await Projects.list()).last['id'];
    await Projects.saveRoom('Shop', p.snapshot, p.lines);
    await Projects.saveRoom('Shop', p.snapshot, p.lines, id: id);
    final rows = await Projects.list();
    expect(Estimate('Shop', rows).cost, p.cost * 2);
    await Projects.deleteRoom('Shop', id);
    await (await Projects.open()).close();
    expect(Estimate('Shop', await Projects.list()).cost, p.cost);
    expect((await Projects.details('Shop'))['customer'], 'Sample');
    await Projects.deleteRoom('Shop', (await Projects.list()).last['id']);
    expect(await Projects.details('Shop'), isEmpty);
    expect(await Projects.list(), isEmpty);
  });
  test('client and plain copies use the same estimate with optional image',
      () async {
    final p = RoomPlan(sample());
    final job = Estimate('Shower remodel • Example', [
      ...p.lines,
      {
        'line': true,
        'labor': true,
        'title': 'Installation • example rate',
        'amount': 12.0,
        'unit': 'hr',
        'cents': 4500,
        'unpriced': false
      },
      p.snapshot
    ]);
    final logo = await smallLogo(Uint8List.sublistView(
        await rootBundle.load('assets/images/ach_calculator.png')));
    expect(base64Decode(logo).take(4), [137, 80, 78, 71]);
    final details = {
      'company': 'Sample Tile Works',
      'companyAddress': '100 Example Lane, Edinburg, TX',
      'companyPhone': '(956) 555-0140',
      'companyEmail': 'office@example.com',
      'customer': 'Jordan Sample',
      'customerAddress': '200 Example Drive, Edinburg, TX',
      'customerPhone': '(956) 555-0119',
      'customerEmail': 'jordan@example.com',
      'ref': 'DEMO-01',
      'logo': logo
    };
    for (final name in ['Customer', 'Plain', 'Multipage']) {
      final report = name == 'Multipage'
          ? Estimate(job.name, [for (int i = 0; i < 12; i++) ...job.entries])
          : job;
      final pdf =
          await estimatePdf(report, details: name == 'Plain' ? null : details);
      expect(String.fromCharCodes(pdf.take(4)), '%PDF');
      if (Platform.environment['EXAMPLES'] == '1') {
        await File('/tmp/$name.pdf').writeAsBytes(pdf);
      }
    }
  });
  testWidgets('phone review renders grid and individual elevations',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 780);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: DesignerPage(
                project: 'Demo', existing: {'design': sample()}))));
    await tester.tap(find.text('Review'));
    await tester.pumpAndSettle();
    expect(find.text('Wall C'), findsNothing);
    await tester.tap(find.text('Wall A'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Wall tile: 88 ft²'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('customer and plain choices are separate', (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Builder(
                builder: (context) => TextButton(
                    onPressed: () => chooseCopy(context),
                    child: const Text('Choose'))))));
    await tester.tap(find.text('Choose'));
    await tester.pumpAndSettle();
    expect(find.text('Customer copy'), findsOneWidget);
    expect(find.text('Plain copy'), findsOneWidget);
  });
}
