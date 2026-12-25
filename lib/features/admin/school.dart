import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../app/people.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'bell_line.dart';
import 'edit_row.dart';
import 'enquiry_form.dart';
import 'school_sign.dart';

enum _View { details, classes, subjects, bells }

/// The school itself: its name, its classes and subjects, and its bells.
class SchoolPage extends StatefulWidget {
  const SchoolPage({super.key, this.arg});

  /// The part to open on, such as `classes`.
  final String? arg;

  @override
  State<SchoolPage> createState() => _SchoolPageState();
}

class _SchoolPageState extends State<SchoolPage> {
  late _View _view = _View.values.asNameMap()[widget.arg] ?? _View.details;

  @override
  Widget build(BuildContext context) {
    final text = MediaQuery.textScalerOf(context).scale(10) / 10;
    return PageFrame(
      title: 'School',
      pinnedHeight: 46 + 14 * text,
      pinned: Choices<_View>(
        options: const [
          (_View.details, 'Details'),
          (_View.classes, 'Classes'),
          (_View.subjects, 'Subjects'),
          (_View.bells, 'Bells'),
        ],
        value: _view,
        onChanged: (v) => setState(() => _view = v),
      ),
      children: [
        KeyedSubtree(
          key: ValueKey(_view),
          child: Reveal(
            child: switch (_view) {
              _View.details => const _Details(),
              _View.classes => const _Classes(),
              _View.subjects => const _Subjects(),
              _View.bells => const Padding(
                padding: EdgeInsets.only(top: 12),
                child: BellLine(),
              ),
            },
          ),
        ),
      ],
    );
  }
}

/// The sign at the gate, then how to reach the school.
class _Details extends StatefulWidget {
  const _Details();

  @override
  State<_Details> createState() => _DetailsState();
}

class _DetailsState extends State<_Details> {
  final _name = TextEditingController();
  final _motto = TextEditingController();
  bool _open = false;
  bool _checked = false;
  int _nudge = 0;

  @override
  void dispose() {
    _name.dispose();
    _motto.dispose();
    super.dispose();
  }

  void _edit(SchoolInfo info) => setState(() {
    _name.text = info.name;
    _motto.text = info.motto;
    _open = true;
    _checked = false;
  });

  void _save() {
    final name = _name.text.trim();
    if (name.isEmpty) {
      Haptic.warn(context);
      setState(() => _checked = true);
      return;
    }
    final directory = context.read<DirectoryStore>();
    directory.updateInfo(
      directory.info.copyWith(name: name, motto: _motto.text.trim()),
    );
    Haptic.success(context);
    FocusScope.of(context).unfocus();
    setState(() {
      _open = false;
      _nudge++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final directory = context.watch<DirectoryStore>();
    final info = directory.info;
    void save(SchoolInfo next) =>
        context.read<DirectoryStore>().updateInfo(next);
    String? filled(String text, String problem) =>
        text.isEmpty ? problem : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        SchoolSign(
          // The board shows what is being typed, before it is saved.
          name: _open ? _name.text.trim() : info.name,
          motto: _open ? _motto.text.trim() : info.motto,
          nudge: _nudge,
          onTap: _open ? null : () => _edit(info),
        ),
        Resize(
          child: _open
              ? Padding(
                  padding: const EdgeInsets.only(top: 18, bottom: 6),
                  child: KeepWriting(
                    fields: [_name, _motto],
                    begun: () =>
                        _name.text.trim() != info.name ||
                        _motto.text.trim() != info.motto,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        AppField(
                          label: 'School name',
                          controller: _name,
                          autofocus: true,
                          capitalization: TextCapitalization.words,
                          error: _checked && _name.text.trim().isEmpty
                              ? 'Enter a name for the school.'
                              : null,
                          onChanged: (_) => setState(() {}),
                        ),
                        const SizedBox(height: 16),
                        AppField(
                          label: 'Motto',
                          controller: _motto,
                          help: 'Leave it empty to show only the name.',
                          action: TextInputAction.done,
                          onChanged: (_) => setState(() {}),
                          onSubmitted: (_) => _save(),
                        ),
                        const SizedBox(height: 10),
                        EditActions(
                          onSave: _save,
                          onCancel: () => setState(() => _open = false),
                        ),
                      ],
                    ),
                  ),
                )
              : Padding(
                  padding: const EdgeInsets.only(top: 10, bottom: 4),
                  child: Text(
                    'Tap the sign, or anything below, to change it.',
                    style: context.type.small,
                  ),
                ),
        ),
        Rows(
          indent: 58,
          children: [
            EditRow(
              label: 'Address',
              value: info.address,
              icon: Symbols.location_on_rounded,
              capitalization: TextCapitalization.words,
              problem: (t) => filled(t, 'Enter the school\'s address.'),
              onSave: (t) => save(info.copyWith(address: t)),
            ),
            EditRow(
              label: 'Phone',
              value: info.phone,
              icon: Symbols.call_rounded,
              keyboard: TextInputType.phone,
              formatters: phoneFormatters,
              problem: phoneProblem,
              onSave: (t) => save(info.copyWith(phone: t)),
            ),
            EditRow(
              label: 'Email',
              value: info.email,
              shown: breakable(info.email),
              icon: Symbols.mail_rounded,
              keyboard: TextInputType.emailAddress,
              problem: (t) => _emailShape.hasMatch(t)
                  ? null
                  : 'Enter a full address, such as office@school.org.',
              help: (_) => 'New people get an address with the same ending.',
              onSave: (t) => save(info.copyWith(email: t)),
            ),
            EditRow(
              label: 'Currency symbol',
              value: info.currency,
              icon: Symbols.payments_rounded,
              maxLength: 3,
              problem: (t) => filled(t, 'Enter a symbol, such as \$ or €.'),
              help: (t) =>
                  'Amounts will read '
                  '${Fmt(now: context.fmt.now, use24Hour: false, currency: t).money(135000)}.',
              onSave: (t) => save(info.copyWith(currency: t)),
            ),
            EditRow(
              label: 'Term',
              value: info.term,
              icon: Symbols.calendar_month_rounded,
              capitalization: TextCapitalization.sentences,
              problem: (t) => filled(t, 'Enter a name for this term.'),
              onSave: (t) => save(info.copyWith(term: t)),
            ),
          ],
        ),
      ],
    );
  }

  static final _emailShape = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
}

/// Every class with its room, its size, and who looks after it.
class _Classes extends StatelessWidget {
  const _Classes();

  Future<void> _change(BuildContext context, SchoolClass c) async {
    final directory = context.read<DirectoryStore>();
    final timetable = context.read<TimetableStore>();
    // What each of the class's teachers teaches them.
    final theirs = <String, List<String>>{};
    for (final t in timetable.teachersOf(c.id)) {
      (theirs[t.teacherId] ??= []).add(
        DirectoryStore.subject(t.subjectId).name,
      );
    }
    String detail(Staff t) {
      final leads = [
        for (final other in directory.classes)
          if (other.homeroomTeacherId == t.id && other.id != c.id) other.id,
      ];
      return [
        if (theirs[t.id] case final subjects?)
          'Teaches them ${Fmt.list(subjects)}'
        else
          'Does not teach them',
        if (leads.isNotEmpty) 'class teacher of ${Fmt.list(leads)}',
      ].join(', ');
    }

    final picked = await pickOne<Staff>(
      context,
      title: 'Class teacher of ${c.id}',
      // People who already know the class come first.
      options: [
        ...directory.teachers.where((t) => theirs.containsKey(t.id)),
        ...directory.teachers.where((t) => !theirs.containsKey(t.id)),
      ],
      label: (t) => t.displayName,
      detail: detail,
      leading: Avatar.new,
      selected: directory.teachers
          .where((t) => t.id == c.homeroomTeacherId)
          .firstOrNull,
    );
    final before = c.homeroomTeacherId;
    if (picked == null || picked.id == before || !context.mounted) return;
    directory.setHomeroom(c.id, picked.id);
    Haptic.success(context);
    Toast.show(
      context,
      '${c.id} and its families are told',
      action: 'Undo',
      onAction: () => directory.setHomeroom(c.id, before),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final directory = context.watch<DirectoryStore>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Tap a class to change its teacher.', style: context.type.small),
        const SizedBox(height: 6),
        Rows(
          indent: 66,
          children: [
            for (final c in directory.classes)
              RowTile(
                key: ValueKey(c.id),
                leading: Container(
                  width: 52,
                  height: 52,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: p.wash,
                    borderRadius: BorderRadius.circular(Corners.control),
                  ),
                  child: Text(
                    c.id,
                    textScaler: TextScaler.noScaling,
                    style: context.type.number.copyWith(
                      fontSize: 19,
                      color: p.accent,
                    ),
                  ),
                ),
                title:
                    classTeacher(directory, c)?.displayName ??
                    'Needs a class teacher',
                subtitle: [
                  if (classTeacher(directory, c) == null)
                    '${directory.nameOf(c.homeroomTeacherId)} has left',
                  '${c.room}, '
                      '${Fmt.count(directory.studentsIn(c.id).length, 'student')}',
                ].join('\n'),
                label:
                    '${c.label}: ${classTeacherName(directory, c)}, '
                    '${c.room}, '
                    '${Fmt.count(directory.studentsIn(c.id).length, 'student')}. '
                    'Change the class teacher',
                trailing: Swap(
                  value: c.homeroomTeacherId,
                  child: switch (classTeacher(directory, c)) {
                    final teacher? => Avatar(teacher, size: 40),
                    null => SizedBox.square(
                      dimension: 40,
                      child: Icon(
                        Symbols.person_off_rounded,
                        color: p.warnText,
                        size: 26,
                      ),
                    ),
                  },
                ),
                onTap: () => _change(context, c),
              ),
          ],
        ),
      ],
    );
  }
}

/// Every subject with the people who teach it.
class _Subjects extends StatelessWidget {
  const _Subjects();

  Future<void> _open(
    BuildContext context,
    Subject subject,
    List<Staff> teachers,
  ) async {
    final who = teachers.length == 1
        ? teachers.single
        : await pickOne<Staff>(
            context,
            title: 'Who teaches ${subject.name}',
            options: teachers,
            label: (t) => t.displayName,
            detail: (t) => t.title,
            leading: Avatar.new,
          );
    if (who == null || !context.mounted) return;
    await context.open(Feature.people, arg: who.id);
  }

  @override
  Widget build(BuildContext context) {
    final directory = context.watch<DirectoryStore>();
    return Rows(
      indent: 58,
      children: [
        for (final s in DirectoryStore.subjects)
          if (directory.staffMembers
                  .where((t) => t.subjectIds.contains(s.id))
                  .toList()
              case final teachers)
            RowTile(
              leading: SubjectMark(s.id),
              title: s.name,
              subtitle: teachers.isEmpty
                  ? 'Nobody teaches this yet'
                  : Fmt.list([for (final t in teachers) t.displayName]),
              trailing: teachers.isEmpty
                  ? const SizedBox.shrink()
                  : AvatarStack(teachers, max: 3),
              onTap: teachers.isEmpty
                  ? null
                  : () => _open(context, s, teachers),
            ),
      ],
    );
  }
}
