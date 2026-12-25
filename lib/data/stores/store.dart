import 'package:flutter/foundation.dart';

import '../clock.dart';
import '../models/models.dart';

/// Base class for everything that holds school data.
///
/// A store owns one slice of the school, exposes read methods that return plain
/// models, and action methods that change them. Every change goes through
/// [commit], which tells the UI to rebuild and storage to save.
///
/// To move to a real backend, keep the read and action methods and replace what
/// happens inside them. Nothing in `features/` touches data any other way.
abstract class SchoolStore extends ChangeNotifier {
  SchoolStore(this.clock);

  final SchoolClock clock;

  DateTime get now => clock.now;

  /// Where this store's data is saved on the device.
  String get key;

  Json toJson();
  void restore(Json json);

  static int _serial = 0;

  /// A short unique id, e.g. `hw-k3f9a1`.
  @protected
  String newId(String prefix) {
    _serial++;
    final stamp = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    return '$prefix-$stamp${_serial.toRadixString(36)}';
  }

  @protected
  void commit([VoidCallback? change]) {
    change?.call();
    notifyListeners();
  }
}

/// A score as people write it: `18`, or `10.5`.
String tidyScore(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

/// A time in a message, `11:30`. In school hours it is clear which half of the
/// day that is.
String clockTime(DateTime t) =>
    '${(t.hour + 11) % 12 + 1}:${t.minute.toString().padLeft(2, '0')}';

/// `a`, `a and b`, `a, b and c`, in a message.
String inWords(List<String> items) => items.length < 2
    ? items.join()
    : '${items.sublist(0, items.length - 1).join(', ')} and ${items.last}';

/// Replaces the first item matching [test], keeping order.
List<T> replaceWhere<T>(
  List<T> items,
  bool Function(T) test,
  T Function(T) change,
) => [for (final item in items) test(item) ? change(item) : item];
