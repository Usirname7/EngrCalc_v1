part of 'designer.dart';

// Coordinates increase right and up. Rect.top is the lower numeric y.
const _epsilon = 1e-7;
bool _solid(Rect r) => r.width > _epsilon && r.height > _epsilon;
String cutMeasure(double x) => fmt(x.abs() < _epsilon ? 0 : x);
String dims(Rect r) => '${cutMeasure(r.width)} × ${cutMeasure(r.height)}';
String origin(Rect r) => '${cutMeasure(r.left)}, ${cutMeasure(r.top)}';

class TilePiece {
  final String face;
  final int row, col;
  final Rect stock;
  final List<Rect> voids;
  final bool cut;
  TilePiece(this.face, this.row, this.col, this.stock, this.voids, Grid g)
      : cut = voids.isNotEmpty ||
            stock.width < g.x - _epsilon ||
            stock.height < g.y - _epsilon;
  String get id => '${face == 'Floor' ? 'F' : face}$row-$col';
  String get size => dims(stock);
  String get label => voids.isNotEmpty
      ? 'Cutout'
      : cut
          ? 'Trim'
          : 'Full';
  String get position => origin(stock);
  Iterable<String> get removals =>
      voids.map((r) => '${dims(r)} at ${origin(r.shift(-stock.topLeft))}');
  bool contains(Offset p) =>
      stock.contains(p) && !voids.any((r) => r.contains(p));
}

class TileSurface {
  final Grid grid;
  final String face;
  final tiles = <TilePiece>[];
  final double gap;
  TileSurface(this.grid, this.face, this.gap, List<Opening> holes) {
    final g = grid;
    final boxes = [
      for (final o in holes)
        if (o.wall == face) Rect.fromLTWH(o.x, o.y, o.width, o.height)
    ];
    double start(int i, double first, double stride) =>
        gap + (i == 0 ? 0 : first + g.g + (i - 1) * stride);
    for (int j = 0; j < g.ny; j++) {
      for (int i = 0; i < g.nx; i++) {
        final bounds = Rect.fromLTWH(
            start(i, g.end, g.x + g.g),
            start(j, g.side, g.y + g.g),
            i == 0 || i == g.nx - 1 ? g.end : g.x,
            j == 0 || j == g.ny - 1 ? g.side : g.y);
        final removed = boxes.map(bounds.intersect).where(_solid).toList();
        var parts = [bounds];
        for (final box in removed) {
          parts = parts.expand((p) {
            final r = p.intersect(box);
            if (!_solid(r)) return [p];
            return [
              Rect.fromLTRB(p.left, p.top, p.right, r.top),
              Rect.fromLTRB(p.left, r.bottom, p.right, p.bottom),
              Rect.fromLTRB(p.left, r.top, r.left, r.bottom),
              Rect.fromLTRB(r.right, r.top, p.right, r.bottom)
            ].where(_solid);
          }).toList();
        }
        if (parts.isEmpty) continue;
        final blank = parts.reduce((a, b) => a.expandToInclude(b));
        tiles.add(TilePiece(face, j + 1, i + 1, blank,
            removed.map(blank.intersect).where(_solid).toList(), g));
      }
    }
  }
  int get cuts => tiles.where((t) => t.cut).length;
}

extension LayoutEngine on RoomPlan {
  Grid makeGrid(double width, double height, double x, double y, double joint) {
    if (joint >= math.min(x, y)) {
      throw const FormatException('Grout joint must be smaller than the tile.');
    }
    if (2 * gap >= math.min(width, height) - _epsilon) {
      throw const FormatException('Reduce edge clearance for this surface.');
    }
    return Grid(width - 2 * gap, height - 2 * gap, x, y, joint);
  }

  TileSurface surface(String face, Grid g) {
    if (g.count > 5000 ||
        g.count + surfaces.values.fold<int>(0, (v, s) => v + s.grid.count) >
            12000) {
      throw const FormatException(
          'Use a smaller zone for detailed layouts (5,000 positions per face, 12,000 total).');
    }
    return surfaces[face] = TileSurface(g, face, gap, holes);
  }
}

Draft demoShower() => newRoom(example: true)
  ..addAll({
    'edgeGap': '1/8',
    'wallRotate': true,
    'curbDepth': '4',
    'curbHeight': '3',
    'glassWidth': '26',
    'glassHeight': '74',
    'openings': [
      {
        'type': 'Niche',
        'wall': 'A',
        'width': '20',
        'height': '14',
        'offset': '20',
        'sill': '40'
      },
      {
        'type': 'Drain',
        'wall': 'Floor',
        'width': '4',
        'height': '4',
        'offset': '28',
        'sill': '16'
      },
      {
        'type': 'Fixture',
        'wall': 'B',
        'width': '5',
        'height': '5',
        'offset': '14',
        'sill': '43'
      }
    ]
  });
