import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'looks.dart';

/// Adds an event to the school calendar.
class NewEventPage extends StatefulWidget {
  const NewEventPage({super.key, this.day});

  final DateTime? day;

  @override
  State<NewEventPage> createState() => _NewEventPageState();
}

class _NewEventPageState extends State<NewEventPage> {
  final _title = TextEditingController();
  final _place = TextEditingController();
  final _about = TextEditingController();
  late final Person _me = context.read<SessionStore>().me;
  late Audience? _audience = AudienceField.initial(context, _me);
  late DateTime _date = _firstDate();
  EventKind _kind = EventKind.academic;
  late int _from = _firstTime();
  late int _to = _from + 60;
  bool _allDay = false;
  bool _asks = true;
  bool _tried = false;
  int _refused = 0;

  DateTime _firstDate() {
    final today = dayOf(context.read<SchoolClock>().now);
    final day = widget.day;
    return day == null || day.isBefore(today) ? today : day;
  }

  /// Three o'clock, or the next full hour when that has passed today.
  int _firstTime() {
    const usual = 15 * 60;
    final now = context.read<SchoolClock>().now;
    return sameDay(_date, now) && now.hour >= 15
        ? ((now.hour + 1) * 60).clamp(usual, 22 * 60)
        : usual;
  }

  @override
  void dispose() {
    _title.dispose();
    _place.dispose();
    _about.dispose();
    super.dispose();
  }

  String? get _titleError =>
      _tried && _title.text.trim().isEmpty ? 'Give the event a name.' : null;
  String? get _placeError =>
      _tried && _place.text.trim().isEmpty ? 'Say where it is.' : null;
  bool get _timesWrong => !_allDay && _to <= _from;
  bool get _started =>
      !_allDay &&
      _date
          .add(Duration(minutes: _from))
          .isBefore(context.read<SchoolClock>().now);

  void _save() {
    setState(() => _tried = true);
    final audience = _audience;
    if (_titleError != null ||
        _placeError != null ||
        _timesWrong ||
        _started ||
        audience == null) {
      setState(() => _refused++);
      Haptic.warn(context);
      if (audience == null) Toast.problem(context, AudienceField.missing);
      return;
    }
    context.read<CommunityStore>().createEvent(
      title: _title.text.trim(),
      about: _about.text.trim(),
      kind: _kind,
      startsAt: _date.add(Duration(minutes: _allDay ? 0 : _from)),
      endsAt: _date.add(Duration(minutes: _allDay ? 23 * 60 + 59 : _to)),
      place: _place.text.trim(),
      createdBy: _me.id,
      allDay: _allDay,
      asksReply: _asks && _kind != EventKind.holiday,
      audience: audience,
    );
    final reach = context.read<DirectoryStore>().reach(audience).length;
    Haptic.success(context);
    Toast.show(
      context,
      'Added for ${Fmt.count(reach, 'person', 'people')}',
      icon: Symbols.event_rounded,
    );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => KeepWriting(
    fields: [_title, _place, _about],
    child: PageFrame(
      title: 'New event',
      bottom: AppButton('Add to the calendar', wide: true, onPressed: _save),
      children: [
        Shake(
          trigger: _refused,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 20,
            children: [
              AppField(
                label: 'Name',
                controller: _title,
                hint: 'Book swap',
                error: _titleError,
                maxLength: 60,
                onChanged: (_) => setState(() {}),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const FieldLabel('What kind?'),
                  const SizedBox(height: 8),
                  Choices<EventKind>(
                    wrap: true,
                    options: [for (final k in EventKind.values) (k, k.label)],
                    icons: {for (final k in EventKind.values) k: k.icon},
                    value: _kind,
                    onChanged: (k) => setState(() => _kind = k),
                  ),
                ],
              ),
              DateField(
                label: 'Day',
                value: _date,
                first: dayOf(context.fmt.now),
                last: addDays(context.fmt.now, 365),
                onChanged: (d) => setState(() => _date = d),
              ),
              SwitchRow(
                title: 'All day',
                value: _allDay,
                onChanged: (v) => setState(() => _allDay = v),
              ),
              Unfold(
                open: !_allDay,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 12,
                      children: [
                        Expanded(
                          child: TimeField(
                            label: 'From',
                            value: _from,
                            onChanged: (v) => setState(() {
                              // Keep the length when only the start moves.
                              final length = (_to - _from).clamp(15, 600);
                              _from = v;
                              _to = (v + length).clamp(0, 23 * 60 + 59);
                            }),
                          ),
                        ),
                        Expanded(
                          child: TimeField(
                            label: 'To',
                            value: _to,
                            onChanged: (v) => setState(() => _to = v),
                          ),
                        ),
                      ],
                    ),
                    Unfold(
                      open: _timesWrong || _started,
                      child: Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          _timesWrong
                              ? 'It has to end after it starts.'
                              : 'That time has already passed.',
                          style: context.type.small.copyWith(
                            color: context.colors.badText,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              AppField(
                label: 'Where',
                controller: _place,
                hint: 'Main hall',
                error: _placeError,
                maxLength: 60,
                onChanged: (_) => setState(() {}),
              ),
              AppField(
                label: 'What should people know? (optional)',
                controller: _about,
                lines: 3,
                maxLength: 600,
              ),
              AudienceField(
                me: _me,
                value: _audience,
                onChanged: (a) => setState(() => _audience = a),
              ),
              Unfold(
                open: _kind != EventKind.holiday,
                child: SwitchRow(
                  title: 'Ask who is coming',
                  value: _asks,
                  onChanged: (v) => setState(() => _asks = v),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
