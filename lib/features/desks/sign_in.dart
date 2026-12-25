import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/people.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'badge.dart';
import 'badge_hero.dart';
import 'badge_print.dart';
import 'scene_route.dart';

/// Signs a visitor in and prints their badge, which then flies to the rail named
/// [place]. Pass [again] to fill the form in from an earlier visit.
Future<void> signInVisitor(
  BuildContext context, {
  required String place,
  Visitor? again,
}) => Navigator.of(context, rootNavigator: true).push(
  SceneRoute<void>(
    builder: (_) => SignInPage(place: place, again: again),
    settings: const RouteSettings(name: 'signIn'),
    enter: Motion.slow,
    leave: BadgeHero.flight,
  ),
);

/// The form a visitor fills in with the front desk, then the printer.
class SignInPage extends StatefulWidget {
  const SignInPage({super.key, required this.place, this.again});

  final String place;
  final Visitor? again;

  @override
  State<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends State<SignInPage> {
  static const _usual = ['Meeting', 'Delivery', 'Repair', 'School tour'];

  final _name = TextEditingController();
  final _purpose = TextEditingController();
  final _phone = TextEditingController();
  final _nameFocus = FocusNode();
  final _purposeFocus = FocusNode();
  final _phoneFocus = FocusNode();
  String? _hostId;

  /// Set after the first try, so nothing is marked wrong before it is typed.
  bool _tried = false;

  /// Signed in, with a badge on its way out of the printer.
  Visitor? _printing;

  @override
  void initState() {
    super.initState();
    if (widget.again case final v?) _fill(v);
  }

  @override
  void dispose() {
    for (final c in [_name, _purpose, _phone]) {
      c.dispose();
    }
    for (final f in [_nameFocus, _purposeFocus, _phoneFocus]) {
      f.dispose();
    }
    super.dispose();
  }

  void _fill(Visitor v) {
    _name.text = v.name;
    _purpose.text = v.purpose;
    _phone.text = v.phone;
    _hostId = v.hostId;
  }

  String? get _nameError =>
      _name.text.trim().isEmpty ? 'Type their name' : null;
  String? get _hostError =>
      _hostId == null ? 'Choose who they are here for' : null;
  String? get _purposeError =>
      _purpose.text.trim().isEmpty ? 'Say what they are here for' : null;
  String? get _phoneError =>
      _phone.text.replaceAll(RegExp(r'\D'), '').length < 7
      ? 'Type a number with at least 7 digits'
      : null;

  String? _shown(String? error) => _tried ? error : null;

  void _signIn() {
    setState(() => _tried = true);
    final wrong = [
      (_nameError, _nameFocus),
      (_hostError, null),
      (_purposeError, _purposeFocus),
      (_phoneError, _phoneFocus),
    ].where((e) => e.$1 != null).firstOrNull;
    if (wrong != null) {
      Haptic.warn(context);
      wrong.$2?.requestFocus();
      return;
    }
    FocusScope.of(context).unfocus();
    final visitor = context.read<FrontDeskStore>().signIn(
      name: _name.text.trim(),
      phone: _phone.text.trim(),
      purpose: _purpose.text.trim(),
      hostId: _hostId!,
    );
    setState(() => _printing = visitor);
  }

  Future<void> _pickHost() async {
    final host = await pickPerson(
      context,
      title: 'Who are they here to see?',
      from: context.read<DirectoryStore>().staffMembers,
      hint: 'Search by name or job',
    );
    if (host != null && mounted) setState(() => _hostId = host.id);
  }

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: context.colors.canvas,
    child: AnimatedSwitcher(
      duration: context.motion(Motion.base),
      transitionBuilder: fadeThrough,
      child: switch (_printing) {
        final visitor? => Scaffold(
          key: const ValueKey('badge'),
          backgroundColor: context.colors.canvas,
          body: BadgePrinting(
            visitor,
            place: widget.place,
            onDone: () {
              // Someone may have gone back already.
              if (ModalRoute.of(context)?.isCurrent ?? false) {
                Navigator.pop(context);
              }
            },
          ),
        ),
        null => _form(),
      },
    ),
  );

  Widget _form() {
    void typed(String _) => setState(() {});
    final host = _hostId;
    return KeepWriting(
      key: const ValueKey('form'),
      fields: [_name, _purpose, _phone],
      child: PageFrame(
        title: 'Sign in a visitor',
        bottom: AppButton(
          'Sign in and print a badge',
          wide: true,
          onPressed: _signIn,
        ),
        children: [
          AppField(
            label: 'Name',
            controller: _name,
            focusNode: _nameFocus,
            autofocus: widget.again == null,
            capitalization: TextCapitalization.words,
            action: TextInputAction.done,
            error: _shown(_nameError),
            onChanged: typed,
          ),
          _BeenBefore(
            name: _name.text,
            onPick: (v) {
              FocusScope.of(context).unfocus();
              setState(() => _fill(v));
            },
          ),
          const SizedBox(height: 18),
          PickerField(
            label: 'Here to see',
            value: host == null
                ? null
                : context.watch<DirectoryStore>().nameOf(host),
            hint: 'Choose a member of staff',
            error: _shown(_hostError),
            onTap: _pickHost,
          ),
          const SizedBox(height: 18),
          AppField(
            label: 'What for',
            controller: _purpose,
            focusNode: _purposeFocus,
            action: TextInputAction.next,
            error: _shown(_purposeError),
            onChanged: typed,
            onSubmitted: (_) => _phoneFocus.requestFocus(),
          ),
          const SizedBox(height: 10),
          Choices<String>(
            wrap: true,
            value: _purpose.text.trim(),
            options: [for (final u in _usual) (u, u)],
            onChanged: (v) => setState(() => _purpose.text = v),
          ),
          const SizedBox(height: 18),
          AppField(
            label: 'Phone',
            controller: _phone,
            focusNode: _phoneFocus,
            keyboard: TextInputType.phone,
            formatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9+()\- ]')),
            ],
            help: 'So the desk can reach them while they are here.',
            error: _shown(_phoneError),
            onChanged: typed,
          ),
        ],
      ),
    );
  }
}

/// Offers to fill the form in for someone who has visited before.
class _BeenBefore extends StatelessWidget {
  const _BeenBefore({required this.name, required this.onPick});

  final String name;
  final ValueChanged<Visitor> onPick;

  @override
  Widget build(BuildContext context) {
    final q = name.trim().toLowerCase();
    final match = q.length < 2
        ? null
        : context
              .watch<FrontDeskStore>()
              .visitors
              .where(
                (v) =>
                    !v.isInside &&
                    v.name.toLowerCase() != q &&
                    v.name.toLowerCase().split(' ').any((w) => w.startsWith(q)),
              )
              .firstOrNull;
    return Resize(
      child: match == null
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.only(top: 8),
              child: RowTile(
                leading: BadgeNumber(match.badge),
                title: match.name,
                subtitle:
                    'Here ${context.fmt.dayInline(match.arrivedAt)}. '
                    'Tap to fill in the rest.',
                onTap: () => onPick(match),
              ),
            ),
    );
  }
}
