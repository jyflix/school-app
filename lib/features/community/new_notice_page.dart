import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'looks.dart';
import 'pinned_paper.dart';

/// Writing a notice, straight onto the paper it will be pinned up as.
class NewNoticePage extends StatefulWidget {
  const NewNoticePage({super.key});

  @override
  State<NewNoticePage> createState() => _NewNoticePageState();
}

class _NewNoticePageState extends State<NewNoticePage> {
  final _title = TextEditingController();
  final _body = TextEditingController();
  late final Person _me = context.read<SessionStore>().me;
  late final List<SchoolClass> _classes = classesFor(context, _me);
  late final bool _wide = _me.role != Role.teacher;
  late Audience _audience = AudienceField.initial(_classes, wide: _wide);
  NoticeTopic _topic = NoticeTopic.general;
  bool _pinned = false;
  String? _problem;
  int _refused = 0;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  bool get _dirty =>
      _title.text.trim().isNotEmpty || _body.text.trim().isNotEmpty;

  void _post() {
    final title = _title.text.trim(), body = _body.text.trim();
    final problem = title.isEmpty
        ? 'Give it a title first.'
        : body.isEmpty
        ? 'Write a line or two under the title.'
        : AudienceField.problem(_audience, wide: _wide);
    if (problem != null) {
      setState(() {
        _problem = problem;
        _refused++;
      });
      return;
    }
    context.read<CommunityStore>().post(
      title: title,
      body: body,
      authorId: _me.id,
      topic: _topic,
      audience: _audience,
      pinned: _pinned,
    );
    final reach = context.read<DirectoryStore>().reach(_audience).length;
    Haptic.success(context);
    Toast.show(
      context,
      'Pinned up for ${Fmt.count(reach, 'person', 'people')}',
      icon: Symbols.campaign_rounded,
    );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    return ListenableBuilder(
      listenable: Listenable.merge([_title, _body]),
      builder: (context, child) => PopScope(
        canPop: !_dirty,
        onPopInvokedWithResult: (popped, _) async {
          if (popped) return;
          final leave = await confirm(
            context,
            title: 'Leave without posting?',
            message: 'What you wrote will be lost.',
            action: 'Leave',
            cancel: 'Keep writing',
            danger: true,
          );
          if (leave && context.mounted) {
            _title.clear();
            _body.clear();
            Navigator.pop(context);
          }
        },
        child: child!,
      ),
      child: PageFrame(
        title: 'New notice',
        bottom: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Unfold(
              open: _problem != null,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  _problem ?? '',
                  textAlign: TextAlign.center,
                  style: type.small.copyWith(color: context.colors.badText),
                ),
              ),
            ),
            AppButton('Post notice', wide: true, onPressed: _post),
          ],
        ),
        children: [
          Shake(
            trigger: _refused,
            child: FeltBoard(
              padding: const EdgeInsets.fromLTRB(14, 16, 14, 18),
              child: PinnedPaper(
                sway: .02,
                padding: const EdgeInsets.fromLTRB(18, 26, 18, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _line(
                      _title,
                      'Title',
                      type.title,
                      lines: 1,
                      limit: 80,
                      action: TextInputAction.next,
                    ),
                    const SizedBox(height: 10),
                    _line(
                      _body,
                      'What should people know?',
                      type.body,
                      lines: 4,
                      limit: 1500,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 24),
          const FieldLabel('What is it about?'),
          const SizedBox(height: 8),
          Choices<NoticeTopic>(
            wrap: true,
            options: [for (final t in NoticeTopic.values) (t, t.label)],
            icons: {for (final t in NoticeTopic.values) t: t.icon},
            value: _topic,
            onChanged: (t) => setState(() => _topic = t),
          ),
          const SizedBox(height: 24),
          AudienceField(
            value: _audience,
            onChanged: (a) => setState(() {
              _audience = a;
              _problem = null;
            }),
            classes: _classes,
            wholeSchool: _wide,
          ),
          const SizedBox(height: 14),
          SwitchRow(
            title: 'Keep it at the top',
            subtitle: 'For things everyone needs to see',
            value: _pinned,
            onChanged: (v) => setState(() => _pinned = v),
          ),
        ],
      ),
    );
  }

  /// A field with no box around it, so it reads as writing on the paper.
  Widget _line(
    TextEditingController controller,
    String hint,
    TextStyle style, {
    required int lines,
    required int limit,
    TextInputAction? action,
  }) => TextField(
    controller: controller,
    minLines: lines,
    maxLines: lines == 1 ? 3 : 14,
    textInputAction: action ?? TextInputAction.newline,
    keyboardType: lines == 1 ? TextInputType.text : TextInputType.multiline,
    textCapitalization: TextCapitalization.sentences,
    inputFormatters: [LengthLimitingTextInputFormatter(limit)],
    style: style,
    onChanged: (_) {
      if (_problem != null) setState(() => _problem = null);
    },
    decoration: InputDecoration(
      hintText: hint,
      hintStyle: style.copyWith(color: context.colors.inkFaint),
      filled: false,
      isCollapsed: true,
      border: InputBorder.none,
      enabledBorder: InputBorder.none,
      focusedBorder: InputBorder.none,
    ),
  );
}
