import 'inbox_store.dart';

/// Jobs that pass from one person to another, such as running a club or driving
/// a bus, and who needs to hear about it.
class Handover {
  /// Who had each job before it last changed hands.
  final _before = <String, String>{};

  /// Passes the job that news calls [about] on, and takes back what was said of
  /// it until now. Returns who should hear: [others] and the two people
  /// themselves. When it goes back to whoever had it before, that is only those
  /// who had read of the change.
  Set<String> pass(
    InboxStore inbox,
    String about, {
    required String from,
    required String to,
    required Iterable<String> others,
  }) {
    // Chosen, and replaced before they knew.
    final unaware = inbox
        .forPerson(from)
        .any((a) => a.about == about && !a.read);
    final read = inbox.withdraw(about);
    if (_before.remove(about) == to) return read;
    _before[about] = from;
    return {...others, to, if (!unaware) from};
  }
}
