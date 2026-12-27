import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';

/// A hill from one side of a scene to the other.
@immutable
class Hill {
  const Hill({
    required this.width,
    required this.crest,
    this.fall = 9,
    this.lean = 0,
  });

  final double width;

  /// How far down the scene its top is.
  final double crest;

  /// How far it drops over half the scene.
  final double fall;

  /// Where its top is, from -1 on the left to 1 on the right.
  final double lean;

  double at(double x) {
    final away = x / width * 2 - 1 - lean;
    return crest + fall * away * away;
  }

  /// The hill and all the ground under it.
  Path path(double bottom) => Path()
    ..moveTo(0, at(0))
    ..quadraticBezierTo(
      width / 2,
      crest + fall * (lean * lean - 1),
      width,
      at(width),
    )
    ..lineTo(width, bottom)
    ..lineTo(0, bottom)
    ..close();
}

/// How many people stand side by side, and how large they and their names are.
///
/// Names are under people, and beside them when words are so large that this
/// leaves more room for everybody.
@immutable
class CrowdFit {
  const CrowdFit._({
    required this.count,
    required this.across,
    required this.pitch,
    required this.unit,
    required this.nameStyle,
    required this.nameShare,
    this.stripe,
  });

  final int count;
  final int across;

  /// From one person to the next.
  final double pitch;

  /// A hundredth of the room one person has, in pixels. People are drawn in
  /// these.
  final double unit;

  /// With the phone's text size worked in.
  final TextStyle nameStyle;

  /// How much of their size the names have kept to fit side by side.
  final double nameShare;

  /// How much of a hill can be seen when names are beside people: everybody has
  /// their own stripe of land then. Null when names are under people.
  final double? stripe;

  bool get beside => stripe != null;

  /// The room somebody needs over their hill when they are picked and have the
  /// sun behind them, in [unit]s.
  static const headroom = 124.0;

  /// How wide somebody is with their elbows in, in [unit]s.
  static const elbows = 75.0;

  /// How much of somebody is as high as their stripe of land, in [unit]s. Hair
  /// and hats look over the top of it.
  static const _tall = 88.0;

  /// The room over the first stripe, as a share of it, for the first head and
  /// the sun behind it.
  static const _brow = .34;

  /// People do not spread out more than this, unless their names do.
  static const _roomiest = 172.0;

  /// From a hill's top to the names on it, and from there to what comes next.
  static const over = 15.0;
  static const under = 9.0;

  /// Between two names next to each other. A picked one is on a badge that
  /// takes some of it.
  static const _apart = 14.0;

  /// From somebody's elbow to a name beside them, where their hand goes up when
  /// they are picked: in [unit]s, and some more in pixels.
  static const _reach = 13.0;
  static const _toName = 12.0;
  double get besideName => (elbows + _reach) * unit + _toName;

  /// Lower than this a stripe would be hard to tap.
  static const _lowest = 48.0;

  /// Every way to set out people called [names] over [width] with the names
  /// under them, whole and on one line. The first has the most side by side.
  /// Names shrink for that, but not to less than [smallest] times their size.
  static List<CrowdFit> options(
    BuildContext context, {
    required List<String> names,
    required TextStyle style,
    required double width,
    double smallest = .84,
  }) {
    final wide = [for (final name in names) lineWidth(context, name, style)];
    final longest = wide.reduce(math.max);
    final size = MediaQuery.textScalerOf(context).scale(style.fontSize!);
    final found = <CrowdFit>[];
    for (final across in const [8, 4, 3, 2, 1]) {
      final pitch = math.min(
        width / across,
        math.max(_roomiest, longest + _apart),
      );
      // A long name may take some room from a short one next to it.
      final closest = [
        0.0,
        for (var i = 1; i < wide.length; i++)
          if (i % across > 0) (wide[i - 1] + wide[i]) / 2,
      ].reduce(math.max);
      final share = [
        1.0,
        pitch / longest,
        if (closest > 0) (pitch - _apart) / closest,
      ].reduce(math.min);
      if (share < smallest && across > 1) continue;
      found.add(
        CrowdFit._(
          count: names.length,
          across: across,
          pitch: pitch,
          unit: pitch / elbows,
          nameStyle: style.copyWith(fontSize: size * share),
          nameShare: share,
        ),
      );
    }
    return found;
  }

  /// Everybody on a stripe of their own in [room], with their whole name beside
  /// them. Where not all fit they go on below it, and the last that can be seen
  /// is cut in half, so that it is plain that there are more.
  static CrowdFit stripes(
    BuildContext context, {
    required List<String> names,
    required TextStyle style,
    required double width,
    required double room,
  }) {
    final longest = names
        .map((name) => lineWidth(context, name, style))
        .reduce(math.max);
    final size = MediaQuery.textScalerOf(context).scale(style.fontSize!);
    final nameHeight = size * style.height!;
    final lowest = math.max(_lowest, nameHeight + 6);

    CrowdFit? fit(int across, double stripe) {
      final pitch = width / across;
      final forPerson = pitch - _toName - longest - _apart;
      final unit = math.min(stripe / _tall, forPerson / (elbows + _reach));
      if (unit < _smallest && across > 1) return null;
      return CrowdFit._(
        count: names.length,
        across: across,
        pitch: pitch,
        unit: math.max(unit, _smallest),
        // Even alone in its row a name may be too long for a narrow window.
        nameStyle: style.copyWith(
          fontSize:
              size *
              math.min(
                1,
                (pitch - _toName - (elbows + _reach) * _smallest) / longest,
              ),
        ),
        nameShare: 1,
        stripe: stripe,
      );
    }

    CrowdFit? best;
    for (final across in const [1, 2, 3, 4]) {
      final rows = (names.length / across).ceil();
      final stripe = math.min(room / (rows + _brow), nameHeight * 2.6);
      if (stripe < lowest) continue;
      final found = fit(across, stripe);
      if (found != null && found.unit > (best?.unit ?? 0)) best = found;
    }
    if (best != null) return best;
    // As few rows as there can be.
    final across = [
      for (final n in const [4, 3, 2, 1])
        if (fit(n, lowest) != null) n,
    ].first;
    final seen = math.max(1, (room / lowest - _brow - .5).floor());
    return fit(across, math.max(lowest, room / (seen + _brow + .5)))!;
  }

  /// Nobody is drawn smaller than this beside their name, in pixels for each
  /// unit.
  static const _smallest = .46;

  int get rows => (count / across).ceil();
  double get nameHeight => nameStyle.fontSize! * nameStyle.height!;

  /// From one hill to the next.
  double get step => stripe ?? headroom * unit + over + nameHeight + under;

  /// The room over the first hill.
  double get brow => switch (stripe) {
    final stripe? => stripe * _brow,
    null => headroom * unit,
  };

  /// What all the rows need from top to bottom.
  double get height => rows * step + (beside ? brow : 0);

  CrowdFit upTo(double unit) => CrowdFit._(
    count: count,
    across: across,
    pitch: pitch,
    unit: math.min(this.unit, unit),
    nameStyle: nameStyle,
    nameShare: nameShare,
    stripe: stripe,
  );

  /// With people small enough for all the rows to fit in [room].
  CrowdFit within(double room) =>
      upTo((room / rows - over - nameHeight - under) / headroom);

  @override
  bool operator ==(Object other) =>
      other is CrowdFit &&
      other.count == count &&
      other.across == across &&
      other.pitch == pitch &&
      other.unit == unit &&
      other.stripe == stripe &&
      other.nameStyle == nameStyle;

  @override
  int get hashCode =>
      Object.hash(count, across, pitch, unit, stripe, nameStyle);
}

/// One person's place in the crowd.
typedef Spot = ({
  /// Which row they are in, and which hill they stand behind.
  int row,
  int hill,

  /// Where they come out from behind it.
  Offset feet,

  /// Where their name goes: the middle of its top if it is under them, and the
  /// left end of its top if it is beside them.
  Offset name,

  /// All that can be tapped: the person and their name.
  Rect cell,
});

/// Who stands where: rows of people, each behind a hill, with their names on
/// the land.
@immutable
class CrowdPlan {
  CrowdPlan(this.fit, {required this.width, this.top = 0, this.air = 0});

  final CrowdFit fit;

  /// Of the hills, which may go on past the people on both sides.
  final double width;

  /// Where the room over the first row starts.
  final double top;

  /// Extra room over every other row.
  final double air;

  /// How large the sun is and how far it comes up behind whoever is picked, in
  /// [CrowdFit.unit]s. It stands behind all of them, up from the ground: round
  /// the head alone it would be a halo.
  static const sunSize = 56.0;
  static const sunHeight = 57.0;

  double get unit => fit.unit;

  double _crest(int hill) => top + fit.brow + hill * (fit.step + air);

  /// Down to just under the last names.
  double get height => switch (fit.stripe) {
    final stripe? => _crest(fit.rows - 1) + stripe,
    null =>
      _crest(fit.rows - 1) + CrowdFit.over + fit.nameHeight + CrowdFit.under,
  };

  /// From the farthest to the nearest. With names beside people there is one
  /// more than there are rows, for the last row to stand behind.
  late final List<Hill> hills = [
    for (var i = 0; i < fit.rows + (fit.beside ? 1 : 0); i++)
      Hill(
        width: width,
        crest: _crest(i),
        fall: 7,
        // One leans to the left and the next to the right, as hills do.
        lean: i.isEven ? -.22 : .22,
      ),
  ];

  late final List<Spot> spots = [for (var i = 0; i < fit.count; i++) _spot(i)];

  Spot _spot(int i) {
    final row = i ~/ fit.across;
    if (fit.beside) return _besideSpot(i, row);
    // A last row that is not full stands in the middle.
    final beside = math.min(fit.across, fit.count - row * fit.across);
    final x = width / 2 + (i % fit.across - (beside - 1) / 2) * fit.pitch;
    final hill = hills[row];
    final name = hill.crest + CrowdFit.over;
    return (
      row: row,
      hill: row,
      feet: Offset(x, hill.at(x)),
      name: Offset(x, name),
      cell: Rect.fromLTRB(
        x - fit.pitch / 2,
        hill.crest - 98 * unit,
        x + fit.pitch / 2,
        name + fit.nameHeight + CrowdFit.under - 2,
      ),
    );
  }

  /// On their own hill and behind the next one.
  Spot _besideSpot(int i, int row) {
    final left = (width - fit.across * fit.pitch) / 2;
    final from = left + i % fit.across * fit.pitch;
    final x = from + CrowdFit.elbows / 2 * unit;
    final own = hills[row];
    final next = hills[row + 1];
    final name = from + fit.besideName;
    final middle = (own.at(name) + next.at(name)) / 2;
    return (
      row: row,
      hill: row + 1,
      feet: Offset(x, next.at(x)),
      name: Offset(name, middle - fit.nameHeight / 2),
      cell: Rect.fromLTRB(
        math.max(0, from - 10),
        own.crest + 1,
        from + fit.pitch - 11,
        next.crest,
      ),
    );
  }

  /// Everybody who stands behind hill [i].
  Iterable<int> behind(int i) sync* {
    for (final (n, spot) in spots.indexed) {
      if (spot.hill == i) yield n;
    }
  }

  /// How much deeper the colour of hill [i] is than that of the farthest, and
  /// that of the ground, which comes after the last of them. Stripes take turns,
  /// like fields.
  double tone(int i) => fit.beside && i < hills.length
      ? i.isEven
            ? 0
            : .13
      : math.min(i, 3) * .12;

  /// Where the sun is when person [i] is picked.
  Offset sunBehind(int i) => spots[i].feet - Offset(0, sunHeight * unit);

  @override
  bool operator ==(Object other) =>
      other is CrowdPlan &&
      other.fit == fit &&
      other.width == width &&
      other.top == top &&
      other.air == air;

  @override
  int get hashCode => Object.hash(fit, width, top, air);
}
