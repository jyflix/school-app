import '../models/models.dart';
import 'store.dart';

/// Notifications. Other stores call [notify] so that an action by one role
/// lands in front of the people it affects.
class InboxStore extends SchoolStore {
  InboxStore(super.clock, {List<AppAlert> alerts = const []})
    : _alerts = [...alerts];

  /// How many each person keeps. A notice to the whole school must not push out
  /// what anyone else was told.
  static const _keep = 40;

  List<AppAlert> _alerts;

  /// Whether a piece of news still holds. [HomeworkStore] answers for homework,
  /// which stops being a student's when they change class. News that does not
  /// hold is out of sight until it does again.
  bool Function(AppAlert news) holds = (_) => true;

  bool _shows(AppAlert news, String personId) =>
      news.personId == personId && holds(news);

  /// What is on someone's list, newest first.
  List<AppAlert> forPerson(String personId) =>
      _alerts.where((a) => _shows(a, personId) && !a.cleared).toList()
        ..sort((a, b) => b.at.compareTo(a.at));

  int unread(String personId) =>
      _alerts.where((a) => _shows(a, personId) && !a.read).length;

  /// All that someone was told about a record, also what they have cleared.
  Iterable<AppAlert> toldAbout(String personId, String about) =>
      _alerts.where((a) => a.personId == personId && a.about == about);

  /// All that anyone was told about a record.
  List<AppAlert> about(String record) =>
      _alerts.where((a) => a.about == record).toList();

  /// Who has news about a record that they have not read yet.
  Set<String> unreadBy(String about) => {
    for (final a in _alerts)
      if (a.about == about && !a.read) a.personId,
  };

  /// Tells people something. [about] names the record it comes from, so that
  /// [withdraw] can take the news back if the record goes away.
  void notify(
    Iterable<String> personIds, {
    required AlertKind kind,
    required String title,
    required String body,
    String? link,
    String? about,
  }) {
    final at = now;
    final fresh = [
      for (final id in personIds.toSet())
        AppAlert(
          id: newId('al'),
          personId: id,
          kind: kind,
          title: title,
          body: body,
          at: at,
          link: link,
          about: about,
        ),
    ];
    if (fresh.isEmpty) return;
    commit(() => _alerts = _trim([...fresh, ..._alerts]));
  }

  /// Keeps the newest few for each person, and every call for help not yet read.
  static List<AppAlert> _trim(List<AppAlert> alerts) {
    final kept = <String, int>{};
    return [
      for (final a in alerts)
        if (kept.update(a.personId, (n) => n + 1, ifAbsent: () => 1) <= _keep ||
            (a.kind == AlertKind.urgent && !a.read))
          a,
    ];
  }

  /// Takes back everything that was sent about a record, or only what some
  /// people were sent. Returns who had already read some of it, and may need to
  /// hear that it no longer holds.
  Set<String> withdraw(String about, {Set<String>? from}) {
    bool matches(AppAlert a) =>
        a.about == about && (from?.contains(a.personId) ?? true);
    final sent = _alerts.where(matches).toList();
    if (sent.isEmpty) return const {};
    commit(() => _alerts = _alerts.where((a) => !matches(a)).toList());
    return {
      for (final a in sent)
        if (a.read) a.personId,
    };
  }

  /// Brings back news that was taken back, for when what replaced it is undone.
  void putBack(List<AppAlert> news) {
    if (news.isEmpty) return;
    commit(() => _alerts = _trim([...news, ..._alerts]));
  }

  /// Puts other words into what was sent, where [change] has any. That is not
  /// news itself, so each piece stays where it is, read or not.
  void reword(AppAlert Function(AppAlert news) change) =>
      commit(() => _alerts = _alerts.map(change).toList());

  void markRead(String alertId) => commit(
    () => _alerts = replaceWhere(
      _alerts,
      (a) => a.id == alertId,
      (a) => a.markRead(),
    ),
  );

  /// Marks everything about one page as read, once someone has opened it. The
  /// page about one child, `reportCard:<exam>/<student>`, also has what went
  /// out to everyone about `reportCard:<exam>`.
  void markAbout(String personId, String link) {
    bool matches(AppAlert a) =>
        a.personId == personId &&
        !a.read &&
        (a.link == link || link.startsWith('${a.link}/'));
    if (!_alerts.any(matches)) return;
    commit(() => _alerts = replaceWhere(_alerts, matches, (a) => a.markRead()));
  }

  void markAllRead(String personId) => commit(
    () => _alerts = replaceWhere(
      _alerts,
      (a) => _shows(a, personId) && !a.read,
      (a) => a.markRead(),
    ),
  );

  /// Takes one off the list. It stays on record as read, so that [withdraw]
  /// still knows who was told.
  void dismiss(String alertId) => _clear((a) => a.id == alertId);

  /// Takes what a person has already read off their list, and returns it so
  /// that it can be put back.
  List<AppAlert> clearRead(String personId) {
    bool matches(AppAlert a) => _shows(a, personId) && a.read && !a.cleared;
    final gone = _alerts.where(matches).toList();
    _clear(matches);
    return gone;
  }

  void _clear(bool Function(AppAlert) test) => commit(
    () =>
        _alerts = replaceWhere(_alerts, test, (a) => a.markRead(cleared: true)),
  );

  /// Puts back something the user just removed, as it was. Not if it has been
  /// withdrawn in the meantime.
  void undoDismiss(AppAlert alert) => commit(
    () =>
        _alerts = replaceWhere(_alerts, (a) => a.id == alert.id, (_) => alert),
  );

  @override
  String get key => 'inbox';

  @override
  Json toJson() => {
    'alerts': [for (final a in _alerts) a.toJson()],
  };

  @override
  void restore(Json json) =>
      commit(() => _alerts = json.list('alerts', AppAlert.fromJson));
}
