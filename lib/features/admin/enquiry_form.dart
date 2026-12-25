import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';

/// What is wrong with a phone number, or null when it can be called.
String? phoneProblem(String text) {
  final digits = text.replaceAll(RegExp(r'\D'), '').length;
  if (digits == 0) return 'Enter a phone number.';
  return digits < 7 ? 'That number is too short to call.' : null;
}

/// What can be typed into a phone field.
final phoneFormatters = [
  FilteringTextInputFormatter.allow(RegExp(r'[\d+()\- ]')),
];

/// Writes down a family that asked about a place. Closes with the new
/// applicant's id.
class EnquiryForm extends StatefulWidget {
  const EnquiryForm({super.key});

  @override
  State<EnquiryForm> createState() => _EnquiryFormState();
}

class _EnquiryFormState extends State<EnquiryForm> {
  final _name = TextEditingController();
  final _guardian = TextEditingController();
  final _phone = TextEditingController();
  final _note = TextEditingController();
  int? _grade;

  /// Problems are only pointed out once someone has tried to add it.
  bool _checked = false;

  @override
  void dispose() {
    for (final c in [_name, _guardian, _phone, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  String? get _nameProblem {
    final name = _name.text.trim();
    if (name.isEmpty) return 'Enter the student\'s name.';
    final same = context
        .read<AdmissionsStore>()
        .applicants
        .where(
          (a) =>
              a.name.toLowerCase() == name.toLowerCase() &&
              a.stage != AdmissionStage.enrolled,
        )
        .firstOrNull;
    return same == null
        ? null
        : '${same.name} is already here, at ${same.stage.label}.';
  }

  void _save() {
    final fine =
        _nameProblem == null &&
        _grade != null &&
        _guardian.text.trim().isNotEmpty &&
        phoneProblem(_phone.text) == null;
    if (!fine) {
      Haptic.warn(context);
      setState(() => _checked = true);
      return;
    }
    final store = context.read<AdmissionsStore>()
      ..add(
        name: _name.text.trim(),
        grade: _grade!,
        guardianName: _guardian.text.trim(),
        phone: _phone.text.trim(),
        note: _note.text.trim(),
      );
    Navigator.pop(context, store.applicants.first.id);
  }

  @override
  Widget build(BuildContext context) {
    final grades = {
      for (final c in context.watch<DirectoryStore>().classes) c.grade,
    }.toList()..sort();
    String? said(String? problem) => _checked ? problem : null;
    void retype(String _) {
      if (_checked) setState(() {});
    }

    return KeepWriting(
      fields: [_name, _guardian, _phone, _note],
      child: PageFrame(
        title: 'New enquiry',
        bottom: AppButton('Add enquiry', wide: true, onPressed: _save),
        children: [
          AppField(
            label: 'Student\'s name',
            controller: _name,
            capitalization: TextCapitalization.words,
            action: TextInputAction.next,
            autofocus: true,
            error: said(_nameProblem),
            onChanged: retype,
          ),
          const SizedBox(height: 20),
          const FieldLabel('Grade they would join'),
          const SizedBox(height: 8),
          Choices<int>(
            options: [for (final g in grades) (g, 'Grade $g')],
            value: _grade,
            wrap: true,
            onChanged: (g) => setState(() => _grade = g),
          ),
          Unfold(
            open: _checked && _grade == null,
            child: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Choose a grade.',
                style: context.type.small.copyWith(
                  color: context.colors.badText,
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          AppField(
            label: 'Parent or guardian',
            controller: _guardian,
            capitalization: TextCapitalization.words,
            action: TextInputAction.next,
            error: said(
              _guardian.text.trim().isEmpty ? 'Enter who called.' : null,
            ),
            onChanged: retype,
          ),
          const SizedBox(height: 20),
          AppField(
            label: 'Their phone number',
            controller: _phone,
            keyboard: TextInputType.phone,
            action: TextInputAction.next,
            formatters: phoneFormatters,
            error: said(phoneProblem(_phone.text)),
            onChanged: retype,
          ),
          const SizedBox(height: 20),
          AppField(
            label: 'Note',
            controller: _note,
            hint: 'What they asked about, or when to call back',
            lines: 3,
          ),
        ],
      ),
    );
  }
}
