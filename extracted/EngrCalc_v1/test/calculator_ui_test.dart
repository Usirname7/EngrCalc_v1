import 'package:engr_calc_v1/main.dart';
import 'package:engr_calc_v1/services/local_data.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> key(WidgetTester tester, String label) =>
    tap(tester, find.byKey(ValueKey('key-$label')));

Future<void> operand(WidgetTester tester, int index, String unit) =>
    tap(tester, find.byKey(ValueKey('unit-$index-$unit')));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('bundles the offline reference files', () async {
    expect(await LocalData.materials(), isNotNull);
    expect(await LocalData.hssShapes(), isNotNull);
  });

  testWidgets('adds feet, inches, and an inserted fraction to metric length', (
    tester,
  ) async {
    await tester.pumpWidget(const EngrCalcApp());
    await key(tester, '5');
    await key(tester, '′');
    await key(tester, '3');
    await key(tester, '″');
    await key(tester, 'a/b');
    expect(find.text('Create fraction'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(0), '1');
    await tester.enterText(find.byType(TextField).at(1), '0');
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, 'Insert'))
          .onPressed,
      isNull,
    );
    for (final malformed in ['-2', '0x10', '+2']) {
      await tester.enterText(find.byType(TextField).at(1), malformed);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextButton>(find.widgetWithText(TextButton, 'Insert'))
            .onPressed,
        isNull,
        reason: 'Reject malformed denominator: $malformed',
      );
    }
    await tester.enterText(find.byType(TextField).at(1), '2');
    await tester.pumpAndSettle();
    await tap(tester, find.text('Insert'));
    await operand(tester, 1, 'm');
    await key(tester, '2');
    await key(tester, '.');
    await key(tester, '5');
    await key(tester, '=');
    expect(find.text('13.4938 ft'), findsOneWidget);
    await tap(tester, find.widgetWithText(TextButton, 'Decimal'));
    expect(find.widgetWithText(TextButton, 'Fraction'), findsOneWidget);
    await tap(tester, find.byTooltip('Convert result'));
    await tap(tester, find.byKey(const ValueKey('result-unit-cm')));
    expect(find.text('411.29 cm'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  const checks = <(String, String?, String)>[
    ('+', null, '9.0 ft'),
    ('−', null, '3.0 ft'),
    ('×', 'number', '18.0 ft'),
    ('×', 'dimension', '18.0 ft²'),
    ('÷', 'number', '2.0 ft'),
    ('÷', 'dimension', '2.0'),
  ];

  for (final (op, mode, expected) in checks) {
    testWidgets('calculates $op ${mode ?? ''}', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(393, 852);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(const EngrCalcApp());
      await key(tester, '6');
      await operand(tester, 1, 'ft');
      await key(tester, op);
      if (mode != null) await tap(tester, find.text('$op $mode'));
      await key(tester, '3');
      await key(tester, '=');
      expect(find.text(expected), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('shows division by zero without dropping input', (tester) async {
    await tester.pumpWidget(const EngrCalcApp());
    await key(tester, '6');
    await key(tester, '÷');
    await tap(tester, find.text('÷ number'));
    await key(tester, '0');
    await key(tester, '=');
    expect(find.text('Cannot divide by zero'), findsOneWidget);
    expect(find.text('6'), findsWidgets);
  });
}
