import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/close_page.dart';
import '../../app/contact.dart';
import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'applicants.dart';
import 'class_choice.dart';
import 'stage_walk.dart';

/// One applicant: where they are on the way in, who to call, and what was said.
class ApplicantPage extends StatefulWidget {
  const ApplicantPage(this.id, {super.key});

  final String id;

  @override
  State<ApplicantPage> createState() => _ApplicantPageState();
}

class _ApplicantPageState extends State<ApplicantPage> {
  /// Whether they are on their way to the next stop. The buttons wait for that,
  /// so that a double tap does not move someone two stops.
  bool _walking = false;

  void _move(Applicant a, AdmissionStage to) {
    if (_walking) return;
    setState(() => _walking = !context.calm);
    context.read<AdmissionsStore>().move(a.id, to);
  }

  Future<void> _moveOn(Applicant a) async {
    if (a.stage != AdmissionStage.offered) return _move(a, a.stage.next!);
    if (_walking) return;
    final store = context.read<AdmissionsStore>();
    final me = context.read<SessionStore>().me.id;
    final place = await chooseClassFor(context, a);
    if (place != null) store.enrol(a.id, place.id, by: me);
  }

  Future<void> _remove(BuildContext context, Applicant a) async {
    final sure = await confirm(
      context,
      title: 'Take ${a.name} off the list?',
      message:
          'Do this when the family no longer wants a place. Their phone number '
          'and note are deleted.',
      action: 'Take off the list',
      danger: true,
    );
    if (!sure || !context.mounted) return;
    final store = context.read<AdmissionsStore>();
    Toast.show(context, '${a.name} is off the list');
    await closeThen(context, () => store.remove(a.id));
  }

  @override
  Widget build(BuildContext context) {
    final a = context
        .watch<AdmissionsStore>()
        .applicants
        .where((a) => a.id == widget.id)
        .firstOrNull;
    if (a == null) {
      return const PageFrame(
        title: 'Applicant',
        children: [
          EmptyState(
            title: 'Not on the list any more',
            message: 'They may have been taken off the admissions list.',
            moment: 1.25,
          ),
        ],
      );
    }
    final type = context.type;
    final directory = context.watch<DirectoryStore>();
    final student = studentOf(directory, a);
    final days = daysWaiting(a, context.watch<SchoolClock>().today);
    final next = a.stage.next;
    final previous = a.stage.previous;

    return PageFrame(
      title: a.name,
      subtitle: 'Grade ${a.grade}',
      bottom: next == null
          ? student == null
                ? null
                : AppButton(
                    'Open their profile',
                    wide: true,
                    icon: Symbols.school_rounded,
                    onPressed: () =>
                        context.open(Feature.studentProfile, arg: student.id),
                  )
          : Row(
              spacing: 10,
              children: [
                if (previous != null)
                  RoundButton(
                    icon: Symbols.arrow_back_rounded,
                    label: 'Move back to ${previous.label}',
                    size: 52,
                    background: context.colors.wash,
                    color: context.colors.accent,
                    onTap: () => _move(a, previous),
                  ),
                Expanded(
                  child: AppButton(
                    a.stage.moveOn,
                    wide: true,
                    onPressed: () => _moveOn(a),
                  ),
                ),
              ],
            ),
      children: [
        StageWalk(
          person: faceOf(a),
          stage: a.stage,
          onArrive: () => setState(() => _walking = false),
        ),
        const SizedBox(height: 18),
        if (next != null)
          MergeSemantics(
            child: Row(
              children: [
                CountUp(days, style: type.figure, from: days),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        days == 1 ? 'day waiting' : 'days waiting',
                        style: type.heading,
                      ),
                      Text(
                        'First asked ${context.fmt.shortDate(a.enquiredOn)}. '
                        '${a.stage.todo.split('. ').last}',
                        style: type.small,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          )
        else
          Text(
            student == null
                ? 'First asked ${context.fmt.shortDate(a.enquiredOn)}.'
                : 'In ${student.classId}, roll number ${student.roll}. First '
                      'asked ${context.fmt.shortDate(a.enquiredOn)}.',
            style: type.body,
          ),
        Section(
          title: 'Family',
          child: RowTile(
            leading: Avatar(guardianFace(a)),
            title: a.guardianName,
            subtitle: a.phone,
            trailing: RoundButton(
              icon: Symbols.call_rounded,
              label: 'Call ${a.guardianName}',
              background: context.colors.wash,
              color: context.colors.accent,
              onTap: () => callNumber(context, a.phone),
            ),
          ),
        ),
        Section(
          title: 'Note',
          child: _NoteBox(a, key: ValueKey(a.id)),
        ),
        if (next != null)
          Padding(
            padding: const EdgeInsets.only(top: 22),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: AppButton(
                'Take off the list',
                kind: ButtonKind.danger,
                small: true,
                onPressed: () => _remove(context, a),
              ),
            ),
          ),
      ],
    );
  }
}

/// What was said, ready to be added to. The save button shows once something
/// has changed.
class _NoteBox extends StatefulWidget {
  const _NoteBox(this.applicant, {super.key});

  final Applicant applicant;

  @override
  State<_NoteBox> createState() => _NoteBoxState();
}

class _NoteBoxState extends State<_NoteBox> {
  late final _text = TextEditingController(text: widget.applicant.note);

  bool get _changed => _text.text.trim() != widget.applicant.note;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => KeepWriting(
    fields: [_text],
    begun: () => _changed,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppField(
          controller: _text,
          hint: 'What they asked about, or when to call back',
          lines: 3,
          onChanged: (_) => setState(() {}),
        ),
        Unfold(
          open: _changed,
          child: Padding(
            padding: const EdgeInsets.only(top: 10),
            child: AppButton(
              'Save note',
              kind: ButtonKind.soft,
              onPressed: () {
                context.read<AdmissionsStore>().setNote(
                  widget.applicant.id,
                  _text.text.trim(),
                );
                Haptic.success(context);
                FocusScope.of(context).unfocus();
              },
            ),
          ),
        ),
      ],
    ),
  );
}
