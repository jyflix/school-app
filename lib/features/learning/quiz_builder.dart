import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'field_problem.dart';
import 'quiz_draft.dart';
import 'quiz_question_editor.dart';

/// Where a teacher writes a quiz: who it is for, then one question at a time.
class QuizBuilder extends StatefulWidget {
  const QuizBuilder({super.key});

  @override
  State<QuizBuilder> createState() => _QuizBuilderState();
}

class _QuizBuilderState extends State<QuizBuilder> {
  final _title = TextEditingController();
  final _questions = [QuestionDraft()];
  final _titleKey = GlobalKey();
  final _editorKey = GlobalKey();
  ({String classId, String subjectId})? _room;
  int _seconds = 30;
  int _open = 0;

  /// Turned on by the first attempt to publish, so nobody is told off for
  /// fields they have not reached yet.
  bool _checked = false;
  int _refusals = 0;
  bool _published = false;

  bool get _touched =>
      _title.text.trim().isNotEmpty || _questions.any((q) => !q.isBlank);

  @override
  void dispose() {
    _title.dispose();
    for (final q in _questions) {
      q.dispose();
    }
    super.dispose();
  }

  /// What is stopping the quiz from going out, or null when it is ready.
  String? get _problem {
    if (_title.text.trim().isEmpty) return 'The quiz needs a title';
    if (_room == null) return 'Choose the class it is for';
    for (final (i, q) in _questions.indexed) {
      if (q.missing case final missing?) return 'Question ${i + 1} $missing';
    }
    return null;
  }

  void _publish() {
    FocusScope.of(context).unfocus();
    if (_problem != null) {
      Haptic.warn(context);
      final titled = _title.text.trim().isNotEmpty && _room != null;
      final broken = _questions.indexWhere((q) => !q.isReady);
      setState(() {
        _checked = true;
        _refusals++;
        if (titled && broken >= 0) _open = broken;
      });
      _bringIntoView(titled ? _editorKey : _titleKey);
      return;
    }
    final room = _room!;
    context.read<LearningStore>().createQuiz(
      title: _title.text.trim(),
      subjectId: room.subjectId,
      classId: room.classId,
      teacherId: context.read<SessionStore>().me.id,
      secondsPerQuestion: _seconds,
      questions: [for (final q in _questions) q.toQuestion()],
    );
    Haptic.success(context);
    setState(() => _published = true);
    final label = context.read<DirectoryStore>().classById(room.classId).label;
    Toast.show(context, '$label can try it now');
    Navigator.pop(context);
  }

  void _bringIntoView(GlobalKey key) =>
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final target = key.currentContext;
        if (target == null || !mounted) return;
        Scrollable.ensureVisible(
          target,
          alignment: .1,
          duration: context.motion(Motion.slow),
          curve: Motion.enter,
        );
      });

  /// Turns to another question. The fields of the last one go, and the keyboard
  /// with them. Otherwise it would go back to whatever was typed in before.
  void _turnTo(int index) {
    FocusScope.of(context).unfocus();
    setState(() => _open = index);
  }

  void _add() {
    final fresh = QuestionDraft();
    _questions.add(fresh);
    _turnTo(_questions.length - 1);
    _bringIntoView(_editorKey);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => fresh.promptFocus.requestFocus(),
    );
  }

  void _remove() {
    FocusScope.of(context).unfocus();
    final gone = _questions[_open];
    setState(() {
      _questions.removeAt(_open);
      _open = _open.clamp(0, _questions.length - 1);
    });
    // Its fields are still on screen until this frame is drawn.
    WidgetsBinding.instance.addPostFrameCallback((_) => gone.dispose());
  }

  Future<void> _leave() async {
    final go = await confirm(
      context,
      title: 'Leave without finishing?',
      message:
          'This quiz has not been given to a class. What you have written '
          'will be lost.',
      action: 'Throw it away',
      cancel: 'Keep writing',
      danger: true,
    );
    if (go && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final me = context.watch<SessionStore>().me;
    final directory = context.watch<DirectoryStore>();
    final load = context.watch<TimetableStore>().teachingLoad(me.id);
    final oneSubject = {for (final l in load) l.subjectId}.length == 1;
    final room = _room;
    final problem = _checked ? _problem : null;

    return PopScope(
      canPop: _published || !_touched,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _leave();
      },
      child: PageFrame(
        title: 'New quiz',
        bottom: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Unfold(
              open: problem != null,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _NotReady(problem ?? ''),
              ),
            ),
            Shake(
              trigger: _refusals,
              child: AppButton(
                room == null
                    ? 'Give to a class'
                    : 'Give to ${directory.classById(room.classId).label}',
                wide: true,
                onPressed: _publish,
              ),
            ),
          ],
        ),
        children: [
          AppField(
            key: _titleKey,
            label: 'Title',
            hint: 'Photosynthesis check',
            controller: _title,
            error: _checked && _title.text.trim().isEmpty
                ? 'Give the quiz a title'
                : null,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 22),
          const FieldLabel('Class'),
          const SizedBox(height: 8),
          Choices(
            wrap: true,
            value: room,
            options: [
              for (final l in load)
                (
                  l,
                  oneSubject
                      ? directory.classById(l.classId).label
                      : '${directory.classById(l.classId).label} '
                            '${DirectoryStore.subject(l.subjectId).name}',
                ),
            ],
            onChanged: (l) => setState(() => _room = l),
          ),
          FieldProblem(
            'Choose the class it is for',
            show: _checked && room == null,
          ),
          const SizedBox(height: 14),
          CountField(
            label: 'Time per question',
            value: _seconds,
            min: 10,
            max: 120,
            step: 5,
            format: (v) => '$v s',
            onChanged: (v) => setState(() => _seconds = v),
          ),
          Section(
            title: Fmt.count(_questions.length, 'question'),
            child: QuestionStrip(
              questions: _questions,
              open: _open,
              checked: _checked,
              onOpen: _turnTo,
              onAdd: _add,
            ),
          ),
          const SizedBox(height: 14),
          KeyedSubtree(
            key: _editorKey,
            child: QuestionEditor(
              _questions[_open],
              key: ValueKey(_questions[_open].id),
              number: _open + 1,
              checked: _checked,
              onChanged: () => setState(() {}),
              onRemove: _questions.length > 1 ? _remove : null,
            ),
          ),
        ],
      ),
    );
  }
}

class _NotReady extends StatelessWidget {
  const _NotReady(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return Semantics(
      liveRegion: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Symbols.error_rounded, size: 21, fill: 1, color: p.badText),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: context.type.small.copyWith(
                color: p.badText,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
