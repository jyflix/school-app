import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';

/// What one class's window shows.
typedef ClassWindow = ({
  String classId,

  /// The subject they have, or null in a break and outside school hours.
  String? subjectId,

  /// Nobody is there to teach it.
  bool noTeacher,

  /// The blind goes up once the register is in.
  bool blind,
});

/// The school from the outside. Every class has a window that shows what it is
/// having at one minute of the day, and the tower's clock says which minute.
class SchoolFront extends StatelessWidget {
  const SchoolFront({
    super.key,
    required this.windows,
    required this.minute,
    required this.isOpen,
    required this.onTap,
  });

  /// In class order. The youngest are on the ground floor.
  final List<ClassWindow> windows;
  final int minute;

  /// False at night and at the weekend, when the windows are dark.
  final bool isOpen;
  final void Function(String classId) onTap;

  static const _side = 10.0;
  static const _tower = 54.0;
  static const _rise = 30.0;
  static const _roof = 8.0;
  static const _floor = 46.0;
  static const _gap = 7.0;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final floors = (windows.length / 4).ceil();
    final height = _rise + _roof + floors * _floor + _gap + 5;
    // The names are part of a picture that cannot grow much wider.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.25,
      child: SizedBox(
        height: height,
        child: LayoutBuilder(
          builder: (context, box) {
            final wing = (box.maxWidth - _side * 2 - _tower) / 2;
            final slot = (wing - _gap) / 2;
            return Stack(
              children: [
                Positioned.fill(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(
                      begin: TimetableStore.dayStart.toDouble(),
                      end: minute.toDouble(),
                    ),
                    duration: context.motion(Motion.slow),
                    curve: Motion.enter,
                    builder: (context, at, _) => CustomPaint(
                      painter: _SchoolPainter(
                        minute: at,
                        wall: p.wash,
                        tower: Color.lerp(p.wash, p.hill, .22)!,
                        roof: p.hill,
                        // Darker than the roof would be lost at night.
                        dark: p.isDark ? p.hill : p.hillShade,
                        face: p.canvas,
                        ink: p.ink,
                      ),
                    ),
                  ),
                ),
                for (final (i, w) in windows.indexed)
                  Positioned(
                    left:
                        _side +
                        _gap / 2 +
                        slot * (i % 4) +
                        (i % 4 > 1 ? _tower + _gap : 0),
                    top: _rise + _roof + _floor * (floors - 1 - i ~/ 4),
                    width: slot,
                    height: _floor + _gap,
                    child: Pressable(
                      onTap: () => onTap(w.classId),
                      label: _label(w),
                      excludeChildSemantics: true,
                      dip: .94,
                      child: Padding(
                        padding: const EdgeInsets.all(_gap / 2),
                        child: _Pane(w, order: i, isOpen: isOpen),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  static String _label(ClassWindow w) => [
    w.classId,
    if (w.subjectId case final id?) DirectoryStore.subject(id).name,
    if (w.noTeacher) 'no teacher',
    if (w.blind) 'register not in yet',
  ].join(', ');
}

/// A window: the class's name, what it is having, and a blind.
class _Pane extends StatelessWidget {
  const _Pane(this.window, {required this.order, required this.isOpen});

  final ClassWindow window;
  final int order;
  final bool isOpen;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final down = window.blind && !window.noTeacher;
    final subject = isOpen ? window.subjectId : null;
    final (icon, color) = switch (subject) {
      _ when down && isOpen => (Symbols.more_horiz_rounded, p.inkSoft),
      null => (null, p.inkSoft),
      _ when window.noTeacher => (Symbols.person_alert_rounded, p.warnText),
      final id => (SubjectLook.of(id).icon, SubjectLook.of(id).color),
    };
    return AnimatedContainer(
      duration: context.motion(Motion.base),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: !isOpen
            ? Color.lerp(p.wash, p.hill, .3)
            : window.noTeacher
            ? p.tint(p.warn, .3)
            : p.canvas,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 1, end: down ? 1 : 0),
            duration: context.motion(Motion.slow + Motion.stagger * order),
            curve: Motion.move,
            builder: (context, t, _) => CustomPaint(
              painter: _BlindPainter(
                down: t,
                color: Color.lerp(p.canvas, p.hill, .3)!,
                line: Color.lerp(p.canvas, p.hill, .46)!,
              ),
            ),
          ),
          Center(
            // Shrinks a little on the narrowest phones.
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: icon == null ? 0 : 5,
                  children: [
                    if (icon != null)
                      Swap(
                        value: icon,
                        alignment: Alignment.center,
                        child: Icon(icon, color: color, size: 20, fill: 1),
                      ),
                    _name(context, isOpen ? p.ink : Colors.white),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _name(BuildContext context, Color color) => Text(
    window.classId,
    maxLines: 1,
    softWrap: false,
    style: context.type.label.copyWith(fontSize: 14, color: color),
  );
}

/// A blind in front of a window, hanging [down] by some part of its height.
class _BlindPainter extends CustomPainter {
  const _BlindPainter({
    required this.down,
    required this.color,
    required this.line,
  });

  final double down;
  final Color color;
  final Color line;

  @override
  void paint(Canvas canvas, Size size) {
    if (down == 0) return;
    final end = size.height * down;
    canvas.drawRect(
      Rect.fromLTRB(0, 0, size.width, end),
      Paint()..color = color,
    );
    final slat = Paint()
      ..color = line
      ..strokeWidth = 1.2;
    for (var y = end; y > 0; y -= 7) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), slat);
    }
  }

  @override
  bool shouldRepaint(_BlindPainter old) =>
      old.down != down || old.color != color || old.line != line;
}

class _SchoolPainter extends CustomPainter {
  const _SchoolPainter({
    required this.minute,
    required this.wall,
    required this.tower,
    required this.roof,
    required this.dark,
    required this.face,
    required this.ink,
  });

  final double minute;
  final Color wall;
  final Color tower;
  final Color roof;
  final Color dark;
  final Color face;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    const side = SchoolFront._side;
    const rise = SchoolFront._rise;
    const half = SchoolFront._tower / 2;
    final ground = size.height - 5;
    final middle = size.width / 2;
    final fill = Paint();

    // The two wings under one flat roof.
    canvas.drawRect(
      Rect.fromLTRB(side, rise + 4, size.width - side, ground),
      fill..color = wall,
    );
    canvas.drawRRect(
      RRect.fromLTRBR(
        side - 5,
        rise,
        size.width - side + 5,
        rise + SchoolFront._roof,
        const Radius.circular(3),
      ),
      fill..color = roof,
    );

    // The tower stands in front of them.
    canvas
      ..drawRect(
        Rect.fromLTRB(middle - half, 18, middle + half, ground),
        fill..color = tower,
      )
      ..drawPath(
        Path()
          ..moveTo(middle - half - 6, 19)
          ..lineTo(middle, 0)
          ..lineTo(middle + half + 6, 19)
          ..close(),
        fill..color = dark,
      );

    // The door, under an arch.
    canvas
      ..drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTRB(middle - 13, ground - 36, middle + 13, ground),
          topLeft: const Radius.circular(13),
          topRight: const Radius.circular(13),
        ),
        fill..color = dark,
      )
      ..drawLine(
        Offset(middle, ground - 36),
        Offset(middle, ground),
        Paint()
          ..color = tower
          ..strokeWidth = 1.6,
      )
      ..drawRRect(
        RRect.fromLTRBR(
          0,
          ground,
          size.width,
          size.height,
          const Radius.circular(3),
        ),
        fill..color = roof,
      );

    _clock(canvas, Offset(middle, 41));
  }

  void _clock(Canvas canvas, Offset at) {
    const r = 14.5;
    canvas
      ..drawCircle(at, r + 2.4, Paint()..color = dark)
      ..drawCircle(at, r, Paint()..color = face);
    final hand = Paint()
      ..color = ink
      ..strokeCap = StrokeCap.round;
    void draw(double turn, double length, double width) => canvas.drawLine(
      at,
      at +
          Offset(math.sin(turn * math.pi * 2), -math.cos(turn * math.pi * 2)) *
              length,
      hand..strokeWidth = width,
    );
    draw(minute / 720, 6.8, 2.6);
    draw(minute / 60, 10.4, 2);
  }

  @override
  bool shouldRepaint(_SchoolPainter old) =>
      old.minute != minute || old.wall != wall || old.ink != ink;
}
