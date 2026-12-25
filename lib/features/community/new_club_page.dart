import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'club_patch.dart';
import 'clubs_page.dart' show weekdays;

/// Starts a club, beginning with its patch.
class NewClubPage extends StatefulWidget {
  const NewClubPage({super.key});

  @override
  State<NewClubPage> createState() => _NewClubPageState();
}

class _NewClubPageState extends State<NewClubPage> {
  final _name = TextEditingController();
  final _about = TextEditingController();
  final _place = TextEditingController();
  String _emblem = 'star';
  int _day = DateTime.wednesday;
  int _time = 14 * 60 + 50;
  int _places = 20;
  bool _tried = false;
  int _refused = 0;

  @override
  void dispose() {
    _name.dispose();
    _about.dispose();
    _place.dispose();
    super.dispose();
  }

  String? _missing(TextEditingController c, String message) =>
      _tried && c.text.trim().isEmpty ? message : null;

  void _save() {
    setState(() => _tried = true);
    if ([_name, _about, _place].any((c) => c.text.trim().isEmpty)) {
      setState(() => _refused++);
      Haptic.warn(context);
      return;
    }
    context.read<CommunityStore>().startClub(
      name: _name.text.trim(),
      about: _about.text.trim(),
      leadId: context.read<SessionStore>().me.id,
      weekday: _day,
      time: _time,
      place: _place.text.trim(),
      capacity: _places,
      emblem: _emblem,
    );
    Haptic.success(context);
    Toast.show(context, 'The club is open to join');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return KeepWriting(
      fields: [_name, _about, _place],
      child: PageFrame(
        title: 'Start a club',
        bottom: AppButton('Open the club', wide: true, onPressed: _save),
        children: [
          Center(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: Swap(
                value: _emblem,
                alignment: Alignment.center,
                child: ClubPatch(ClubLook.all[_emblem]!, sewn: true, size: 132),
              ),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            child: Row(
              spacing: 6,
              children: [
                for (final MapEntry(:key, value: look) in ClubLook.all.entries)
                  Pressable(
                    onTap: () {
                      Haptic.tick(context);
                      setState(() => _emblem = key);
                    },
                    selected: _emblem == key,
                    label: look.name,
                    radius: 30,
                    child: AnimatedContainer(
                      duration: context.motion(Motion.base),
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: _emblem == key
                              ? p.accent
                              : p.accent.withValues(alpha: 0),
                          width: 2.5,
                        ),
                      ),
                      child: ClubPatch(look, sewn: true, size: 48),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 26),
          Shake(
            trigger: _refused,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 20,
              children: [
                AppField(
                  label: 'Name',
                  controller: _name,
                  hint: 'Film making',
                  error: _missing(_name, 'Give the club a name.'),
                  maxLength: 30,
                  onChanged: (_) => setState(() {}),
                ),
                AppField(
                  label: 'What do you do there?',
                  controller: _about,
                  lines: 2,
                  error: _missing(_about, 'One sentence is enough.'),
                  maxLength: 200,
                  onChanged: (_) => setState(() {}),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const FieldLabel('Which day?'),
                    const SizedBox(height: 8),
                    Choices<int>(
                      wrap: true,
                      options: [
                        for (final (i, d) in weekdays.indexed)
                          (i + 1, d.substring(0, 3)),
                      ],
                      value: _day,
                      onChanged: (d) => setState(() => _day = d),
                    ),
                  ],
                ),
                TimeField(
                  label: 'Starts at',
                  value: _time,
                  onChanged: (t) => setState(() => _time = t),
                ),
                AppField(
                  label: 'Where',
                  controller: _place,
                  hint: 'Room 204',
                  action: TextInputAction.done,
                  error: _missing(_place, 'Say where to go.'),
                  maxLength: 40,
                  onChanged: (_) => setState(() {}),
                ),
                CountField(
                  label: 'Places',
                  value: _places,
                  min: 4,
                  max: 60,
                  step: 2,
                  onChanged: (v) => setState(() => _places = v),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
