import 'package:material_ui/material_ui.dart';

import '../../data/data.dart';

/// What still has to be fixed in a question, by field.
typedef DraftProblems = ({
  String? prompt,
  String? options,
  String? answer,
  Set<int> empty,
});

/// A question while a teacher is writing it.
class QuestionDraft {
  QuestionDraft() : id = _next++;

  static int _next = 0;
  static const fewest = 2;
  static const most = 4;

  /// Keeps fields apart when questions are removed.
  final int id;
  final prompt = TextEditingController();
  final promptFocus = FocusNode();
  final why = TextEditingController();
  final options = [TextEditingController(), TextEditingController()];

  /// The option marked as right, once there is one.
  int? answer;

  bool get isBlank =>
      prompt.text.trim().isEmpty &&
      why.text.trim().isEmpty &&
      options.every((o) => o.text.trim().isEmpty);

  bool get isReady {
    final p = problems;
    return p.prompt == null && p.options == null && p.answer == null;
  }

  DraftProblems get problems {
    final texts = [for (final o in options) o.text.trim()];
    final empty = {
      for (final (i, t) in texts.indexed)
        if (t.isEmpty) i,
    };
    final different = {for (final t in texts) t.toLowerCase()};
    return (
      prompt: prompt.text.trim().isEmpty ? 'Write the question' : null,
      options: empty.isNotEmpty
          ? options.length > fewest
                ? 'Fill in every answer, or take the empty one out'
                : 'Write at least two answers to choose from'
          : different.length < texts.length
          ? 'Two answers are the same. Change one of them'
          : null,
      answer: answer == null ? 'Tap the circle beside the right answer' : null,
      empty: empty,
    );
  }

  /// The first thing missing, to finish "Question 2 ...".
  String? get missing {
    final p = problems;
    if (p.prompt != null) return 'has no question written';
    if (p.options != null) {
      return p.empty.isEmpty
          ? 'has two answers that are the same'
          : 'needs all its answers filled in';
    }
    return p.answer == null ? null : 'has no right answer marked';
  }

  void addOption() => options.add(TextEditingController());

  void removeOption(int index) {
    options.removeAt(index).dispose();
    final right = answer;
    if (right == null) return;
    if (right == index) {
      answer = null;
    } else if (right > index) {
      answer = right - 1;
    }
  }

  QuizQuestion toQuestion() => QuizQuestion(
    prompt: prompt.text.trim(),
    options: [for (final o in options) o.text.trim()],
    answer: answer!,
    why: why.text.trim(),
  );

  void dispose() {
    prompt.dispose();
    promptFocus.dispose();
    why.dispose();
    for (final o in options) {
      o.dispose();
    }
  }
}
