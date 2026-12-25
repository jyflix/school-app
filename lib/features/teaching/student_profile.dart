import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../app/people.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'student_flags.dart';
import 'student_place.dart';
import 'student_progress.dart';
import 'student_sections.dart';

/// What a member of staff needs to know about one student: where they are now,
/// what keeps them safe, and who to ring.
///
/// Mood entries are private to the student and are never shown here.
class StudentProfilePage extends StatefulWidget {
  const StudentProfilePage({super.key, this.studentId});

  final String? studentId;

  @override
  State<StudentProfilePage> createState() => _StudentProfilePageState();
}

class _StudentProfilePageState extends State<StudentProfilePage> {
  late String? _id = widget.studentId;

  @override
  Widget build(BuildContext context) {
    final directory = context.watch<DirectoryStore>();
    final me = context.watch<SessionStore>().me;
    if (me is! Staff) {
      return const PageFrame(
        title: 'Student profile',
        children: [
          EmptyState(
            title: 'This page is for staff',
            message: 'Your own details are under your picture on Today.',
            moment: 1.25,
          ),
        ],
      );
    }
    final person = directory.find(_id ?? '');
    if (person is! Student) {
      return PageFrame(
        title: 'Student profile',
        children: [
          EmptyState(
            title: _id == null
                ? 'No student chosen'
                : 'That student is not here',
            message: _id == null
                ? 'Find one by name or class.'
                : 'They may have left the school.',
            action: 'Find a student',
            onAction: _find,
            moment: 1.25,
          ),
        ],
      );
    }
    final teaches = me.role == Role.teacher || me.role == Role.admin;
    final office = me.role == Role.admin || me.role == Role.frontDesk;
    final flags = studentFlags(context, person);
    final guardian = directory.guardiansOf(person.id).firstOrNull;
    // Two buttons fit side by side, or the second moves up to its section.
    final roomy =
        MediaQuery.widthOf(context) /
            MediaQuery.textScalerOf(context).scale(1) >
        320;
    return PageFrame(
      key: ValueKey(person.id),
      title: person.name,
      subtitle: directory.classById(person.classId).label,
      actions: [
        RoundButton(
          icon: Symbols.search_rounded,
          label: 'Find a student',
          onTap: _find,
        ),
      ],
      bottom: guardian == null && !(teaches && roomy)
          ? null
          : _Actions(person, guardian: guardian, canThank: teaches && roomy),
      children: [
        StudentBanner(person, place: whereabouts(context, person, flags)),
        for (final f in flags)
          if (!f.away)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Note(
                [f.text, ?f.detail].join('. '),
                icon: f.icon,
                tone: f.tone,
                action: me.role == Role.frontDesk ? f.link?.$3 : null,
                onAction: f.link == null || me.role != Role.frontDesk
                    ? null
                    : () => context.open(f.link!.$1, arg: f.link!.$2),
              ),
            ),
        FamilySection(person),
        AttendanceSection(person, canOpen: teaches),
        if (teaches) ...[ResultsSection(person), HomeworkSection(person)],
        MeritsSection(person, canGive: teaches && !roomy),
        BusSection(person, canOpen: office),
        Section(
          title: 'At school',
          child: Facts([
            (
              'Class teacher',
              classLeadName(directory, directory.classById(person.classId)),
            ),
            ('Roll number', '${person.roll}'),
            ('Born', context.fmt.longDate(person.born)),
          ]),
        ),
        // Only for the people who would hand it to a paramedic.
        if (office)
          Section(
            title: 'Health',
            action: me.role == Role.frontDesk ? 'Open record' : null,
            onAction: me.role == Role.frontDesk
                ? () => context.open(Feature.health, arg: person.id)
                : null,
            child: Facts([
              ('Blood group', person.bloodGroup),
              (
                'Allergies',
                person.allergies.isEmpty
                    ? 'None recorded'
                    : Fmt.list(person.allergies),
              ),
            ]),
          ),
      ],
    );
  }

  Future<void> _find() async {
    final s = await pickStudent(context);
    if (s != null && mounted) setState(() => _id = s.id);
  }
}

/// Always within reach: write home, or thank the student.
class _Actions extends StatelessWidget {
  const _Actions(this.student, {this.guardian, required this.canThank});

  final Student student;
  final Guardian? guardian;
  final bool canThank;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 10,
    children: [
      if (guardian case final g?)
        Expanded(
          child: AppButton(
            'Message ${g.firstName}',
            icon: canThank ? null : Feature.chat.icon,
            wide: true,
            onPressed: () => openChat(context, g),
          ),
        ),
      if (canThank)
        Expanded(
          child: AppButton(
            'Give merits',
            kind: ButtonKind.soft,
            wide: true,
            onPressed: () => context.open(Feature.merits, arg: student.id),
          ),
        ),
    ],
  );
}
