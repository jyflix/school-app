import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'bits.dart';
import 'slip.dart';

/// Writes one bill and sends it to every student in the classes chosen. Closes
/// with the bill's title once it has gone out.
class NewBillPage extends StatefulWidget {
  const NewBillPage({super.key});

  @override
  State<NewBillPage> createState() => _NewBillPageState();
}

/// One line of the bill while it is being typed.
class _Line {
  final label = TextEditingController();
  final amount = TextEditingController();

  int? get cents => parseMoney(amount.text);

  bool get isEmpty => label.text.trim().isEmpty && amount.text.trim().isEmpty;
  bool get isReady => label.text.trim().isNotEmpty && (cents ?? 0) > 0;

  void dispose() {
    label.dispose();
    amount.dispose();
  }
}

class _NewBillPageState extends State<NewBillPage> {
  final _title = TextEditingController();
  final _lines = [_Line()];
  Set<String> _classes = {};
  DateTime? _dueOn;

  @override
  void dispose() {
    _title.dispose();
    for (final l in _lines) {
      l.dispose();
    }
    super.dispose();
  }

  void _changed([_]) => setState(() {});

  /// The next thing to fill in, or null when the bill can go out.
  String? get _missing {
    final typed = _lines.where((l) => !l.isEmpty);
    if (_title.text.trim().isEmpty) return 'Give the bill a name';
    if (typed.isEmpty) return 'Add what it is for and how much';
    if (typed.any((l) => !l.isReady)) return 'Finish the line you started';
    if (_classes.isEmpty) return 'Choose at least one class';
    if (_dueOn == null) return 'Choose when it is due';
    return null;
  }

  /// The chosen classes that already have a bill with this name to pay.
  List<String> _twice() {
    final title = _title.text.trim().toLowerCase();
    final directory = context.read<DirectoryStore>();
    final billed = {
      for (final i in context.watch<FinanceStore>().invoices())
        if (!i.isPaid && i.title.toLowerCase() == title)
          directory.student(i.studentId).classId,
    };
    return [
      for (final c in directory.classes)
        if (_classes.contains(c.id) && billed.contains(c.id)) c.id,
    ];
  }

  void _send() {
    final title = _title.text.trim();
    final finance = context.read<FinanceStore>();
    final sent = finance.issue(
      title: title,
      lines: [
        for (final l in _lines)
          if (!l.isEmpty) InvoiceLine(l.label.text.trim(), l.cents!),
      ],
      classIds: [
        for (final c in context.read<DirectoryStore>().classes)
          if (_classes.contains(c.id)) c.id,
      ],
      dueOn: _dueOn!,
    );
    Toast.show(
      context,
      '${Fmt.count(sent.length, 'bill')} sent',
      action: 'Undo',
      onAction: () => finance.takeBack([for (final i in sent) i.id]),
    );
    Navigator.pop(context, title);
  }

  @override
  Widget build(BuildContext context) {
    final directory = context.watch<DirectoryStore>();
    final today = context.select((SchoolClock c) => c.today);
    final students = [for (final c in _classes) ...directory.studentsIn(c)];
    final each = _lines.fold(0, (sum, l) => sum + (l.cents ?? 0));
    final missing = _missing;
    final all = {for (final c in directory.classes) c.id};
    return KeepWriting(
      fields: [
        _title,
        for (final l in _lines) ...[l.label, l.amount],
      ],
      child: PageFrame(
        title: 'New bill',
        bottom: missing == null
            ? MoneySlide(
                'Slide to send ${Fmt.count(students.length, 'bill')}',
                icon: Symbols.send_rounded,
                onDone: _send,
              )
            : AppButton(missing, wide: true),
        children: [
          AppField(
            label: 'What is it for?',
            hint: 'Science fair kit',
            controller: _title,
            onChanged: _changed,
          ),
          const SizedBox(height: 22),
          const FieldLabel('Lines on the bill'),
          const SizedBox(height: 8),
          for (final l in _lines)
            Padding(
              key: ObjectKey(l),
              padding: const EdgeInsets.only(bottom: 10),
              child: _LineFields(
                l,
                last: l == _lines.last,
                onChanged: _changed,
                onRemove: _lines.length == 1
                    ? null
                    : () => setState(() {
                        _lines.remove(l);
                        l.dispose();
                      }),
              ),
            ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton(
              'Add a line',
              small: true,
              kind: ButtonKind.soft,
              icon: Symbols.add_rounded,
              onPressed: () => setState(() => _lines.add(_Line())),
            ),
          ),
          const SizedBox(height: 22),
          const FieldLabel('Who gets it?'),
          const SizedBox(height: 8),
          MultiChoices(
            options: [for (final c in directory.classes) (c.id, c.id)],
            values: _classes,
            onChanged: (v) => setState(() => _classes = v),
          ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton(
              _classes.length == all.length ? 'Clear' : 'The whole school',
              small: true,
              kind: ButtonKind.plain,
              onPressed: () => setState(
                () => _classes = _classes.length == all.length ? {} : all,
              ),
            ),
          ),
          const SizedBox(height: 14),
          DateField(
            label: 'When is it due?',
            value: _dueOn,
            first: addDays(today, 1),
            onChanged: (d) => setState(() => _dueOn = d),
          ),
          const SizedBox(height: 28),
          _Preview(
            title: _title.text.trim(),
            lines: [
              for (final l in _lines)
                if (!l.isEmpty) (l.label.text.trim(), l.cents ?? 0),
            ],
            each: each,
            dueOn: _dueOn,
            students: students,
            twice: _twice(),
          ),
        ],
      ),
    );
  }
}

class _LineFields extends StatelessWidget {
  const _LineFields(
    this.line, {
    required this.last,
    required this.onChanged,
    required this.onRemove,
  });

  final _Line line;
  final bool last;
  final ValueChanged<String> onChanged;

  /// Null for the only line.
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final label = AppField(
      hint: 'Kit and materials',
      controller: line.label,
      onChanged: onChanged,
    );
    final amount = MoneyField.bare(
      controller: line.amount,
      hint: '${context.fmt.currency}0',
      action: last ? TextInputAction.done : null,
      onChanged: onChanged,
    );
    final remove = onRemove == null
        ? null
        : RoundButton(
            icon: Symbols.close_rounded,
            label: 'Remove this line',
            onTap: onRemove,
          );
    if (textRoom(context) < 270) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          label,
          Row(
            spacing: 10,
            children: [
              Expanded(child: amount),
              ?remove,
            ],
          ),
        ],
      );
    }
    return Row(
      spacing: 10,
      children: [
        Expanded(flex: 3, child: label),
        Expanded(flex: 2, child: amount),
        ?remove,
      ],
    );
  }
}

/// The bill as families will get it, on a pile that grows with the number of
/// copies, and what it all comes to.
class _Preview extends StatelessWidget {
  const _Preview({
    required this.title,
    required this.lines,
    required this.each,
    required this.dueOn,
    required this.students,
    required this.twice,
  });

  final String title;
  final List<(String, int)> lines;
  final int each;
  final DateTime? dueOn;
  final List<Student> students;

  /// Classes that would owe a bill with this name twice.
  final List<String> twice;

  @override
  Widget build(BuildContext context) {
    final fmt = context.fmt;
    final type = context.type;
    final p = context.colors;
    final families = {for (final s in students) s.guardianIds.join(' ')}.length;
    final due = dueOn;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Before it goes out', style: type.title),
        const SizedBox(height: 10),
        BigMoney(each * students.length, size: 40),
        Text(
          students.isEmpty
              ? 'Choose classes to see how many families get it.'
              : '${Fmt.count(students.length, 'bill')} to '
                    '${Fmt.count(families, 'family', 'families')}, '
                    '${fmt.money(each)} each',
          style: type.small,
        ),
        Resize(
          child: twice.isEmpty
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: Note(
                    '${Fmt.list(twice)} already '
                    '${twice.length == 1 ? 'has' : 'have'} a bill called '
                    '$title that is not paid yet. Those families would owe '
                    'both.',
                    icon: Symbols.content_copy_rounded,
                    tone: Tone.warn,
                  ),
                ),
        ),
        const SizedBox(height: 18),
        _Pile(
          copies: students.length,
          child: TornPaper(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 26),
            radius: Corners.tile,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  title.isEmpty ? 'Name of the bill' : title,
                  style: type.heading.copyWith(
                    color: title.isEmpty ? p.inkFaint : null,
                  ),
                ),
                Text(
                  due == null ? 'No due date yet' : 'Due ${fmt.weekday(due)}',
                  style: type.small,
                ),
                const DashedRule(),
                for (final (label, cents) in lines)
                  SlipLine(label.isEmpty ? 'Line' : label, fmt.money(cents)),
                SlipLine('Total', fmt.money(each), strong: true),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// A sheet of paper with a few more fanned out below it, more of them the more
/// [copies] there are.
class _Pile extends StatelessWidget {
  const _Pile({required this.copies, required this.child});

  final int copies;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final sheets = switch (copies) {
      < 2 => 0,
      < 25 => 1,
      < 60 => 2,
      _ => 3,
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (var i = 3; i > 0; i--)
            Positioned.fill(
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: i <= sheets ? 1 : 0),
                duration: context.motion(Motion.slow),
                curve: Motion.pop,
                builder: (context, t, sheet) => Transform.translate(
                  offset: Offset(0, 5.0 * i * t),
                  child: Transform.rotate(
                    angle: (i.isOdd ? -.014 : .012) * i * t,
                    child: Opacity(opacity: t.clamp(0, 1), child: sheet),
                  ),
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Color.alphaBlend(
                      p.ink.withValues(alpha: .05 * i),
                      p.surface,
                    ),
                    borderRadius: BorderRadius.circular(Corners.tile),
                  ),
                ),
              ),
            ),
          child,
        ],
      ),
    );
  }
}
