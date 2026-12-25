import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

import '../models/models.dart';
import 'directory_store.dart';
import 'inbox_store.dart';
import 'store.dart';

/// What stand-ins are told about the lessons they cover.
mixin CoverNews on SchoolStore {
  DirectoryStore get directory;
  InboxStore get inbox;
  List<Cover> get covers;
  bool isAhead(DateTime date, int slot);
  Cover? coverFor(DateTime date, String classId, int slot);

  /// What the news that someone covers a lesson is filed under, and the news
  /// that they no longer do.
  static String _covering(Cover c) => '${c.batch ?? c.id}/${c.coverTeacherId}';
  static String _released(Cover c) => '${c.id}/off/${c.coverTeacherId}';

  /// Tells stand-ins which lessons they were [given] and which were [taken] from
  /// them, in one message each.
  ///
  /// Whoever has not read that a lesson was theirs need not hear that it is not.
  /// That news just goes, or is told anew for the other lessons it was about.
  @protected
  void tellStandIns({
    List<Cover> given = const [],
    List<Cover> taken = const [],
  }) {
    final news = <String, List<Cover>>{}, off = <String, List<Cover>>{};
    for (final c in given) {
      inbox.withdraw(_released(c));
      (news[_covering(c)] ??= []).add(c);
    }
    for (final c in taken) {
      if (inbox.unreadBy(_covering(c)).isEmpty) {
        (off[c.coverTeacherId!] ??= []).add(c);
      }
      news[_covering(c)] ??= [];
    }
    for (final MapEntry(key: about, value: fresh) in news.entries) {
      final left = [
        for (final c in covers)
          if (_covering(c) == about && isAhead(c.date, c.slot)) c,
      ];
      final unread = inbox.unreadBy(about).isNotEmpty;
      if (unread || left.isEmpty) inbox.withdraw(about);
      _tell(unread ? left : fresh, taking: true, about: about);
    }
    for (final lessons in off.values) {
      _tell(
        lessons,
        taking: false,
        about: lessons.length == 1 ? _released(lessons.single) : null,
      );
    }
  }

  void _tell(List<Cover> lessons, {required bool taking, String? about}) {
    if (lessons.isEmpty) return;
    final standIn = directory.staff(lessons.first.coverTeacherId!);
    if (!standIn.active) return;
    final (title, body) = lessons.length == 1
        ? _aboutOne(lessons.single, taking)
        : _aboutSeveral(lessons, taking);
    inbox.notify(
      [standIn.id],
      kind: AlertKind.notice,
      title: title,
      body: taking ? '$body Thank you.' : body,
      link: lessons.length == 1 ? 'timetable' : 'cover',
      about: about,
    );
  }

  (String title, String body) _aboutOne(Cover c, bool taking) {
    final when = 'Lesson ${c.slot} on ${_date(c.date)}';
    if (taking) {
      return (
        'You are covering ${c.classId}',
        '$when for ${directory.nameOf(c.absentTeacherId)}.',
      );
    }
    final now = coverFor(c.date, c.classId, c.slot)?.coverTeacherId;
    return (
      'You are no longer covering ${c.classId}',
      now == null
          ? '$when is no longer yours to take.'
          : '$when is with ${directory.nameOf(now)} now.',
    );
  }

  (String title, String body) _aboutSeveral(List<Cover> lessons, bool taking) {
    final days = [for (final c in lessons) c.date]..sort();
    final (first, last) = (_date(days.first), _date(days.last));
    final absent = {for (final c in lessons) c.absentTeacherId};
    final whose = absent.length > 1
        ? ''
        : ', for ${directory.nameOf(absent.single)}';
    return (
      taking
          ? 'You are covering ${lessons.length} lessons'
          : '${lessons.length} lessons are no longer yours to cover',
      '${first == last ? first : '$first to $last'}$whose.',
    );
  }

  /// `Tuesday 17 March`.
  static String _date(DateTime day) => DateFormat('EEEE d MMMM').format(day);
}
