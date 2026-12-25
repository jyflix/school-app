import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/people.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'lateness.dart';

/// Picks a student and logs that they have just come in late.
Future<void> logLateArrival(BuildContext context) async {
  final student = await pickStudent(context, title: 'Who has just come in?');
  if (student == null || !context.mounted) return;
  await showSheet<void>(
    context,
    title: student.name,
    message: describe(context, student),
    builder: (_) => _LateForm(student),
  );
}

class _LateForm extends StatefulWidget {
  const _LateForm(this.student);

  final Student student;

  @override
  State<_LateForm> createState() => _LateFormState();
}

class _LateFormState extends State<_LateForm> {
  static const _usual = [
    'Missed the bus',
    'Traffic',
    'Overslept',
    'Appointment',
  ];
  static const _other = 'Something else';

  final _own = TextEditingController();
  String? _reason;
  bool _tried = false;

  @override
  void dispose() {
    _own.dispose();
    super.dispose();
  }

  String get _words => _reason == _other ? _own.text.trim() : _reason ?? '';

  void _log() {
    if (_words.isEmpty) {
      Haptic.warn(context);
      setState(() => _tried = true);
      return;
    }
    context.read<FrontDeskStore>().logLate(widget.student.id, _words);
    Haptic.success(context);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final fmt = context.fmt;
    final type = context.type;
    final p = context.colors;
    final student = widget.student;
    final minute = context.select((SchoolClock c) => c.minuteOfDay);
    final desk = context.watch<FrontDeskStore>();
    final last = desk.lastSeen(student.id, fmt.now);
    if (last is Collected || last is SentHome) return _Back(student, last!);
    final already = desk
        .latesOn(fmt.now)
        .where((l) => l.studentId == student.id)
        .firstOrNull;
    if (already != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Note(
            '${student.firstName} was already logged at '
            '${fmt.time(already.at)} today.',
            icon: Symbols.schedule_rounded,
          ),
          const SizedBox(height: 16),
          AppButton(
            'Close',
            kind: ButtonKind.soft,
            wide: true,
            onPressed: () => Navigator.pop(context),
          ),
        ],
      );
    }
    final before = lateThisMonth(context, student.id);
    return KeepWriting(
      fields: [_own],
      begun: () => _reason == _other && _own.text.trim().isNotEmpty,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(fmt.time(fmt.now), style: type.figure),
          Text(
            minute > TimetableStore.dayStart
                ? '${Fmt.minutes(minute - TimetableStore.dayStart)} after the '
                      'first bell'
                : 'Before the first bell',
            style: type.body,
          ),
          const SizedBox(height: 20),
          const FieldLabel('Why?'),
          const SizedBox(height: 9),
          Choices<String>(
            wrap: true,
            value: _reason,
            options: [for (final r in _usual) (r, r), (_other, _other)],
            onChanged: (r) => setState(() {
              _reason = r;
              _tried = false;
            }),
          ),
          Unfold(
            open: _reason == _other,
            child: _reason == _other
                ? Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: AppField(
                      label: 'What happened',
                      controller: _own,
                      autofocus: true,
                      action: TextInputAction.done,
                      error: _tried && _own.text.trim().isEmpty
                          ? 'Write a few words'
                          : null,
                      onChanged: (_) => setState(() {}),
                      onSubmitted: (_) => _log(),
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
          if (_tried && _reason == null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                'Choose a reason first.',
                style: type.small.copyWith(color: p.badText),
              ),
            ),
          if (before >= 3) ...[
            const SizedBox(height: 16),
            Note(
              '${student.firstName} has been late ${Fmt.count(before, 'time')} '
              'this month. It may help to ask if everything is all right.',
              icon: Symbols.favorite_rounded,
            ),
          ],
          const SizedBox(height: 20),
          AppButton(
            'Log ${student.firstName} as late',
            wide: true,
            onPressed: _log,
          ),
        ],
      ),
    );
  }
}

/// For a student who had left today. They are not late, so nobody asks why.
class _Back extends StatelessWidget {
  const _Back(this.student, this.left);

  final Student student;
  final Whereabouts left;

  void _log(BuildContext context) {
    final desk = context.read<FrontDeskStore>()..logLate(student.id, '');
    final back = desk.returnsOn(context.fmt.now).first;
    Haptic.success(context);
    Toast.show(
      context,
      '${student.firstName} is back in school',
      action: 'Undo',
      onAction: () => desk.undoReturn(back.id),
    );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final fmt = context.fmt;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(fmt.time(fmt.now), style: context.type.figure),
        Text(switch (left) {
          Collected(:final pass, :final at) =>
            'Left at ${fmt.time(at)} with ${pass.pickupBy}.',
          _ => 'Sent home at ${fmt.time(left.at!)}.',
        }, style: context.type.body),
        const SizedBox(height: 20),
        AppButton(
          'Log ${student.firstName} as back',
          wide: true,
          onPressed: () => _log(context),
        ),
      ],
    );
  }
}
