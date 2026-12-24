import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';

/// The picture and cloth colour of a club's patch.
final class ClubLook {
  const ClubLook(this.name, this.icon, this.color);

  /// What the picture shows, for choosing one.
  final String name;
  final IconData icon;

  /// Dark enough for a white picture, in light and dark mode.
  final Color color;

  static const all = <String, ClubLook>{
    'garden': ClubLook(
      'Plant',
      Symbols.potted_plant_rounded,
      Color(0xFF2F7D3B),
    ),
    'robot': ClubLook('Robot', Symbols.smart_toy_rounded, Color(0xFF5B4BC4)),
    'music': ClubLook('Music', Symbols.music_note_rounded, Color(0xFFB73A72)),
    'chess': ClubLook('Chess', Symbols.chess_knight_rounded, Color(0xFF3B4457)),
    'football': ClubLook(
      'Ball',
      Symbols.sports_soccer_rounded,
      Color(0xFFBC4A14),
    ),
    'drama': ClubLook(
      'Masks',
      Symbols.theater_comedy_rounded,
      Color(0xFFB02A37),
    ),
    'art': ClubLook('Brush', Symbols.brush_rounded, Color(0xFF0A7C78)),
    'debate': ClubLook(
      'Voice',
      Symbols.record_voice_over_rounded,
      Color(0xFF1F63B5),
    ),
    'code': ClubLook('Code', Symbols.code_rounded, Color(0xFF39527A)),
    'camera': ClubLook(
      'Camera',
      Symbols.photo_camera_rounded,
      Color(0xFF6B4A8A),
    ),
    'cook': ClubLook('Cooking', Symbols.cookie_rounded, Color(0xFF8A5A1C)),
    'hike': ClubLook('Hiking', Symbols.hiking_rounded, Color(0xFF4F6B22)),
    'help': ClubLook(
      'Helping hands',
      Symbols.volunteer_activism_rounded,
      Color(0xFFA63A5B),
    ),
    'star': ClubLook('Star', Symbols.star_rounded, Color(0xFF7A5A00)),
  };

  static ClubLook of(Club club) => all[club.emblem] ?? all['star']!;
}

/// A round cloth patch. When [sewn] turns on, a needle runs round the edge and
/// leaves the stitches behind; when it turns off they are unpicked.
class ClubPatch extends StatefulWidget {
  const ClubPatch(
    this.look, {
    super.key,
    required this.sewn,
    this.size = 56,
    this.animate = false,
  });

  final ClubLook look;
  final bool sewn;
  final double size;

  /// Whether a change of [sewn] is played. Small patches in lists just change.
  final bool animate;

  @override
  State<ClubPatch> createState() => _ClubPatchState();
}

class _ClubPatchState extends State<ClubPatch>
    with SingleTickerProviderStateMixin {
  late final AnimationController _thread = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
    value: widget.sewn ? 1 : 0,
  );

  @override
  void didUpdateWidget(ClubPatch old) {
    super.didUpdateWidget(old);
    if (old.sewn == widget.sewn) return;
    final to = widget.sewn ? 1.0 : 0.0;
    if (!widget.animate || context.calm) {
      _thread.value = to;
    } else {
      _thread.animateTo(
        to,
        duration: Duration(milliseconds: widget.sewn ? 1500 : 600),
        curve: Curves.easeInOut,
      );
    }
  }

  @override
  void dispose() {
    _thread.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: AnimatedBuilder(
      animation: _thread,
      builder: (context, icon) {
        final t = _thread.value;
        // Loose patches sit a little crooked, and pull straight as they are
        // sewn down.
        return Transform.rotate(
          angle: widget.animate ? (1 - Curves.easeOut.transform(t)) * -.16 : 0,
          child: CustomPaint(
            size: Size.square(widget.size),
            painter: _PatchPainter(
              color: widget.look.color,
              thread: t,
              needle: _thread.isAnimating && widget.sewn,
            ),
            child: SizedBox.square(dimension: widget.size, child: icon),
          ),
        );
      },
      child: Icon(
        widget.look.icon,
        size: widget.size * .5,
        fill: 1,
        color: Colors.white,
      ),
    ),
  );
}

class _PatchPainter extends CustomPainter {
  _PatchPainter({
    required this.color,
    required this.thread,
    required this.needle,
  });

  final Color color;

  /// How much of the edge is stitched, 0 to 1.
  final double thread;
  final bool needle;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    canvas.drawCircle(c, r, Paint()..color = color);
    // The merrowed rim every cloth patch has.
    canvas.drawCircle(
      c,
      r * .955,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * .09
        ..color = Color.lerp(color, Colors.black, .22)!,
    );
    final count = size.width < 80 ? 18 : 28;
    final ring = Rect.fromCircle(center: c, radius: r * .8);
    final step = math.pi * 2 / count;
    final stitch = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = math.max(1.4, r * .045)
      ..color = Colors.white.withValues(alpha: .92);
    for (var i = 0; i < count; i++) {
      final part = (thread * count - i).clamp(0.0, 1.0);
      if (part == 0) break;
      canvas.drawArc(
        ring,
        -math.pi / 2 + i * step,
        step * .58 * part,
        false,
        stitch,
      );
    }
    if (needle && thread < 1) {
      final angle = -math.pi / 2 + thread * math.pi * 2;
      final tip = c + Offset(math.cos(angle), math.sin(angle)) * r * .8;
      final along = angle + math.pi / 2 - .5;
      final tail = tip - Offset(math.cos(along), math.sin(along)) * r * .55;
      canvas.drawLine(
        tail,
        tip,
        Paint()
          ..strokeWidth = r * .07
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xFFDDE3EE),
      );
    }
  }

  @override
  bool shouldRepaint(_PatchPainter old) =>
      old.thread != thread || old.color != color || old.needle != needle;
}

/// The strip of cloth a student's patches are sewn onto.
class PatchSash extends StatelessWidget {
  const PatchSash(this.clubs, {super.key, required this.onTap});

  final List<Club> clubs;
  final ValueChanged<Club> onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return Container(
      decoration: BoxDecoration(
        color: p.wash,
        borderRadius: BorderRadius.circular(Corners.panel),
      ),
      child: CustomPaint(
        painter: _SeamPainter(p.accent.withValues(alpha: .45)),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 26, horizontal: 22),
          child: Wrap(
            spacing: 18,
            runSpacing: 18,
            alignment: WrapAlignment.center,
            children: [
              for (final (i, club) in clubs.indexed)
                Reveal(
                  key: ValueKey(club.id),
                  order: i,
                  from: const Offset(0, -20),
                  scale: 1.3,
                  child: Pressable(
                    onTap: () => onTap(club),
                    label: club.name,
                    radius: 40,
                    child: ClubPatch(ClubLook.of(club), sewn: true, size: 76),
                  ),
                ),
              // Room for more, so the sash never looks finished.
              for (var i = clubs.length; i < 3; i++)
                ExcludeSemantics(
                  child: CustomPaint(
                    size: const Size.square(76),
                    painter: _EmptyPatch(p.accent.withValues(alpha: .4)),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Two lines of stitching along the edges of the sash.
class _SeamPainter extends CustomPainter {
  _SeamPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (final y in [9.0, size.height - 9]) {
      for (var x = 20.0; x < size.width - 24; x += 12) {
        canvas.drawLine(Offset(x, y), Offset(x + 6, y), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_SeamPainter old) => old.color != color;
}

class _EmptyPatch extends CustomPainter {
  _EmptyPatch(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..color = color;
    const count = 20;
    const step = math.pi * 2 / count;
    final ring = (Offset.zero & size).deflate(2);
    for (var i = 0; i < count; i++) {
      canvas.drawArc(ring, i * step, step * .5, false, paint);
    }
  }

  @override
  bool shouldRepaint(_EmptyPatch old) => old.color != color;
}
