import 'package:material_ui/material_ui.dart';

import '../../data/data.dart';

/// What a teacher has put on the page in front of them. Nobody else sees any
/// of it until the page goes back.
class MarksSoFar extends ChangeNotifier {
  MarksSoFar() {
    comment.addListener(notifyListeners);
  }

  final comment = TextEditingController();

  /// How the page looked before each stroke, tick or rubbing out.
  final _before = <List<PenStroke>>[];

  List<PenStroke> get strokes => _strokes;
  List<PenStroke> _strokes = const [];

  /// Null until one has been given.
  double? get score => _score;
  double? _score;

  /// The marks the page had to begin with: none, unless it is being changed.
  List<PenStroke> _firstStrokes = const [];
  double? _firstScore;
  String _firstComment = '';

  /// Nothing would be lost by leaving now.
  bool get isEmpty =>
      identical(_strokes, _firstStrokes) &&
      _score == _firstScore &&
      comment.text.trim() == _firstComment;

  bool get canUndo => _before.isNotEmpty;

  void draw(List<PenStroke> strokes) {
    _before.add(_strokes);
    _strokes = strokes;
    notifyListeners();
  }

  void undo() {
    _strokes = _before.removeLast();
    notifyListeners();
  }

  void give(double score) {
    _score = score;
    notifyListeners();
  }

  /// A clean page for the next student.
  void clear() => _start(const [], null, '');

  /// Carries on from the marks a page already has.
  void load(Submission work) => _start(work.strokes, work.score, work.comment);

  void _start(List<PenStroke> strokes, double? score, String words) {
    _strokes = _firstStrokes = strokes;
    _score = _firstScore = score;
    _firstComment = words;
    _before.clear();
    comment.text = words;
    notifyListeners();
  }

  @override
  void dispose() {
    comment.dispose();
    super.dispose();
  }
}
