import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import 'map_ink.dart';
import 'map_layout.dart';
import 'place_labels.dart';

/// A name set in type, ready to be placed on the map.
///
/// The name of somebody's own stop is a flag instead: a pill with their picture
/// in it.
class MapName {
  MapName(this.text, {this.bold = false, this.person});

  final String text;
  final bool bold;

  /// Whose stop this is, for a flag.
  final Person? person;

  /// On one line and, when it has more than one word, on two.
  final _ways = <({TextPainter ink, TextPainter halo})>[];

  static const _size = 13.0;
  static const _flagPad = 5.0;

  /// Across the picture in a flag.
  static const picture = 28.0;

  /// Leaves out the last way to show a flag, which is the picture without the
  /// name.
  List<Size> inFull(List<Size> sizes) =>
      person == null ? sizes : sizes.sublist(0, sizes.length - 1);

  List<Size> measure(AppType type, Palette p, Color land, TextScaler scaler) {
    final flag = person != null;
    final style = type.caption.copyWith(
      fontSize: flag ? _size + 1 : _size,
      height: 1.12,
      fontWeight: bold || flag ? FontWeight.w700 : FontWeight.w600,
      color: p.ink,
    );
    final outline = outlined(style, land, 3.4);
    TextPainter set(String words, TextStyle style) => TextPainter(
      text: TextSpan(text: words, style: style),
      textDirection: TextDirection.ltr,
      textAlign: flag ? TextAlign.left : TextAlign.center,
      textScaler: scaler,
    )..layout();
    for (final words in {text, _broken(text)}) {
      _ways.add((ink: set(words, style), halo: set(words, outline)));
    }
    return [
      for (final w in _ways)
        flag
            ? Size(
                w.ink.width + picture + _flagPad * 2 + 13,
                (w.ink.height + 8).clamp(picture + _flagPad * 2, 200),
              )
            : w.ink.size,
      if (flag) const Size.square(picture + _flagPad * 2),
    ];
  }

  /// The name with its line break nearest the middle.
  static String _broken(String text) {
    final gaps = [
      for (var i = 0; i < text.length; i++)
        if (text[i] == ' ') i,
    ];
    if (gaps.isEmpty) return text;
    final middle = text.length / 2;
    final at = gaps.reduce(
      (a, b) => (a - middle).abs() <= (b - middle).abs() ? a : b,
    );
    return text.replaceRange(at, at + 1, '\n');
  }

  /// Where the picture goes in a flag placed at [box].
  static Rect pictureIn(Rect box) => Rect.fromCenter(
    center: Offset(box.left + _flagPad + picture / 2, box.center.dy),
    width: picture,
    height: picture,
  );

  void paint(Canvas canvas, PlacedLabel place, Offset marker, Palette p) {
    final way = _ways.elementAtOrNull(place.size);
    final box = place.box;
    if (person == null) {
      way?.halo.paint(canvas, box.topLeft);
      way?.ink.paint(canvas, box.topLeft);
      return;
    }
    final shape = RRect.fromRectAndRadius(
      box,
      Radius.circular(box.height.clamp(0, picture + _flagPad * 2) / 2),
    );
    // A short pole from the flag to its stop.
    final foot = Offset(
      marker.dx.clamp(box.left + 14, box.right - 14),
      marker.dy.clamp(box.top + 14, box.bottom - 14),
    );
    final pole = Paint()..strokeWidth = 8;
    canvas
      ..drawLine(marker, foot, pole..color = p.canvas)
      ..drawRRect(shape.inflate(2), Paint()..color = p.canvas)
      ..drawLine(
        marker,
        foot,
        pole
          ..strokeWidth = 4
          ..color = p.accent,
      )
      ..drawRRect(shape, Paint()..color = p.accent)
      ..drawRRect(shape.deflate(2.2), Paint()..color = p.raised);
    if (way == null) return;
    way.ink.paint(
      canvas,
      Offset(
        box.left + _flagPad + picture + 6,
        box.center.dy - way.ink.height / 2,
      ),
    );
  }

  void dispose() {
    for (final w in _ways) {
      w.ink.dispose();
      w.halo.dispose();
    }
    _ways.clear();
  }
}

/// [style] as an outline in [color], to go under the same words so they read on
/// any ground.
TextStyle outlined(TextStyle style, Color color, double width) => TextStyle(
  fontFamily: style.fontFamily,
  fontSize: style.fontSize,
  height: style.height,
  fontWeight: style.fontWeight,
  letterSpacing: style.letterSpacing,
  leadingDistribution: style.leadingDistribution,
  foreground: Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeJoin = StrokeJoin.round
    ..color = color,
);

/// Paints the names of the stops where [places] says.
class NamesPainter extends CustomPainter {
  const NamesPainter({
    required this.names,
    required this.places,
    required this.markers,
    required this.palette,
  });

  final List<MapName> names;
  final List<PlacedLabel> places;
  final List<Offset> markers;
  final Palette palette;

  @override
  void paint(Canvas canvas, Size size) {
    for (final (i, name) in names.indexed) {
      name.paint(canvas, places[i], markers[i], palette);
    }
  }

  @override
  bool shouldRepaint(NamesPainter old) =>
      old.names != names || old.places != places || old.palette != palette;
}

/// Says, once and quietly, that nobody is really being tracked.
class Simulated extends StatelessWidget {
  const Simulated({super.key});

  static const _words = 'Simulated position';
  static const _padding = EdgeInsets.symmetric(horizontal: 7, vertical: 3);

  static TextStyle _style(BuildContext context) => context.type.caption
      .copyWith(fontSize: 11.5, height: 1.2, color: context.colors.inkSoft);

  /// The space it takes up at [scaler].
  static Size measure(BuildContext context, TextScaler scaler) {
    final painter = TextPainter(
      text: TextSpan(text: _words, style: _style(context)),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();
    final size = _padding.inflateSize(painter.size);
    painter.dispose();
    return size;
  }

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: MapInk.of(context.colors).land.withValues(alpha: .86),
      borderRadius: BorderRadius.circular(9),
    ),
    child: Padding(
      padding: _padding,
      child: Text(
        _words,
        maxLines: 1,
        textScaler: MediaQuery.textScalerOf(context)
            .clamp(maxScaleFactor: MapLayout.maxText),
        style: _style(context),
      ),
    ),
  );
}
