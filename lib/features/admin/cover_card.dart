import 'dart:async';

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

  /// Who the plate still names while the next face is in the air.
  String? _shown;
  bool _flying = false;
  bool _choosing = false;

  Cover get _cover => widget.cover;

  Future<void> _assign(Staff teacher) async {
    if (_flying || teacher.id == _cover.coverTeacherId) return;
    final from = rectOf(_faces[teacher.id]!);
    final to = rectOf(_seat);
    setState(() {
      _flying = true;
      _shown = _cover.coverTeacherId ?? _cover.absentTeacherId;
    });
    // Saved straight away; only the picture takes its time.
    context.read<TimetableStore>().assignCover(_cover.id, teacher.id);
    if (from != null && to != null) {
      await flyTo(
        context,
        from: from,
        to: to,
        lift: 26,
        duration: const Duration(milliseconds: 460),
        child: Avatar(teacher, size: 52),
      );
    }
    if (!mounted) return;
    Haptic.success(context);
    setState(() {
      _flying = false;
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
      open: !_cover.isAssigned || _choosing || _flying,
      child: _choices(context, timetable),
    );
    if (widget.quiet) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [_row(context, timetable), choices],
      );
    }
    return Panel(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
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
          const SizedBox(height: 14),
          _plate(context),
          choices,
        ],
      ),
    );
  }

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
              ],
            ),
          ),
          if (!_choosing) _change(),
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
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
      decoration: BoxDecoration(
        color: p.canvas,
        borderRadius: BorderRadius.circular(Corners.tile),
        border: Border.all(color: p.line),
      ),
      child: Row(
        children: [
          AnimatedOpacity(
            key: _seat,
            duration: context.motion(Motion.base),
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
                    Text(
                      directory.nameOf(id),
                      style: context.type.row.copyWith(
                        color: covered ? p.ink : p.inkSoft,
                      ),
                    ),
                    Text(
                      covered
                          ? 'Covering for $away'
                          : _cover.note.isEmpty
                          ? 'Away'
                          : 'Away: ${_cover.note.toLowerCase()}',
                      style: context.type.small,
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (covered && !_choosing)
            _change()
          else if (!covered)
            const Tag(
              'No teacher',
              tone: Tone.warn,
              icon: Symbols.person_off_rounded,
            ),
        ],
      ),
    );
  }

  Widget _choices(BuildContext context, TimetableStore timetable) {
    final all = candidatesFor(timetable, _cover);
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  all.isEmpty ? 'Nobody is free then' : 'Free then',
                  style: context.type.label.copyWith(fontSize: 15),
                ),
              ),
              if (_choosing)
                AppButton(
                  'Keep',
                  kind: ButtonKind.plain,
                  small: true,
                  onPressed: () => setState(() => _choosing = false),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (all.isEmpty)
            Text(
              'Every teacher has a lesson at this time. Ask someone to take two '
              'classes together, or move the lesson in the timetable.',
              style: context.type.small,
            )
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (i, c) in all.indexed)
                    _Face(
                      c,
                      faceKey: _faces.putIfAbsent(c.teacher.id, GlobalKey.new),
                      best: i == 0,
                      current: c.teacher.id == _cover.coverTeacherId,
                      onTap: () => unawaited(_assign(c.teacher)),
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
    required this.current,
    required this.onTap,
  });

  final Candidate candidate;
  final GlobalKey faceKey;
  final bool best;
  final bool current;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final reason = candidate.teaches
        ? 'Teaches this'
        : switch (candidate.covers) {
            0 => 'No covers yet',
            final n => Fmt.count(n, 'cover'),
          };
    return Pressable(
      onTap: onTap,
      selected: current,
      dip: .93,
      child: Container(
        width: MediaQuery.textScalerOf(context).scale(92),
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
              child: KeyedSubtree(
                key: faceKey,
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
