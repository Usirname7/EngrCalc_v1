part of 'field_tools.dart';

class TileStudio extends StatefulWidget {
  final RoomPlan plan;
  final ValueChanged<Draft> onChange;
  const TileStudio(this.plan, this.onChange, {super.key});
  @override
  State<TileStudio> createState() => _StudioState();
}

class _StudioState extends State<TileStudio> {
  late RoomPlan plan = widget.plan;
  String face = '3D';
  double yaw = .53, pitch = .52, zoom = 1, startZoom = 1;
  Offset down = Offset.zero;
  Offset pan = Offset.zero, startPan = Offset.zero, focal = Offset.zero;
  TilePiece? chosen;
  bool highlight = true, ids = true, resize = false;
  int drag = -1;
  Opening? original;
  _Plane? plane;
  String? warning;
  List<TilePiece> get pieces => [
        for (final s in plan.surfaces.values)
          if (face == '3D' || face == s.face) ...s.tiles
      ];
  void focus(String name) {
    face = name;
    resize = false;
    pan = Offset.zero;
    zoom = 1;
    chosen = null;
    warning = null;
    if (name == '3D') {
      yaw = .53;
      pitch = .52;
    }
  }

  void start(_Scene view, ScaleStartDetails d) {
    drag = -1;
    startZoom = zoom;
    startPan = pan;
    focal = d.pointerCount > 1 ? d.localFocalPoint : down;
    if (face == '3D') return;
    plane = view.planes.single;
    final p = plane!.inverse(focal);
    drag = plan.holes.indexWhere((o) =>
        o.wall == face &&
        Rect.fromLTWH(o.x, o.y, o.width, o.height).contains(p));
    if (drag >= 0) original = plan.holes[drag];
  }

  void move(ScaleUpdateDetails d) {
    final delta = d.localFocalPoint - focal;
    if (d.pointerCount > 1) {
      drag = -1;
      zoom = (startZoom * d.scale).clamp(.65, 7.0);
      pan = startPan + delta;
    } else if (face == '3D') {
      yaw += d.focalPointDelta.dx * .012;
      pitch = (pitch + d.focalPointDelta.dy * .009).clamp(.08, 1.53);
    } else if (resize) {
      final p = plane!, v = p.inverse(d.localFocalPoint) - p.inverse(focal);
      final data = jsonDecode(jsonEncode(plan.data)) as Draft;
      String size(double n) => fmt(convert(
          'Length', math.max(1.0, (n * 16).round() / 16), 'in', data['unit']));
      data[face == 'B' || face == 'D' ? 'width' : 'length'] =
          size(p.width + v.dx);
      data[face == 'Floor' ? 'width' : 'height'] = size(p.height + v.dy);
      try {
        plan = RoomPlan(data);
        chosen = null;
        widget.onChange(data);
        warning =
            'Room • ${cutMeasure(plan.l)} × ${cutMeasure(plan.w)} × ${cutMeasure(plan.h)} in';
      } on FormatException catch (e) {
        warning = e.message;
      }
    } else if (drag >= 0) {
      final o = original!,
          p = plane!,
          v = p.inverse(d.localFocalPoint) - p.inverse(focal);
      String snapped(double x, double max) => fmt(convert(
          'Length',
          ((x * 16).round() / 16).clamp(0.0, math.max(0.0, max)).toDouble(),
          'in',
          plan.data['unit']));
      final data = jsonDecode(jsonEncode(plan.data)) as Draft;
      final hole = data['openings'][drag];
      hole['offset'] = snapped(o.x + v.dx, p.width - o.width);
      hole['sill'] =
          o.type == 'Door' ? '0' : snapped(o.y + v.dy, p.height - o.height);
      try {
        final updated = RoomPlan(data);
        plan = updated;
        chosen = null;
        widget.onChange(data);
        warning =
            '${o.type} • left ${cutMeasure(plan.holes[drag].x)}″ • bottom ${cutMeasure(plan.holes[drag].y)}″';
      } on FormatException catch (e) {
        warning = e.message;
      }
    } else {
      pan += d.focalPointDelta;
    }
    setState(() {});
  }

  Future<void> schedule() async {
    final items = pieces.where((p) => p.cut).toList();
    final pick = await showModalBottomSheet<TilePiece>(
        context: context,
        showDragHandle: true,
        builder: (ctx) => SafeArea(
                child: Column(children: [
              Text('${items.length} cuts • inches',
                  style: Theme.of(ctx).textTheme.titleLarge),
              const Text('Select a piece to locate it on its surface.'),
              Expanded(
                  child: ListView.builder(
                      itemCount: items.length,
                      itemBuilder: (_, i) {
                        final t = items[i];
                        return ListTile(
                            leading: Text(t.id),
                            title: Text(t.size),
                            subtitle: Text(t.voids.isEmpty
                                ? 'From left, bottom  •  ${t.position}'
                                : 'Remove ${t.removals.join(" and ")}'),
                            onTap: () => Navigator.pop(ctx, t));
                      }))
            ])));
    if (mounted && pick != null) {
      setState(() {
        focus(pick.face);
        chosen = pick;
      });
    }
  }

  Future<void> printPlan() async {
    try {
      final bytes = await layoutPdf(plan);
      await Printing.layoutPdf(
          name: 'Tile-layout.pdf',
          onLayout: (_) => bytes,
          dynamicLayout: false);
    } catch (_) {
      if (mounted) {
        notify(context, 'Could not print this layout. Try a smaller zone.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final all = pieces, cuts = all.where((e) => e.cut).length;
    final t = chosen;
    return Scaffold(
        backgroundColor: _slate,
        appBar: AppBar(
            backgroundColor: _slate,
            foregroundColor: Colors.white,
            title: const Text('Tile studio'),
            actions: [
              IconButton(
                  tooltip: 'Reset view',
                  onPressed: () => setState(() => focus(face)),
                  icon: const Icon(Icons.center_focus_strong)),
              IconButton(
                  tooltip: 'Print / save cut sheets',
                  onPressed: printPlan,
                  icon: const Icon(Icons.print_outlined))
            ]),
        body: SafeArea(
            child: Column(children: [
          SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(children: [
                for (final k in ['3D', 'Floor', ...walls])
                  if (k != 'C' || plan.data['openFront'] != true)
                    Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                            showCheckmark: false,
                            selectedColor: _aqua,
                            backgroundColor: const Color(0xff243d51),
                            side: BorderSide.none,
                            labelStyle: TextStyle(
                                color: k == face ? _slate : Colors.white),
                            selected: face == k,
                            label: Text(k.length == 1 ? 'Wall $k' : k),
                            onSelected: (_) => setState(() => focus(k))))
              ])),
          Expanded(child: LayoutBuilder(builder: (_, b) {
            final view = _Scene(plan, face, t, highlight, ids, b.biggest, yaw,
                pitch, zoom, pan);
            return Listener(
                onPointerDown: (e) => down = e.localPosition,
                child: GestureDetector(
                    dragStartBehavior: DragStartBehavior.down,
                    key: const Key('tileCanvas'),
                    behavior: HitTestBehavior.opaque,
                    onScaleStart: (d) => start(view, d),
                    onScaleUpdate: move,
                    onTapUp: (d) => setState(() {
                          chosen = view.hit(d.localPosition);
                          resize = false;
                          warning = null;
                        }),
                    child: CustomPaint(size: b.biggest, painter: view)));
          })),
          Padding(
              padding: const EdgeInsets.fromLTRB(10, 6, 10, 10),
              child: Text(
                  warning ??
                      (face == '3D'
                          ? 'Drag to orbit  ·  Pinch to zoom  ·  Tap a tile'
                          : resize
                              ? 'Drag right or up to enlarge this face'
                              : 'Drag to pan or move a cutout  ·  Pinch to zoom'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70, fontSize: 12))),
          Container(
              decoration: const BoxDecoration(
                  color: Color(0xfff5f8fa),
                  borderRadius:
                      BorderRadius.vertical(top: Radius.circular(22))),
              constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(context).height * .36),
              child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(children: [
                          Expanded(
                              child: Text(
                                  t == null
                                      ? '${all.length} tiles  ·  $cuts cuts'
                                      : '${t.id}  ·  ${t.label}',
                                  style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                      color: _slate))),
                          TextButton.icon(
                              onPressed: cuts > 0 ? schedule : null,
                              icon: const Icon(Icons.list_alt),
                              label: const Text('Cut list'))
                        ]),
                        if (t == null) ...[
                          Wrap(spacing: 8, children: [
                            FilterChip(
                                label: const Text('Highlight cuts'),
                                selectedColor: _gold,
                                selected: highlight,
                                onSelected: (v) =>
                                    setState(() => highlight = v)),
                            if (face != '3D')
                              FilterChip(
                                  label: const Text('Resize room'),
                                  selected: resize,
                                  onSelected: (v) => setState(() {
                                        resize = v;
                                        warning = null;
                                      })),
                            if (face != '3D')
                              FilterChip(
                                  label: const Text('Tile IDs'),
                                  selected: ids,
                                  onSelected: (v) => setState(() => ids = v)),
                          ]),
                          Text(face == '3D'
                              ? 'Near walls are hidden. Choose a surface to see IDs or move openings. Counts include hidden walls.'
                              : face == 'Floor'
                                  ? 'Start at the front left, looking toward wall A.'
                                  : 'Face the wall. Rows start at the floor, columns at the left.'),
                        ] else ...[
                          Row(children: [
                            CustomPaint(
                                size: const Size(78, 78),
                                painter: _PiecePainter(t)),
                            const SizedBox(width: 14),
                            Expanded(
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                  Text('${t.size} in',
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 18,
                                          color: _slate)),
                                  Text(
                                      '${t.face == 'Floor' ? 'Floor' : 'Wall ${t.face}'}  •  Row ${t.row}, column ${t.col}'),
                                  Text(
                                      'Left ${cutMeasure(t.stock.left)}″  •  ${t.face == 'Floor' ? 'Front' : 'Bottom'} ${cutMeasure(t.stock.top)}″'),
                                ]))
                          ]),
                          if (t.voids.isNotEmpty)
                            Text(
                                'Remove orange from the trimmed blank. Width × height at X, Y from lower left (in)\n${t.removals.join("\n")}'),
                          Row(children: [
                            if (face == '3D')
                              TextButton(
                                  onPressed: () => setState(() {
                                        focus(t.face);
                                        chosen = t;
                                      }),
                                  child: const Text('Face view')),
                            const Spacer(),
                            IconButton(
                                tooltip: 'Previous tile',
                                onPressed: () => setState(() => chosen =
                                    all[(all.indexOf(t) - 1) % all.length]),
                                icon: const Icon(Icons.chevron_left)),
                            IconButton(
                                tooltip: 'Next tile',
                                onPressed: () => setState(() => chosen =
                                    all[(all.indexOf(t) + 1) % all.length]),
                                icon: const Icon(Icons.chevron_right)),
                            IconButton(
                                tooltip: 'Clear selection',
                                onPressed: () => setState(() => chosen = null),
                                icon: const Icon(Icons.close))
                          ])
                        ],
                        const Text(
                            'Finished sizes in inches. Verify on site before cutting. Flat surfaces only. Save the room after closing to keep changes.',
                            style: TextStyle(
                                fontSize: 12, color: Color(0xff465f73)))
                      ])))
        ])));
  }
}
