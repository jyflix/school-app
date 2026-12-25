import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'cover_plan.dart';

/// A lesson whose teacher is away, and the people who could take it.
///
/// Tap a face and it flies to the name plate, which rolls over to the new name.
class CoverCard extends StatefulWidget {
  const CoverCard(this.cover, {super.key, this.quiet = false});

  final Cover cover;

  /// A plain row, for lessons that already have someone.
  final bool quiet;

  @override
  State<CoverCard> createState() => _CoverCardState();
}

class _CoverCardState extends State<CoverCard> {
  final _seat = GlobalKey();
  final _faces = <String, GlobalKey>{};

  /// Who the plate still names while the next face is in the air, and who that
  /// is. The faces keep their places until it has landed.
  String? _shown;
  String? _flying;
  List<Candidate> _held = const [];
  bool _choosing = false;

  Cover get _cover => widget.cover;

  Future<void> _assign(Staff teacher, List<Candidate> from) async {
    if (_flying != null) return;
    if (teacher.id == _cover.coverTeacherId) {
      setState(() => _choosing = false);
      return;
    }
    final start = rectOf(_faces[teacher.id]!);
    final end = rectOf(_seat);
    setState(() {
      _flying = teacher.id;
      _held = from;
      _shown = _cover.coverTeacherId ?? _cover.absentTeacherId;
    });
    // Saved straight away; only the picture takes its time.
    context.read<TimetableStore>().assignCover(_cover.id, teacher.id);
    if (start != null && end != null) {
      await flyTo(
        context,
        from: start,
        to: end,
        lift: 26,
        duration: const Duration(milliseconds: 460),
        child: Avatar(teacher, size: 52),
      );
    }
    if (!mounted) return;
    Haptic.success(context);
    setState(() {
      _flying = null;
      _choosing = false;
      _shown = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final timetable = context.watch<TimetableStore>();
    final lesson = lessonOf(timetable, _cover);
    if (lesson == null) return const SizedBox.shrink();
    final choices = Unfold(
      open: !_cover.isAssigned || _choosing || _flying != null,
      child: _choices(context, timetable),
    );
    if (widget.quiet) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [_row(context, timetable), choices],
      );
    }
    return Panel(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                SubjectMark(lesson.subjectId),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(coverName(timetable, _cover), style: type.heading),
                      Text(
                        '${coverTime(context, _cover)}, ${lesson.room}',
                        style: type.small,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: _plate(context),
          ),
          choices,
        ],
      ),
    );
  }

  /// Large text leaves no room for anything beside a name.
  bool get _below => context.largeText || context.cramped;

  Widget _change() => AppButton(
    'Change',
    kind: ButtonKind.plain,
    small: true,
    onPressed: () => setState(() => _choosing = true),
  );

  Widget _row(BuildContext context, TimetableStore timetable) {
    final directory = context.watch<DirectoryStore>();
    final id = _shown ?? _cover.coverTeacherId ?? _cover.absentTeacherId;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Row(
        children: [
          KeyedSubtree(key: _seat, child: Avatar(directory.find(id))),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Swap(
                  value: id,
                  child: Text(directory.nameOf(id), style: context.type.row),
                ),
                Text(
                  '${coverName(timetable, _cover)} for '
                  '${directory.nameOf(_cover.absentTeacherId)}\n'
                  '${coverTime(context, _cover)}',
                  style: context.type.small,
                ),
                if (_below && !_choosing) _change(),
              ],
            ),
          ),
          if (!_below && !_choosing) _change(),
        ],
      ),
    );
  }

  /// The name on the door: who has this lesson.
  Widget _plate(BuildContext context) {
    final p = context.colors;
    final directory = context.watch<DirectoryStore>();
    final away = directory.nameOf(_cover.absentTeacherId);
    final id = _shown ?? _cover.coverTeacherId ?? _cover.absentTeacherId;
    final covered = id != _cover.absentTeacherId;
    final end = covered && !_choosing
        ? _change()
        : covered
        ? null
        : const Tag(
            'No teacher',
            tone: Tone.warn,
            icon: Symbols.person_off_rounded,
          );
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
      decoration: BoxDecoration(
        color: p.canvas,
        borderRadius: BorderRadius.circular(Corners.tile),
        border: Border.all(color: p.line),
      ),
      child: Row(
        children: [
          Opacity(
            key: _seat,
            opacity: covered ? 1 : .45,
            child: Avatar(directory.find(id), size: 40),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Swap(
              value: id,
              child: SizedBox(
                width: double.infinity,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    WholeWords(
                      directory.nameOf(id),
                      style: context.type.row.copyWith(
                        color: covered ? p.ink : p.inkSoft,
                      ),
                    ),
                    WholeWords(
                      covered
                          ? 'Covering for $away'
                          : directory.find(_cover.absentTeacherId)?.active !=
                                true
                          ? 'Has left'
                          : _cover.note.isEmpty
                          ? 'Away'
                          : 'Away: ${_cover.note.toLowerCase()}',
                      style: context.type.small,
                    ),
                    if (_below && end != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: end,
                      ),
                  ],
                ),
              ),
            ),
          ),
          if (!_below) ?end,
        ],
      ),
    );
  }

  Widget _choices(BuildContext context, TimetableStore timetable) {
    final all = _flying == null ? candidatesFor(timetable, _cover) : _held;
    // A card's faces run to its edge; a row's to the edge of the page.
    final side = widget.quiet ? 0.0 : 16.0;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.symmetric(horizontal: side),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    all.isEmpty ? 'Nobody is free then' : 'Free then',
                    style: context.type.label.copyWith(fontSize: 15),
                  ),
                ),
                if (_choosing)
                  AppButton(
                    'Keep as it is',
                    kind: ButtonKind.plain,
                    small: true,
                    onPressed: () => setState(() => _choosing = false),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          if (all.isEmpty)
            Padding(
              padding: EdgeInsets.symmetric(horizontal: side),
              child: Text(
                'Every teacher has a lesson at this time. Move the lesson in '
                'the timetable, or ask someone to take two classes together.',
                style: context.type.small,
              ),
            )
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.symmetric(horizontal: math.max(0, side - 10)),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (i, c) in all.indexed)
                    _Face(
                      c,
                      faceKey: _faces.putIfAbsent(c.teacher.id, GlobalKey.new),
                      best: i == 0,
                      gone: c.teacher.id == _flying,
                      current: c.teacher.id == _cover.coverTeacherId,
                      onTap: () => unawaited(_assign(c.teacher, all)),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Someone who is free, with the reason to pick them.
class _Face extends StatelessWidget {
  const _Face(
    this.candidate, {
    required this.faceKey,
    required this.best,
    required this.gone,
    required this.current,
    required this.onTap,
  });

  final Candidate candidate;
  final GlobalKey faceKey;
  final bool best;

  /// On the way to the name plate.
  final bool gone;
  final bool current;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final (teacher: _, :teaches, :today, :covers, :free) = candidate;
    final reason = current && !gone
        ? 'Has it now'
        : [
            if (teaches) 'Teaches this',
            if (free == 1)
              'Last free lesson'
            else if (today > 0)
              '${Fmt.count(today, 'cover')} that\u00A0day'
            else if (!teaches)
              covers == 0 ? 'No covers yet' : Fmt.count(covers, 'cover'),
          ].join('\n');
    return Pressable(
      onTap: onTap,
      selected: current,
      dip: .93,
      child: Container(
        width: MediaQuery.textScalerOf(context).scale(98),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                // The first choice is ringed, and says why underneath.
                border: Border.all(
                  color: best ? p.accent : Colors.transparent,
                  width: 2.5,
                ),
              ),
              child: Opacity(
                key: faceKey,
                opacity: gone ? .25 : 1,
                child: Avatar(candidate.teacher, size: 52),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              candidate.teacher.displayName,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: type.small.copyWith(
                color: p.ink,
                fontWeight: FontWeight.w600,
                height: 1.2,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              reason,
              textAlign: TextAlign.center,
              style: type.caption.copyWith(
                color: best ? p.goodText : p.inkFaint,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
