import 'dart:math' as math;
import 'dart:ui';

import '../../../data/data.dart';
import 'route_shape.dart';

/// A house seen from above.
typedef House = ({Offset at, Size size, bool dark});

/// A tree seen from above.
typedef Tree = ({Offset at, double radius});

/// The town the buses drive through, seen from above and measured in town units.
///
/// The water, the park and the school field are drawn by hand to match the names
/// of the stops. Streets, houses and trees are scattered by rule, always the same
/// way, and keep clear of the bus roads and the water wherever those run.
class Town {
  Town._(this.roads) {
    _layStreets();
    _plantTrees();
  }

  static Town? _last;
  static List<BusRoute>? _for;

  /// The town for a set of routes. Kept, because every map shows the same one.
  static Town of(List<BusRoute> routes) {
    if (!identical(routes, _for)) {
      _for = routes;
      _last = Town._([for (final r in routes) RouteShape.through(r.stops)]);
    }
    return _last!;
  }

  /// How far the land goes. Well past the stops on every side, so a map of any
  /// shape is filled.
  static const land = Rect.fromLTRB(-520, -520, 1520, 1520);

  /// The slant of the streets and houses.
  static const slant = -.2;

  /// Half the width of a bus road and its kerb.
  static const roadside = 27.0;

  /// Every bus road, in the order of the routes.
  final List<RouteShape> roads;

  /// Where the school stands: the end of every road.
  Offset get school => roads.first.points.last;

  static final sea = blobThrough(const [
    Offset(-700, 330),
    Offset(-60, 380),
    Offset(8, 470),
    Offset(2, 590),
    Offset(30, 690),
    Offset(112, 742),
    Offset(124, 792),
    Offset(58, 842),
    Offset(2, 890),
    Offset(16, 986),
    Offset(150, 1010),
    Offset(300, 1002),
    Offset(420, 1080),
    Offset(560, 1300),
    Offset(500, 1700),
    Offset(-700, 1700),
  ]);

  static final lake = blobThrough(const [
    Offset(905, 150),
    Offset(1000, 96),
    Offset(1120, 130),
    Offset(1180, 260),
    Offset(1110, 385),
    Offset(985, 408),
    Offset(908, 330),
    Offset(886, 236),
  ]);

  static const _riverBed = [
    Offset(985, 380),
    Offset(918, 470),
    Offset(900, 560),
    Offset(836, 622),
    Offset(800, 712),
    Offset(836, 806),
    Offset(806, 912),
    Offset(748, 1010),
    Offset(770, 1160),
    Offset(730, 1400),
    Offset(760, 1700),
  ];

  static final river = _smooth(_riverBed);

  static final park = blobThrough(const [
    Offset(448, 392),
    Offset(484, 316),
    Offset(572, 292),
    Offset(660, 330),
    Offset(676, 410),
    Offset(622, 478),
    Offset(530, 492),
    Offset(466, 462),
  ]);

  /// The school's playing field, turned by [slant].
  static const field = (at: Offset(366, 776), size: Size(132, 84));

  /// The line in to the station, and the station itself.
  static final railway = _smooth(const [
    Offset(760, -600),
    Offset(748, -260),
    Offset(700, -80),
    Offset(664, 36),
    Offset(634, 104),
  ]);
  static const station = (at: Offset(634, 112), size: Size(74, 27));

  /// Out on the rocks, to go with the stop that looks at it.
  static const lighthouse = Offset(-6, 632);

  /// The jetty at the harbour.
  static const pier = [Offset(26, 928), Offset(-72, 962)];

  /// Boats out on the water: where, how big, and which way they point.
  static const boats = [
    (at: Offset(-34, 760), size: 1.0, angle: -.5),
    (at: Offset(-96, 640), size: 1.25, angle: .4),
    (at: Offset(120, 1062), size: 1.1, angle: .2),
    (at: Offset(1022, 214), size: 1.0, angle: -.9),
  ];

  late final List<List<Offset>> streets;
  late final List<House> houses;
  late final List<Tree> trees;

  static List<Offset> _smooth(List<Offset> bed) {
    final out = <Offset>[bed.first];
    for (var i = 0; i < bed.length - 1; i++) {
      final p0 = bed[math.max(0, i - 1)], p1 = bed[i];
      final p2 = bed[i + 1], p3 = bed[math.min(bed.length - 1, i + 2)];
      final a = p1 + (p2 - p0) / 6, b = p2 - (p3 - p1) / 6;
      for (var n = 1; n <= 10; n++) {
        final t = n / 10, u = 1 - t;
        out.add(
          p1 * (u * u * u) +
              a * (3 * u * u * t) +
              b * (3 * u * t * t) +
              p2 * (t * t * t),
        );
      }
    }
    return out;
  }

  static bool _wet(Offset p, [double margin = 0]) {
    for (final d in [
      Offset.zero,
      if (margin > 0) ...[
        Offset(margin, 0),
        Offset(-margin, 0),
        Offset(0, margin),
        Offset(0, -margin),
      ],
    ]) {
      if (sea.contains(p + d) || lake.contains(p + d)) return true;
    }
    return river.any((r) => (r - p).distance < 20 + margin);
  }

  static bool _onField(Offset p, double margin) {
    final local = _turn(p - field.at, -slant);
    return local.dx.abs() < field.size.width / 2 + margin &&
        local.dy.abs() < field.size.height / 2 + margin;
  }

  static Offset _turn(Offset o, double angle) => Offset(
    o.dx * math.cos(angle) - o.dy * math.sin(angle),
    o.dx * math.sin(angle) + o.dy * math.cos(angle),
  );

  static bool _byRailway(Offset p, double margin) =>
      railway.any((r) => (r - p).distance < 26 + margin) ||
      (station.at - p).distance < 44 + margin;

  double _roadGap(Offset p) =>
      roads.fold(double.infinity, (best, r) => math.min(best, r.gapTo(p)));

  /// How built-up a place is, 1 beside a stop and 0 out in the fields.
  double _bustle(Offset p) {
    var best = double.infinity;
    for (final r in roads) {
      for (final d in r.stopsAt) {
        best = math.min(best, (r.at(d) - p).distance);
      }
    }
    return (1.25 - best / 190).clamp(0.0, 1.0);
  }

  // A grid with a slight wave, so the streets look walked rather than ruled.
  static const _cell = Size(112, 92);
  static const _middle = Offset(500, 500);

  static Offset _grid(double u, double v) {
    final x = u * _cell.width, y = v * _cell.height;
    final bent = Offset(
      x + math.sin(y / 150) * 13,
      y + math.sin(x / 190 + 1) * 15,
    );
    return _middle + _turn(bent, slant);
  }

  void _layStreets() {
    final r = math.Random(7);
    final lines = <List<Offset>>[];
    final built = <House>[];
    bool open(Offset p) => !_wet(p, 8) && !park.contains(p) && !_onField(p, 16);

    for (var u = -9; u <= 9; u++) {
      for (var v = -10; v <= 10; v++) {
        // Always draw the same number of random values per cell, so changing one
        // rule does not reshuffle the whole town.
        final keep = [for (var i = 0; i < 2; i++) r.nextDouble()];
        final lots = [
          for (var i = 0; i < 4; i++) (r.nextDouble(), r.nextDouble()),
        ];
        for (final (i, (du, dv)) in const [(1.0, 0.0), (0.0, 1.0)].indexed) {
          final way = [
            for (var n = 0; n <= 6; n++) _grid(u + du * n / 6, v + dv * n / 6),
          ];
          if (way.every(open) && keep[i] < _bustle(way[3]) + .12) {
            lines.add(way);
          }
        }
        final busy = _bustle(_grid(u + .5, v + .5));
        if (busy == 0) continue;
        for (final (i, (lu, lv)) in const [
          (.28, .3),
          (.72, .3),
          (.28, .72),
          (.72, .72),
        ].indexed) {
          final (chance, shape) = lots[i];
          if (chance > busy * .84) continue;
          final at = _grid(u + lu, v + lv);
          final size = Size(26 + shape * 12, 21 + (shape * 7 % 1) * 8);
          final reach = size.longestSide / 2;
          if (_roadGap(at) < roadside + reach + 7) continue;
          if (_wet(at, reach + 8) || park.contains(at)) continue;
          if (_onField(at, reach + 8) || _byRailway(at, reach)) continue;
          built.add((at: at, size: size, dark: shape > .72));
        }
      }
    }
    streets = lines;
    houses = built;
  }

  void _plantTrees() {
    final r = math.Random(23);
    final planted = <Tree>[];
    bool clear(Offset p, double radius) =>
        planted.every((t) => (t.at - p).distance > t.radius + radius + 7) &&
        _roadGap(p) > roadside + radius + 5;

    // A few in the park.
    for (var i = 0; i < 240 && planted.length < 13; i++) {
      final p = Offset(440 + r.nextDouble() * 240, 285 + r.nextDouble() * 210);
      final radius = 11 + r.nextDouble() * 7;
      final inside = [
        for (var a = 0; a < 6; a++)
          park.contains(p + Offset.fromDirection(a * math.pi / 3, radius + 9)),
      ].every((x) => x);
      if (inside && clear(p, radius)) planted.add((at: p, radius: radius));
    }
    // The orchard, in rows.
    for (var row = 0; row < 3; row++) {
      for (var i = 0; i < 6; i++) {
        final p =
            const Offset(250, 236) + _turn(Offset(i * 30, row * 29), slant);
        if (_roadGap(p) > roadside + 16) planted.add((at: p, radius: 9.5));
      }
    }
    // The rest stand about in the fields and along the water.
    for (var i = 0; i < 900 && planted.length < 150; i++) {
      final p = Offset(
        land.left + r.nextDouble() * land.width,
        land.top + r.nextDouble() * land.height,
      );
      final radius = 9 + r.nextDouble() * 7;
      if (_wet(p, radius + 6) || park.contains(p) || _onField(p, radius + 10)) {
        continue;
      }
      if (_byRailway(p, radius)) continue;
      final housed = houses.any((h) => (h.at - p).distance < radius + 30);
      if (!housed && clear(p, radius)) planted.add((at: p, radius: radius));
    }
    trees = planted;
  }
}
