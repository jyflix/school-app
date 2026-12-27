import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/people.dart';
import '../../app/sun_reveal.dart';
import '../../core/core.dart';
import '../../data/data.dart';

/// Signs in whoever has [role] in the demo school. Their email and password are
/// known, so there are only boxes for them once somebody wants to use another.
/// [key] is for finding the sheet.
Future<void> showSignIn(BuildContext context, Role role, {Key? key}) =>
    showSheet<void>(
      context,
      key: key,
      theme: buildTheme(role, Theme.of(context).brightness),
      builder: (_) => _SignInForm(role),
    );

class _SignInForm extends StatefulWidget {
  const _SignInForm(this.role);

  final Role role;

  @override
  State<_SignInForm> createState() => _SignInFormState();
}

class _SignInFormState extends State<_SignInForm> {
  late final _who = demoAccount(context.read<DirectoryStore>(), widget.role);
  final _email = TextEditingController();
  final _password = TextEditingController(text: SessionStore.demoPassword);
  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();
  final _face = GlobalKey();
  bool _another = false;
  bool _hidden = true;
  String? _emailProblem;
  String? _passwordProblem;
  int _refused = 0;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  void _useAnother() {
    // Something else is under the finger by the time it taps again.
    TapGuard.of(context)?.hold();
    _emailFocus.requestFocus();
    setState(() => _another = true);
  }

  void _submit() {
    final session = context.read<SessionStore>();
    // As long as nobody types another, it is the one that the box shows.
    final typed = _email.text.trim();
    final result = session.check(
      typed.isEmpty ? _who.email : typed,
      _password.text,
    );
    if (result.person case final person?) {
      TextInput.finishAutofillContext();
      Haptic.success(context);
      // The app opens out of the picture of whoever was picked.
      SunReveal.run(
        _face.currentContext!,
        () => session.signInAs(person.id),
        inside: true,
      );
      return;
    }
    Haptic.warn(context);
    final aboutEmail = result.problem!.contains('email');
    // Nobody can see what is in it, so typing replaces it.
    if (!aboutEmail) {
      _password.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _password.text.length,
      );
    }
    (aboutEmail ? _emailFocus : _passwordFocus).requestFocus();
    setState(() {
      _refused++;
      _emailProblem = aboutEmail
          ? '${result.problem}. Leave it empty to go on as ${_who.firstName}.'
          : null;
      _passwordProblem = aboutEmail
          ? null
          : '${result.problem}. In this demo it is '
                '"${SessionStore.demoPassword}".';
    });
  }

  @override
  Widget build(BuildContext context) => Shake(
    trigger: _refused,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Avatar(_who, key: _face, size: 60),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    headingLevel: 1,
                    child: WholeWords(_who.name, style: context.type.title),
                  ),
                  Text(describe(context, _who), style: context.type.small),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Unfold(
          open: _another,
          child: _another ? _boxes(context) : const SizedBox(),
        ),
        AppButton('Sign in', wide: true, onPressed: _submit),
        Unfold(
          open: !_another,
          child: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: AppButton(
              'Use another email',
              wide: true,
              small: true,
              kind: ButtonKind.plain,
              onPressed: _useAnother,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _boxes(BuildContext context) => AutofillGroup(
    child: Padding(
      padding: const EdgeInsets.only(bottom: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppField(
            label: 'Email',
            hint: _who.email,
            controller: _email,
            focusNode: _emailFocus,
            error: _emailProblem,
            keyboard: TextInputType.emailAddress,
            capitalization: TextCapitalization.none,
            autofillHints: const [AutofillHints.username],
          ),
          const SizedBox(height: 16),
          AppField(
            label: 'Password',
            controller: _password,
            focusNode: _passwordFocus,
            error: _passwordProblem,
            obscure: _hidden,
            capitalization: TextCapitalization.none,
            autofillHints: const [AutofillHints.password],
            action: TextInputAction.done,
            onSubmitted: (_) => _submit(),
            trailing: IconButton(
              tooltip: _hidden ? 'Show password' : 'Hide password',
              icon: Icon(
                _hidden
                    ? Symbols.visibility_rounded
                    : Symbols.visibility_off_rounded,
                color: context.colors.inkFaint,
              ),
              onPressed: () => setState(() => _hidden = !_hidden),
            ),
          ),
        ],
      ),
    ),
  );
}
