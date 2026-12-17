import 'dart:math' as math;
import 'package:engr_calc_v1/core/designer.dart';
import 'package:engr_calc_v1/core/field_math.dart';
import 'package:engr_calc_v1/core/trades.dart';
import 'package:engr_calc_v1/screens/field_tools.dart';
import 'package:engr_calc_v1/screens/home.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> show(WidgetTester tester, Widget body, double scale) async {
  await tester.pumpWidget(MaterialApp(
      key: UniqueKey(),
      theme: ThemeData(fontFamily: "LayoutSans"),
      builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!),
      home: Scaffold(body: body)));
  await tester.pumpAndSettle();
}

void expectFullLabel(WidgetTester tester, Finder finder,
    {required String note}) {
  expect(finder, findsWidgets, reason: note);
  for (final element in finder.evaluate()) {
    final paragraph = element.findRenderObject();
    expect(paragraph, isA<RenderParagraph>(), reason: note);
    final rendered = paragraph! as RenderParagraph;
    final painter = TextPainter(
        text: rendered.text,
        textDirection: rendered.textDirection,
        textScaler: rendered.textScaler)
      ..layout(maxWidth: rendered.size.width);
    try {
      expect(painter.height, lessThanOrEqualTo(rendered.size.height + 1),
          reason: note);
      expect(
          painter.computeLineMetrics().map((l) => l.width).fold(0.0, math.max),
          lessThanOrEqualTo(rendered.size.width + 1),
          reason: note);
    } finally {
      painter.dispose();
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final font = FontLoader('LayoutSans')
      ..addFont(rootBundle.load('assets/fonts/NotoSans-Regular.ttf'));
    await font.load();
  });
  for (final (width, scale) in const [
    (320.0, 1.0),
    (360.0, 1.0),
    (412.0, 1.0),
    (360.0, 1.5),
    (320.0, 2.0)
  ]) {
    testWidgets(
        'worksheet and conversion labels fit at $width dp, $scale× text',
        (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 2800);
      addTearDown(tester.view.reset);
      for (final tool in allTools) {
        final units = tool.fields
            .map((field) =>
                field.options.reduce((a, b) => a.length >= b.length ? a : b))
            .toList();
        await show(tester, Worksheet(tool, draft: {'units': units}), scale);
        final note = tool.title;
        expect(tester.takeException(), isNull, reason: note);
        for (final (i, field) in tool.fields.indexed) {
          if (field.options.length == 1) {
            expectFullLabel(
                tester, find.text('${field.label} (${unitLabel(units[i])})'),
                note: note);
          } else {
            final key = find.byKey(ValueKey('Unit:${units[i]}'));
            expectFullLabel(
                tester,
                find.descendant(
                    of: key, matching: find.text(unitLabel(units[i]))),
                note: note);
          }
        }
      }
      for (final entry in units.entries) {
        final longest = entry.value.keys.toList()
          ..sort((a, b) => b.length.compareTo(a.length));
        final from = longest.first;
        final to = longest[1];
        await show(
            tester,
            ConvertPage(draft: {'kind': entry.key, 'from': from, 'to': to}),
            scale);
        for (final (caption, unit) in [('From', from), ('To', to)]) {
          expectFullLabel(
              tester,
              find.descendant(
                  of: find.byKey(ValueKey('$caption:$unit')),
                  matching: find.text(unitLabel(unit))),
              note: entry.key);
        }
        expect(tester.takeException(), isNull, reason: entry.key);
      }
    });
  }

  testWidgets('Pipe Bore displays US GPM and spells it out in the menu',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 740);
    addTearDown(tester.view.reset);
    await show(tester, const ToolsPage(), 1.5);
    await tester.enterText(find.byType(TextField).first, 'pipe bore');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pipe bore'));
    await tester.pumpAndSettle();
    final picker = find.byKey(const ValueKey('Unit:US gpm'));
    expectFullLabel(
        tester, find.descendant(of: picker, matching: find.text('US GPM')),
        note: 'Pipe Bore');
    await tester.tap(picker);
    await tester.pumpAndSettle();
    expectFullLabel(
        tester, find.text('US GPM (US gallons per minute)').hitTestable(),
        note: 'Flow menu');
    await tester.tap(find.text('US GPM (US gallons per minute)').hitTestable());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.enterText(find.byType(TextField).first, '60');
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(1), '1');
    await tester.pumpAndSettle();
    expect(find.text('4.950743503 in'), findsOneWidget);
  });

  testWidgets('core tools and 3D pages lay out on small screens and large text',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 700);
    addTearDown(tester.view.reset);
    for (final screen in [
      const CalcPage(),
      const MixedCuts(),
      const DesignerPage(),
      EstimateForm('Preview estimate', const {}),
      JobPage('Layout check', load: () async => []),
      TileStudio(RoomPlan(demoShower()), (_) {}),
    ]) {
      await show(tester, screen, 2);
      expect(tester.takeException(), isNull,
          reason: screen.runtimeType.toString());
      final vertical = find.byWidgetPredicate((w) =>
          w is Scrollable &&
          axisDirectionToAxis(w.axisDirection) == Axis.vertical);
      if (vertical.evaluate().isNotEmpty) {
        for (var i = 0; i < 4; i++) {
          await tester.drag(vertical.first, const Offset(0, -320));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull,
              reason: screen.runtimeType.toString());
        }
      }
    }
  });

  testWidgets('room setup, materials and review fit at 320 dp with large text',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 760);
    addTearDown(tester.view.reset);
    await show(tester, DesignerPage(existing: {'design': demoShower()}), 2);
    await tester.tap(find.text('Choose materials'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Calculate & price'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final studio = find.text('3D view & tile cuts');
    await tester.ensureVisible(studio);
    await tester.tap(studio);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('tileCanvas')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
