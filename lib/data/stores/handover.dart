import '../models/models.dart';
import 'inbox_store.dart';

/// The last time a job changed hands: on which day, who had it until then and
/// follows what becomes of it, and who people thought had it before they were
/// told.
typedef _Change = ({DateTime day, Set<String> had, Json thought});

/// Jobs that pass from one person to another, such as running a club or driving
/// a bus, and who needs to hear about it.
class Handover {
  Map<String, _Change> _last = {};

  /// Passes the job that news calls [about] on, and takes back what was said of
  /// it until now. Returns who should hear: [others], the two people
  /// themselves, and whoever had it earlier that day or has yet to read that
  /// they lost it. Never those who think already that it is [to], because they
  /// have read of no change.
  Set<String> pass(
    InboxStore inbox,
    String about, {
    required String from,
    required String to,
    required Iterable<String> others,
  }) {
    final last = _last[about];
    final today = inbox.clock.today;
    final unread = inbox.unreadBy(about);
    inbox.withdraw(about);
    final had = {
      // Not someone who was chosen, and replaced before they knew.
      if (!unread.contains(from)) from,
      ...?last?.had.where((id) => last.day == today || unread.contains(id)),
    };
    // Whoever has not read the news still thinks what they thought before it.
    final thought = {
      for (final id in {...others, ...had})
        id: unread.contains(id) ? last?.thought[id] : from,
    };
    _last[about] = (day: today, had: had, thought: thought);
    return {to, ...thought.keys}.where((id) => thought[id] != to).toSet();
  }

  Json toJson() => {
    for (final MapEntry(key: about, value: last) in _last.entries)
      about: {
        'day': last.day.toIso8601String(),
        'had': [...last.had],
        'thought': last.thought,
      },
  };

  void restore(Json json) => _last = {
    for (final about in json.keys)
      about: (
        day: json.object(about).date('day'),
        had: json.object(about).strings('had').toSet(),
        thought: json.object(about).object('thought'),
      ),
  };
}
