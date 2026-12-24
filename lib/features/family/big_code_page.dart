import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'ticket_halves.dart';

/// A pass filling the whole screen in black on white, to hold up at the front
/// desk. It looks the same in dark mode, because a scanner and a person across a
/// counter both need the contrast.
class BigCodePage extends StatelessWidget {
  const BigCodePage(this.id, {super.key});

  final String id;

  static const _ink = Color(0xFF14171F);

  @override
  Widget build(BuildContext context) {
    final pass = context.watch<FrontDeskStore>().pass(id);
    final student = context.watch<DirectoryStore>().find(pass?.studentId);
    final type = context.type;
    final fmt = context.fmt;
    final green = Palette.of(Role.parent, Brightness.light).goodText;
    final used = pass?.state == PassState.used;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayFor(Brightness.light),
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: pass == null
              ? const SizedBox.shrink()
              : LayoutBuilder(
                  builder: (context, box) => SingleChildScrollView(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: box.maxHeight),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Align(
                              alignment: AlignmentDirectional.centerEnd,
                              child: RoundButton(
                                icon: Symbols.close_rounded,
                                label: 'Close',
                                color: _ink,
                                onTap: () => Navigator.maybePop(context),
                              ),
                            ),
                            Column(
                              children: [
                                Text(
                                  student?.name ?? 'Student',
                                  textAlign: TextAlign.center,
                                  style: type.display.copyWith(color: _ink),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${pass.pickupBy}, ${pass.relation}\n'
                                  '${fmt.day(pass.pickupAt)} at '
                                  '${fmt.time(pass.pickupAt)}',
                                  textAlign: TextAlign.center,
                                  style: type.row.copyWith(
                                    color: const Color(0xFF4A5162),
                                  ),
                                ),
                                const SizedBox(height: 18),
                                Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    AnimatedOpacity(
                                      duration: context.motion(Motion.slow),
                                      opacity: pass.state == PassState.active
                                          ? 1
                                          : .12,
                                      child: CodeView.qr(
                                        pass.code,
                                        size: math.min(
                                          box.maxWidth - 60,
                                          box.maxHeight * .44,
                                        ),
                                        label: 'QR code for ${pass.code}',
                                      ),
                                    ),
                                    if (used)
                                      Stamp(
                                        'COLLECTED',
                                        detail: fmt.time(pass.usedAt!),
                                        color: green,
                                        size: 40,
                                      ),
                                    if (pass.state == PassState.cancelled)
                                      const Stamp(
                                        'CANCELLED',
                                        color: Color(0xFFB3261E),
                                        size: 38,
                                      ),
                                  ],
                                ),
                              ],
                            ),
                            Padding(
                              padding: const EdgeInsets.only(top: 14),
                              child: Semantics(
                                label: 'Code ${pass.code.split('').join(' ')}',
                                excludeSemantics: true,
                                child: FittedBox(
                                  child: Text(
                                    spacedCode(pass.code),
                                    textScaler: TextScaler.noScaling,
                                    style: type.figure.copyWith(
                                      color: used
                                          ? _ink.withValues(alpha: .3)
                                          : _ink,
                                      fontSize: 76,
                                      letterSpacing: 2,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}
