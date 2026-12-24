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
    double? brief,
    this.clip = 1,
    this.fall = 0,
  }) : brief = brief ?? (width < legible ? 1 : 0);

  final Visitor visitor;
  final double width;

  /// How far it has changed to its short form, 0 to 1: a large number and the
  /// name. Small badges are short unless told otherwise.
  final double brief;

  /// How far the clip has closed, 0 to 1. Null leaves it off.
  final double? clip;

  /// How far the paper has dropped out of the clip, 0 to 1.
  final double fall;

  /// Narrower than this, the small print could not be read.
  static const legible = 120.0;

  /// Narrower than this, only the number is left.
  static const _nameless = 80.0;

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
                  ? _paper()
                  : Opacity(
                      opacity: (1.4 - fall * 1.4).clamp(0, 1),
                      child: Transform.translate(
                        offset: Offset(0, fall * 190),
                        child: Transform.rotate(
                          angle: fall * .22,
                          child: _paper(),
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

  Widget _paper() => MediaQuery.withNoTextScaling(
    child: Stack(
      fit: StackFit.expand,
      children: [
        if (brief < 1) _Paper(visitor),
        if (brief > 0)
          Opacity(
            opacity: brief,
            child: _BriefPaper(visitor, named: width >= _nameless),
          ),
      ],
    ),
  );
}

/// The paper itself: a coloured head with the number, and lines below it.
class _Sheet extends StatelessWidget {
  const _Sheet({required this.head, required this.top, required this.lines});

  final double head;
  final Widget top;
  final List<Widget> lines;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(15),
    child: ColoredBox(
      color: BadgeInk.of(context).paper,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: head,
            color: context.colors.hill,
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
            child: top,
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 12, 13),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: lines,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _Paper extends StatelessWidget {
  const _Paper(this.visitor);

  final Visitor visitor;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final small = type.caption.copyWith(
      fontSize: 14.5,
      height: 1.2,
      color: BadgeInk.inkSoft,
    );
    return _Sheet(
      head: 88,
      top: Row(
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
      lines: [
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
        Text('Seeing', style: small),
        Text(
          context.read<DirectoryStore>().nameOf(visitor.hostId),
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
          style: small,
        ),
      ],
    );
  }
}

/// The same paper for a small badge: only what can be read at that size.
class _BriefPaper extends StatelessWidget {
  const _BriefPaper(this.visitor, {required this.named});

  final Visitor visitor;
  final bool named;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    return _Sheet(
      head: named ? 122 : 176,
      top: Center(
        child: Text(
          '${visitor.badge}',
          style: type.figure.copyWith(
            fontSize: named ? 88 : 128,
            height: 1,
            color: Colors.white,
          ),
        ),
      ),
      lines: [
        if (named)
          for (final word in visitor.name.split(' ').take(2))
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  word,
                  style: type.title.copyWith(
                    fontSize: 36,
                    height: 1.1,
                    color: BadgeInk.ink,
                  ),
                ),
              ),
            ),
      ],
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
