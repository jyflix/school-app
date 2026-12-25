import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/people.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'enquiry_form.dart';

/// Adds a student or a member of staff. Closes with the new person's id.
class AddPersonPage extends StatefulWidget {
  const AddPersonPage({super.key, this.staff = false});

  /// Starts with the staff form.
  final bool staff;

  @override
  State<AddPersonPage> createState() => _AddPersonPageState();
}

class _AddPersonPageState extends State<AddPersonPage> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _guardian = TextEditingController();
  final _title = TextEditingController();
  final _pay = TextEditingController();

  late bool _staff = widget.staff;
  String? _classId;
  House? _house;
  Role _role = Role.teacher;
  Set<String> _subjects = {};

  /// Problems are only pointed out once someone has tried to save.
  bool _checked = false;

  @override
  void dispose() {
    for (final c in [_name, _phone, _guardian, _title, _pay]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Everything that still has to be put right, by field.
  Map<String, String> get _problems => {
    if (_name.text.trim().isEmpty) 'name': 'Enter their name.',
    'phone': ?phoneProblem(_phone.text),
    if (_staff) ...{
      if (_role == Role.teacher && _subjects.isEmpty)
        'subjects': 'Choose at least one subject.',
      if ((int.tryParse(_pay.text) ?? 0) <= 0)
        'pay': 'Enter what they are paid each month.',
    } else ...{
      if (_classId == null) 'class': 'Choose a class.',
      if (_guardian.text.trim().isEmpty)
        'guardian': 'Enter a parent or guardian.',
    },
  };

  void _save() {
    if (_problems.isNotEmpty) {
      Haptic.warn(context);
      setState(() => _checked = true);
      return;
    }
    final directory = context.read<DirectoryStore>();
    final person = _staff
        ? directory.hire(
            name: _name.text.trim(),
            role: _role,
            title: _jobTitle,
            phone: _phone.text.trim(),
            monthlyPay: int.parse(_pay.text) * 100,
            subjectIds: _role == Role.teacher ? _subjects.toList() : const [],
          )
        : directory.enrol(
            name: _name.text.trim(),
            classId: _classId!,
            guardianName: _guardian.text.trim(),
            guardianPhone: _phone.text.trim(),
            house: _house,
            by: context.read<SessionStore>().me.id,
          );
    Haptic.success(context);
    Navigator.pop(context, person.id);
  }

  /// A parent who is already at the school, so that a brother or sister joins
  /// the same family.
  Guardian? _known(DirectoryStore directory) => directory.guardians
      .where(
        (g) => g.name == _guardian.text.trim() && g.phone == _phone.text.trim(),
      )
      .firstOrNull;

  @override
  Widget build(BuildContext context) {
    final wrong = _checked ? _problems : const <String, String>{};
    return KeepWriting(
      fields: [_name, _phone, _guardian, _title, _pay],
      child: PageFrame(
        title: _staff ? 'Add staff' : 'Add a student',
        bottom: AppButton(
          _staff ? 'Add to staff' : 'Add student',
          wide: true,
          onPressed: _save,
        ),
        children: [
          Segments<bool>(
            options: const [(false, 'Student'), (true, 'Staff')],
            value: _staff,
            onChanged: (v) => setState(() {
              _staff = v;
              _checked = false;
            }),
          ),
          const SizedBox(height: 22),
          AppField(
            label: 'Full name',
            controller: _name,
            capitalization: TextCapitalization.words,
            error: wrong['name'],
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 20),
          KeyedSubtree(
            key: ValueKey(_staff),
            child: Reveal(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 20,
                children: _staff ? _staffFields(wrong) : _studentFields(wrong),
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _studentFields(Map<String, String> wrong) {
    final directory = context.watch<DirectoryStore>();
    final known = _known(directory);
    return [
      PickerField(
        label: 'Class',
        value: _classId == null ? null : directory.classById(_classId!).label,
        error: wrong['class'],
        onTap: () async {
          final c = await pickClass(context, selectedId: _classId);
          if (c != null && mounted) setState(() => _classId = c.id);
        },
      ),
      AppField(
        label: 'Parent or guardian',
        controller: _guardian,
        capitalization: TextCapitalization.words,
        error: wrong['guardian'],
        onChanged: (_) => setState(() {}),
      ),
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _phoneField('Their phone number', wrong, TextInputAction.done),
          Unfold(
            open: known != null,
            child: known == null
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Note(
                      '${known.name} is already here as '
                      '${describe(context, known)}. The new student joins the '
                      'same family.',
                      icon: Symbols.family_restroom_rounded,
                    ),
                  ),
          ),
        ],
      ),
      _group(
        'House',
        Choices<House?>(
          options: [
            (null, 'Keep houses even'),
            for (final h in House.values) (h, h.label),
          ],
          value: _house,
          wrap: true,
          onChanged: (h) => setState(() => _house = h),
        ),
      ),
    ];
  }

  List<Widget> _staffFields(Map<String, String> wrong) => [
    _group(
      'Role',
      Choices<Role>(
        options: [
          for (final r in Role.values)
            if (r.isStaff) (r, r.label),
        ],
        value: _role,
        wrap: true,
        onChanged: (r) => setState(() => _role = r),
      ),
    ),
    Unfold(
      open: _role == Role.teacher,
      child: _group(
        'Subjects',
        MultiChoices<String>(
          options: [for (final s in DirectoryStore.subjects) (s.id, s.name)],
          values: _subjects,
          onChanged: (v) => setState(() => _subjects = v),
        ),
        error: wrong['subjects'],
      ),
    ),
    AppField(
      label: 'Job title',
      controller: _title,
      hint: _usualTitle,
      help: _title.text.trim().isEmpty
          ? 'Leave it empty to use "$_usualTitle".'
          : null,
      onChanged: (_) => setState(() {}),
    ),
    _phoneField('Phone number', wrong),
    AppField(
      label: 'Pay each month',
      controller: _pay,
      keyboard: TextInputType.number,
      formatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(6),
      ],
      action: TextInputAction.done,
      error: wrong['pay'],
      help: switch (int.tryParse(_pay.text)) {
        final pay? when pay > 0 => '${context.fmt.money(pay * 100)} a month',
        _ => 'Whole amounts, before tax',
      },
      onChanged: (_) => setState(() {}),
    ),
  ];

  String get _jobTitle =>
      _title.text.trim().isEmpty ? _usualTitle : _title.text.trim();

  /// What most people in this role are called.
  String get _usualTitle => switch (_role) {
    Role.teacher when _subjects.isNotEmpty =>
      '${DirectoryStore.subject(_subjects.first).name} teacher',
    final other => other.label,
  };

  Widget _phoneField(
    String label,
    Map<String, String> wrong, [
    TextInputAction? action,
  ]) => AppField(
    label: label,
    controller: _phone,
    keyboard: TextInputType.phone,
    action: action,
    formatters: phoneFormatters,
    error: wrong['phone'],
    onChanged: (_) => setState(() {}),
  );

  Widget _group(String label, Widget child, {String? error}) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      FieldLabel(label),
      const SizedBox(height: 8),
      child,
      if (error != null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            error,
            style: context.type.small.copyWith(color: context.colors.badText),
          ),
        ),
    ],
  );
}
