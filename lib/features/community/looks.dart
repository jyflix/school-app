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

/// The classes someone may write to: every class for the office, and the ones
/// they teach for teachers.
List<SchoolClass> classesFor(BuildContext context, Person me) {
  final directory = context.read<DirectoryStore>();
  final all = directory.classes;
  if (me.role != Role.teacher) return all;
  final mine = {
    for (final l in context.read<TimetableStore>().teachingLoad(me.id))
      l.classId,
    for (final c in directory.homeroomsOf(me.id)) c.id,
  };
  return [
    for (final c in all)
      if (mine.contains(c.id)) c,
  ];
}

/// Chooses who a notice, event or poll reaches, and says how many people that
/// is.
class AudienceField extends StatefulWidget {
  const AudienceField({
    super.key,
    required this.value,
    required this.onChanged,
    required this.classes,
    required this.wholeSchool,
  });

  final Audience value;
  final ValueChanged<Audience> onChanged;
  final List<SchoolClass> classes;

  /// Whether it can go to everyone. Teachers write to their own classes.
  final bool wholeSchool;

  /// Where a new form starts.
  static Audience initial(List<SchoolClass> classes, {required bool wide}) =>
      wide
      ? Audience.everyone
      : Audience(
          roles: const {Role.student, Role.parent},
          classIds: {if (classes.isNotEmpty) classes.first.id},
        );

  /// What still needs choosing, or null when it is fine.
  static String? problem(Audience a, {required bool wide}) =>
      !wide && a.classIds.isEmpty ? 'Choose at least one class.' : null;

  @override
  State<AudienceField> createState() => _AudienceFieldState();
}

enum _Group { students, parents, staff }

class _AudienceFieldState extends State<AudienceField> {
  late bool _someClasses =
      !widget.wholeSchool || widget.value.classIds.isNotEmpty;

  Set<_Group> get _groups {
    final roles = widget.value.roles;
    if (roles.isEmpty) return _Group.values.toSet();
    return {
      if (roles.contains(Role.student)) _Group.students,
      if (roles.contains(Role.parent)) _Group.parents,
      if (roles.contains(Role.teacher)) _Group.staff,
    };
  }

  void _setGroups(Set<_Group> groups) {
    if (groups.isEmpty) return;
    final families = groups.length > 1 || !groups.contains(_Group.staff);
    widget.onChanged(
      Audience(
        roles: groups.length == _Group.values.length
            ? const {}
            : {
                if (groups.contains(_Group.students)) Role.student,
                if (groups.contains(_Group.parents)) Role.parent,
                if (groups.contains(_Group.staff)) ...staffRoles,
              },
        classIds: families ? widget.value.classIds : const {},
      ),
    );
  }

  void _setClasses(Set<String> ids) =>
      widget.onChanged(Audience(roles: widget.value.roles, classIds: ids));

  @override
  Widget build(BuildContext context) {
    final reach = context.read<DirectoryStore>().reach(widget.value).length;
    final families =
        _groups.contains(_Group.students) || _groups.contains(_Group.parents);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FieldLabel('Who is it for?'),
        MultiChoices<_Group>(
          options: [
            (_Group.students, 'Students'),
            (_Group.parents, 'Parents'),
            if (widget.wholeSchool) (_Group.staff, 'Staff'),
          ],
          values: _groups,
          onChanged: _setGroups,
        ),
        if (widget.wholeSchool)
          Unfold(
            open: families,
            child: Padding(
              padding: const EdgeInsets.only(top: 8),
              child: SwitchRow(
                title: 'Only some classes',
                value: _someClasses,
                onChanged: (on) {
                  setState(() => _someClasses = on);
                  if (!on) _setClasses(const {});
                },
              ),
            ),
          ),
        Unfold(
          open: families && _someClasses,
          child: Padding(
            padding: const EdgeInsets.only(top: 10),
            child: MultiChoices<String>(
              options: [for (final c in widget.classes) (c.id, c.id)],
              values: widget.value.classIds,
              onChanged: _setClasses,
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Reaches ${Fmt.count(reach, 'person', 'people')}.',
          style: context.type.small,
        ),
      ],
    );
  }
}
