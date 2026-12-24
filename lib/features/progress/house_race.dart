import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'student_scope.dart';

/// Where one house stands.
typedef Standing = ({House house, int points});

/// The house race: four lanes from the hills up into the night sky.
///
/// All four set off together. Last place stops first and first place arrives
/// last, so nobody knows who won until the end. How high a marker is always
/// matches the number beside it.
class HouseRace extends StatefulWidget {
  const HouseRace({
    super.key,
    required this.race,
    this.marked = const {},
    this.onArrive,
  });

  /// First to last.
  final List<Standing> race;

  /// Houses to point out, each with the word to use, such as "Yours".
  final Map<House, String> marked;

  /// Called with the number of houses home so far, last place first.
  final ValueChanged<int>? onArrive;

  @override
  State<HouseRace> createState() => HouseRaceState();
}

/// Lets the page run the race again.
class HouseRaceState extends State<HouseRace>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3700),
  )..addListener(_feel);
  bool _started = false;
  int _home = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (context.calm) {
      _controller.value = 1;
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => widget.onArrive?.call(_Lane.ends.length),
      );
    } else {
      _controller.forward();
    }
  }

  /// Runs it from the start.
  void again() {
    _home = 0;
    _controller.forward(from: 0);
  }

  /// A tick as each house arrives, and a stronger one for the winner.
  void _feel() {
    final home = _Lane.ends.where((end) => _controller.value >= end).length;
    if (home <= _home) return;
    _home = home;
    if (context.calm) return;
    home == _Lane.ends.length ? Haptic.success(context) : Haptic.tick(context);
    widget.onArrive?.call(home);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.35);
    final phone = MediaQuery.sizeOf(context);
    return Semantics(
      container: true,
      image: true,
      label: [
        for (final (i, s) in widget.race.indexed)
          '${ordinal(i + 1)}, ${s.house.label}, '
              '${Fmt.count(s.points, 'point')}'
              '${switch (widget.marked[s.house]) {
                final String words => ', $words',
                null => '',
              }}',
      ].join('. '),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Corners.panel),
        child: RepaintBoundary(
          child: CustomPaint(
            size: Size(double.infinity, math.min(480, phone.height * .56)),
            painter: _RacePainter(
              run: _controller,
              lanes: [
                for (final house in House.values)
                  if (widget.race.indexWhere((s) => s.house == house)
                      case final place when place >= 0)
                    _Lane(
                      house: house,
                      points: widget.race[place].points,
                      place: place,
                      mark: widget.marked[house],
                    ),
              ],
              number: type.number.copyWith(
                color: Colors.white,
                fontSize: scaler.scale(19),
                fontWeight: FontWeight.w800,
              ),
              name: type.small.copyWith(
                color: Colors.white,
                fontSize: scaler.scale(14),
                fontWeight: FontWeight.w700,
              ),
              small: type.caption.copyWith(
                color: Colors.white.withValues(alpha: .72),
                fontSize: scaler.scale(12),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Lane {
  const _Lane({
    required this.house,
    required this.points,
    required this.place,
    required this.mark,
  });

  final House house;
  final int points;

  /// 0 for first.
  final int place;
  final String? mark;

  /// When each place is home, first to last, as a share of the whole run.
  static const ends = [.86, .69, .56, .46];

  /// The later a house finishes, the slower it sets off, so the winner has to
  /// come from behind.
  static const _paces = [
    Cubic(.52, .02, .34, 1),
    Cubic(.42, .08, .34, 1),
    Cubic(.3, .24, .36, 1),
    Cubic(.18, .42, .4, 1),
  ];

  /// How much of its own distance it has covered at [t].
  double covered(double t) =>
      _paces[place].transform((t / ends[place]).clamp(0.0, 1.0));

  /// 0 until it is home, then 1 shortly after.
  double home(double t) => ((t - ends[place]) / .1).clamp(0.0, 1.0);
}

class _RacePainter extends CustomPainter {
  _RacePainter({
    required this.run,
    required this.lanes,
    required this.number,
    required this.name,
    required this.small,
  }) : super(repaint: run);

  final Animation<double> run;
  final List<_Lane> lanes;
  final TextStyle number;
  final TextStyle name;
  final TextStyle small;

  static const _sky = Color(0xFF141B3D);
  static const _glow = Color(0xFF1C2654);
  static const _far = Color(0xFF263468);
  static const _hill = Color(0xFF0D3B46);
  static const _near = Color(0xFF082B34);

  @override
  void paint(Canvas canvas, Size size) {
    final t = run.value;
    final w = size.width, h = size.height;
    final line = name.fontSize! * 1.3;
    final foot = h - line * (lanes.any((l) => l.mark != null) ? 4.1 : 3.2);
    final top = number.fontSize! * 1.3 + 46;
    final most = lanes.fold(1, (m, l) => math.max(m, l.points));
    double height(double points) => foot - (foot - top) * points / most;

    _background(canvas, size, foot, t);
    _marks(canvas, w, most, height);
    final gutter = _text('$most', small, 60).width + 18;
    final wide = (w - gutter - 8) / lanes.length;
    final names = _sameSize([for (final l in lanes) l.house.label], wide - 6);
    for (final (i, lane) in lanes.indexed) {
      final x = gutter + wide * (i + .5);
      if (lane.mark != null) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTRB(x - wide / 2 + 3, 12, x + wide / 2 - 3, h - 10),
            const Radius.circular(16),
          ),
          Paint()..color = Colors.white.withValues(alpha: .09),
        );
      }
      _lane(canvas, lane, x, wide, foot, height, t, names, line);
    }
  }

  void _background(Canvas canvas, Size size, double foot, double t) {
    final w = size.width, h = size.height;
    canvas.drawRect(Offset.zero & size, Paint()..color = _sky);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * .5, foot + 30),
        width: w * 1.9,
        height: (foot - 20) * 1.15,
      ),
      Paint()..color = _glow,
    );
    // The stars sink a little while the houses climb.
    final sink = Curves.easeInOut.transform(t) * 34;
    final random = math.Random(4);
    for (var i = 0; i < 46; i++) {
      final at = Offset(
        random.nextDouble() * w,
        (random.nextDouble() * (foot + 20) - 30 + sink) % (foot + 10),
      );
      final r = .7 + random.nextDouble() * 1.1;
      final color = Colors.white.withValues(
        alpha: .35 + random.nextDouble() * .45,
      );
      // A star next to a number on the scale could be read as part of it.
      if (at.dx < 48) continue;
      i % 9 == 0
          ? _twinkle(canvas, at, r * 2.6, color)
          : canvas.drawCircle(at, r, Paint()..color = color);
    }
    Path ridge(double base, double swell, double phase) {
      final path = Path()..moveTo(0, h);
      for (var x = 0.0; x <= w + 8; x += 8) {
        path.lineTo(x, base + math.sin(x / w * math.pi * 2 + phase) * swell);
      }
      return path
        ..lineTo(w, h)
        ..close();
    }

    canvas
      ..drawPath(ridge(foot - 16, 16, .6), Paint()..color = _far)
      ..drawPath(ridge(foot + 4, 8, 2.6), Paint()..color = _hill)
      ..drawPath(ridge(foot + 40, 7, 4.4), Paint()..color = _near);
  }

  /// A thin line at every round number, so heights can be compared.
  void _marks(
    Canvas canvas,
    double w,
    int most,
    double Function(double) height,
  ) {
    final step = [
      for (final s in const [5, 10, 20, 50, 100, 200, 500, 1000, 2000, 5000])
        if (most / s <= 5) s,
    ].firstOrNull;
    if (step == null) return;
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: .16)
      ..strokeWidth = 1;
    for (var v = step; v <= most; v += step) {
      final y = height(v.toDouble());
      final label = _text('$v', small, 60);
      final left = 12 + label.width + 6;
      for (var x = left; x < w - 10; x += 8) {
        canvas.drawLine(Offset(x, y), Offset(x + 3, y), paint);
      }
      label.paint(canvas, Offset(12, y - label.height / 2));
    }
  }

  void _lane(
    Canvas canvas,
    _Lane lane,
    double x,
    double wide,
    double foot,
    double Function(double) height,
    double t,
    TextStyle names,
    double line,
  ) {
    final color = lane.house.color;
    final now = lane.points * lane.covered(t);
    final home = lane.home(t);
    final at = Offset(x, height(now) - 4);
    final r = math.min(23.0, wide * .33);

    // The trail: three flat tapers, one inside the other.
    for (final (share, alpha) in [(.86, .26), (.52, .5), (.2, 1.0)]) {
      canvas.drawPath(
        Path()
          ..moveTo(x - r * share, at.dy)
          ..lineTo(x + r * share, at.dy)
          ..lineTo(x + r * share * .28, foot + 6)
          ..lineTo(x - r * share * .28, foot + 6)
          ..close(),
        Paint()..color = color.withValues(alpha: alpha),
      );
    }

    if (lane.place == 0 && home > 0 && home < 1) _burst(canvas, at, r, home);

    // Lands with a small overshoot.
    final grow = 1 + math.sin(home * math.pi) * .16;
    canvas
      ..drawCircle(at, (r + 3) * grow, Paint()..color = Colors.white)
      ..drawCircle(at, r * grow, Paint()..color = color);
    _icon(canvas, lane.house.icon, at, r * 1.16 * grow, on: color);

    final points = _text('${now.round()}', number, wide + 10);
    points.paint(
      canvas,
      Offset(x - points.width / 2, at.dy - r - 6 - points.height),
    );

    // On the hill: the place once it is known, then the name.
    var y = foot + line * .5;
    if (home > 0) {
      final place = _text(
        ordinal(lane.place + 1),
        number.copyWith(fontSize: number.fontSize! * 1.12),
        wide,
      );
      final s = Motion.pop.transform(home);
      canvas
        ..save()
        ..translate(x, y + place.height / 2)
        ..scale(s);
      place.paint(canvas, -place.size.center(Offset.zero));
      canvas.restore();
    }
    y += line * 1.35;
    final label = _text(lane.house.label, names, wide);
    label.paint(canvas, Offset(x - label.width / 2, y));
    if (lane.mark case final mark?) {
      final words = _text(mark, small.copyWith(color: Colors.white), wide - 8);
      words.paint(canvas, Offset(x - words.width / 2, y + line));
    }
  }

  /// The names in one size, small enough for the longest.
  TextStyle _sameSize(List<String> words, double width) {
    final widest = [
      for (final word in words) _text(word, name, double.infinity).width,
    ].reduce(math.max);
    return widest <= width
        ? name
        : name.copyWith(fontSize: name.fontSize! * width / widest);
  }

  /// Small stars thrown out as the winner arrives.
  void _burst(Canvas canvas, Offset at, double r, double t) {
    final out = Curves.easeOutCubic.transform(t);
    for (var i = 0; i < 12; i++) {
      final angle = i * math.pi / 6 + .2;
      final far = r + 8 + out * (i.isEven ? 46 : 30);
      _twinkle(
        canvas,
        at + Offset(math.sin(angle), -math.cos(angle)) * far,
        (i.isEven ? 6.5 : 4.5) * (1 - t * .8),
        Colors.white.withValues(alpha: 1 - t),
      );
    }
  }

  /// A star with four points.
  void _twinkle(Canvas canvas, Offset at, double r, Color color) {
    final path = Path()..moveTo(at.dx, at.dy - r);
    for (var i = 1; i <= 8; i++) {
      final reach = i.isEven ? r : r * .3;
      final a = i * math.pi / 4;
      path.lineTo(at.dx + math.sin(a) * reach, at.dy - math.cos(a) * reach);
    }
    canvas.drawPath(path..close(), Paint()..color = color);
  }

  void _icon(
    Canvas canvas,
    IconData icon,
    Offset at,
    double size, {
    required Color on,
  }) {
    final glyph = TextPainter(
      textDirection: TextDirection.ltr,
      text: TextSpan(
        text: String.fromCharCode(icon.codePoint),
        style: TextStyle(
          fontFamily: icon.fontFamily,
          package: icon.fontPackage,
          fontSize: size,
          height: 1,
          // The same choice [IconMark] makes for its tiles.
          color: on.computeLuminance() > .34
              ? const Color(0xFF14171F)
              : Colors.white,
          fontVariations: const [
            FontVariation('FILL', 1),
            FontVariation('wght', 600),
          ],
        ),
      ),
    )..layout();
    glyph.paint(canvas, at - glyph.size.center(Offset.zero));
  }

  /// One line of text, made smaller when it would not fit.
  TextPainter _text(String text, TextStyle style, double width) {
    TextPainter lay(TextStyle style) => TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final whole = lay(style);
    return whole.width <= width
        ? whole
        : lay(style.copyWith(fontSize: style.fontSize! * width / whole.width));
  }

  @override
  bool shouldRepaint(_RacePainter old) =>
      old.number != number || !_same(old.lanes, lanes);

  static bool _same(List<_Lane> a, List<_Lane> b) =>
      a.length == b.length &&
      a.indexed.every(
        (e) =>
            e.$2.points == b[e.$1].points &&
            e.$2.place == b[e.$1].place &&
            e.$2.mark == b[e.$1].mark,
      );
}
