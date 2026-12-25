import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'family_bits.dart';

/// How a change to someone's health card reaches the school. Families write to
/// the front desk, who keeps the card; the front desk changes it here.
class HealthChange extends StatelessWidget {
  const HealthChange(this.student, {super.key, required this.forDesk});

  final Student student;
  final bool forDesk;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final desk = context.watch<DirectoryStore>().firstWithRole(Role.frontDesk);
    if (forDesk) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Families tell you in a message. Keep the card right here.',
            style: type.body,
          ),
          const SizedBox(height: 14),
          AppButton(
            'Edit allergies',
            kind: ButtonKind.soft,
            icon: Symbols.edit_rounded,
            onPressed: () => showSheet<void>(
              context,
              title: 'Allergies',
              message: 'Lunches with these in them are refused at checkout.',
              builder: (_) => _EditAllergies(student),
            ),
          ),
        ],
      );
    }
    final own = context.watch<SessionStore>().me.id == student.id;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          own
              ? 'A new allergy, medicine or worry? Write to '
                    '${desk.displayName} at the front desk, who keeps this '
                    'card.'
              : 'A new allergy, medicine or condition? Write to '
                    '${desk.displayName} at the front desk, who keeps '
                    '${student.firstName}\u2019s card.',
          style: type.body,
        ),
        const SizedBox(height: 14),
        AppButton(
          'Tell the front desk',
          kind: ButtonKind.soft,
          icon: Symbols.chat_bubble_rounded,
          onPressed: () => _write(context, desk, own: own),
        ),
      ],
    );
  }

  Future<void> _write(
    BuildContext context,
    Staff desk, {
    required bool own,
  }) async {
    final said = await showSheet<String>(
      context,
      title: 'What has changed?',
      message: 'This goes to ${desk.displayName} as a message.',
      builder: (_) => const _WriteChange(),
    );
    if (said == null || !context.mounted) return;
    chatWith(
      context,
      desk.id,
      say: own
          ? 'My health card: $said'
          : '${student.name}, ${student.classId}, health card: $said',
    );
  }
}

class _WriteChange extends StatefulWidget {
  const _WriteChange();

  @override
  State<_WriteChange> createState() => _WriteChangeState();
}

class _WriteChangeState extends State<_WriteChange> {
  final _text = TextEditingController();
  bool _tried = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => KeepWriting(
    fields: [_text],
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppField(
          controller: _text,
          autofocus: true,
          lines: 3,
          hint: 'A new inhaler, to use before PE',
          error: _tried && _text.text.trim().isEmpty
              ? 'Write what the school should know.'
              : null,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 18),
        AppButton(
          'Send message',
          wide: true,
          icon: Symbols.send_rounded,
          onPressed: () {
            final text = _text.text.trim();
            if (text.isEmpty) {
              Haptic.warn(context);
              return setState(() => _tried = true);
            }
            Navigator.of(context).pop(text);
          },
        ),
      ],
    ),
  );
}

class _EditAllergies extends StatefulWidget {
  const _EditAllergies(this.student);

  final Student student;

  @override
  State<_EditAllergies> createState() => _EditAllergiesState();
}

class _EditAllergiesState extends State<_EditAllergies> {
  late Set<String> _picked = {...widget.student.allergies};
  final _other = TextEditingController();

  /// What the kitchen labels its dishes with, so that menus can warn.
  static const _common = [
    'Peanuts',
    'Tree nuts',
    'Dairy',
    'Eggs',
    'Gluten',
    'Fish',
    'Soy',
    'Sesame',
  ];

  late final _options = {..._common, ...widget.student.allergies};

  @override
  void dispose() {
    _other.dispose();
    super.dispose();
  }

  void _save() {
    final other = _other.text.trim();
    // Typed in although it is on the list already.
    final known = _options.where((a) => a.toLowerCase() == other.toLowerCase());
    final directory = context.read<DirectoryStore>();
    directory.updatePerson(
      directory
          .student(widget.student.id)
          .copyWith(
            allergies: {
              ..._picked,
              if (other.isNotEmpty) known.firstOrNull ?? other,
            }.toList(),
          ),
    );
    // Lunch may already be ordered.
    context.read<CanteenStore>().recheck(widget.student.id);
    Haptic.success(context);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => KeepWriting(
    fields: [_other],
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MultiChoices(
          options: [for (final a in _options) (a, a)],
          values: _picked,
          onChanged: (v) => setState(() => _picked = v),
        ),
        const SizedBox(height: 16),
        AppField(
          controller: _other,
          label: 'Something else',
          hint: 'Bee stings',
          action: TextInputAction.done,
        ),
        const SizedBox(height: 18),
        AppButton('Save allergies', wide: true, onPressed: _save),
      ],
    ),
  );
}
