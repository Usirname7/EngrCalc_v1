import 'dart:ui' show Rect, Offset;
import 'dart:math' as math;
import '../services/projects.dart';
import '../services/estimate.dart';
import 'field_math.dart';
import 'trades.dart' show whole;
part 'tile_layout.dart';

const walls = ['A', 'B', 'C', 'D'];
const supplies = <String, (String, String)>{
  'floor': ('Floor tile', 'cartons'),
  'wall': ('Wall tile', 'cartons'),
  'mortar': ('Thinset mortar', 'bags'),
  'grout': ('Grout', 'bags'),
  'board': ('Tile backer', 'sheets'),
  'seal': ('Waterproofing', 'kits'),
  'paint': ('Wall paint', 'gal'),
};

Draft newRoom({bool example = false}) => {
      'name': example ? 'Sample shower' : '',
      'unit': 'in',
      'length': example ? '60' : '',
      'width': example ? '36' : '',
      'height': example ? '96' : '',
      'openings': <Draft>[],
      'walls': example ? ['A', 'B', 'D'] : [...walls],
      'floor': true,
      'wall': true,
      'openFront': example,
      'curbHeight': '',
      'curbDepth': '',
      'glassWidth': '',
      'glassHeight': '',
      'tileHeight': '',
      'waste': '10',
      'tileX': example ? '12' : '',
      'tileY': example ? '12' : '',
      'joint': '1/8',
      'wallJoint': '1/8',
      'edgeGap': '0',
      'wallRotate': false,
      'floorPack': example ? '10' : '',
      'wallSizeX': example ? '12' : '',
      'wallSizeY': example ? '24' : '',
      'wallPack': example ? '8' : '',
      'direction': 'Best fit',
      'coats': '2',
      for (final k in supplies.keys) ...{
        '${k}Price': '',
        '${k}Yield': '',
        '${k}SKU': ''
      },
      'example': example,
    };

typedef Opening = ({
  String wall,
  String type,
  double x,
  double y,
  double width,
  double height
});

class Grid {
  final double l, w, x, y, g;
  Grid(this.l, this.w, this.x, this.y, this.g);
  int get nx => whole((l + g) / (x + g));
  int get ny => whole((w + g) / (y + g));
  int get count => nx * ny;
  double get end => nx == 1 ? l : (l - (nx - 2) * x - (nx - 1) * g) / 2;
  double get side => ny == 1 ? w : (w - (ny - 2) * y - (ny - 1) * g) / 2;
  double get smallest => math.min(end, side);
  String get description => '$nx × $ny • ${fmt(x)} × ${fmt(y)} in';
}

class RoomPlan {
  final Draft data;
  final List<Draft> lines = [];
  final List<Opening> holes = [];
  final List<String> notes = [];
  final List<String> pending = [];
  late final double l, w, h, tileHeight, floorArea, wallArea, paintArea, waste;
  Grid? grid, alternate;
  final surfaces = <String, TileSurface>{};
  late final double gap;
  double curbHeight = 0, curbDepth = 0, glassHeight = 0, glassWidth = 0;
  int get cost => lines.fold<int>(0, (total, line) => total + subtotal(line));
  int get missing => lines.where((r) => r['unpriced']).length;
  double side(String wall) => wall == 'A' || wall == 'C' ? l : w;
  double dimension(dynamic s, String name, {bool zero = false, String? unit}) {
    if (s.toString().isEmpty) throw FormatException('Enter a value for $name.');
    final v = Field(name, 'in', zero: zero).parse(s, unit ?? data['unit']);
    if (v > 120000 || (!zero && v < .001)) throw FormatException('Check $name');
    return v;
  }

  double number(String key, String label,
          {bool integer = false, bool zero = false}) =>
      data[key].toString().isEmpty
          ? throw FormatException('Enter a value for $label.')
          : Field(label, 'count', integer: integer, zero: zero)
              .parse(data[key], 'count');
  RoomPlan(this.data) {
    l = dimension(data['length'], 'Length');
    w = dimension(data['width'], 'Width');
    h = dimension(data['height'], 'Height');
    final bool tileWall = data['wall'];
    final bool tileFloor = data['floor'];
    final selected = List<String>.from(data['walls']);
    if (tileWall && selected.isEmpty) {
      throw const FormatException(
          'Choose at least one wall or turn wall tile off.');
    }
    tileHeight = !tileWall
        ? 0
        : (data['tileHeight'] as String).trim().isEmpty
            ? h
            : dimension(data['tileHeight'], 'Tile height');
    if (tileHeight > h + 1e-7) {
      throw const FormatException('Tile height exceeds wall height.');
    }
    waste = number('waste', 'Extra', zero: true);
    if (waste > 100) {
      throw const FormatException('Use an extra allowance from 0 to 100%.');
    }
    if (data['openFront'] == true) {
      selected.remove('C');
      notes.add('Front C open • three walls');
      if ((data['curbDepth'] ?? '') != '' || (data['curbHeight'] ?? '') != '') {
        curbHeight = dimension(data['curbHeight'] ?? '', 'Curb height');
        curbDepth = dimension(data['curbDepth'] ?? '', 'Curb depth');
        if (curbHeight > h || curbDepth > w) {
          throw const FormatException('Check curb dimensions.');
        }
        notes.add(
            'Front curb outside floor • ${fmt(l)} × ${fmt(curbDepth)} × ${fmt(curbHeight)} in • visual only');
      }
      if ((data['glassWidth'] ?? '') != '' ||
          (data['glassHeight'] ?? '') != '') {
        glassWidth = dimension(data['glassWidth'] ?? '', 'Glass width');
        glassHeight = dimension(data['glassHeight'] ?? '', 'Glass height');
        if (glassWidth > l || glassHeight + curbHeight > h) {
          throw const FormatException('Glass exceeds shower size.');
        }
        notes.add(
            'Glass panel • ${fmt(glassWidth)} × ${fmt(glassHeight)} in • visual only');
      }
    }
    gap = dimension(data['edgeGap'] ?? '0', 'Edge clearance',
        unit: 'in', zero: true);
    double all = (2 * (l + w) - (data['openFront'] == true ? l : 0)) * h,
        tiled =
            selected.fold<double>(0, (sum, k) => sum + side(k) * tileHeight);
    for (final r in data['openings']) {
      if (data['openFront'] == true && r['wall'] == 'C') {
        throw const FormatException('Move the opening off the open front C.');
      }
      final hole = (
        wall: r['wall'] as String,
        type: r['type'] as String,
        x: dimension(r['offset'], 'Offset', zero: true),
        y: dimension(r['sill'], 'Sill', zero: true),
        width: dimension(r['width'], 'Opening width'),
        height: dimension(r['height'], 'Opening height')
      );
      if (hole.x + hole.width >
              (hole.wall == 'Floor' ? l : side(hole.wall)) + 1e-7 ||
          hole.y + hole.height > (hole.wall == 'Floor' ? w : h) + 1e-7) {
        throw FormatException('${hole.type} extends beyond wall ${hole.wall}.');
      }
      for (final other in holes) {
        if (hole.wall == other.wall &&
            hole.x < other.x + other.width - 1e-7 &&
            other.x < hole.x + hole.width - 1e-7 &&
            hole.y < other.y + other.height - 1e-7 &&
            other.y < hole.y + hole.height - 1e-7) {
          throw FormatException('Openings overlap on wall ${hole.wall}.');
        }
      }
      holes.add(hole);
      if (hole.wall != 'Floor') all -= hole.width * hole.height;
      if (selected.contains(hole.wall)) {
        tiled -= hole.width *
            math.max(0, math.min(hole.height, tileHeight - hole.y));
      }
      notes.add(
          '${hole.type} on ${hole.wall} • ${fmt(hole.width)} × ${fmt(hole.height)} in • offset ${fmt(hole.x)} in • sill ${fmt(hole.y)} in');
    }
    floorArea = l * w / 144;
    wallArea = math.max(0, tiled / 144);
    paintArea = all - tiled < 1e-7 ? 0 : (all - tiled) / 144;
    if (tileFloor) {
      final x = dimension(data['tileX'], 'Tile length', unit: 'in'),
          y = dimension(data['tileY'], 'Tile width', unit: 'in'),
          g = dimension(data['joint'], 'Joint', zero: true, unit: 'in');
      if (g >= math.min(x, y)) {
        throw const FormatException('Joint must be smaller than the tile.');
      }
      final a = makeGrid(l, w, x, y, g), b = makeGrid(l, w, y, x, g);
      final rotate = data['direction'] == 'Rotate 90°' ||
          (data['direction'] == 'Best fit' &&
              (b.count < a.count ||
                  (b.count == a.count && b.smallest > a.smallest)));
      grid = rotate ? b : a;
      alternate = rotate ? a : b;
      final floor = surface('Floor', grid!);
      final ordered = whole(floor.tiles.length * (1 + waste / 100));
      final pack = number('floorPack', 'Floor tiles per carton', integer: true);
      if (ordered > 0) buy('floor', whole(ordered / pack));
      notes.addAll([
        'Floor grid ${grid!.description} • ${floor.tiles.length} positions • $ordered tiles with extra • ${fmt(pack)} per carton',
        'Centered edge pieces ${fmt(grid!.end)} in long and ${fmt(grid!.side)} in wide • joint ${fmt(g)} in'
      ]);
    }
    if (tileWall && wallArea > 0) {
      final x = dimension(data['wallSizeX'], 'Wall tile length', unit: 'in'),
          y = dimension(data['wallSizeY'], 'Wall tile width', unit: 'in');
      final joint = dimension(data['wallJoint'] ?? '1/8', 'Wall joint',
          zero: true, unit: 'in');
      final rotate = data['wallRotate'] == true;
      int positions = 0;
      for (final wall in walls.where(selected.contains)) {
        final s = surface(
            wall,
            makeGrid(
                side(wall), tileHeight, rotate ? y : x, rotate ? x : y, joint));
        positions += s.tiles.length;
      }
      final tileCount = whole(positions * (1 + waste / 100));
      final pack = number('wallPack', 'Wall tiles per carton', integer: true);
      if (tileCount > 0) buy('wall', whole(tileCount / pack));
      notes.add(
          'Walls ${selected.join(", ")} up to ${fmt(tileHeight)} in • ${fmt(x)} × ${fmt(y)} in • $tileCount tiles with extra (no offcut reuse) • joint ${fmt(joint)} in • ${rotate ? 'rotated' : 'as entered'} • ${fmt(pack)} per carton');
    }
    if (surfaces.isNotEmpty) {
      notes.add(
          'Edge clearance per side: ${fmt(gap)} in. Layout counts one blank per occupied position.');
    }
    final tiledArea = wallArea + (tileFloor ? floorArea : 0);
    for (final k in ['mortar', 'grout', 'board', 'seal', 'paint']) {
      final area = k == 'board'
          ? wallArea
          : k == 'paint'
              ? paintArea
              : tiledArea;
      if (area <= 0) continue;
      if ((data['${k}Yield'] as String).trim().isEmpty) {
        pending.add(supplies[k]!.$1);
        continue;
      }
      final coverage = number('${k}Yield', '${supplies[k]!.$1} coverage');
      final coats = k == 'paint' ? number('coats', 'Coats', integer: true) : 1;
      buy(k, whole(area * coats * (1 + waste / 100) / coverage));
      notes.add(
          '${supplies[k]!.$1} • ${fmt(area)} ft² • ${fmt(coverage)} ft² per unit${k == "paint" ? " • $coats coats" : ""}');
    }
  }
  void buy(String key, int amount) {
    final price = (data['${key}Price'] as String).trim(),
        sku = (data['${key}SKU'] as String).trim();
    final item = <String, dynamic>{
      'line': true,
      'done': false,
      'labor': false,
      'part': key,
      'title': supplies[key]!.$1 + (sku.isEmpty ? '' : ' • $sku'),
      'unit': supplies[key]!.$2,
      'amount': amount.toDouble(),
      'cents': price.isEmpty
          ? 0
          : parsePrice(price.endsWith('.') ? '${price}0' : price),
      'unpriced': price.isEmpty
    };
    subtotal(item);
    lines.add(item);
  }

  Draft get snapshot => {
        'design': data,
        'title': 'Room • ${data["name"]}',
        'inputs': '${fmt(l)} × ${fmt(w)} × ${fmt(h)} in • ${fmt(waste)}% extra',
        'summary':
            'Floor: ${fmt(floorArea)} ft²\nWall tile: ${fmt(wallArea)} ft²\nUntiled walls: ${fmt(paintArea)} ft²',
        'plan': [
          ...notes,
          if (pending.isNotEmpty)
            'Excluded without coverage: ${pending.join(", ")}',
          if (data['example'] == true)
            'Example dimensions. Confirm measurements before ordering.'
        ]
      };
}
