part of 'field_tools.dart';

class MixedCuts extends StatefulWidget {
  final Draft? draft;
  const MixedCuts({super.key, this.draft});
  @override
  State<MixedCuts> createState() => _MixedState();
}

class _MixedState extends State<MixedCuts> {
  late String stock = widget.draft?['stock'] ?? '96',
      kerf = widget.draft?['kerf'] ?? '1/8';
  late String unit = widget.draft?['unit'] ?? 'in';
  late final rows = [
    for (final r in widget.draft?['cuts'] ??
        [
          ['', '1'],
          ['', '1']
        ])
      List<String>.from(r)
  ];
  @override
  Widget build(BuildContext context) {
    List<Stick> boards = [];
    String? message;
    double size = 0;
    if (rows.every((r) => r.every((v) => v.trim().isNotEmpty)) &&
        stock.isNotEmpty &&
        kerf.isNotEmpty) {
      try {
        size = readNumber(stock, unit);
        boards = pack(size, readNumber(kerf, unit), [
          for (final row in rows)
            (readNumber(row[0], unit), qty.parse(row[1], 'pcs').toInt())
        ]);
      } on FormatException catch (e) {
        message = e.message;
      }
    }
    final plan = <String>[];
    for (final (index, b) in boards.indexed) {
      final counts = <double, int>{};
      for (final p in b.parts) {
        counts[p] = (counts[p] ?? 0) + 1;
      }
      final pieces =
          counts.entries.map((e) => '${e.value} × ${fmt(e.key)}').join(' + ');
      plan.add(
          'Stock ${index + 1} ($unit): $pieces • ${fmt(b.remaining)} left');
    }
    Widget input(String value, String label, ValueChanged<String> set) =>
        captionedInput(
            context,
            label,
            TextFormField(
                initialValue: value,
                onChanged: (s) => setState(() => set(s)),
                decoration:
                    const InputDecoration(border: OutlineInputBorder())));
    return ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: boards.length + 1,
        itemBuilder: (context, i) {
          if (i > 0) {
            return Card(
                child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(plan[i - 1]),
                          const SizedBox(height: 8),
                          CustomPaint(
                              size: const Size(double.infinity, 24),
                              painter: CutPainter(boards[i - 1], size))
                        ])));
          }
          return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                    'Best-fit plan for matching stock. Blue segments are cuts. Gray shows spare stock and blade loss. Other layouts may use fewer boards.'),
                const SizedBox(height: 14),
                picker(
                    'All dimensions',
                    unit,
                    ['in', 'mm', 'cm', 'ft', 'm'],
                    (v) => setState(() {
                          String change(String s) {
                            try {
                              return fmt(convert(
                                  'Length', readNumber(s, unit), unit, v));
                            } on FormatException {
                              return s;
                            }
                          }

                          stock = change(stock);
                          kerf = change(kerf);
                          for (final r in rows) {
                            r[0] = change(r[0]);
                          }
                          unit = v;
                        })),
                const SizedBox(height: 12),
                Row(
                    key: ValueKey(unit),
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                          child:
                              input(stock, 'Stock length', (s) => stock = s)),
                      const SizedBox(width: 8),
                      Expanded(
                          child: input(kerf, 'Blade kerf', (s) => kerf = s))
                    ]),
                for (final r in rows)
                  Padding(
                      key: ValueKey((unit, r)),
                      padding: const EdgeInsets.only(top: 12),
                      child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                                flex: 2,
                                child: input(
                                    r[0], 'Length ($unit)', (s) => r[0] = s)),
                            const SizedBox(width: 8),
                            Expanded(
                                child: input(r[1], 'Qty', (s) => r[1] = s)),
                            IconButton(
                                tooltip: 'Remove cut',
                                onPressed: rows.length == 1
                                    ? null
                                    : () => setState(() => rows.remove(r)),
                                icon: const Icon(Icons.remove_circle_outline))
                          ])),
                TextButton.icon(
                    onPressed: rows.length >= 100
                        ? null
                        : () => setState(() => rows.add(['', '1'])),
                    icon: const Icon(Icons.add),
                    label: const Text('Add cut')),
                if (message != null)
                  Text(message,
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.error)),
                if (boards.isNotEmpty)
                  Output({
                    'Stock needed': '${boards.length} pcs',
                    'Length per stock': '$stock $unit',
                    'Combined offcuts':
                        '${fmt(boards.fold<double>(0, (sum, b) => sum + b.remaining))} $unit'
                  }, {
                    'mixed': true,
                    'title': 'Mixed cuts',
                    'stock': stock,
                    'unit': unit,
                    'kerf': kerf,
                    'cuts': rows,
                    'inputs': 'Stock $stock $unit • Kerf $kerf $unit',
                    'plan': plan
                  }, widget.draft?['project'])
              ]);
        });
  }
}

class CutPainter extends CustomPainter {
  final Stick board;
  final double size;
  CutPainter(this.board, this.size);
  @override
  void paint(Canvas canvas, Size s) {
    final paint = Paint()..color = const Color(0xffd7dfe6);
    canvas.drawRect(Offset.zero & s, paint);
    final width =
        (size - board.remaining - board.parts.reduce((a, b) => a + b));
    // Allocate blade spaces between pieces, leaving the actual offcut at right.
    final gaps =
        board.remaining == 0 ? board.parts.length - 1 : board.parts.length;
    final gap = gaps > 0 ? math.max(0, width / gaps) : 0;
    double x = 0;
    for (final (i, p) in board.parts.indexed) {
      paint.color =
          i.isEven ? const Color(0xff1c527f) : const Color(0xff4597b5);
      canvas.drawRect(
          Rect.fromLTWH(x * s.width / size, 0, p * s.width / size, s.height),
          paint);
      x += p + gap;
    }
  }

  @override
  bool shouldRepaint(CutPainter old) => true;
}

class Drawing extends StatefulWidget {
  final String name;
  final List<double> a;
  const Drawing(this.name, this.a, {super.key});
  @override
  State<Drawing> createState() => _DrawingState();
}

class _DrawingState extends State<Drawing> {
  double angle = .75;
  @override
  Widget build(BuildContext context) {
    final stair = widget.name == 'Stair layout';
    return Column(children: [
      const SizedBox(height: 12),
      CustomPaint(
          size: Size(double.infinity, stair ? 205 : 160),
          painter: PlanPainter(widget.name, widget.a, angle)),
      if (stair)
        Row(children: [
          const Text('Side'),
          Expanded(
              child: Slider(
                  value: angle, onChanged: (v) => setState(() => angle = v))),
          const Text('3D')
        ]),
      Text(stair
          ? 'Schematic • illustrative width'
          : 'Schematic • dimensions in results')
    ]);
  }
}

class PlanPainter extends CustomPainter {
  final String name;
  final List<double> a;
  final double angle;
  PlanPainter(this.name, this.a, this.angle);
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()
      ..color = const Color(0xff215479)
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    c.drawRRect(
        RRect.fromRectAndRadius(Offset.zero & s, const Radius.circular(12)),
        Paint()..color = const Color(0xffe6f1f6));
    final w = s.width - 40, h = s.height - 32;
    c.translate(20, s.height - 16);
    void line(double x, double y, double x2, double y2) =>
        c.drawLine(Offset(x, -y), Offset(x2, -y2), p);
    if (name == 'Stair layout') {
      final n = (a[0] / a[1]).ceil();
      if (n > 300) {
        final label = TextPainter(
            text: const TextSpan(
                text: 'Diagram limited to 300 risers',
                style: TextStyle(color: Color(0xff123957))),
            textDirection: TextDirection.ltr)
          ..layout(maxWidth: w);
        label.paint(c, Offset(0, -h / 2));
        return;
      }
      final dx = (n - 1) * a[2];
      // Project the tread width away from the climb to keep all faces visible.
      final depth = Offset(-math.min(w * .28, 72.0) * angle, -32 * angle);
      final scale = math.min((w + depth.dx) / dx, (h + depth.dy) / a[0]);
      c.translate(
          (w - dx * scale - depth.dx) / 2, -(h - a[0] * scale + depth.dy) / 2);
      p.strokeWidth = 1.15;
      for (int j = n - 1; j >= 0; j--) {
        final start = Offset(j * a[2] * scale, -j * a[0] / n * scale);
        final end = start.translate(0, -a[0] / n * scale);
        for (final (from, to, fill) in [
          (start, end, 0xff699eb9),
          if (j < n - 1) (end, end.translate(a[2] * scale, 0), 0xffb7d8e3)
        ]) {
          final path = Path()
            ..addPolygon([from, to, to + depth, from + depth], true);
          c.drawPath(path, Paint()..color = Color(fill));
          c.drawPath(path, p);
        }
      }
    } else if (name == 'Tile layout') {
      final scale = math.min(w / a[0], h / a[1]);
      final x = a[0] * scale, y = a[1] * scale;
      c.translate((w - x) / 2, -(h - y) / 2);
      c.drawRect(Rect.fromLTWH(0, -y, x, y), p);
      for (final horizontal in [true, false]) {
        final extent = horizontal ? y : x;
        final step = ((horizontal ? a[3] : a[2]) + a[4]) * scale / 12;
        final n = whole((extent + scale * a[4] / 12) / step);
        if (n > 150) continue;
        for (int i = 1; i < n; i++) {
          final pos = extent / 2 + (i - n / 2) * step;
          if (horizontal) {
            line(0, pos, x, pos);
          } else {
            line(pos, 0, pos, y);
          }
        }
      }
    } else if (name == 'Weld consumables' || name == 'Fillet weld volume') {
      final x = w / 2 - 50;
      c.drawRect(Rect.fromLTWH(x - 18, -h, 18, h), p);
      c.drawRect(Rect.fromLTWH(x - 18, 0, 170, 12), p);
      final path = Path()
        ..addPolygon([Offset(x, 0), Offset(x, -70), Offset(x + 70, 0)], true);
      c.drawPath(path, Paint()..color = const Color(0xffe79d43));
      c.drawPath(path, p);
    } else {
      final beam = name == 'Simple beam' || name.startsWith('Beam •');
      if (beam) {
        line(0, 22, w, 22);
        for (final x in [0.0, w]) {
          line(x - 10, 0, x, 22);
          line(x, 22, x + 10, 0);
        }
        void arrow(double x, double top) {
          line(x, top, x, 28);
          line(x - 5, 36, x, 28);
          line(x + 5, 36, x, 28);
        }

        if (a[1] > 0) {
          line(0, 85, w, 85);
          for (int i = 0; i <= 8; i++) {
            arrow(w * i / 8, 85);
          }
        }
        p.color = Colors.deepOrange;
        if (a[2] > 0) arrow(w / 2, h);
      } else if (name == 'Pipe offset') {
        final rad = a[1] * math.pi / 180;
        final scale = math.min(h / math.sin(rad), w * .6 / math.cos(rad));
        final x = scale * math.cos(rad), y = scale * math.sin(rad);
        line(0, 0, w * .2, 0);
        line(w * .2, 0, w * .2 + x, y);
        line(w * .2 + x, y, w, y);
      } else {
        final k = math.min(w / 12, h / a[1]);
        line(0, 0, 12 * k, 0);
        line(12 * k, 0, 12 * k, a[1] * k);
        line(0, 0, 12 * k, a[1] * k);
      }
    }
  }

  @override
  bool shouldRepaint(PlanPainter old) => true;
}
