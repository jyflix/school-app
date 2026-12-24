import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';

/// A classroom door with the class on it. The light in the window is on only
/// while the class is being taught.
class ClassroomDoor extends StatelessWidget {
  const ClassroomDoor(
    this.label, {
    super.key,
    this.lit = false,
    this.width = 60,
  });

  final String label;
  final bool lit;
  final double width;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return ExcludeSemantics(
      child: SizedBox(
        width: width,
        height: width * 1.42,
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: lit ? 1 : 0),
          duration: context.motion(Motion.scene),
          curve: Motion.move,
          builder: (context, light, child) => CustomPaint(
            painter: _DoorPainter(
              door: p.hill,
              frame: p.hillShade,
              dark: Color.lerp(p.hillShade, Colors.black, .25)!,
              sun: p.sun,
              person: p.onSun,
              light: light,
            ),
            child: child,
          ),
          child: Align(
            alignment: const Alignment(0, .42),
            child: Text(
              label,
              textScaler: TextScaler.noScaling,
              style: context.type.title.copyWith(
                color: Colors.white,
                fontSize: width * .37,
                height: 1,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DoorPainter extends CustomPainter {
  const _DoorPainter({
    required this.door,
    required this.frame,
    required this.dark,
    required this.sun,
    required this.person,
    required this.light,
  });

  final Color door;
  final Color frame;
  final Color dark;
  final Color sun;
  final Color person;

  /// How far the light in the window is on, 0 to 1.
  final double light;

  @override
  void paint(Canvas canvas, Size size) {
    final u = size.width / 60;
    RRect box(double l, double t, double r, double b, double radius) =>
        RRect.fromLTRBAndCorners(
          l * u,
          t * u,
          size.width - r * u,
          size.height - b * u,
          topLeft: Radius.circular(radius * u),
          topRight: Radius.circular(radius * u),
          bottomLeft: Radius.circular(2 * u),
          bottomRight: Radius.circular(2 * u),
        );
    canvas
      ..drawRRect(box(0, 0, 0, 0, 13), Paint()..color = frame)
      ..drawRRect(box(4, 4, 4, 0, 10), Paint()..color = door);

    final window = RRect.fromRectAndRadius(
      Rect.fromLTWH(14 * u, 12 * u, 32 * u, 23 * u),
      Radius.circular(5 * u),
    );
    canvas.drawRRect(window, Paint()..color = Color.lerp(dark, sun, light)!);
    if (light > 0) {
      canvas
        ..save()
        ..clipRRect(window);
      final ink = Paint()..color = person.withValues(alpha: light * .85);
      // The class, looking at the board.
      for (final (x, y) in const [(21.0, 29.0), (30.0, 27.5), (39.0, 29.0)]) {
        canvas
          ..drawCircle(Offset(x * u, y * u), 2.9 * u, ink)
          ..drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH((x - 4.2) * u, (y + 3.6) * u, 8.4 * u, 10 * u),
              Radius.circular(3.6 * u),
            ),
            ink,
          );
      }
      canvas.restore();
    }
    // The handle.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(50 * u, 44 * u, 2.6 * u, 15 * u),
        Radius.circular(1.3 * u),
      ),
      Paint()..color = Colors.white.withValues(alpha: .85),
    );
  }

  @override
  bool shouldRepaint(_DoorPainter old) =>
      old.light != light || old.door != door || old.sun != sun;
}
