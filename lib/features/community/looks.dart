import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';

extension TopicLook on NoticeTopic {
  String get label => switch (this) {
    NoticeTopic.general => 'General',
    NoticeTopic.academics => 'Lessons',
    NoticeTopic.events => 'Events',
    NoticeTopic.sports => 'Sports',
    NoticeTopic.transport => 'Transport',
    NoticeTopic.urgent => 'Urgent',
  };

  IconData get icon => switch (this) {
    NoticeTopic.general => Symbols.campaign_rounded,
    NoticeTopic.academics => Symbols.school_rounded,
    NoticeTopic.events => Symbols.celebration_rounded,
    NoticeTopic.sports => Symbols.sports_soccer_rounded,
    NoticeTopic.transport => Symbols.directions_bus_rounded,
    NoticeTopic.urgent => Symbols.priority_high_rounded,
  };
}

extension EventLook on EventKind {
  String get label => switch (this) {
    EventKind.academic => 'School',
    EventKind.holiday => 'Holiday',
    EventKind.sports => 'Sports',
    EventKind.arts => 'Arts',
    EventKind.trip => 'Trip',
    EventKind.meeting => 'Meeting',
  };

  IconData get icon => switch (this) {
    EventKind.academic => Symbols.school_rounded,
    EventKind.holiday => Symbols.beach_access_rounded,
    EventKind.sports => Symbols.sports_soccer_rounded,
    EventKind.arts => Symbols.palette_rounded,
    EventKind.trip => Symbols.directions_bus_rounded,
    EventKind.meeting => Symbols.handshake_rounded,
  };

  Color colorIn(Palette p) =>
      p.series[switch (this) {
        EventKind.academic => 0,
        EventKind.sports => 1,
        EventKind.trip => 2,
        EventKind.arts => 4,
        EventKind.holiday => 5,
        EventKind.meeting => 6,
      }];
}

extension AreaLook on TicketArea {
  IconData get icon => switch (this) {
    TicketArea.building => Symbols.handyman_rounded,
    TicketArea.technology => Symbols.computer_rounded,
    TicketArea.transport => Symbols.directions_bus_rounded,
    TicketArea.academics => Symbols.school_rounded,
    TicketArea.safety => Symbols.health_and_safety_rounded,
    TicketArea.other => Symbols.help_rounded,
  };
}

const staffRoles = {
  Role.teacher,
  Role.admin,
  Role.accountant,
  Role.librarian,
  Role.driver,
  Role.frontDesk,
};

/// Who something is for, in words: "Everyone", "Students and parents, 8B".
String audienceLabel(Audience a) {
  if (a.isEveryone) return 'Everyone';
  final groups = [
    if (a.roles.contains(Role.student)) 'students',
    if (a.roles.contains(Role.parent)) 'parents',
    if (a.roles.containsAll(staffRoles))
      'staff'
    else
      for (final r in staffRoles)
        if (a.roles.contains(r)) r.plural.toLowerCase(),
  ];
  final who = groups.isEmpty ? '' : Fmt.list(groups);
  final classes = Fmt.list(a.classIds.toList()..sort());
  final text = [
    if (who.isNotEmpty) who,
    if (classes.isNotEmpty)
      who.isEmpty
          ? '${a.classIds.length == 1 ? 'Grade' : 'Grades'} $classes'
          : classes,
  ].join(', ');
  return text[0].toUpperCase() + text.substring(1);
}

/// [audienceLabel] inside a sentence: "students and parents, 8B".
String audienceInline(Audience a) {
  final label = audienceLabel(a);
  return label[0].toLowerCase() + label.substring(1);
}

/// In place of something that was for someone when they heard of it and is not
/// any more, such as the news of a class they are no longer in.
EmptyState notForYou(String what, Audience audience) => EmptyState(
  title: 'This $what is not for you any more',
  message: 'It is for ${audienceInline(audience)}.',
  moment: 1.25,
);

/// Who hears when something is taken back: "Everyone" or, when it is not the
/// reader's own, "Mr Okafor and everyone".
String everyoneWith(BuildContext context, String authorId) {
  final author = context.read<DirectoryStore>().find(authorId);
  final me = context.read<SessionStore>().me.id;
  return author != null && author.active && author.id != me
      ? '${author.displayName} and everyone'
      : 'Everyone';
}

/// Staff the way their names are read: "Mr Okafor" under O.
List<Staff> byLastName(List<Staff> staff) => [...staff]
  ..sort((a, b) {
    final last = a.lastName.compareTo(b.lastName);
    return last == 0 ? a.name.compareTo(b.name) : last;
  });

/// The classes someone may write to: every class for the office, and the ones
/// they teach for teachers.
List<SchoolClass> classesFor(BuildContext context, Person me) {
  final directory = context.read<DirectoryStore>();
  if (me.role != Role.teacher) return directory.classes;
  final mine = {
    for (final l in context.read<TimetableStore>().teachingLoad(me.id))
      l.classId,
    for (final c in directory.homeroomsOf(me.id)) c.id,
  };
  return [
    for (final c in directory.classes)
      if (mine.contains(c.id)) c,
  ];
}

/// Chooses who a notice, event or poll reaches, and says how many people that
/// is. Teachers write to their own classes, the office to anyone.
class AudienceField extends StatefulWidget {
  const AudienceField({
    super.key,
    required this.me,
    required this.value,
    required this.onChanged,
  });

  final Person me;

  /// Null until it is clear who it is for.
  final Audience? value;
  final ValueChanged<Audience?> onChanged;

  /// Where a new form starts: everyone for the office, and a teacher's own
  /// class. A teacher without one has to choose.
  static Audience? initial(BuildContext context, Person me) {
    if (me.role != Role.teacher) return Audience.everyone;
    final own = context.read<DirectoryStore>().homeroomsOf(me.id);
    return own.isEmpty
        ? null
        : Audience(
            roles: const {Role.student, Role.parent},
            classIds: {for (final c in own) c.id},
          );
  }

  /// What to say while there is no [value].
  static const missing = 'Choose at least one class.';

  @override
  State<AudienceField> createState() => _AudienceFieldState();
}

enum _Group { students, parents, staff }

class _AudienceFieldState extends State<AudienceField> {
  late final bool _wholeSchool = widget.me.role != Role.teacher;
  late final _all = classesFor(context, widget.me);
  late var _groups = _wholeSchool
      ? _Group.values.toSet()
      : {_Group.students, _Group.parents};
  late var _classes = widget.value?.classIds ?? const <String>{};
  late var _someClasses = !_wholeSchool;

  bool get _families =>
      _groups.contains(_Group.students) || _groups.contains(_Group.parents);

  void _change(VoidCallback change) {
    setState(change);
    final some = _families && _someClasses;
    widget.onChanged(
      some && _classes.isEmpty
          ? null
          : !some && _groups.length == _Group.values.length
          ? Audience.everyone
          : Audience(
              roles: {
                if (_groups.contains(_Group.students)) Role.student,
                if (_groups.contains(_Group.parents)) Role.parent,
                if (_groups.contains(_Group.staff)) ...staffRoles,
              },
              classIds: some ? _classes : const {},
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final audience = widget.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FieldLabel('Who is it for?'),
        const SizedBox(height: 8),
        MultiChoices<_Group>(
          options: [
            (_Group.students, 'Students'),
            (_Group.parents, 'Parents'),
            if (_wholeSchool) (_Group.staff, 'Staff'),
          ],
          values: _groups,
          onChanged: (groups) {
            if (groups.isNotEmpty) _change(() => _groups = groups);
          },
        ),
        if (_wholeSchool)
          Unfold(
            open: _families,
            child: Padding(
              padding: const EdgeInsets.only(top: 8),
              child: SwitchRow(
                title: 'Only some classes',
                value: _someClasses,
                onChanged: (on) => _change(() => _someClasses = on),
              ),
            ),
          ),
        Unfold(
          open: _families && _someClasses,
          child: Padding(
            padding: const EdgeInsets.only(top: 10),
            child: MultiChoices<String>(
              options: [for (final c in _all) (c.id, c.id)],
              values: _classes,
              onChanged: (ids) => _change(() => _classes = ids),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          audience == null
              ? AudienceField.missing
              : 'Reaches ${Fmt.count(context.read<DirectoryStore>().reach(audience).length, 'person', 'people')}.',
          style: context.type.small,
        ),
      ],
    );
  }
}
