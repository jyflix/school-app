import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/today_frame.dart';
import '../../core/core.dart';
import '../../data/data.dart';

/// A child standing on the school's hill, under the sky as it is right now.
class ChildPortrait extends StatelessWidget {
  const ChildPortrait(this.child, {super.key});

  final Student child;

  static const _face = 92.0;
  static const _horizon = 84.0;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final minute = context.select((SchoolClock c) => c.minuteOfDay);
    final room = context.watch<DirectoryStore>().classById(child.classId).room;
    final small = type.small.copyWith(
      color: Colors.white.withValues(alpha: .88),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(Corners.panel),
      child: LayoutBuilder(
        builder: (context, box) => CustomPaint(
          painter: SkyPainter(
            t: TodayFrame.dial.positionOf(minute),
            arc: SunArc(
              width: box.maxWidth,
              top: 26,
              horizon: _horizon,
              inset: 46,
            ),
            hill: p.hill,
            hillShade: p.hillShade,
            dark: p.isDark,
            sunRadius: 17,
            showSundial: false,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, _horizon - 34, 18, 18),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                  child: Avatar(child, size: _face),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 44),
                      Text(
                        'Class ${child.classId}',
                        style: type.title.copyWith(color: Colors.white),
                      ),
                      Text('Roll ${child.roll}, $room', style: small),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Container(
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              color: child.house.color,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2),
                            ),
                            child: Icon(
                              child.house.icon,
                              size: 13,
                              fill: 1,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${child.house.label} house',
                              style: small.copyWith(color: Colors.white),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
