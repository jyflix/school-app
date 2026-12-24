import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'bubble.dart';

/// Two ways to get going: a small sunset for the focus timer, and a speech
/// bubble for asking a teacher.
class DeskTiles extends StatelessWidget {
  const DeskTiles(this.me, {super.key});

  final Student me;

  @override
  Widget build(BuildContext context) {
    final stacked = MediaQuery.textScalerOf(context).scale(10) > 13;
    final sunset = _Sunset(me);
    final ask = _Ask(me);
    return stacked
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 14,
            children: [sunset, ask],
          )
        : IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                Expanded(child: sunset),
                Expanded(child: ask),
              ],
            ),
          );
  }
}

class _Sunset extends StatelessWidget {
  const _Sunset(this.me);

  final Student me;

  static const _height = 164.0;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final today = context.select((SchoolClock c) => c.today);
    final done = context.watch<LearningStore>().focusMinutes(
      me.id,
      since: today,
    );
    final words = MediaQuery.textScalerOf(context).scale(48);
    return Pressable(
      onTap: () => context.open(Feature.focus),
      radius: Corners.panel,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Corners.panel),
        child: SizedBox(
          height: _height + words - 48,
          child: LayoutBuilder(
            builder: (context, box) {
              final horizon = box.maxHeight - words - 30;
              return CustomPaint(
                painter: SkyPainter(
                  t: .84,
                  arc: SunArc(
                    width: box.maxWidth,
                    top: 24,
                    horizon: horizon,
                    inset: box.maxWidth * .22,
                  ),
                  hill: p.hill,
                  hillShade: p.hillShade,
                  dark: p.isDark,
                  sunRadius: 17,
                  showSundial: false,
                  drift: .16,
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 12, 14),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Focus timer',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: type.heading.copyWith(color: Colors.white),
                      ),
                      Text(
                        done == 0
                            ? 'Study by a sunset'
                            : '${Fmt.minutes(done)} today',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: type.small.copyWith(color: Colors.white),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Ask extends StatelessWidget {
  const _Ask(this.me);

  final Student me;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final p = context.colors;
    final waiting = context
        .watch<LearningStore>()
        .doubts(studentId: me.id)
        .where((d) => !d.isAnswered)
        .length;
    return Pressable(
      onTap: () => context.open(Feature.questions),
      radius: Corners.panel,
      child: Bubble(
        color: p.wash,
        padding: const EdgeInsets.fromLTRB(16, 16, 14, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '?',
              textScaler: TextScaler.noScaling,
              style: type.figure.copyWith(
                fontSize: 54,
                color: p.isDark ? p.ink : p.accent,
              ),
            ),
            const SizedBox(height: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Ask a teacher', style: type.heading),
                Text(
                  waiting == 0
                      ? 'Stuck on something?'
                      : '$waiting waiting for an answer',
                  style: type.small,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
