part of 'field_tools.dart';

const _slate = Color(0xff102333),
    _aqua = Color(0xff60e0ce),
    _gold = Color(0xffffbd72);

class _Plane {
  final String name;
  final Offset zero, u, v;
  final double width, height;
  _Plane(this.name, this.zero, this.u, this.v, this.width, this.height);
  Offset at(Offset p) => zero + u * p.dx + v * p.dy;
  Offset inverse(Offset p) {
    final d = p - zero, det = u.dx * v.dy - u.dy * v.dx;
    return Offset(
        (d.dx * v.dy - d.dy * v.dx) / det, (d.dy * u.dx - d.dx * u.dy) / det);
  }

  Path path(Rect r) => Path()
    ..addPolygon(
        [at(r.topLeft), at(r.topRight), at(r.bottomRight), at(r.bottomLeft)],
        true);
  Rect get rect => Rect.fromLTWH(0, 0, width, height);
}

class _Scene extends CustomPainter {
  final RoomPlan room;
  final String face;
  final TilePiece? selected;
  final bool highlight, ids;
  final planes = <_Plane>[];
  final Size viewport;
  final trim = <(_Plane, Color)>[];
  final double scale;
  _Scene(this.room, this.face, this.selected, this.highlight, this.ids,
      this.viewport, double angle, double pitch, double zoom, Offset pan)
      : scale = zoom *
            math.min(
                math.max(1.0, viewport.width - 46) /
                    (face == '3D'
                        ? room.l * math.cos(angle).abs() +
                            (room.w + room.curbDepth) * math.sin(angle).abs()
                        : face == 'Floor'
                            ? room.l
                            : room.side(face)),
                math.max(1.0, viewport.height - 54) /
                    (face == '3D'
                        ? room.h * math.cos(pitch) +
                            ((room.w + room.curbDepth) * math.cos(angle).abs() +
                                    room.l * math.sin(angle).abs()) *
                                math.sin(pitch)
                        : face == 'Floor'
                            ? room.w
                            : room.h)) {
    final mid = viewport.center(pan);
    final l = room.l, w = room.w, h = room.h;
    if (face != '3D') {
      final a = face == 'Floor' ? l : room.side(face),
          b = face == 'Floor' ? w : h;
      planes.add(_Plane(face, mid + Offset(-a, b) * (scale / 2),
          Offset(scale, 0), Offset(0, -scale), a, b));
      return;
    }
    final c = math.cos(angle), s = math.sin(angle);
    final x = Offset(c, -s * math.sin(pitch)) * scale,
        y = Offset(-s, -c * math.sin(pitch)) * scale,
        z = Offset(0, -math.cos(pitch)) * scale;
    final base = mid - (x * l + y * (w - room.curbDepth) + z * h) / 2;
    if (c > .025 && room.data['openFront'] == true) {
      final d = room.curbDepth, b = room.curbHeight;
      if (d > 0) {
        trim.add((
          _Plane('End', base - y * d + x * (s > 0 ? 0 : l), y, z, d, b),
          const Color(0xff668496)
        ));
        trim.add((
          _Plane('Front', base - y * d, x, z, l, b),
          const Color(0xffb3c9d2)
        ));
        trim.add((
          _Plane('Top', base - y * d + z * b, x, y, l, d),
          const Color(0xffe1edf0)
        ));
      }
      if (room.glassWidth > 0) {
        trim.add((
          _Plane('Glass', base - y * (d / 2) + z * b, x, z, room.glassWidth,
              room.glassHeight),
          const Color(0x4942bfc9)
        ));
      }
    }
    planes.add(_Plane('Floor', base, x, y, l, w));
    if (c > .025) planes.add(_Plane('A', base + y * w, x, z, l, h));
    if (s > .025) planes.add(_Plane('B', base + y * w + x * l, -y, z, w, h));
    if (c < -.025 && room.data['openFront'] != true) {
      planes.add(_Plane('C', base + x * l, -x, z, l, h));
    }
    if (s < -.025) planes.add(_Plane('D', base, y, z, w, h));
  }
  TilePiece? hit(Offset p) {
    for (final plane in planes.reversed) {
      final q = plane.inverse(p);
      if (!plane.rect.contains(q)) continue;
      for (final t in room.surfaces[plane.name]?.tiles ?? <TilePiece>[]) {
        if (t.contains(q)) return t;
      }
    }
    return null;
  }

  @override
  void paint(Canvas c, Size size) {
    c.save();
    c.clipRect(Offset.zero & size);
    c.drawRect(
        Offset.zero & size,
        Paint()
          ..shader = const RadialGradient(
                  radius: .77, colors: [Color(0xff2c475c), _slate])
              .createShader(Offset.zero & size));
    final brush = Paint()..isAntiAlias = true;
    void fill(Path p, Color color) => c.drawPath(
        p,
        brush
          ..style = PaintingStyle.fill
          ..color = color);
    void edge(Path p, Color color, double width) => c.drawPath(
        p,
        brush
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..color = color);
    void label(String s, Offset point, Color color, {bool badge = false}) {
      final t = TextPainter(
          text: TextSpan(
              text: s,
              style: TextStyle(
                  fontFamily: 'Roboto',
                  fontSize: badge ? 12 : 10,
                  fontWeight: FontWeight.w600,
                  color: color)),
          textDirection: TextDirection.ltr)
        ..layout();
      final r =
          Rect.fromCenter(center: point, width: t.width, height: t.height);
      if (badge) {
        c.drawRRect(
            RRect.fromRectAndRadius(r.inflate(4), const Radius.circular(4)),
            Paint()..color = _slate);
      }
      t.paint(c, r.topLeft);
    }

    for (final plane in planes) {
      final k = plane.name;
      final boundary = plane.path(plane.rect);
      fill(boundary, const Color(0xff465e70));
      final surface = room.surfaces[k];
      if (surface != null) {
        for (final t in surface.tiles) {
          final shape = plane.path(t.stock)..fillType = PathFillType.evenOdd;
          for (final r in t.voids) {
            shape.addPath(plane.path(r), Offset.zero);
          }
          final box = shape.getBounds();
          if (!box.overlaps(Offset.zero & size)) continue;
          final chosen = t == selected;
          final tint = k == 'Floor'
              ? const Color(0xff83a9bc)
              : k == 'B' || k == 'D'
                  ? const Color(0xffadc7d2)
                  : const Color(0xffdae8ea);
          final base = highlight && t.cut ? _gold : tint;
          fill(
              shape,
              chosen
                  ? _aqua
                  : Color.lerp(base, Colors.white,
                      ((t.col * 7 + t.row * 3) % 5) * .039)!);
          edge(shape, chosen ? Colors.white : _slate, chosen ? 2 : .68);
          if (ids && box.width > 39 && box.height > 17 && face != '3D') {
            final points = [
              box.center,
              Offset(box.center.dx, box.top + 9),
              Offset(box.center.dx, box.bottom - 9)
            ];
            for (final point in points) {
              if (!t.voids.any((r) => plane.path(r).getBounds().overlaps(
                  Rect.fromCenter(center: point, width: 35, height: 14)))) {
                label(t.id, point, _slate);
                break;
              }
            }
          }
        }
      }
      for (final o in room.holes.where((o) => o.wall == k)) {
        final r = plane.path(Rect.fromLTWH(o.x, o.y, o.width, o.height));
        fill(r, const Color(0xff18374b));
        edge(r, _aqua, 1.4);
        if (r.getBounds().width > 55 && r.getBounds().height > 22) {
          label(o.type, r.getBounds().center, _aqua);
        }
      }
      edge(boundary, const Color(0xffedf6fc), 1);
      if (k != 'Floor' || face != '3D') {
        label(
            '$k  ·  ${cutMeasure(plane.width)}″',
            plane.at(Offset(plane.width / 2, plane.height)) -
                const Offset(0, 13),
            Colors.white,
            badge: true);
      }
      if (face != '3D') {
        label(
            '${cutMeasure(plane.height)}″    •    ${k == "Floor" ? "Front C" : "Floor"}',
            plane.at(Offset(plane.width / 2, 0)) + const Offset(0, 13),
            Colors.white,
            badge: true);
      }
    }
    for (final (panel, color) in trim) {
      final path = panel.path(panel.rect);
      fill(path, color);
      edge(path, panel.name == 'Glass' ? const Color(0xffc3ffff) : _slate, 1.2);
      if (panel.name == 'Glass') {
        final a = panel.width * .12, b = panel.height * .6;
        for (final i in [0.0, .08]) {
          c.drawLine(
              panel.at(Offset(a, b + i * panel.height)),
              panel.at(Offset(a * 3, b + (i + .12) * panel.height)),
              Paint()
                ..color = Colors.white54
                ..strokeWidth = 1.5);
        }
      }
    }
    c.restore();
  }

  @override
  bool shouldRepaint(_Scene old) => true;
}

class _PiecePainter extends CustomPainter {
  final TilePiece tile;
  _PiecePainter(this.tile);
  @override
  void paint(Canvas c, Size size) {
    final b = tile.stock;
    final s =
        math.min((size.width - 10) / b.width, (size.height - 10) / b.height);
    c.translate(
        (size.width - b.width * s) / 2, (size.height + b.height * s) / 2);
    c.scale(s, -s);
    c.translate(-b.left, -b.top);
    c.drawRect(b, Paint()..color = _aqua);
    for (final r in tile.voids) {
      c.drawRect(r, Paint()..color = _gold);
      c.drawRect(
          r,
          Paint()
            ..color = Colors.brown
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1 / s);
    }
    c.drawRect(
        b,
        Paint()
          ..color = _slate
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1 / s);
    c.drawCircle(b.topLeft, 3 / s, Paint()..color = _slate);
  }

  @override
  bool shouldRepaint(_PiecePainter old) => old.tile != tile;
}
