import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:engr_calc_v1/screens/field_tools.dart';
import 'package:engr_calc_v1/core/designer.dart';
import 'package:engr_calc_v1/services/layout_pdf.dart';

RoomPlan model() => RoomPlan(demoShower());
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('centered grid leaves edge clearance and exact internal grout', () {
    final p = model();
    expect(p.surfaces.keys, ['Floor', 'A', 'B', 'D']);
    final tiles = p.surfaces['Floor']!.tiles;
    expect(tiles.first.stock.left, .125);
    expect(tiles.last.stock.right, 59.875);
    expect(tiles[1].stock.left - tiles.first.stock.right, .125);
    final drain = tiles.singleWhere((t) => t.voids.isNotEmpty);
    expect(drain.id, 'F2-3');
    expect(drain.removals.single, '4 × 4 at 4, 4');
    expect(drain.contains(const Offset(30, 18)), false);
    expect(drain.contains(const Offset(25, 18)), true);
    expect(p.surfaces['A']!.tiles.where((t) => t.voids.isNotEmpty).length, 2);
    expect(p.surfaces['A']!.grid.x, 24);
  });
  test('opening removes complete positions and trims adjoining blanks', () {
    final p = RoomPlan(newRoom(example: true)
      ..addAll({
        'wallJoint': '0',
        'openings': [
          {
            'type': 'Door',
            'wall': 'A',
            'offset': '0',
            'sill': '0',
            'width': '16',
            'height': '48'
          }
        ]
      }));
    final a = p.surfaces['A']!;
    expect(a.tiles.length, 18);
    expect(a.tiles.first.id, 'A1-2');
    expect(a.tiles.first.stock, const Rect.fromLTWH(16, 0, 8, 24));
    expect(a.tiles.first.voids, isEmpty);
    expect(p.lines.last['amount'], 6);
  });
  test('reject excessive gap or unbounded grid', () {
    expect(() => RoomPlan(newRoom(example: true)..['edgeGap'] = '18'),
        throwsFormatException);
    expect(() => RoomPlan(newRoom(example: true)..['length'] = '120000'),
        throwsFormatException);
  });
  test('cut sheets render for all faces', () async {
    final pdf = await layoutPdf(model());
    expect(String.fromCharCodes(pdf.take(4)), '%PDF');
    if (Platform.environment['EXAMPLES'] == '1') {
      await File('/tmp/Tile-Cuts.pdf').writeAsBytes(pdf);
    }
  });
  testWidgets('open demo from room, resize the floor and return to review',
      (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(393, 852);
    addTearDown(t.view.reset);
    await t.pumpWidget(const MaterialApp(home: Scaffold(body: DesignerPage())));
    await t.tap(find.text('Try 3D shower'));
    await t.pumpAndSettle();
    await t.tap(find.text('Floor'));
    await t.pumpAndSettle();
    await t.tap(find.text('Resize room'));
    await t.pumpAndSettle();
    await t.drag(find.byKey(const Key('tileCanvas')), const Offset(38, 0));
    await t.pumpAndSettle();
    expect(find.textContaining('Room •'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.textContaining('Floor: 15 ft²'), findsNothing);
    await t.tap(find.text('Room'));
    await t.pumpAndSettle();
    expect(find.text('Drain'), findsWidgets);
    expect(t.takeException(), isNull);
  });
  for (final width in [320.0, 393.0]) {
    testWidgets('orbit, inspect, drag drain and reopen cut list at $width',
        (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = Size(width, 780);
      addTearDown(t.view.reset);
      RoomPlan? changed;
      await t.pumpWidget(
          MaterialApp(home: TileStudio(model(), (d) => changed = RoomPlan(d))));
      final canvas = find.byKey(const Key('tileCanvas'));
      await t.drag(canvas, const Offset(65, 10));
      await t.pumpAndSettle();
      await t.tap(find.text('Floor'));
      await t.pumpAndSettle();
      await t.tapAt(t.getCenter(canvas) + const Offset(40, 0));
      await t.pumpAndSettle();
      expect(find.byTooltip('Next tile'), findsOneWidget);
      await t.drag(canvas, const Offset(45, 0));
      await t.pumpAndSettle();
      expect(changed!.holes[1].x, greaterThan(28));
      await t.tap(find.text('Cut list'));
      await t.pumpAndSettle();
      await t.tap(find.text('F1-1'));
      await t.pumpAndSettle();
      expect(find.textContaining('Row 1, column 1'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }
}
