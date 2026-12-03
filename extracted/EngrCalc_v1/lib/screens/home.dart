import 'package:flutter/material.dart';

import '../core/math_engine.dart';
import '../services/local_data.dart';

class Home extends StatelessWidget {
  const Home({super.key});
  @override
  Widget build(BuildContext context) => const CalcPage();
}

class CalcPage extends StatefulWidget {
  const CalcPage({super.key});
  @override
  State<CalcPage> createState() => _CalcPageState();
}

class _CalcPageState extends State<CalcPage> {
  static const cyan = Color(0xff35e4ff), navy = Color(0xff071322);
  static const units = ['ft', 'in', 'yd', 'm', 'cm', 'mm'];
  final values = ['', ''];
  final selectedUnits = ['ft', 'm'];
  final history = <String>[];
  int active = 0;
  String op = '+', outputUnit = 'ft';
  double? answer;
  String? error;
  bool fractional = false;
  bool get scalar => op.endsWith('number');
  bool get area => MathEngine.isAreaOperation(op);
  bool get ratio => MathEngine.isDimensionlessOperation(op);
  void invalidate() {
    answer = null;
    error = null;
  }

  void append(String s) => setState(() {
        values[active] += s;
        invalidate();
      });
  void backspace() => setState(() {
        final s = values[active];
        if (s.isNotEmpty) values[active] = s.substring(0, s.length - 1);
        invalidate();
      });
  void sign() => setState(() {
        final s = values[active];
        values[active] = s.startsWith('-') ? s.substring(1) : '-$s';
        invalidate();
      });
  double measurement(int i) {
    final s = values[i];
    final n = MathEngine.number(s);
    return s.contains("'") || s.contains('"')
        ? n
        : MathEngine.toInches(n, selectedUnits[i]);
  }

  String get result {
    if (error != null) return error!;
    if (answer == null) return '0';
    final n = answer!;
    if (ratio) return MathEngine.fmt(n, 6);
    final f = MathEngine.lengthToInches[outputUnit]!;
    if (area) return '${MathEngine.fmt(n / (f * f))} $outputUnit²';
    if (fractional) return MathEngine.feetInches(n);
    return '${MathEngine.fmt(n / f)} $outputUnit';
  }

  void calculate() => setState(() {
        try {
          final a = measurement(0);
          if (scalar && (values[1].contains("'") || values[1].contains('"'))) {
            throw const FormatException('Enter a unitless number');
          }
          final b = scalar ? MathEngine.number(values[1]) : measurement(1);
          final n = MathEngine.calculateMeasurement(a, b, op);
          if (!n.isFinite) throw const FormatException('Result out of range');
          outputUnit = selectedUnits[0];
          answer = n;
          error = null;
          history.insert(
            0,
            '${values[0]} ${selectedUnits[0]} $op ${values[1]} ${scalar ? '' : selectedUnits[1]} = $result',
          );
        } catch (e) {
          answer = null;
          error = e.toString().replaceFirst('FormatException: ', '');
        }
      });
  Future<void> chooseOperation(String symbol) async {
    String? choice = symbol;
    if (symbol == '×' || symbol == '÷') {
      choice = await showModalBottomSheet<String>(
        context: context,
        builder: (c) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                title: Text('$symbol number'),
                onTap: () => Navigator.pop(c, '$symbol number'),
              ),
              ListTile(
                title: Text('$symbol dimension'),
                onTap: () => Navigator.pop(c, '$symbol dimension'),
              ),
            ],
          ),
        ),
      );
    }
    final selected = choice;
    if (selected == null || !mounted) return;
    setState(() {
      op = selected;
      active = 1;
      invalidate();
    });
  }

  Future<void> fraction() async {
    String n = '', d = '';
    final digits = RegExp(r'^\d+$');
    bool validPart(String text, int minimum) =>
        digits.hasMatch(text) && (int.tryParse(text) ?? -1) >= minimum;
    final value = await showDialog<String>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, refresh) => AlertDialog(
          title: const Text('Create fraction'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Numerator'),
                onChanged: (v) => refresh(() => n = v),
              ),
              TextField(
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Denominator'),
                onChanged: (v) => refresh(() => d = v),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: validPart(n, 0) && validPart(d, 1)
                  ? () => Navigator.pop(c, '$n/$d')
                  : null,
              child: const Text('Insert'),
            ),
          ],
        ),
      ),
    );
    if (value != null && mounted) {
      setState(() {
        final s = values[active];
        final quoted = s.endsWith('"');
        final base = quoted ? s.substring(0, s.length - 1) : s;
        values[active] =
            '$base${base.isEmpty || base == '-' || base.endsWith(' ') ? '' : ' '}$value${quoted ? '"' : ''}';
        invalidate();
      });
    }
  }

  void page(String title, Widget child) => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => Scaffold(
            appBar: AppBar(title: Text(title)),
            body: child,
          ),
        ),
      );
  void info(String title, String body) => showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(title),
          content: Text(body),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('Close'),
            ),
          ],
        ),
      );
  Widget panel(Widget child, {bool glow = false, Color? accent}) => Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: navy,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: glow ? (accent ?? cyan) : const Color(0xff557398),
            width: glow ? 2.5 : 1.5,
          ),
          boxShadow: glow
              ? [
                  BoxShadow(
                    color: (accent ?? cyan).withValues(alpha: .55),
                    blurRadius: 12,
                  ),
                ]
              : [],
        ),
        child: child,
      );
  Widget input(int i) => Expanded(
        child: GestureDetector(
          key: ValueKey('operand-$i'),
          onTap: () => setState(() => active = i),
          child: panel(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(i == 0 ? Icons.straighten : Icons.swap_horiz,
                        size: 19),
                    const SizedBox(width: 5),
                    Text(
                      i == 1 && scalar ? 'Number' : 'Length',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 17,
                      ),
                    ),
                  ],
                ),
                SizedBox(
                  height: 58,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        values[i].isEmpty ? '0' : values[i],
                        style: const TextStyle(
                          fontSize: 42,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ),
                if (i != 1 || !scalar)
                  Wrap(
                    spacing: 3,
                    runSpacing: 4,
                    children: units
                        .map(
                          (u) => GestureDetector(
                            onTap: () => setState(() {
                              active = i;
                              selectedUnits[i] = u;
                              invalidate();
                            }),
                            child: Container(
                              key: ValueKey('unit-$i-$u'),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: selectedUnits[i] == u
                                    ? const Color(0xff155c89)
                                    : navy,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: selectedUnits[i] == u
                                      ? cyan
                                      : const Color(0xff557398),
                                ),
                              ),
                              child:
                                  Text(u, style: const TextStyle(fontSize: 12)),
                            ),
                          ),
                        )
                        .toList(),
                  ),
              ],
            ),
            glow: active == i,
          ),
        ),
      );
  Widget key(
    String label,
    VoidCallback tap, {
    bool orange = false,
    bool selected = false,
  }) =>
      Expanded(
        child: Padding(
          padding: const EdgeInsets.all(3),
          child: Material(
            color: orange
                ? const Color(0xffff8a00)
                : selected
                    ? const Color(0xff805022)
                    : const Color(0xff29394d),
            shape: StadiumBorder(
              side: BorderSide(
                color: orange || selected
                    ? const Color(0xffffbd39)
                    : const Color(0xff526b88),
              ),
            ),
            child: InkWell(
              customBorder: const StadiumBorder(),
              key: ValueKey('key-$label'),
              onTap: tap,
              child: Center(
                child: Text(
                  label,
                  style: const TextStyle(
                      fontSize: 25, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ),
        ),
      );
  Widget row(List<Widget> children) =>
      SizedBox(height: 53, child: Row(children: children));
  Widget tool(IconData icon, String label, VoidCallback tap) => Expanded(
        child: InkWell(
          onTap: tap,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 28),
              const SizedBox(height: 4),
              Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 11),
              ),
            ],
          ),
        ),
      );
  @override
  Widget build(BuildContext context) => Theme(
        data: ThemeData.dark(useMaterial3: true),
        child: Scaffold(
          backgroundColor: const Color(0xff030c18),
          body: SafeArea(
            child: Stack(
              children: [
                Positioned.fill(
                    child: CustomPaint(painter: _BlueprintPainter())),
                ListView(
                  padding: const EdgeInsets.all(10),
                  children: [
                    Row(
                      children: [
                        PopupMenuButton<String>(
                          icon: const Icon(Icons.menu, size: 30),
                          onSelected: (v) {
                            if (v == 'Clear') {
                              setState(() {
                                values[0] = '';
                                values[1] = '';
                                invalidate();
                                active = 0;
                              });
                            } else if (v == 'Convert') {
                              page('Convert', const ConvertPage());
                            } else if (v == 'Data') {
                              page('Reference data', const DataPage());
                            } else {
                              info('EngrCalc',
                                  'Offline engineering calculator.');
                            }
                          },
                          itemBuilder: (_) => [
                            'Clear',
                            'Convert',
                            'Data',
                            'About'
                          ]
                              .map((v) =>
                                  PopupMenuItem(value: v, child: Text(v)))
                              .toList(),
                        ),
                        Expanded(
                          child: Column(
                            children: [
                              Text.rich(
                                const TextSpan(
                                  children: [
                                    TextSpan(text: 'Engr'),
                                    TextSpan(
                                      text: 'Calc',
                                      style:
                                          TextStyle(color: Color(0xffffa000)),
                                    ),
                                  ],
                                ),
                                style: const TextStyle(
                                  fontSize: 34,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const Text(
                                'Build • Calculate • Convert',
                                style: TextStyle(fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.history, size: 30),
                          onPressed: () => info(
                            'History',
                            history.isEmpty
                                ? 'No calculations yet'
                                : history.join('\n\n'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [input(0), const SizedBox(width: 8), input(1)],
                    ),
                    const SizedBox(height: 10),
                    panel(
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.check_circle,
                                color: Colors.greenAccent,
                              ),
                              const SizedBox(width: 6),
                              const Text(
                                'Result',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const Spacer(),
                              TextButton(
                                onPressed: () =>
                                    setState(() => fractional = !fractional),
                                child:
                                    Text(fractional ? 'Fraction' : 'Decimal'),
                              ),
                            ],
                          ),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              result,
                              key: const ValueKey('calculation-result'),
                              style: TextStyle(
                                color: error != null
                                    ? Colors.redAccent
                                    : area
                                        ? Colors.greenAccent
                                        : cyan,
                                fontSize: 42,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const Divider(),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  answer != null && !area && !ratio
                                      ? MathEngine.feetInches(answer!)
                                      : area
                                          ? 'Area'
                                          : ratio
                                              ? 'Unitless ratio'
                                              : 'Feet & Inches',
                                  style: const TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              if (!ratio)
                                PopupMenuButton<String>(
                                  tooltip: 'Convert result',
                                  onSelected: (u) => setState(() {
                                    outputUnit = u;
                                    fractional = false;
                                  }),
                                  itemBuilder: (_) => units
                                      .map(
                                        (u) => PopupMenuItem(
                                          key: ValueKey('result-unit-$u'),
                                          value: u,
                                          child: Text(u),
                                        ),
                                      )
                                      .toList(),
                                  child: const Padding(
                                    padding: EdgeInsets.all(8),
                                    child: Text('⇄ Convert'),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                      glow: true,
                    ),
                    const SizedBox(height: 8),
                    row(
                      ['÷', '×', '−', '+']
                          .map(
                            (s) => key(
                              s,
                              () => chooseOperation(s),
                              selected: op.startsWith(s),
                            ),
                          )
                          .toList(),
                    ),
                    if (op.length > 1)
                      Center(
                        child: Text(op, style: const TextStyle(color: cyan)),
                      ),
                    Row(
                      children: [
                        Expanded(
                          flex: 4,
                          child: Column(
                            children: [
                              row([
                                key("′", () => append("' ")),
                                key('7', () => append('7')),
                                key('8', () => append('8')),
                                key('9', () => append('9')),
                              ]),
                              row([
                                key('a/b', fraction),
                                key('4', () => append('4')),
                                key('5', () => append('5')),
                                key('6', () => append('6')),
                              ]),
                              row([
                                key('±', sign),
                                key('1', () => append('1')),
                                key('2', () => append('2')),
                                key('3', () => append('3')),
                              ]),
                              row([
                                key('″', () => append('"')),
                                key('0', () => append('0')),
                                key('.', () => append('.')),
                                key('⌫', backspace),
                              ]),
                            ],
                          ),
                        ),
                        SizedBox(
                          width: 65,
                          height: 212,
                          child: Column(
                            children: [key('=', calculate, orange: true)],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    panel(
                      Row(
                        children: [
                          tool(Icons.functions, 'Fractions', fraction),
                          tool(
                            Icons.camera_alt_outlined,
                            'Tape Measure',
                            () => info(
                              'Tape Measure',
                              'Camera measurement is not implemented. Use a physical tape for accurate measurements.',
                            ),
                          ),
                          tool(
                            Icons.help_outline,
                            'Help',
                            () => info(
                              'Help',
                              'Select a length field, choose its unit and enter a value. Use a/b for fractions. Multiplication and division offer number or dimension modes.',
                            ),
                          ),
                          tool(
                            Icons.build_outlined,
                            'Tools',
                            () => page('Tools', const ToolsPage()),
                          ),
                        ],
                      ),
                      glow: true,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
}

class _BlueprintPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = const Color(0xff102945)
      ..strokeWidth = .6;
    for (double x = 0; x < size.width; x += 18) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    for (double y = 0; y < size.height; y += 18) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    final p = Paint()
      ..color = const Color(0xff145fa5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final x = size.width * .76;
    canvas.drawRect(Rect.fromLTWH(x, 20, 13, 145), p);
    final boom = Path()
      ..moveTo(x - 85, 64)
      ..lineTo(x + 6, 20)
      ..lineTo(x + 90, 64)
      ..close();
    canvas.drawPath(boom, p);
    for (double y = 25; y < 155; y += 13) {
      canvas.drawLine(Offset(x, y), Offset(x + 13, y + 13), p);
      canvas.drawLine(Offset(x + 13, y), Offset(x, y + 13), p);
    }
    canvas.drawLine(Offset(x - 60, 64), Offset(x - 60, 105), p);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class ConvertPage extends StatefulWidget {
  const ConvertPage({super.key});
  @override
  State<ConvertPage> createState() => _ConvertPageState();
}

class _ConvertPageState extends State<ConvertPage> {
  final value = TextEditingController(text: '1');
  String from = 'ft', to = 'in', output = '';
  static const units = ['in', 'ft', 'yd', 'mm', 'cm', 'm', 'km'];
  @override
  void dispose() {
    value.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Length conversion',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          TextField(
            controller: value,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Value'),
          ),
          DropdownButtonFormField<String>(
            initialValue: from,
            items: units
                .map((u) => DropdownMenuItem(value: u, child: Text(u)))
                .toList(),
            onChanged: (u) => setState(() => from = u!),
          ),
          DropdownButtonFormField<String>(
            initialValue: to,
            items: units
                .map((u) => DropdownMenuItem(value: u, child: Text(u)))
                .toList(),
            onChanged: (u) => setState(() => to = u!),
          ),
          FilledButton(
            onPressed: () {
              try {
                setState(
                  () => output =
                      '${MathEngine.fmt(MathEngine.length(MathEngine.number(value.text), from, to), 8)} $to',
                );
              } catch (e) {
                setState(() => output = e.toString());
              }
            },
            child: const Text('Convert'),
          ),
          SelectableText(output, style: const TextStyle(fontSize: 22)),
        ],
      );
}

class ToolsPage extends StatefulWidget {
  const ToolsPage({super.key});
  @override
  State<ToolsPage> createState() => _ToolsPageState();
}

class _ToolsPageState extends State<ToolsPage> {
  final a = TextEditingController(),
      b = TextEditingController(),
      c = TextEditingController();
  String tool = 'Concrete volume (yd³)', output = '';
  static const inputLabels = {
    'Concrete volume (yd³)': ['Length (ft)', 'Width (ft)', 'Thickness (in)'],
    'Board feet': ['Thickness (in)', 'Width (in)', 'Length (in)'],
    'Cylinder volume': ['Diameter (in)', 'Length (in)'],
    'Ohm voltage': ['Current (A)', 'Resistance (Ω)'],
    'Ohm current': ['Voltage (V)', 'Resistance (Ω)'],
    'Ohm resistance': ['Voltage (V)', 'Current (A)'],
    'Electrical power': ['Voltage (V)', 'Current (A)'],
    'Slope percent': ['Rise (in)', 'Run (in)'],
  };
  List<String> get labels => inputLabels[tool]!;
  static const tools = [
    'Concrete volume (yd³)',
    'Board feet',
    'Cylinder volume',
    'Ohm voltage',
    'Ohm current',
    'Ohm resistance',
    'Electrical power',
    'Slope percent',
  ];
  @override
  void dispose() {
    a.dispose();
    b.dispose();
    c.dispose();
    super.dispose();
  }

  void calculate() {
    try {
      final x = MathEngine.number(a.text), y = MathEngine.number(b.text);
      final z = labels.length == 3 ? MathEngine.number(c.text) : 0.0;
      final result = switch (tool) {
        'Concrete volume (yd³)' => MathEngine.concreteYards(x, y, z),
        'Board feet' => MathEngine.boardFeet(x, y, z),
        'Cylinder volume' => MathEngine.cylinder(x, y),
        'Ohm voltage' => MathEngine.volts(x, y),
        'Ohm current' => MathEngine.amps(x, y),
        'Ohm resistance' => MathEngine.ohms(x, y),
        'Electrical power' => MathEngine.power(x, y),
        'Slope percent' => MathEngine.slope(x, y),
        _ => 0.0,
      };
      setState(
        () => output = MathEngine.fmt(result) +
            (tool == 'Concrete volume (yd³)'
                ? ' yd³'
                : tool == 'Board feet'
                    ? ' bd ft'
                    : tool == 'Slope percent'
                        ? '%'
                        : ''),
      );
    } catch (e) {
      setState(() => output = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Engineering tools',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          DropdownButtonFormField<String>(
            initialValue: tool,
            isExpanded: true,
            items: tools
                .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                .toList(),
            onChanged: (t) => setState(() {
              tool = t!;
              a.clear();
              b.clear();
              c.clear();
              output = '';
            }),
          ),
          TextField(
            controller: a,
            decoration: InputDecoration(labelText: labels[0]),
          ),
          TextField(
            controller: b,
            decoration: InputDecoration(labelText: labels[1]),
          ),
          if (labels.length == 3)
            TextField(
              controller: c,
              decoration: InputDecoration(labelText: labels[2]),
            ),
          FilledButton(onPressed: calculate, child: const Text('Calculate')),
          SelectableText(output, style: const TextStyle(fontSize: 22)),
          const Text(
            'Confirm units and assumptions. Do not use as a substitute for code-compliant engineering review.',
          ),
        ],
      );
}

class DataPage extends StatefulWidget {
  const DataPage({super.key});
  @override
  State<DataPage> createState() => _DataPageState();
}

class _DataPageState extends State<DataPage> {
  String status = 'Local reference databases are bundled with the app.';
  dynamic data;
  Future<void> load() async {
    try {
      final loaded = await LocalData.materials();
      setState(() {
        data = loaded;
        status = 'Material data loaded.';
      });
    } catch (e) {
      setState(() => status = 'Could not load material data: $e');
    }
  }

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Offline reference library',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          Text(status),
          FilledButton(
            onPressed: load,
            child: const Text('Load material weight data'),
          ),
          if (data != null) SelectableText(data.toString()),
          const Text(
            'Steel shape table search and filtering are not integrated yet.',
          ),
        ],
      );
}
