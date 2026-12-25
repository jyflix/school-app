import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';

/// Which day a task is for: today, tomorrow, or one from the calendar.
class DayChips extends StatelessWidget {
  const DayChips({super.key, required this.value, required this.onChanged});

  final DateTime value;
  final ValueChanged<DateTime> onChanged;

  @override
  Widget build(BuildContext context) {
    final today = context.select((SchoolClock c) => c.today);
    final days = daysBetween(today, value);
    final other = days < 0 || days > 1;
    return Choices<int>(
      wrap: true,
      options: [
        (0, 'Today'),
        (1, 'Tomorrow'),
        (2, other ? context.fmt.day(value) : 'Pick a day'),
      ],
      icons: const {2: Symbols.calendar_month_rounded},
      value: other ? 2 : days,
      onChanged: (v) async {
        if (v < 2) return onChanged(addDays(today, v));
        final picked = await pickDay(
          context,
          title: 'Pick a day',
          value: days < 0 ? today : value,
          first: today,
          last: DateTime(today.year + 1, today.month, today.day),
        );
        if (picked != null) onChanged(picked);
      },
    );
  }
}

/// The line at the top of the list where new tasks are written.
class PlannerAdd extends StatefulWidget {
  const PlannerAdd({super.key, required this.onAdd});

  final void Function(String title, DateTime due) onAdd;

  @override
  State<PlannerAdd> createState() => _PlannerAddState();
}

class _PlannerAddState extends State<PlannerAdd> {
  final _text = TextEditingController();
  final _focus = FocusNode();

  /// Null means today, so the page is still right after midnight.
  DateTime? _due;
  String? _error;
  int _refused = 0;

  /// What was just added, until the next one is started.
  String? _added;

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _add(DateTime due, {bool keepTyping = false}) {
    final title = _text.text.trim();
    if (title.isEmpty) {
      Haptic.warn(context);
      setState(() {
        _error = 'Write what you need to do first.';
        _refused++;
      });
      _focus.requestFocus();
      return;
    }
    Haptic.success(context);
    widget.onAdd(title, due);
    _text.clear();
    setState(() {
      _error = null;
      _added = 'Added for ${context.fmt.dayInline(due)}';
    });
    // Several things often come to mind at once.
    if (keepTyping) _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final today = context.select((SchoolClock c) => c.today);
    final due = _due ?? today;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Shake(
          trigger: _refused,
          child: AppField(
            controller: _text,
            focusNode: _focus,
            hint: 'Add a task',
            error: _error,
            action: TextInputAction.done,
            maxLength: 120,
            onChanged: (_) {
              if (_error != null || _added != null) {
                setState(() => _error = _added = null);
              }
            },
            onSubmitted: (_) => _add(due, keepTyping: true),
            trailing: Padding(
              padding: const EdgeInsets.all(4),
              // A tooltip inside a text field breaks screen reading once the
              // field scrolls away, and this button is already named.
              child: TooltipVisibility(
                visible: false,
                child: ValueListenableBuilder(
                  valueListenable: _text,
                  builder: (context, value, _) {
                    final ready = value.text.trim().isNotEmpty;
                    return RoundButton(
                      icon: Symbols.add_rounded,
                      label: 'Add to list',
                      color: ready
                          ? p.onAccent
                          : p.isDark
                          ? p.ink
                          : p.accent,
                      background: ready ? p.accent : p.wash,
                      onTap: () => _add(due),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        DayChips(value: due, onChanged: (d) => setState(() => _due = d)),
        Unfold(
          open: _added != null,
          child: Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Semantics(
              liveRegion: true,
              child: Row(
                children: [
                  DrawnTick(
                    done: _added != null,
                    size: 20,
                    width: 2.6,
                    color: p.goodText,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(_added ?? '', style: context.type.small),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// What someone decided in the task sheet.
sealed class TaskChange {
  const TaskChange();
}

/// The task has new words or a new day.
final class TaskChanged extends TaskChange {
  const TaskChanged(this.title, this.due);

  final String title;
  final DateTime due;
}

/// The task should go.
final class TaskDeleted extends TaskChange {
  const TaskDeleted();
}

/// Opens a sheet to change a task. Null when nothing was decided.
Future<TaskChange?> editTask(BuildContext context, PlannerTask task) =>
    showSheet<TaskChange>(
      context,
      title: 'Change this task',
      builder: (context) => _TaskForm(task),
    );

class _TaskForm extends StatefulWidget {
  const _TaskForm(this.task);

  final PlannerTask task;

  @override
  State<_TaskForm> createState() => _TaskFormState();
}

class _TaskFormState extends State<_TaskForm> {
  late final _text = TextEditingController(text: widget.task.title);
  late DateTime _due = widget.task.due;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _save() {
    final title = _text.text.trim();
    if (title.isEmpty) {
      Haptic.warn(context);
      setState(() => _error = 'Write what you need to do, or delete it.');
      return;
    }
    Navigator.pop(context, TaskChanged(title, _due));
  }

  @override
  Widget build(BuildContext context) => KeepWriting(
    fields: [_text],
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppField(
          controller: _text,
          error: _error,
          maxLength: 120,
          action: TextInputAction.done,
          onChanged: (_) {
            if (_error != null) setState(() => _error = null);
          },
          onSubmitted: (_) => _save(),
        ),
        const SizedBox(height: 12),
        DayChips(value: _due, onChanged: (d) => setState(() => _due = d)),
        const SizedBox(height: 20),
        AppButton('Save changes', wide: true, onPressed: _save),
        const SizedBox(height: 8),
        AppButton(
          'Delete task',
          wide: true,
          kind: ButtonKind.danger,
          icon: Symbols.delete_rounded,
          onPressed: () => Navigator.pop(context, const TaskDeleted()),
        ),
      ],
    ),
  );
}
