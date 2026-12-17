import 'dart:math' as math;
import 'math_engine.dart';

// Each multiplier converts one unit to the base of its own dimension.
// NIST SP 811 Appendix B. US liquid and Imperial measures stay distinct.
const pound = 0.45359237;
const lbf = pound * 9.80665;
const gallon = 3.785411784;
const units = <String, Map<String, double>>{
  'Length': {
    'in': 0.0254,
    'mm': 0.001,
    'ft': 0.3048,
    'cm': 0.01,
    'm': 1,
    'yd': 0.9144,
    'km': 1000,
    'mi': 1609.344,
    'mil': 0.0000254
  },
  'Area': {
    'ft²': 0.09290304,
    'm²': 1,
    'in²': 0.00064516,
    'yd²': 0.83612736,
    'cm²': 0.0001,
    'mm²': 1e-6,
    'acre': 4046.8564224,
    'ha': 10000
  },
  'Volume': {
    'US gal': gallon,
    'L': 1,
    'mL': 0.001,
    'in³': 0.016387064,
    'ft³': 28.316846592,
    'yd³': 764.554857984,
    'm³': 1000,
    'Imp gal': 4.54609,
    'US fl oz': gallon / 128,
    'US qt': gallon / 4,
    'bd ft': 2.359737216
  },
  'Mass': {
    'lb': pound,
    'kg': 1,
    'oz': pound / 16,
    'g': 0.001,
    'mg': 1e-6,
    'US ton': 2000 * pound,
    't': 1000
  },
  'Temperature': {'°F': 1, '°C': 1, 'K': 1},
  'Pressure': {
    'psi': lbf / 0.0254 / 0.0254,
    'kPa': 1000,
    'Pa': 1,
    'MPa': 1e6,
    'bar': 1e5,
    'atm': 101325,
    'ksi': 1000 * lbf / 0.0254 / 0.0254
  },
  'Flow': {
    'US gpm': gallon,
    'L/min': 1,
    'L/s': 60,
    'm³/h': 1000 / 60,
    'cfm': 28.316846592,
    'ft³/s': 28.316846592 * 60
  },
  'Angle': {'°': math.pi / 180, 'rad': 1, 'turn': 2 * math.pi},
  'Force': {'lbf': lbf, 'N': 1, 'kN': 1000, 'kip': 1000 * lbf, 'kgf': 9.80665},
  'Torque': {
    'ft·lbf': lbf * 0.3048,
    'N·m': 1,
    'in·lbf': lbf * 0.0254,
    'kgf·m': 9.80665
  },
  'Power': {
    'hp (mech)': 550 * lbf * 0.3048,
    'kW': 1000,
    'W': 1,
    'MW': 1e6,
    'BTU (IT)/h': 1055.05585262 / 3600
  },
  'Energy': {
    'kWh': 3.6e6,
    'J': 1,
    'kJ': 1000,
    'Wh': 3600,
    'BTU (IT)': 1055.05585262
  },
  'Time': {'h': 3600, 'min': 60, 's': 1, 'ms': 0.001, 'day': 86400},
  'Speed': {
    'mph': 0.44704,
    'km/h': 1 / 3.6,
    'm/s': 1,
    'ft/s': 0.3048,
    'ft/min': 0.3048 / 60
  },
  'Density': {
    'lb/ft³': pound / 0.028316846592,
    'kg/m³': 1,
    'g/cm³': 1000,
    'lb/US gal': pound * 1000 / gallon
  },
  'Voltage': {'V': 1, 'mV': 0.001, 'kV': 1000},
  'Current': {'A': 1, 'mA': 0.001, 'µA': 1e-6},
  'Resistance': {'Ω': 1, 'kΩ': 1000, 'MΩ': 1e6, 'mΩ': 0.001},
  'Frequency': {'Hz': 1, 'rpm': 1 / 60, 'kHz': 1000, 'MHz': 1e6},
};

double checked(double x) {
  if (!x.isFinite) throw const FormatException('Value is out of range');
  return x;
}

double convert(String kind, double x, String from, String to) {
  final table = units[kind];
  if (table == null || !table.containsKey(from) || !table.containsKey(to)) {
    throw const FormatException('Incompatible units');
  }
  checked(x);
  if (kind == 'Temperature') {
    final c =
        switch (from) { '°F' => (x - 32) * 5 / 9, 'K' => x - 273.15, _ => x };
    if (x < switch (from) { '°F' => -459.67, 'K' => 0, _ => -273.15 }) {
      throw const FormatException('Below absolute zero');
    }
    if (from == to) return x;
    final out =
        switch (to) { '°F' => c * 9 / 5 + 32, 'K' => c + 273.15, _ => c };
    return checked(out.abs() < 1e-12 ? 0 : out);
  }
  return checked(x * (table[from]! / table[to]!));
}

double readNumber(String input, String unit) {
  final s = input
      .trim()
      .replaceAll('’', "'")
      .replaceAll('”', '"')
      .replaceAll('′', "'")
      .replaceAll('″', '"')
      .replaceAll('−', '-');
  final explicit = RegExp(r"""['"]|ft|in""", caseSensitive: false).hasMatch(s);
  if (explicit && !units['Length']!.containsKey(unit)) {
    throw const FormatException('Use the displayed unit');
  }
  if (s.contains(',') ||
      RegExp(r"""(?:ft|')\s*[+-]""", caseSensitive: false).hasMatch(s)) {
    throw const FormatException('Check signs and use a decimal point');
  }
  final value = checked(MathEngine.number(s));
  return explicit ? convert('Length', value, 'in', unit) : value;
}

String fmt(double v) {
  checked(v);
  if (v == 0) return '0';
  if (v.abs() < 1e-7 || v.abs() >= 1e10) return v.toStringAsExponential(7);
  return double.parse(v.toStringAsPrecision(10))
      .toString()
      .replaceFirst(RegExp(r'\.0$'), '');
}

String tape(double inches, {int denominator = 16}) {
  if (inches.abs() > 1e10) return '${fmt(inches)} in';
  return '≈ ${MathEngine.feetInches(inches, denominator: denominator)}  (1/$denominator in)';
}

class Field {
  final String label, unit, initial;
  final bool zero, signed, integer;
  const Field(this.label, this.unit,
      {this.initial = '',
      this.zero = false,
      this.signed = false,
      this.integer = false});
  List<String> get options {
    for (final table in units.values) {
      if (table.containsKey(unit)) return table.keys.toList();
    }
    return [unit];
  }

  double parse(String text, String selected) {
    double v = readNumber(text, selected);
    if (selected != unit) {
      final kind = units.keys.firstWhere((k) => units[k]!.containsKey(unit));
      v = convert(kind, v, selected, unit);
    }
    if (!signed && (v < 0 || (!zero && v == 0))) {
      throw FormatException(
          '$label must be ${zero ? "zero or more" : "positive"}');
    }
    if (integer && (v > 1000000 || v != v.truncateToDouble())) {
      throw FormatException('$label must be a whole number up to 1,000,000');
    }
    return v;
  }
}

typedef Results = Map<String, String>;

class Tool {
  final String title, trade, description;
  final List<Field> fields;
  final Results Function(List<double>) solve;
  const Tool(this.title, this.trade, this.description, this.fields, this.solve);
  Results run(List<String> raw, List<String> selected) => solve([
        for (int i = 0; i < fields.length; i++)
          fields[i].parse(raw[i], selected[i])
      ]);
}

const qty = Field('Quantity', 'pcs', integer: true, initial: '1');
const length = Field('Length', 'ft');
const width = Field('Width', 'ft');
const volts = Field('Voltage', 'V');
const amps = Field('Current', 'A');
const resistance = Field('Resistance', 'Ω');
const waste = Field('Extra material', '%', zero: true, initial: '0');

Results volume(double cubicInches) => {
      'Volume': '${fmt(cubicInches)} in³',
      'Cubic feet': '${fmt(cubicInches / 1728)} ft³',
      'Capacity': '${fmt(cubicInches / 231)} US gal',
      'Liters': '${fmt(cubicInches * 0.016387064)} L',
    };
Results cuts(List<double> a) {
  final [stock, piece, kerf, count] = a;
  if (piece > stock) throw const FormatException('Cut length exceeds stock');
  // The final piece can use the factory end only when the remaining stock fits exactly.
  if (stock < 1e-8 ||
      stock / piece > 1e12 ||
      !stock.isFinite ||
      !kerf.isFinite) {
    throw const FormatException('Check stock and cut dimensions');
  }
  final n = ((stock + kerf) / (piece + kerf)).round();
  final exact = n > 0 && (n * piece + (n - 1) * kerf - stock).abs() < 1e-9;
  final per = exact ? n : (stock / (piece + kerf) + 1e-12).floor();
  if (per < 1) {
    throw const FormatException('Allow room for the blade or use longer stock');
  }
  final boards = (count / per).ceil();
  final last = count.toInt() - (boards - 1) * per;
  double offcut(int pieces) => math.max(0, stock - pieces * (piece + kerf));
  return {
    'Stock needed': boards == 1 ? '1 pc' : '$boards pcs',
    'Pieces per full stock': '$per',
    'Last stock': last == 1 ? '1 pc' : '$last pcs',
    'Offcut per full stock': '${fmt(offcut(per))} in',
    'Last offcut': '${fmt(offcut(last))} in'
  };
}

final tools = [
  Tool(
      'Cut list',
      'Carpentry',
      'Equal cuts from identical stock. Includes saw kerf. Assumes square ends.',
      const [
        Field('Stock length', 'ft'),
        Field('Cut length', 'in'),
        Field('Blade kerf', 'in', zero: true, initial: '1/8'),
        qty
      ],
      (a) => cuts([a[0] * 12, ...a.skip(1)])),
  Tool('Square up', 'Layout', 'Measure across opposite corners of a rectangle.',
      const [length, width], (a) {
    final d = math.sqrt(a[0] * a[0] + a[1] * a[1]);
    return {
      'Diagonal': '${fmt(d)} ft',
      'Tape': tape(d * 12),
      'Area': '${fmt(a[0] * a[1])} ft²',
      'Perimeter': '${fmt(2 * (a[0] + a[1]))} ft'
    };
  }),
  Tool(
      'Concrete volume',
      'Masonry',
      'Rectangular slab with optional extra material.',
      const [length, width, Field('Thickness', 'in'), waste], (a) {
    final v = MathEngine.concreteYards(a[0], a[1], a[2]);
    final order = v * (1 + a[3] / 100);
    return {
      'Including extra': '${fmt(order)} yd³',
      'Net volume': '${fmt(v)} yd³',
      'Net metric': '${fmt(v * 0.764554857984)} m³'
    };
  }),
  Tool(
      'Board feet',
      'Carpentry',
      'Use nominal or actual dimensions consistently.',
      const [Field('Thickness', 'in'), Field('Width', 'in'), length, qty],
      (a) => {
            'Total':
                '${fmt(MathEngine.boardFeet(a[0], a[1], a[2] * 12) * a[3])} bd ft'
          }),
  Tool(
      'Even spacing',
      'Layout',
      'Equal center marks between two endpoints.',
      const [
        Field('Span', 'in'),
        Field('Interior marks', 'pcs', integer: true)
      ],
      (a) => {
            'Center spacing': '${fmt(a[0] / (a[1] + 1))} in',
            'Tape': tape(a[0] / (a[1] + 1)),
            'Intervals': fmt(a[1] + 1)
          }),
  Tool(
      'Stair layout',
      'Carpentry',
      'Uniform risers with the upper floor as the final landing. Geometry only. Check local requirements.',
      const [
        Field('Total rise', 'in'),
        Field('Maximum riser', 'in'),
        Field('Tread run', 'in')
      ], (a) {
    final n = checked(a[0] / a[1]).ceil();
    if (n < 2) {
      throw const FormatException('Enter a rise requiring at least two risers');
    }
    return {
      'Risers': '$n',
      'Exact rise per step': '${fmt(a[0] / n)} in',
      'Treads': '${n - 1}',
      'Total run': '${fmt((n - 1) * a[2])} in'
    };
  }),
  Tool(
      'Slope & pitch',
      'Layout',
      'Signed rise over horizontal run.',
      const [Field('Rise', 'in', signed: true), Field('Run', 'in')],
      (a) => {
            'Grade': '${fmt(MathEngine.slope(a[0], a[1]))}%',
            'Pitch': '${fmt(12 * a[0] / a[1])} in / ft',
            'Angle': '${fmt(math.atan(a[0] / a[1]) * 180 / math.pi)}°'
          }),
  Tool(
      'Cylinder volume',
      'Plumbing',
      'Full circular pipe or tank. Use the actual inside diameter.',
      const [Field('Inside diameter', 'in'), length],
      (a) => volume(MathEngine.cylinder(a[0], a[1] * 12))),
  Tool(
      'Pipe fall',
      'Plumbing',
      'Vertical drop from a horizontal run and specified pitch.',
      const [
        Field('Horizontal run', 'ft'),
        Field('Drop per foot', 'in/ft', zero: true)
      ],
      (a) => {'Drop': '${fmt(a[0] * a[1])} in', 'Tape': tape(a[0] * a[1])}),
  Tool(
      'Fillet weld volume',
      'Welding',
      'Ideal equal-leg triangular fillet. Excludes reinforcement and process loss.',
      const [Field('Leg size', 'in'), length, qty],
      (a) => {'Weld metal': '${fmt(a[0] * a[0] * 6 * a[1] * a[2])} in³'}),
  Tool('Ohm voltage', 'Electrical', 'DC • V = I × R', const [amps, resistance],
      (a) => {'Voltage': '${fmt(MathEngine.volts(a[0], a[1]))} V'}),
  Tool('Ohm current', 'Electrical', 'DC • I = V ÷ R', const [volts, resistance],
      (a) => {'Current': '${fmt(MathEngine.amps(a[0], a[1]))} A'}),
  Tool('Ohm resistance', 'Electrical', 'DC • R = V ÷ I', const [volts, amps],
      (a) => {'Resistance': '${fmt(MathEngine.ohms(a[0], a[1]))} Ω'}),
  Tool('Electrical power', 'Electrical', 'DC • P = V × I', const [volts, amps],
      (a) => {'Power': '${fmt(MathEngine.power(a[0], a[1]))} W'}),
  for (final three in [false, true])
    Tool(
        three ? 'Three-phase power' : 'Single-phase power',
        'Electrical',
        three
            ? 'Balanced AC. Use RMS line-to-line voltage and line current.'
            : 'AC. Use RMS voltage and current.',
        const [volts, amps, Field('Power factor', 'ratio', zero: true)], (a) {
      if (a[2] > 1) {
        throw const FormatException('Power factor must be between 0 and 1');
      }
      final va = a[0] * a[1] * (three ? math.sqrt(3) : 1);
      return {
        'Real power': '${fmt(va * a[2] / 1000)} kW',
        'Apparent power': '${fmt(va / 1000)} kVA'
      };
    }),
];
