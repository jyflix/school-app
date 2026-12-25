import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'bubble.dart';

/// A student's question with room to answer it right there. Once it is sent,
/// the answer takes the place of the box it was written in.
class WaitingQuestion extends StatefulWidget {
  const WaitingQuestion(
    this.doubt, {
    super.key,
    this.onAnswered,
    this.writing = false,
  });

  final Doubt doubt;
  final VoidCallback? onAnswered;

  /// Opens with the answer box ready.
  final bool writing;

  @override
  State<WaitingQuestion> createState() => _WaitingQuestionState();
}

class _WaitingQuestionState extends State<WaitingQuestion> {
  final _answer = TextEditingController();
  final _focus = FocusNode();
  late bool _writing;
  String? _problem;
  int _refusals = 0;

  @override
  void initState() {
    super.initState();
    // Picks up an answer that was left half way.
    _answer.text =
        context.read<LearningStore>().answerDrafts[widget.doubt.id] ?? '';
    _writing = widget.writing || _answer.text.trim().isNotEmpty;
  }

  @override
  void dispose() {
    _answer.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _write() {
    setState(() => _writing = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  void _send() {
    final text = _answer.text.trim();
    if (text.isEmpty) {
      Haptic.warn(context);
      setState(() {
        _problem = 'Write an answer first';
        _refusals++;
      });
      return;
    }
    _focus.unfocus();
    context.read<LearningStore>().answer(widget.doubt.id, text);
    Haptic.success(context);
    setState(() => _writing = false);
    widget.onAnswered?.call();
  }

  @override
  Widget build(BuildContext context) {
    final doubt = widget.doubt;
    final type = context.type;
    final p = context.colors;
    final directory = context.read<DirectoryStore>();
    final person = directory.find(doubt.studentId);
    final room = person is Student
        ? directory.classById(person.classId).label
        : null;
    final first = person?.firstName ?? 'this student';
    final below = context.largeText;
    final open = !doubt.isAnswered && !_writing;
    final answer = AppButton(
      'Answer',
      small: true,
      kind: ButtonKind.soft,
      onPressed: _write,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.only(end: 24),
          child: Bubble(
            child: Text(
              doubt.question,
              style: type.body.copyWith(fontSize: 17.5),
            ),
          ),
        ),
        const SizedBox(height: 5),
        Row(
          children: [
            Avatar(person, size: 40),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(person?.displayName ?? 'Former member', style: type.row),
                  Text(
                    room == null
                        ? context.fmt.dayTime(doubt.askedAt)
                        : '$room, ${context.fmt.dayTimeInline(doubt.askedAt)}',
                    style: type.small,
                  ),
                  if (below)
                    Unfold(
                      open: open,
                      child: Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: answer,
                      ),
                    ),
                ],
              ),
            ),
            if (!below) ...[
              const SizedBox(width: 10),
              Swap(
                value: open,
                // Keeps its room, so that the name beside it stays as it is.
                child: Visibility(
                  visible: open,
                  maintainState: true,
                  maintainAnimation: true,
                  maintainSize: true,
                  child: answer,
                ),
              ),
            ],
          ],
        ),
        Unfold(
          open: !open,
          child: SwapBlock(
            value: doubt.isAnswered,
            child: doubt.isAnswered
                ? Padding(
                    padding: const EdgeInsetsDirectional.only(
                      start: 24,
                      top: 14,
                    ),
                    child: SpeakUp(
                      mine: true,
                      child: Bubble(
                        mine: true,
                        child: Text(
                          doubt.answer!,
                          style: type.body.copyWith(color: p.onAccent),
                        ),
                      ),
                    ),
                  )
                : _box(first),
          ),
        ),
      ],
    );
  }

  Widget _box(String first) => Padding(
    padding: const EdgeInsets.only(top: 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Shake(
          trigger: _refusals,
          child: AppField(
            controller: _answer,
            focusNode: _focus,
            hint: 'Your answer to $first',
            lines: 3,
            error: _problem,
            onChanged: (text) {
              context.read<LearningStore>().answerDrafts[widget.doubt.id] =
                  text;
              if (_problem != null) setState(() => _problem = null);
            },
          ),
        ),
        const SizedBox(height: 10),
        Row(
          spacing: 8,
          children: [
            Expanded(
              child: AppButton(
                'Send to $first',
                small: true,
                wide: true,
                onPressed: _send,
              ),
            ),
            if (!widget.writing)
              AppButton(
                'Not now',
                small: true,
                kind: ButtonKind.plain,
                onPressed: () {
                  _focus.unfocus();
                  setState(() => _writing = false);
                },
              ),
          ],
        ),
      ],
    ),
  );
}
