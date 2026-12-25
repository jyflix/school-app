import '../models/models.dart';
import 'directory_store.dart';
import 'inbox_store.dart';
import 'store.dart';

/// The drivers' calls for help, and who in the office has dealt with them.
mixin AlarmRecords on SchoolStore {
  DirectoryStore get directory;
  InboxStore get inbox;
  BusRoute route(String id);

  List<BusAlarm> _alarms = [];

  List<Json> alarmsToJson() => [for (final a in _alarms) a.toJson()];

  void restoreAlarms(Json json) =>
      _alarms = json.list('alarms', BusAlarm.fromJson);

  /// What nobody in the office has dealt with yet, oldest first.
  List<BusAlarm> openAlarms(String routeId) => [
    for (final a in _alarms)
      if (a.routeId == routeId && a.isOpen) a,
  ];

  /// The last call for help from a route today, or from one driver on it.
  BusAlarm? lastAlarm(String routeId, {String? driverId}) => _alarms
      .where(
        (a) =>
            a.routeId == routeId &&
            (driverId == null || a.driverId == driverId) &&
            sameDay(a.at, now),
      )
      .lastOrNull;

  Set<String> get _office => {
    directory.firstWithRole(Role.admin).id,
    directory.firstWithRole(Role.frontDesk).id,
  };

  /// Raises an alarm with the school office straight away. Until somebody there
  /// has dealt with it, more words from the driver that day are added to it.
  void sos(String routeId, String driverId, String message) {
    final open = openAlarms(routeId)
        .where((a) => a.driverId == driverId && sameDay(a.at, now))
        .lastOrNull;
    final alarm =
        open?.add(message) ??
        BusAlarm(
          id: newId('sos'),
          routeId: routeId,
          driverId: driverId,
          at: now,
          said: [message],
        );
    commit(
      () => _alarms = open == null
          ? [..._alarms, alarm]
          : replaceWhere(_alarms, (a) => a.id == alarm.id, (_) => alarm),
    );
    inbox.notify(
      _office,
      kind: AlertKind.urgent,
      title: 'Help needed on ${route(routeId).name}',
      body: '${directory.nameOf(driverId)}: $message',
      link: 'transport:$routeId',
      about: alarm.id,
    );
  }

  /// Somebody in the office takes an alarm on. The driver and the rest of the
  /// office are told who.
  void dealWith(String alarmId, {required String by}) {
    final alarm = _alarms.where((a) => a.id == alarmId).firstOrNull;
    if (alarm == null || !alarm.isOpen) return;
    commit(
      () => _alarms = replaceWhere(
        _alarms,
        (a) => a.id == alarmId,
        (a) => a.deal(by, now),
      ),
    );
    final link = 'transport:${alarm.routeId}';
    inbox
      ..markAbout(by, link)
      ..withdraw('$alarmId/dealt');
    final who = directory.nameOf(by);
    void tell(Iterable<String> ids, String title, String link) => inbox.notify(
      ids,
      kind: AlertKind.bus,
      title: title,
      body: '${route(alarm.routeId).name}. ${alarm.said.join(' ')}',
      link: link,
      about: '$alarmId/dealt',
    );
    tell([alarm.driverId], '$who has your call for help', 'trip');
    tell(_office.difference({by}), '$who dealt with the call for help', link);
  }

  /// Takes [dealWith] back. Whoever had read that somebody has it is told that
  /// nobody does.
  void reopenAlarm(String alarmId) {
    final alarm = _alarms.where((a) => a.id == alarmId).firstOrNull;
    if (alarm == null || alarm.isOpen) return;
    commit(
      () => _alarms = replaceWhere(
        _alarms,
        (a) => a.id == alarmId,
        (a) => a.reopen(),
      ),
    );
    final who = directory.nameOf(alarm.dealtBy!);
    for (final id in inbox.withdraw('$alarmId/dealt')) {
      final own = id == alarm.driverId;
      inbox.notify(
        [id],
        kind: own ? AlertKind.bus : AlertKind.urgent,
        title: own
            ? 'Nobody has your call for help yet'
            : 'Help still needed on ${route(alarm.routeId).name}',
        body: own
            ? '$who marked it by mistake. The office can still see it.'
            : '$who marked it as dealt with by mistake.',
        link: own ? 'trip' : 'transport:${alarm.routeId}',
        about: '$alarmId/dealt',
      );
    }
  }
}
