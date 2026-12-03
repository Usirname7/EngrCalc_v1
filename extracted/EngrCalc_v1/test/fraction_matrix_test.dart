import 'package:engr_calc_v1/core/math_engine.dart';
import 'package:engr_calc_v1/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// Independent oracle in metric units. The expected results never call the parser,
// calculator or conversion under test.
const millimeters = <String, double>{
  'in': 25.4,
  'ft': 304.8,
  'cm': 10,
  'mm': 1,
  'm': 1000,
};

const unitPairs = <(String, String)>[
  ('in', 'in'),
  ('ft', 'in'),
  ('in', 'ft'),
  ('ft', 'ft'),
  ('in', 'cm'),
  ('ft', 'mm'),
  ('cm', 'in'),
  ('m', 'ft'),
];

const denominators = [2, 3, 4, 5, 7, 8, 12, 16, 32, 64];

class Fraction {
  const Fraction(this.whole, this.numerator, this.denominator, this.negative);

  factory Fraction.seed(int i) {
    final d = denominators[i % denominators.length];
    // Includes proper and improper fractions, with and without a whole part.
    return Fraction(
      i % 5 < 2 ? 0 : (i % 11) + 1,
      1 + (i * 17 % (d * 2)),
      d,
      i % 7 < 3,
    );
  }

  final int whole, numerator, denominator;
  final bool negative;

  String literal([int? feet]) {
    final sign = negative ? '-' : '';
    final fraction = '${whole == 0 ? '' : '$whole '}$numerator/$denominator';
    return feet == null ? '$sign$fraction' : "$sign$feet' $fraction\"";
  }

  double get value =>
      (negative ? -1 : 1) * (whole * denominator + numerator) / denominator;
}

class Scenario {
  Scenario(this.index)
      : units = unitPairs[index % unitPairs.length],
        a = Fraction.seed(index + 1),
        b = Fraction.seed(index * 3 + 7),
        subtract = (index ~/ unitPairs.length).isOdd;

  final int index;
  final (String, String) units;
  final Fraction a, b;
  final bool subtract;
  String get op => subtract ? '−' : '+';

  int? get feetA =>
      units.$1 == 'ft' && (index ~/ 8) % 3 != 1 ? (index ~/ 8) % 9 : null;
  int? get feetB =>
      units.$2 == 'ft' && (index ~/ 8) % 3 != 2 ? (index ~/ 8 + 4) % 9 : null;

  String get name =>
      '#$index ${a.literal(feetA)} ${units.$1} $op ${b.literal(feetB)} ${units.$2}';

  String get target {
    if (units.$1 == units.$2) return units.$1 == 'ft' ? 'cm' : 'mm';
    return units.$2;
  }

  double metric(Fraction n, String unit, int? feet) => feet == null
      ? n.value * millimeters[unit]!
      : (n.negative ? -1 : 1) * (feet * 304.8 + n.value.abs() * 25.4);

  double get expectedMm =>
      metric(a, units.$1, feetA) +
      (subtract ? -1 : 1) * metric(b, units.$2, feetB);
}

Future<void> tap(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> key(WidgetTester tester, String label) =>
    tap(tester, find.byKey(ValueKey('key-$label')));

Future<void> enter(
    WidgetTester tester, int i, Fraction n, String unit, int? feet) async {
  await tap(tester, find.byKey(ValueKey('unit-$i-$unit')));
  if (n.negative) await key(tester, '±');
  if (feet != null) {
    for (final digit in feet.toString().split('')) {
      await key(tester, digit);
    }
    await key(tester, '′');
  }
  if (n.whole != 0) {
    for (final digit in n.whole.toString().split('')) {
      await key(tester, digit);
    }
  }
  await key(tester, 'a/b');
  await tester.enterText(find.byType(TextField).at(0), '${n.numerator}');
  await tester.enterText(find.byType(TextField).at(1), '${n.denominator}');
  await tester.pumpAndSettle();
  await tap(tester, find.widgetWithText(TextButton, 'Insert'));
  if (feet != null) await key(tester, '″');
}

void expectDisplay(WidgetTester tester, String unit, double expected) {
  final result = tester.widget<Text>(
    find.byKey(const ValueKey('calculation-result')),
  );
  final stamp = result.data!;
  expect(stamp, endsWith(' $unit'));
  // The UI rounds to four decimal places.
  expect(double.parse(stamp.split(' ').first), closeTo(expected, 0.00005001));
}

void main() {
  group('400 independent-oracle fraction calculations', () {
    for (var i = 0; i < 400; i++) {
      final s = Scenario(i);
      test(s.name, () {
        double parse(Fraction n, String unit, int? feet) {
          final value = MathEngine.number(n.literal(feet));
          return feet == null ? MathEngine.toInches(value, unit) : value;
        }

        final a = parse(s.a, s.units.$1, s.feetA);
        final b = parse(s.b, s.units.$2, s.feetB);
        final answer = MathEngine.calculateMeasurement(a, b, s.op);
        expect(answer, closeTo(s.expectedMm / 25.4, 1e-9));
        final converted = MathEngine.length(answer, 'in', s.target);
        expect(converted, closeTo(s.expectedMm / millimeters[s.target]!, 1e-9));
        expect(MathEngine.length(converted, s.target, 'in'),
            closeTo(answer, 1e-9));
      });
    }
  });

  group('144 touchscreen fraction and unit conversions', () {
    for (var i = 0; i < 144; i++) {
      final s = Scenario(i);
      testWidgets(s.name, (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(393, 852);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        await tester.pumpWidget(const EngrCalcApp());
        await enter(tester, 0, s.a, s.units.$1, s.feetA);
        await key(tester, s.op);
        await enter(tester, 1, s.b, s.units.$2, s.feetB);
        await key(tester, '=');
        expectDisplay(
            tester, s.units.$1, s.expectedMm / millimeters[s.units.$1]!);
        await tap(tester, find.byTooltip('Convert result'));
        await tap(tester, find.byKey(ValueKey('result-unit-${s.target}')));
        expectDisplay(tester, s.target, s.expectedMm / millimeters[s.target]!);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
