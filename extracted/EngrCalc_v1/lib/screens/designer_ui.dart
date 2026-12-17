part of 'field_tools.dart';

class DesignerPage extends StatefulWidget {
  final String? project;
  final Draft? existing;
  const DesignerPage({super.key, this.project, this.existing});
  @override
  State<DesignerPage> createState() => _DesignerState();
}

class _DesignerState extends State<DesignerPage> {
  late Draft data = widget.existing == null
      ? newRoom()
      : jsonDecode(jsonEncode(widget.existing!['design'])) as Draft;
  @override
  void initState() {
    super.initState();
    data.putIfAbsent('wallJoint', () => '1/8');
    data.putIfAbsent('wallRotate', () => false);
    data.putIfAbsent('edgeGap', () => '0');
  }

  late String project = widget.project ?? '';
  String face = 'Floor';
  int step = 0;
  bool saving = false;
  final scroll = ScrollController();
  List get holes => data['openings'];
  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  void go(int n) {
    FocusScope.of(context).unfocus();
    setState(() => step = n);
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  Widget title(String text) => Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 10),
      child: Text(text,
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(fontWeight: FontWeight.w700)));
  Widget input(String key, String label,
      {Draft? source, String? suffix, int limit = 22}) {
    final m = source ?? data;
    return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: captionedInput(
            context,
            suffix == null ? label : '$label ($suffix)',
            TextFormField(
                key: ValueKey((m, key)),
                initialValue: m[key] ?? '',
                maxLength: limit,
                inputFormatters: key.endsWith('Price')
                    ? [
                        TextInputFormatter.withFunction((old, next) =>
                            RegExp(r'^\d{0,8}(\.\d{0,2})?$').hasMatch(next.text)
                                ? next
                                : old)
                      ]
                    : null,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                    counterText: '', border: const OutlineInputBorder()),
                onChanged: (v) => setState(() => m[key] =
                    key.endsWith('Price') && v.startsWith('.')
                        ? '0$v'
                        : v.trim()))));
  }

  Widget pair(Widget first, Widget second) =>
      LayoutBuilder(builder: (context, constraints) {
        final inline =
            constraints.maxWidth >= MediaQuery.textScalerOf(context).scale(285);
        return Flex(
          direction: inline ? Axis.horizontal : Axis.vertical,
          crossAxisAlignment:
              inline ? CrossAxisAlignment.start : CrossAxisAlignment.stretch,
          children: [
            Flexible(flex: inline ? 1 : 0, child: first),
            const SizedBox(width: 10, height: 4),
            Flexible(flex: inline ? 1 : 0, child: second),
          ],
        );
      });
  Widget toggle(String key, String label) => SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(label),
      value: data[key],
      onChanged: (v) => setState(() => data[key] = v));
  void unitsChanged(String next) {
    final previous = data['unit'];
    final changes = <void Function()>[];
    try {
      void queue(Draft d, String k) {
        final s = d[k] as String;
        if (s.trim().isEmpty) return;
        final value =
            fmt(convert('Length', readNumber(s, previous), previous, next));
        changes.add(() => d[k] = value);
      }

      for (final k in [
        'length',
        'width',
        'height',
        'tileHeight',
        'curbHeight',
        'curbDepth',
        'glassWidth',
        'glassHeight'
      ]) {
        queue(data, k);
      }
      for (final r in holes) {
        for (final k in ['width', 'height', 'sill', 'offset']) {
          queue(r, k);
        }
      }
      setState(() {
        for (final f in changes) {
          f();
        }
        data['unit'] = next;
      });
    } on FormatException {
      notify(context, 'Finish entering measurements before changing units.');
    }
  }

  Widget entry(Draft r) => Card(
      key: ObjectKey(r),
      child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(children: [
            Row(children: [
              Expanded(
                  flex: 3,
                  child: picker(
                      'Opening',
                      r['type'],
                      ['Door', 'Window', 'Niche', 'Drain', 'Fixture'],
                      (v) => setState(() {
                            r['type'] = v;
                            if (v == 'Drain') {
                              r['wall'] = 'Floor';
                            } else if (r['wall'] == 'Floor') {
                              r['wall'] = 'A';
                            }
                            if (v == 'Door') r['sill'] = '0';
                          }))),
              const SizedBox(width: 8),
              Expanded(
                  flex: 2,
                  child: r['type'] == 'Drain'
                      ? const Text('Floor')
                      : picker('Wall', r['wall'], walls,
                          (v) => setState(() => r['wall'] = v))),
              IconButton(
                  tooltip: 'Remove opening',
                  onPressed: () => setState(() => holes.remove(r)),
                  icon: const Icon(Icons.close))
            ]),
            pair(input('width', 'Width', source: r),
                input('height', 'Height', source: r)),
            pair(
                input('offset',
                    r['type'] == 'Drain' ? 'From left' : 'Start offset',
                    source: r),
                r['type'] != 'Door'
                    ? input('sill',
                        r['type'] == 'Drain' ? 'From front' : 'From floor',
                        source: r)
                    : const Text('  From floor'))
          ])));
  Widget room() {
    final unit = data['unit'] as String;
    return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        key: ValueKey((data, unit)),
        children: [
          if (widget.project == null)
            TextFormField(
                initialValue: project,
                maxLength: 80,
                decoration: const InputDecoration(
                    labelText: 'Project name',
                    counterText: '',
                    border: OutlineInputBorder()),
                onChanged: (v) => setState(() => project = v.trim())),
          if (widget.existing == null)
            TextButton.icon(
                onPressed: () => setState(() {
                      data = newRoom(example: data['example'] != true);
                      face = 'Floor';
                    }),
                icon: const Icon(Icons.bathtub_outlined),
                label: Text(data['example'] == true
                    ? 'Clear sample and start fresh'
                    : 'Try a 60 × 36 in sample shower')),
          if (widget.existing == null &&
              holes.isEmpty &&
              (data['length'] == '' || data['example'] == true))
            OutlinedButton.icon(
                icon: const Icon(Icons.view_in_ar),
                label: const Text('Try 3D shower'),
                onPressed: () {
                  data = demoShower();
                  face = 'Floor';
                  go(2);
                  openStudio(RoomPlan(data));
                }),
          input('name', 'Room or area name', limit: 60),
          const SizedBox(height: 6),
          picker('Room & opening units', unit, ['in', 'ft', 'mm', 'cm', 'm'],
              unitsChanged),
          pair(input('length', 'Length A / C', suffix: unit),
              input('width', 'Width B / D', suffix: unit)),
          input('height', 'Wall height', suffix: unit),
          const Text(
              'Enter inside dimensions. Tape marks such as 5′ 3 1/2″ override the selected unit. Model separate zones without counting a floor twice.'),
          SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Open front • side C'),
              subtitle: const Text(
                  'Exclude this side from wall tile and paint for a three-sided shower.'),
              value: data['openFront'],
              onChanged: (v) => setState(() {
                    data['openFront'] = v;
                    if (v) {
                      data['walls'].remove('C');
                    }
                    face = 'Floor';
                  })),
          if (data['openFront'] == true) ...[
            ExpansionTile(title: const Text('Curb & glass preview'), children: [
              const Text(
                  'Optional, in room units. The curb sits outside the measured floor. Glass starts on the left. Add these materials separately.'),
              pair(input('curbDepth', 'Curb depth'),
                  input('curbHeight', 'Curb height')),
              pair(input('glassWidth', 'Panel width'),
                  input('glassHeight', 'Panel height'))
            ])
          ],
          title('Openings & drains'),
          const Text(
              'Measure clockwise from the start of each wall. A starts at top left, B at top right, C at bottom right, D at bottom left.'),
          for (final r in holes) entry(r),
          OutlinedButton.icon(
              onPressed: () => setState(() => holes.add(<String, dynamic>{
                    'type': 'Door',
                    'wall': 'A',
                    'width': '',
                    'height': '',
                    'offset': '0',
                    'sill': '0'
                  })),
              icon: const Icon(Icons.add),
              label: const Text('Add opening')),
          const Text(
              'For a rectangular drain, measure from the front left facing A. Enter its footprint as width × height (front to back). Niches and fixtures are rectangular face cutouts only.'),
        ]);
  }

  Widget tile(String k) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        pair(
            input(k == 'floor' ? 'tileX' : 'wallSizeX', 'Tile horizontal',
                suffix: 'in'),
            input(k == 'floor' ? 'tileY' : 'wallSizeY', 'Tile vertical',
                suffix: 'in')),
        input('${k}Pack', 'Tiles per carton'),
        if (k == 'floor') ...[
          input('joint', 'Grout joint', suffix: 'in'),
          picker(
              'Centered grid',
              data['direction'],
              ['Best fit', 'As entered', 'Rotate 90°'],
              (s) => setState(() => data['direction'] = s)),
          const Text(
              'Best fit compares two orientations, favoring fewer tile positions, then wider edge cuts. No reuse of offcuts.')
        ],
      ]);
  Widget finishes() =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        input('waste', 'Extra material allowance', suffix: '%'),
        const Text(
            'Applied once before rounding up to whole packs. Use actual tile sizes. Enter tile sizes in inches or use tape marks.'),
        input('edgeGap', 'Clearance at each edge', suffix: 'in'),
        const Text(
            'Use finished inside spans. Enter the required perimeter clearance separately. All layouts are flat and centered.'),
        toggle('floor', 'Tile this floor'),
        if (data['floor']) tile('floor'),
        toggle('wall', 'Tile selected walls'),
        if (data['wall']) ...[
          Wrap(spacing: 8, children: [
            for (final w in walls)
              if (w != 'C' || data['openFront'] != true)
                FilterChip(
                    label: Text(w),
                    selected: data['walls'].contains(w),
                    onSelected: (v) => setState(() {
                          if (v) {
                            data['walls'].add(w);
                          } else {
                            data['walls'].remove(w);
                          }
                        }))
          ]),
          input('tileHeight', 'Tile height • blank for full wall',
              suffix: data['unit']),
          tile('wall'),
          input('wallJoint', 'Wall grout joint', suffix: 'in'),
          toggle('wallRotate', 'Rotate wall tiles 90°'),
          const Text(
              'Cartons count one tile per occupied position. Add niche interiors, trim and corners separately.'),
        ],
        title('Optional supplies'),
        const Text(
            'Enter the square feet covered by one package from its product label. Leave a field blank to exclude that supply. Prices are entered on the next screen.'),
        for (final k in ['mortar', 'grout', 'board', 'seal', 'paint'])
          if (k == 'paint' ||
              (k == 'board' ? data['wall'] : data['wall'] || data['floor']))
            input(
                '${k}Yield',
                '${supplies[k]!.$1} • ft² / ${switch (k) {
                  "board" => "sheet",
                  "seal" => "kit",
                  "paint" => "gal",
                  _ => "bag"
                }}'),
        if (data['paintYield'] != '') input('coats', 'Paint coats'),
        const Text(
            'Backer applies to tiled walls. Mortar, grout and waterproofing apply to tiled surfaces. Paint applies to untiled walls. Use coverage for the full specified waterproofing system.'),
      ]);
  Future<void> save(RoomPlan p) async {
    if (saving) return;
    if (project.trim().isEmpty || (data['name'] as String).trim().isEmpty) {
      go(0);
      notify(context, 'Name the project and the room.');
      return;
    }
    setState(() => saving = true);
    try {
      await Projects.saveRoom(project, p.snapshot, p.lines,
          id: widget.existing?['id']);
      if (!mounted) return;
      if (widget.project == null) {
        Navigator.of(context).pushReplacement(MaterialPageRoute<void>(
            builder: (_) => Scaffold(
                appBar: AppBar(title: Text(project)),
                body: SafeArea(
                    child: _JobScope(project, child: JobPage(project))))));
      } else {
        Navigator.pop(context);
      }
    } catch (_) {
      if (mounted) {
        setState(() => saving = false);
        notify(context, 'Unable to save the room.');
      }
    }
  }

  void openStudio(RoomPlan p) {
    Navigator.push<void>(
        context,
        MaterialPageRoute(
            builder: (_) => TileStudio(p, (next) {
                  if (mounted) {
                    setState(() => data = next);
                  }
                })));
  }

  Widget review(RoomPlan p) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (p.surfaces.isNotEmpty) ...[
          FilledButton.icon(
              onPressed: () => openStudio(p),
              icon: const Icon(Icons.view_in_ar),
              label: const Text('3D view & tile cuts')),
          const SizedBox(height: 8)
        ],
        SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              for (final k in ['Floor', ...walls])
                if (k != 'C' || data['openFront'] != true)
                  Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                          selected: k == face,
                          label: Text(k == 'Floor' ? k : 'Wall $k'),
                          onSelected: (_) => setState(() => face = k)))
            ])),
        CustomPaint(
            size: const Size(double.infinity, 235),
            painter: RoomPainter(p, face)),
        const SizedBox(height: 8),
        const Text('Blue = tile    •    Amber = door    •    Green = window'),
        title('Surface quantities'),
        Text(p.snapshot['summary']),
        if (p.grid != null) ...[
          title('Floor layout'),
          Text('${p.grid!.description} • ${p.grid!.count} positions'),
          Text('Rotated option • ${p.alternate!.count} positions'),
          Text(
              'End cuts ${fmt(p.grid!.end)} in • Side cuts ${fmt(p.grid!.side)} in'),
        ],
        title('Purchase quantities'),
        const Text(
            'Add prices per package in USD. Leave unknown prices blank.'),
        for (final l in p.lines)
          Card(
              child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                            '${supplies[l["part"]]!.$1}  •  ${fmt(l["amount"])} ${l["unit"]}',
                            style:
                                const TextStyle(fontWeight: FontWeight.bold)),
                        input('${l["part"]}SKU', 'Product / SKU (optional)',
                            limit: 65),
                        pair(
                            input('${l["part"]}Price', 'Unit price',
                                suffix: 'USD'),
                            Text(
                                l['unpriced']
                                    ? 'Price pending'
                                    : money(subtotal(l)),
                                textAlign: TextAlign.end))
                      ]))),
        if (p.pending.isNotEmpty)
          Text('Excluded without coverage: ${p.pending.join(", ")}.'),
        title('Room materials • ${money(p.cost)}'),
        Text(
            '${p.missing} unpriced • Labor, tax and other project items excluded. Confirm dimensions and coverage before ordering.'),
      ]);
  @override
  Widget build(BuildContext context) {
    RoomPlan? plan;
    String? issue;
    if (step == 2) {
      try {
        plan = RoomPlan(data);
      } on FormatException catch (e) {
        issue = e.message;
      }
    }
    return Column(children: [
      Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
          child: SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 0, label: Text('Room')),
                ButtonSegment(value: 1, label: Text('Materials')),
                ButtonSegment(value: 2, label: Text('Review'))
              ],
              showSelectedIcon: false,
              selected: {step},
              onSelectionChanged: (s) => go(s.first))),
      Expanded(
          child: SingleChildScrollView(
              controller: scroll,
              padding: const EdgeInsets.all(16),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (data['example'] == true)
                      const Text('Sample dimensions • verify before purchase',
                          style: TextStyle(color: Color(0xff924000))),
                    if (step == 0)
                      room()
                    else if (step == 1)
                      finishes()
                    else if (plan != null)
                      review(plan)
                    else ...[
                      title('Check measurements'),
                      Text(issue ?? 'Complete the room and material fields.'),
                      const Text(
                          'Use Room and Materials above to correct missing dimensions.'),
                      for (final k in supplies.keys)
                        if (data['${k}Price'] != '')
                          input('${k}Price', '${supplies[k]!.$1} unit price'),
                    ]
                  ]))),
      Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            if (step > 0)
              TextButton(
                  onPressed: () => go(step - 1), child: const Text('Back')),
            Expanded(
                child: FilledButton(
                    onPressed: saving
                        ? null
                        : step < 2
                            ? () => go(step + 1)
                            : plan == null
                                ? null
                                : () => save(plan!),
                    child: Text(step == 0
                        ? 'Choose materials'
                        : step == 1
                            ? 'Calculate & price'
                            : widget.existing == null
                                ? 'Save room & shopping list'
                                : 'Update room & shopping list')))
          ]))
    ]);
  }
}

class RoomPainter extends CustomPainter {
  final RoomPlan plan;
  final String face;
  RoomPainter(this.plan, this.face);
  @override
  void paint(Canvas c, Size s) {
    final p = plan;
    final floor = face == 'Floor';
    final width = floor ? p.l : p.side(face), height = floor ? p.w : p.h;
    final scale = math.min((s.width - 70) / width, (s.height - 60) / height);
    final w = width * scale, h = height * scale;
    final pen = Paint()..strokeWidth = 1.5;
    const blue = Color(0xff174567);
    const pale = Color(0xffb5d9e9);
    c.drawRRect(
        RRect.fromRectAndRadius(Offset.zero & s, const Radius.circular(14)),
        pen..color = const Color(0xffeff4f6));
    c.translate((s.width - w) / 2, (s.height - h) / 2);
    void label(String text, double x, double y) {
      final t = TextPainter(
          text: TextSpan(
              text: text,
              style: const TextStyle(
                  fontSize: 12, fontWeight: FontWeight.bold, color: blue)),
          textDirection: TextDirection.ltr)
        ..layout();
      t.paint(c, Offset(x - t.width / 2, y - t.height / 2));
    }

    void rect(Rect r, Color color) => c.drawRect(
        r,
        pen
          ..style = PaintingStyle.fill
          ..color = color);
    final frame = Rect.fromLTWH(0, 0, w, h);
    rect(frame, Colors.white);
    if (floor && p.grid != null) {
      final g = p.grid!;
      rect(frame, pale);
      pen.color = Colors.white;
      for (final vertical in [true, false]) {
        final n = vertical ? g.nx : g.ny;
        if (n > 150) continue;
        final gap = (vertical ? g.x : g.y) + g.g;
        for (int i = 1; i < n; i++) {
          final a = (vertical ? w : h) / 2 + (i - n / 2) * gap * scale;
          if (vertical) {
            c.drawLine(Offset(a, 0), Offset(a, h), pen);
          } else {
            c.drawLine(Offset(0, a), Offset(w, a), pen);
          }
        }
      }
    } else if (!floor && p.data['walls'].contains(face)) {
      rect(Rect.fromLTWH(0, h - p.tileHeight * scale, w, p.tileHeight * scale),
          pale);
    }
    c.drawRect(
        frame,
        pen
          ..color = blue
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2);
    if (floor) {
      label('A   •   ${fmt(width)} in', w / 2, -15);
      label('B', w + 16, h / 2);
      label(p.data['openFront'] == true ? 'Open side C' : 'C', w / 2, h + 15);
      label('D', -16, h / 2);
    } else {
      label('Wall $face   •   ${fmt(width)} × ${fmt(height)} in', w / 2, -15);
      label('Floor', w / 2, h + 15);
    }
    for (final o in p.holes) {
      if (o.wall == 'Floor') {
        if (floor) {
          rect(
              Rect.fromLTWH(o.x * scale, h - (o.y + o.height) * scale,
                  o.width * scale, o.height * scale),
              blue);
        }
        continue;
      }
      final color =
          o.type == 'Door' ? const Color(0xffdb7c11) : const Color(0xff188566);
      final start = o.x * scale, len = o.width * scale;
      if (floor) {
        final r = switch (o.wall) {
          'A' => Rect.fromLTWH(start, -3, len, 6),
          'B' => Rect.fromLTWH(w - 3, start, 6, len),
          'C' => Rect.fromLTWH(w - start - len, h - 3, len, 6),
          _ => Rect.fromLTWH(-3, h - start - len, 6, len)
        };
        rect(r, color);
      } else if (o.wall == face) {
        final r = Rect.fromLTWH(
            start, h - (o.y + o.height) * scale, len, o.height * scale);
        rect(r, color.withAlpha(95));
        c.drawRect(
            r,
            pen
              ..color = color
              ..style = PaintingStyle.stroke);
        if (r.width > 56 && r.height > 22) {
          label(o.type, r.center.dx, r.center.dy);
        }
      }
    }
  }

  @override
  bool shouldRepaint(RoomPainter old) => true;
}
