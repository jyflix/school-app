import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/people.dart';
import '../../core/core.dart';
import '../../data/data.dart';

/// Asks for the email and password of [role]'s demo account, which are filled
/// in already. Returns who signed in, or null.
Future<Person?> askToSignIn(BuildContext context, Role role) =>
    showSheet<Person>(
      context,
      theme: buildTheme(role, Theme.of(context).brightness),
      title: 'Sign in',
      builder: (_) => _SignInForm(role: role),
    );

class _SignInForm extends StatefulWidget {
  const _SignInForm({required this.role});

  final Role role;

  @override
  State<_SignInForm> createState() => _SignInFormState();
}

class _SignInFormState extends State<_SignInForm> {
  late final _who = demoAccount(context.read<DirectoryStore>(), widget.role);
  late final _email = TextEditingController(text: _who.email);
  final _password = TextEditingController(text: SessionStore.demoPassword);
  bool _hidden = true;
  String? _emailProblem;
  String? _passwordProblem;
  int _refused = 0;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _submit() {
    final result = context.read<SessionStore>().check(
      _email.text,
      _password.text,
    );
    if (result.person case final person?) {
      TextInput.finishAutofillContext();
      Haptic.success(context);
      Navigator.pop(context, person);
      return;
    }
    Haptic.warn(context);
    final aboutEmail = result.problem!.contains('email');
    setState(() {
      _refused++;
      _emailProblem = aboutEmail ? result.problem : null;
      _passwordProblem = aboutEmail
          ? null
          : '${result.problem}. In this demo it is '
                '"${SessionStore.demoPassword}".';
    });
  }

  @override
  Widget build(BuildContext context) => Shake(
    trigger: _refused,
    child: AutofillGroup(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Avatar(_who, size: 60),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    WholeWords(_who.name, style: context.type.title),
                    Text(describe(context, _who), style: context.type.small),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          AppField(
            label: 'Email',
            controller: _email,
            error: _emailProblem,
            keyboard: TextInputType.emailAddress,
            capitalization: TextCapitalization.none,
            autofillHints: const [AutofillHints.username],
          ),
          const SizedBox(height: 16),
          AppField(
            label: 'Password',
            controller: _password,
            error: _passwordProblem,
            help: 'Filled in for you. Every demo account uses the same one.',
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
          const SizedBox(height: 22),
          AppButton('Sign in', wide: true, onPressed: _submit),
        ],
      ),
    ),
  );
}
