import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/people.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'family_bits.dart';
import 'ticket_shape.dart';

/// `482 915`, the way people read a six-digit code aloud.
String spacedCode(String code) =>
    code.length == 6 ? '${code.substring(0, 3)} ${code.substring(3)}' : code;

/// The half a family keeps: who, when, with whom and why.
class TicketBody extends StatelessWidget {
  const TicketBody(this.pass, {super.key, required this.stamped});

  final GatePass pass;

  /// Drops the front desk's stamp into its box.
  final bool stamped;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final fmt = context.fmt;
    final student = context.watch<DirectoryStore>().find(pass.studentId);
    final small = type.small.copyWith(
      color: Colors.white.withValues(alpha: .86),
    );
    final strong = type.row.copyWith(color: Colors.white);
    Widget fact(String label, String value) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: small),
        Text(value, style: strong),
      ],
    );
    final facts = [
      fact('Collected by', '${pass.pickupBy}\n${pass.relation}'),
      fact('Why', pass.reason),
    ];
    return ColoredBox(
      color: p.hill,
      child: CustomPaint(
        painter: TicketGround(p.hillShade),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Avatar(student, size: 42),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          student?.name ?? 'A student who has left',
                          style: type.heading.copyWith(color: Colors.white),
                        ),
                        if (student != null)
                          Text(describe(context, student), style: small),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 10,
                runSpacing: 14,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(fmt.day(pass.pickupAt), style: strong),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          fmt.time(pass.pickupAt),
                          maxLines: 1,
                          style: type.figure.copyWith(
                            color: Colors.white,
                            height: 1.1,
                          ),
                        ),
                      ),
                    ],
                  ),
                  _StampSpot(pass, stamped: stamped),
                ],
              ),
              const SizedBox(height: 16),
              if (context.largeText)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 10,
                  children: facts,
                )
              else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 18,
                  children: [for (final f in facts) Expanded(child: f)],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The box on every ticket that only the front desk fills in.
class _StampSpot extends StatelessWidget {
  const _StampSpot(this.pass, {required this.stamped});

  final GatePass pass;
  final bool stamped;

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    alignment: Alignment.center,
    children: [
      CustomPaint(
        painter: DashedBox(Colors.white.withValues(alpha: stamped ? .2 : .5)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 124, minHeight: 62),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: AnimatedOpacity(
              opacity: stamped ? 0 : 1,
              duration: context.motion(Motion.quick),
              child: Text(
                'Front desk',
                style: context.type.small.copyWith(
                  color: Colors.white.withValues(alpha: .8),
                ),
              ),
            ),
          ),
        ),
      ),
      if (stamped)
        Positioned.fill(
          child: OverflowBox(
            maxWidth: 240,
            maxHeight: 120,
            child: Stamp(
              'COLLECTED',
              detail: pass.usedAt == null
                  ? null
                  : context.fmt.time(pass.usedAt!),
              color: Colors.white,
              size: 20,
              angle: -.1,
            ),
          ),
        ),
    ],
  );
}

/// The half the front desk takes: the code, for a scanner and for people.
class TicketStub extends StatelessWidget {
  const TicketStub(this.pass, {super.key, this.codeKey, required this.onOpen});

  final GatePass pass;
  final Key? codeKey;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final active = pass.state == PassState.active;
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('Code for the front desk', style: type.small),
        const SizedBox(height: 4),
        Semantics(
          label: 'Code ${pass.code.split('').join(' ')}',
          excludeSemantics: true,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              spacedCode(pass.code),
              style: type.figure.copyWith(letterSpacing: 1),
            ),
          ),
        ),
        const SizedBox(height: 6),
        // Keeps its place after it stops working, so the stub does not jump
        // while it falls.
        AnimatedOpacity(
          opacity: active && onOpen != null ? 1 : 0,
          duration: context.motion(Motion.quick),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Symbols.open_in_full_rounded, size: 17, color: p.accent),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  'Show it big',
                  style: type.label.copyWith(color: p.accent, fontSize: 15),
                ),
              ),
            ],
          ),
        ),
      ],
    );
    final code = CodeView.qr(
      pass.code,
      key: codeKey,
      size: 104,
      label: 'QR code for ${pass.code}',
    );
    return Pressable(
      onTap: active ? onOpen : null,
      dip: .985,
      child: ColoredBox(
        color: paperOf(p),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
          child: context.largeText
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 14,
                  children: [code, words],
                )
              : Row(
                  children: [
                    code,
                    const SizedBox(width: 18),
                    Expanded(child: words),
                  ],
                ),
        ),
      ),
    );
  }
}
