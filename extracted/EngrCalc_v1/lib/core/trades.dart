import 'dart:math' as math;
import 'field_math.dart';

int whole(double v) {
  checked(v);
  if (v > 1e9) throw const FormatException('Quantity too large');
  return (v - v.round()).abs() < 1e-9 && v >= 1 ? v.round() : v.ceil();
}

const height = Field('Height', 'ft');
const openings = Field('Openings', 'ft²', initial: '0', zero: true);
const cover = Field('Coverage per pack', 'ft²');
const wall = [length, height, openings];
double net(List<double> a) {
  final area = a[0] * a[1] - a[2];
  if (area <= 0) {
    throw const FormatException('Openings must be smaller than the wall');
  }
  return area;
}

double extra(double a, double pct) => a * (1 + pct / 100);
String measure(double x, String unit) => '${fmt(x)} $unit';
const span = Field('Span', 'ft');
const modulus = Field('Elastic modulus', 'ksi', initial: '29000');
const inertia = Field('Moment of inertia', 'in⁴');
const section = Field('Section modulus', 'in³');
const axisNote =
    'Simple supports, linear elastic bending about x. Include self-weight in the uniform load. No capacity or stability check.';
Results beam(List<double> a) {
  final [feet, w, p, e, i, s] = a;
  final l = feet * 12;
  final moment = w * feet * feet / 8 + p * feet / 4;
  final delta = (5 * w / 12 * math.pow(l, 4) / 384 + p * math.pow(l, 3) / 48) /
      (e * 1000 * i);
  return {
    'Reaction per support': measure((w * feet + p) / 2, 'lbf'),
    'Peak moment': measure(moment, 'ft·lbf'),
    'Midspan deflection': measure(delta, 'in'),
    'Elastic bending stress': measure(moment * 12 / s / 1000, 'ksi')
  };
}

const loads = [
  span,
  Field('Uniform load', 'lbf/ft', zero: true, initial: '0'),
  Field('Center load', 'lbf', zero: true, initial: '0'),
  modulus
];
Tool beamTool(Map<String, dynamic> profile) => Tool(
    'Beam • ${profile["label"]}',
    'Structural',
    '$axisNote\nIx = ${profile["AM"]} in⁴ • Sx = ${profile["AO"]} in³ • ${profile["E"]} lb/ft',
    loads,
    (a) =>
        beam([...a, double.parse(profile['AM']), double.parse(profile['AO'])]));

final trades = [
  Tool(
      'Common rafter',
      'Carpentry',
      'Horizontal run from ridge face to wall. Tail overhang measured horizontally. No birdsmouth allowance.',
      const [
        Field('Run', 'ft'),
        Field('Rise per 12 in', 'in'),
        Field('Overhang', 'in', zero: true, initial: '0'),
        qty
      ], (a) {
    final x = (12 * a[0] + a[2]) * math.sqrt(1 + math.pow(a[1] / 12, 2));
    return {
      'Rafter length': measure(x, 'in'),
      'Tape': tape(x),
      'Roof angle': measure(math.atan(a[1] / 12) * 180 / math.pi, '°'),
      'Total length': measure(x * a[3] / 12, 'ft')
    };
  }),
  Tool(
      'Tile layout',
      'Remodeling',
      'Straight grid, centered full tile pattern with equal edge cuts. No offcut reuse. Enter clear dimensions after perimeter gaps.',
      const [
        length,
        width,
        Field('Tile length', 'in'),
        Field('Tile width', 'in'),
        Field('Joint', 'in', initial: '1/8', zero: true),
        waste
      ], (a) {
    final [l, w, x, y, g, pct] = a;
    final cols = whole((l * 12 + g) / (x + g)),
        rows = whole((w * 12 + g) / (y + g));
    double edge(double d, double t, int n) =>
        n == 1 ? d * 12 : (d * 12 - (n - 2) * t - (n - 1) * g) / 2;
    return {
      'Tiles to buy': measure(
          whole(extra((cols * rows).toDouble(), pct)).toDouble(), 'tiles'),
      'Grid': '$cols × $rows',
      'End tile length': measure(edge(l, x, cols), 'in'),
      'Side tile width': measure(edge(w, y, rows), 'in'),
      'Floor': measure(l * w, 'ft²')
    };
  }),
  Tool(
      'Flooring',
      'Remodeling',
      'Use the coverage printed on one carton.',
      const [length, width, cover, waste],
      (a) => {
            'Cartons': '${whole(extra(a[0] * a[1], a[3]) / a[2])} cartons',
            'Area with extra': measure(extra(a[0] * a[1], a[3]), 'ft²')
          }),
  Tool('Paint', 'Remodeling',
      'One wall, less openings. Use the product coverage per coat.', const [
    ...wall,
    Field('Coats', 'coats', integer: true, initial: '2'),
    Field('Coverage per gallon', 'ft²'),
    waste
  ], (a) {
    final gallons = extra(net(a) * a[3] / a[4], a[5]);
    return {
      'Whole gallons': '${whole(gallons)} US gal',
      'Liquid required': measure(gallons, 'US gal'),
      'Net wall': measure(net(a), 'ft²')
    };
  }),
  Tool(
      'Drywall',
      'Remodeling',
      'Area estimate for one face, assuming usable offcuts.',
      const [
        ...wall,
        Field('Sheet width', 'ft', initial: '4'),
        Field('Sheet length', 'ft', initial: '8'),
        waste
      ],
      (a) => {
            'Sheets': '${whole(extra(net(a), a[5]) / (a[3] * a[4]))} sheets',
            'Net wall': measure(net(a), 'ft²')
          }),
  Tool(
      'Block & mortar',
      'Masonry',
      'Use nominal module dimensions including joints. Enter the manufacturer’s block yield per bag.',
      const [
        ...wall,
        Field('Module length', 'in', initial: '16'),
        Field('Module height', 'in', initial: '8'),
        Field('Blocks per mortar bag', 'blocks'),
        waste
      ], (a) {
    final n = net(a) * 144 / (a[3] * a[4]);
    return {
      'Blocks': '${whole(extra(n, a[6]))} blocks',
      'Mortar': '${whole(extra(n / a[5], a[6]))} bags',
      'Net wall': measure(net(a), 'ft²')
    };
  }),
  Tool(
      'Rebar grid',
      'Masonry',
      'Single mat, continuous bars. Enter the planned inset to outer bar centerlines on each side. No splice, bend or lap allowances.',
      const [
        length,
        width,
        Field('Max spacing', 'in'),
        Field('Inset', 'in', zero: true)
      ], (a) {
    final l = a[0] * 12 - 2 * a[3], w = a[1] * 12 - 2 * a[3];
    if (l <= 0 || w <= 0) throw const FormatException('Inset leaves no grid');
    final m = whole(w / a[2]) + 1, n = whole(l / a[2]) + 1;
    return {
      'Total bar': measure((m * l + n * w) / 12, 'ft'),
      'Lengthwise': '$m × ${fmt(l)} in',
      'Crosswise': '$n × ${fmt(w)} in'
    };
  }),
  Tool(
      'Pipe offset',
      'Plumbing',
      'Two equal bends. Takeoff is center to pipe end for each fitting. Confirm manufacturer dimensions.',
      const [
        Field('Offset', 'in'),
        Field('Bend angle', '°', initial: '45'),
        Field('Takeoff per fitting', 'in', zero: true)
      ], (a) {
    if (a[1] >= 90) throw const FormatException('Angle must be under 90°');
    final r = a[1] * math.pi / 180,
        travel = a[0] / math.sin(r),
        cut = travel - 2 * a[2];
    if (cut <= 0) {
      throw const FormatException('Takeoffs exceed available travel');
    }
    return {
      'Pipe cut': measure(cut, 'in'),
      'Tape': tape(cut),
      'Center travel': measure(travel, 'in'),
      'Advance': measure(a[0] / math.tan(r), 'in')
    };
  }),
  Tool(
      'Pipe bore',
      'Plumbing',
      'Full flow at a specified velocity limit. Compare with actual inside diameter. Excludes pressure loss and code sizing.',
      const [Field('Flow', 'US gpm'), Field('Velocity limit', 'ft/s')],
      (a) => {
            'Minimum inside diameter': measure(
                math.sqrt(4 * a[0] * 231 / (60 * 12 * a[1] * math.pi)), 'in')
          }),
  for (final three in [false, true])
    Tool(
        three ? 'Three-phase voltage drop' : 'Two-wire voltage drop',
        'Electrical',
        '${three ? "Balanced line-to-line AC" : "DC or single-phase AC"}. Resistive estimate at unity power factor. Use conductor resistance at operating temperature. No ampacity check.',
        const [
          volts,
          amps,
          Field('One-way distance', 'ft'),
          Field('Resistance', 'Ω/1000 ft')
        ], (a) {
      final drop = (three ? math.sqrt(3) : 2) * a[1] * a[2] * a[3] / 1000;
      if (drop >= a[0]) {
        throw const FormatException(
            'Drop reaches supply voltage. Check assumptions.');
      }
      return {
        'Voltage drop': measure(drop, 'V'),
        'Percent': measure(100 * drop / a[0], '%'),
        'At load': measure(a[0] - drop, 'V')
      };
    }),
  Tool(
      'Conduit fill',
      'Electrical',
      'One conductor size. Use actual insulated area and raceway internal area. Enter the applicable fill limit. No compliance check.',
      const [
        Field('Raceway area', 'in²'),
        Field('Area per wire', 'in²'),
        qty,
        Field('Fill limit', '%')
      ], (a) {
    if (a[3] > 100) throw const FormatException('Limit cannot exceed 100%');
    return {
      'Actual fill': measure(100 * a[1] * a[2] / a[0], '%'),
      'Count at entered limit': '${(a[0] * a[3] / 100 / a[1]).floor()} wires'
    };
  }),
  for (final commercial in [false, true])
    Tool(
        commercial ? 'Commercial load' : 'Home load',
        'Electrical',
        '${commercial ? "Balanced three-phase, line-to-line" : "Single-phase at supply voltage"}. Enter apparent power totals by group. Arithmetic estimate only. No demand factors, circuit sizing or code checks.',
        [
          Field('Supply', 'V', initial: commercial ? '480' : '240'),
          for (final group in ['Lighting', 'Outlets', 'Equipment', 'HVAC'])
            Field(group, 'VA', zero: true, initial: '0')
        ], (a) {
      final sum = a.skip(1).reduce((x, y) => x + y);
      return {
        'Connected load': measure(sum / 1000, 'kVA'),
        'Equivalent line current':
            measure(sum / (a.first * (commercial ? math.sqrt(3) : 1)), 'A')
      };
    }),
  Tool(
      'Weld consumables',
      'Welding',
      'Equal-leg triangular fillet. Enter metal density and process deposition efficiency. Adjust extra for profile and losses.',
      const [
        Field('Leg size', 'in'),
        length,
        qty,
        Field('Density', 'lb/in³', initial: '0.283'),
        Field('Efficiency', '%'),
        Field('Price per lb', 'USD', zero: true, initial: '0'),
        waste
      ], (a) {
    if (a[4] > 100) {
      throw const FormatException('Efficiency cannot exceed 100%');
    }
    final deposited = 6 * a[0] * a[0] * a[1] * a[2] * a[3],
        buy = extra(deposited * 100 / a[4], a[6]);
    return {
      'Filler to buy': measure(buy, 'lb'),
      'Deposited': measure(deposited, 'lb'),
      'Filler cost': measure(buy * a[5], 'USD')
    };
  }),
  const Tool('Simple beam', 'Structural', axisNote,
      [...loads, inertia, section], beam),
];
final allTools = [...tools, ...trades];

class Stick {
  final List<double> parts = [];
  double remaining;
  Stick(this.remaining);
  bool fits(double piece, double kerf) =>
      (remaining - piece).abs() < 1e-8 || remaining >= piece + kerf - 1e-8;
  void add(double piece, double kerf) {
    parts.add(piece);
    remaining = math.max(0, remaining - piece - kerf);
  }
}

// Best-fit decreasing. Deterministic feasible layout, no optimality guarantee.
List<Stick> pack(double stock, double kerf, List<(double, int)> requests) {
  if (!stock.isFinite ||
      stock <= 0 ||
      !kerf.isFinite ||
      kerf < 0 ||
      requests.isEmpty) {
    throw const FormatException('Check stock and blade width');
  }
  final parts = <double>[];
  for (final (length, count) in requests) {
    if (length <= 0 ||
        !length.isFinite ||
        count < 1 ||
        !Stick(stock).fits(length, kerf)) {
      throw const FormatException('Check cuts and blade clearance');
    }
    if (parts.length + count > 2000) {
      throw const FormatException('Limit each plan to 2,000 cuts');
    }
    parts.addAll(List.filled(count, length));
  }
  parts.sort((a, b) => b.compareTo(a));
  final boards = <Stick>[];
  for (final p in parts) {
    Stick? best;
    for (final board in boards) {
      if (board.fits(p, kerf) &&
          (best == null || board.remaining < best.remaining)) {
        best = board;
      }
    }
    if (best == null) {
      best = Stick(stock);
      boards.add(best);
    }
    best.add(p, kerf);
  }
  return boards;
}
