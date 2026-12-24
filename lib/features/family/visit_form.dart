import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/people.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'allergy_line.dart';
import 'family_bits.dart';
import 'health_bits.dart';
import 'keep_writing.dart';

/// Logs a visit to the sick bay. As soon as someone is picked, what they are
/// allergic to comes before anything else.
class VisitForm extends StatefulWidget {
  const VisitForm({super.key, this.student});

  final Student? student;

  @override
  State<VisitForm> createState() => _VisitFormState();
}

class _VisitFormState extends State<VisitForm> {
  late Student? _student = widget.student;
  final _wrong = TextEditingController();
  final _done = TextEditingController();
  CareOutcome? _outcome;
  bool _tried = false;
  int _refused = 0;

  @override
  void dispose() {
    _wrong.dispose();
    _done.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final picked = await pickStudent(context, title: 'Who is it?');
    if (picked != null && mounted) setState(() => _student = picked);
  }

  void _log() {
    final student = _student;
    final wrong = _wrong.text.trim();
    final done = _done.text.trim();
    final outcome = _outcome;
    if (student == null || wrong.isEmpty || done.isEmpty || outcome == null) {
      Haptic.warn(context);
      return setState(() {
        _tried = true;
        _refused++;
      });
    }
    context.read<FrontDeskStore>().logHealthVisit(
      studentId: student.id,
      complaint: wrong,
      care: done.endsWith('.') ? done : '$done.',
      outcome: outcome,
    );
    Haptic.success(context);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final fmt = context.fmt;
    final directory = context.watch<DirectoryStore>();
    final student = _student;
    final parents = student == null
        ? const <Guardian>[]
        : directory.guardiansOf(student.id);
    final resting = student == null
        ? null
        : context
              .watch<FrontDeskStore>()
              .healthVisits(studentId: student.id)
              .where(
                (v) =>
                    v.outcome == CareOutcome.resting && sameDay(v.at, fmt.now),
              )
              .firstOrNull;

    return KeepWriting(
      begun: _wrong.text.trim().isNotEmpty || _done.text.trim().isNotEmpty,
      child: PageFrame(
        title: 'Log a visit',
        bottom: AppButton(
          'Log the visit',
          wide: true,
          icon: Symbols.check_rounded,
          onPressed: _log,
        ),
        children: [
          const SizedBox(height: 4),
          Shake(
            trigger: student == null ? _refused : 0,
            child: PickerField(
              label: 'Student',
              value: student == null
                  ? null
                  : '${student.name}, ${student.classId}',
              hint: 'Choose a student',
              icon: Symbols.person_search_rounded,
              error: _tried && student == null
                  ? 'Choose who came to the sick bay.'
                  : null,
              onTap: _pick,
            ),
          ),
          Unfold(
            open: student != null,
            child: student == null
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: Swap(value: student.id, child: AllergyLine(student)),
                  ),
          ),
          if (resting != null)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Note(
                '${student!.firstName} is resting here already, since '
                '${fmt.time(resting.at)}.',
                tone: Tone.warn,
                icon: Symbols.bed_rounded,
              ),
            ),
          const SizedBox(height: 22),
          IdeaField(
            controller: _wrong,
            label: 'What is wrong',
            hint: 'In their own words',
            ideas: const [
              'Headache',
              'Stomach ache',
              'Feels sick',
              'Bumped head',
              'Cut or graze',
            ],
            error: _tried && _wrong.text.trim().isEmpty
                ? 'Write what is wrong. Their parents will read it.'
                : null,
            onChanged: () => setState(() {}),
          ),
          const SizedBox(height: 22),
          IdeaField(
            controller: _done,
            label: 'What you did',
            hint: 'Cold pack for ten minutes',
            many: true,
            ideas: const [
              'Rest',
              'Water',
              'Cold pack',
              'Plaster',
              'Temperature normal',
            ],
            error: _tried && _done.text.trim().isEmpty
                ? 'Write what you did for them.'
                : null,
            onChanged: () => setState(() {}),
          ),
          const SizedBox(height: 22),
          Shake(
            trigger: _outcome == null ? _refused : 0,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Labelled(
                  'And now',
                  child: Choices(
                    wrap: true,
                    options: [
                      for (final o in const [
                        CareOutcome.resting,
                        CareOutcome.backToClass,
                        CareOutcome.sentHome,
                      ])
                        (o, o.label),
                    ],
                    icons: {for (final o in CareOutcome.values) o: o.icon},
                    value: _outcome,
                    onChanged: (o) => setState(() => _outcome = o),
                  ),
                ),
                ProblemLine(
                  _tried && _outcome == null ? 'Say where they are now.' : null,
                ),
              ],
            ),
          ),
          if (parents.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 24),
              child: Row(
                children: [
                  AvatarStack(parents, size: 34),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      '${Fmt.list([for (final g in parents) g.name])} will get '
                      'a notification with what you write.',
                      style: type.small,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
