import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../app/people.dart';
import '../../core/core.dart';
import '../../data/data.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    final directory = context.watch<DirectoryStore>();
    final me = context.watch<SessionStore>().me;
    final fmt = context.fmt;
    return PageFrame(
      title: me.name,
      subtitle: describe(context, me),
      actions: [
        RoundButton(
          icon: Feature.idCard.icon,
          label: 'ID card',
          onTap: () => context.open(Feature.idCard),
        ),
      ],
      children: [
        _Portrait(me),
        Section(
          title: 'Contact',
          action: 'Change phone',
          onAction: () => _editPhone(context, me),
          child: Facts([
            // Lets a long address break before the @.
            ('Email', me.email.replaceFirst('@', '\u200B@')),
            ('Phone', me.phone),
          ]),
        ),
        ...switch (me) {
          Student s => [
            Section(
              title: 'At school',
              child: Facts([
                ('Class', directory.classById(s.classId).label),
                ('Roll number', '${s.roll}'),
                ('House', s.house.label),
                (
                  'Class teacher',
                  classLeadName(directory, directory.classById(s.classId)),
                ),
              ]),
            ),
            Section(
              title: 'Family',
              child: Rows(
                indent: 58,
                children: [
                  for (final g in directory.guardiansOf(s.id))
                    PersonTile(g, subtitle: g.relation),
                ],
              ),
            ),
            Section(
              title: 'Health',
              child: Facts([
                ('Born', fmt.longDate(s.born)),
                ('Blood group', s.bloodGroup),
                (
                  'Allergies',
                  s.allergies.isEmpty ? 'None' : Fmt.list(s.allergies),
                ),
              ]),
            ),
          ],
          Guardian g => [
            Section(
              title: 'Children',
              child: Rows(
                indent: 58,
                children: [
                  for (final c in directory.childrenOf(g.id)) PersonTile(c),
                ],
              ),
            ),
          ],
          Staff s => [
            Section(
              title: 'At school',
              child: Facts([
                ('Job', s.title),
                if (s.subjectIds.isNotEmpty)
                  (
                    'Teaches',
                    Fmt.list([
                      for (final id in s.subjectIds)
                        DirectoryStore.subject(id).name,
                    ]),
                  ),
                if (directory.homeroomsOf(s.id) case final own
                    when own.isNotEmpty)
                  (
                    'Class teacher of',
                    Fmt.list([for (final c in own) c.label]),
                  ),
                ('Joined', fmt.month(s.joined)),
              ]),
            ),
          ],
        },
      ],
    );
  }

  Future<void> _editPhone(BuildContext context, Person me) async {
    final phone = await showSheet<String>(
      context,
      title: 'Phone number',
      message: 'The school uses this to reach you.',
      builder: (context) => _PhoneForm(me.phone),
    );
    if (phone == null || phone == me.phone || !context.mounted) return;
    context.read<DirectoryStore>().updatePerson(switch (me) {
      Student s => s.copyWith(phone: phone),
      Guardian g => g.copyWith(phone: phone),
      Staff s => s.copyWith(phone: phone),
    });
    Toast.show(context, 'Phone number saved');
  }
}

/// Closes its sheet with the new number.
class _PhoneForm extends StatefulWidget {
  const _PhoneForm(this.phone);

  final String phone;

  @override
  State<_PhoneForm> createState() => _PhoneFormState();
}

class _PhoneFormState extends State<_PhoneForm> {
  late final _text = TextEditingController(text: widget.phone);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => KeepWriting(
    fields: [_text],
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppField(
          controller: _text,
          autofocus: true,
          keyboard: TextInputType.phone,
          action: TextInputAction.done,
          formatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9+() -]')),
          ],
        ),
        const SizedBox(height: 18),
        ValueListenableBuilder(
          valueListenable: _text,
          builder: (context, value, _) => AppButton(
            'Save',
            wide: true,
            onPressed: value.text.replaceAll(RegExp(r'\D'), '').length < 7
                ? null
                : () => Navigator.pop(context, value.text.trim()),
          ),
        ),
      ],
    ),
  );
}

/// The person against their own bit of sky.
class _Portrait extends StatelessWidget {
  const _Portrait(this.person);

  final Person person;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return SizedBox(
      height: 150,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            bottom: 28,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(Corners.panel),
              child: LayoutBuilder(
                builder: (context, box) => TweenAnimationBuilder<double>(
                  tween: Tween(begin: -.05, end: .3),
                  duration: context.motion(const Duration(milliseconds: 1500)),
                  curve: Motion.enter,
                  builder: (context, t, _) => CustomPaint(
                    painter: SkyPainter(
                      t: t,
                      arc: SunArc(width: box.maxWidth, top: 34, horizon: 92),
                      hill: p.hill,
                      hillShade: p.hillShade,
                      dark: p.isDark,
                      sunRadius: 15,
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            bottom: 0,
            child: Container(
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: p.canvas,
                shape: BoxShape.circle,
              ),
              child: Avatar(person, size: 78),
            ),
          ),
        ],
      ),
    );
  }
}
