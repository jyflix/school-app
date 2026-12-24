import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';

/// The paper and metal visitor badges are made of.
@immutable
class BadgeInk {
  const BadgeInk._(this.paper, this.metal, this.metalShade);

  factory BadgeInk.of(BuildContext context) => context.colors.isDark
      ? const BadgeInk._(
          Color(0xFFE6DDC8),
          Color(0xFF9AA3B2),
          Color(0xFF6D7688),
        )
      : const BadgeInk._(
          Color(0xFFF8F1E0),
          Color(0xFFA9B2C0),
          Color(0xFF77818F),
        );

  final Color paper;
  final Color metal;
  final Color metalShade;

  /// Lettering on the paper, by day and by night.
  static const ink = Color(0xFF26242C);
  static const inkSoft = Color(0xFF5C574F);
}

/// A visitor's paper badge, held by a metal clip.
class VisitorBadge extends StatelessWidget {
  const VisitorBadge(
    this.visitor, {
    super.key,
    this.width = 148,
    this.clip = 1,
    this.fall = 0,
  });

  final Visitor visitor;
  final double width;

  /// How far the clip has closed, 0 to 1. Null leaves it off.
  final double? clip;

  /// How far the paper has dropped out of the clip, 0 to 1.
  final double fall;

  /// Drawn at this size and scaled, so it looks the same everywhere.
  static const _size = Size(200, 280);
  static const _top = 28.0;

  /// Height for a width of one.
  static const ratio = 280 / 200;

  /// Where the paper starts, as a share of the height. The clip is above it.
  static const paperTop = _top / 280;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    height: width * ratio,
    child: FittedBox(
      child: SizedBox.fromSize(
        size: _size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              top: _top,
              left: 0,
              right: 0,
              bottom: 0,
              child: fall == 0
                  ? _Paper(visitor)
                  : Opacity(
                      opacity: (1.4 - fall * 1.4).clamp(0, 1),
                      child: Transform.translate(
                        offset: Offset(0, fall * 190),
                        child: Transform.rotate(
                          angle: fall * .22,
                          child: _Paper(visitor),
                        ),
                      ),
                    ),
            ),
            if (clip case final closed?)
              Positioned.fill(child: BadgeClip(closed: closed)),
          ],
        ),
      ),
    ),
  );
}

class _Paper extends StatelessWidget {
  const _Paper(this.visitor);

  final Visitor visitor;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final host = context.read<DirectoryStore>().nameOf(visitor.hostId);
    TextStyle small(Color color) =>
        type.caption.copyWith(fontSize: 14.5, height: 1.2, color: color);
    return MediaQuery.withNoTextScaling(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(15),
        child: ColoredBox(
          color: BadgeInk.of(context).paper,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                height: 88,
                color: p.hill,
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 9),
                        child: Text(
                          'VISITOR',
                          maxLines: 1,
                          style: type.caption.copyWith(
                            fontSize: 15,
                            letterSpacing: 1.6,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                    Text(
                      '${visitor.badge}',
                      style: type.figure.copyWith(
                        fontSize: 58,
                        height: 1,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 12, 13),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          visitor.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: type.title.copyWith(
                            fontSize: 25,
                            height: 1.08,
                            color: BadgeInk.ink,
                          ),
                        ),
                      ),
                      Text('Seeing', style: small(BadgeInk.inkSoft)),
                      Text(
                        host,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: type.row.copyWith(
                          fontSize: 18,
                          height: 1.25,
                          color: BadgeInk.ink,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        'In at ${context.fmt.time(visitor.arrivedAt)}',
                        maxLines: 1,
                        style: small(BadgeInk.inkSoft),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The metal clip on its own, in the same box as the badge it holds.
class BadgeClip extends StatelessWidget {
  const BadgeClip({super.key, required this.closed});

  final double closed;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.fitWidth,
    alignment: Alignment.topCenter,
    child: CustomPaint(
      size: VisitorBadge._size,
      painter: _ClipPainter(BadgeInk.of(context), closed),
    ),
  );
}

/// A clip seen from the front. Its lip comes down over the paper as it closes.
class _ClipPainter extends CustomPainter {
  const _ClipPainter(this.ink, this.closed);

  final BadgeInk ink;
  final double closed;

  @override
  void paint(Canvas canvas, Size size) {
    final x = size.width / 2;
    final metal = Paint()..color = ink.metal;
    final shade = Paint()..color = ink.metalShade;
    canvas
      ..drawCircle(
        Offset(x, 7),
        5.5,
        Paint()
          ..color = ink.metalShade
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4,
      )
      ..drawPath(
        Path()
          ..moveTo(x - 17, 11)
          ..lineTo(x + 17, 11)
          ..lineTo(x + 27, 34)
          ..lineTo(x - 27, 34)
          ..close(),
        metal,
      )
      ..drawCircle(Offset(x, 22), 3.5, shade);
    // Open, the lip is lifted and seen almost edge on.
    final top = 16 + closed * 15;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(x - 34, top, x + 34, top + 6 + closed * 9),
        const Radius.circular(4),
      ),
      shade,
    );
  }

  @override
  bool shouldRepaint(_ClipPainter old) =>
      old.closed != closed || old.ink != ink;
}

/// A badge in one of the two places it flies between: the printer and the rail.
class BadgeHero extends StatelessWidget {
  const BadgeHero({
    super.key,
    required this.place,
    required this.visitor,
    required this.child,
  });

  /// The page the badge lands on, so two rails never claim the same one.
  final String place;
  final Visitor visitor;
  final Widget child;

  /// How long the way to the rail takes.
  static const flight = Duration(milliseconds: 620);

  @override
  Widget build(BuildContext context) => context.calm
      ? child
      : Hero(
          tag: ('badge', place, visitor.id),
          curve: Curves.linear,
          createRectTween: (from, to) => _HangPath(begin: from, end: to),
          flightShuttleBuilder: (_, _, _, _, _) => Material(
            type: MaterialType.transparency,
            child: LayoutBuilder(
              builder: (context, box) =>
                  VisitorBadge(visitor, width: box.maxWidth),
            ),
          ),
          child: child,
        );
}

/// Carried to just above its hook, then dropped onto it.
class _HangPath extends RectTween {
  _HangPath({super.begin, super.end});

  static const _above = 24.0;
  static const _over = .76;

  @override
  Rect lerp(double t) {
    final carried = Motion.move.transform(math.min(1, t / _over));
    final dropped = Curves.easeInQuad.transform(
      ((t - _over) / (1 - _over)).clamp(0.0, 1.0),
    );
    return Rect.lerp(
      begin,
      end!.shift(const Offset(0, -_above)),
      carried,
    )!.shift(Offset(0, dropped * _above));
  }
}

/// A badge number on a scrap of the same paper, for lists.
class BadgeNumber extends StatelessWidget {
  const BadgeNumber(this.number, {super.key});

  final int number;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Badge $number',
    excludeSemantics: true,
    child: Container(
      width: 42,
      height: 48,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: BadgeInk.of(context).paper,
        borderRadius: BorderRadius.circular(7),
        border: Border(top: BorderSide(color: context.colors.hill, width: 9)),
      ),
      alignment: Alignment.center,
      child: Text(
        '$number',
        textScaler: TextScaler.noScaling,
        style: context.type.number.copyWith(
          fontSize: 21,
          height: 1,
          color: BadgeInk.ink,
        ),
      ),
    ),
  );
}
