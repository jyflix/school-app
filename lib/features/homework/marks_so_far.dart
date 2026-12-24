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

  /// Nothing would be lost by leaving now.
  bool get isEmpty =>
      _strokes.isEmpty && _score == null && comment.text.trim().isEmpty;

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
  void clear() {
    _strokes = const [];
    _before.clear();
    _score = null;
    comment.clear();
    notifyListeners();
  }

  @override
  void dispose() {
    comment.dispose();
    super.dispose();
  }
}
