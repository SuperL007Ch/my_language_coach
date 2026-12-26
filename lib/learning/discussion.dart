import 'dart:convert';

import 'package:material_ui/material_ui.dart';

typedef DiscussionData = Map<String, dynamic>;

class ExerciseDiscussion extends StatefulWidget {
  const ExerciseDiscussion({
    super.key,
    required this.exercise,
    required this.answer,
    required this.feedback,
    required this.turns,
    required this.ask,
    required this.close,
  });
  final DiscussionData exercise;
  final String answer;
  final DiscussionData? feedback;
  final List<DiscussionData> turns;
  final Future<DiscussionData> Function(DiscussionData) ask;
  final VoidCallback close;
  @override
  State<ExerciseDiscussion> createState() => _DiscussionState();
}

class _DiscussionState extends State<ExerciseDiscussion> {
  final input = TextEditingController();
  final scroll = ScrollController();
  final newest = GlobalKey();
  int sizeStep = 0;
  bool waiting = false;
  String? error;

  @override
  void dispose() {
    scroll.dispose();
    input.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    final question = input.text.trim();
    if (waiting || question.isEmpty) return;
    setState(() {
      waiting = true;
      error = null;
    });
    FocusManager.instance.primaryFocus?.unfocus();
    final history = widget.turns.reversed.take(3).toList().reversed.toList();
    final body = <String, dynamic>{
      'mode': 'discuss',
      'exercise': widget.exercise,
      'answer': widget.answer,
      if (widget.feedback case final feedback?)
        'feedback': [
          feedback['explanation'],
          feedback['suggestion'],
        ].join('\n'),
      'history': history,
      'question': question,
    };
    // Leave room for the account ID under the backend's 20 KB request limit.
    while (history.isNotEmpty && utf8.encode(jsonEncode(body)).length > 19000) {
      history.removeAt(0);
    }
    try {
      final result = await widget.ask(body);
      if (!mounted) return;
      final reply = result['reply'];
      if (reply is! String || reply.trim().isEmpty) {
        throw const FormatException();
      }
      widget.turns.add({'question': question, 'reply': reply.trim()});
      input.clear();
    } catch (_) {
      if (mounted) error = 'Could not get a reply. Your question is still here. Please try again.';
    } finally {
      if (mounted) {
        setState(() => waiting = false);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final anchor = newest.currentContext;
          if (!mounted || anchor == null || !scroll.hasClients) return;
          final box = anchor.findRenderObject() as RenderBox;
          final pos = scroll.position;
          // Show the beginning of a long reply, keeping short exchanges in context.
          final offset =
              pos.maxScrollExtent -
              (box.size.height - pos.viewportDimension).clamp(
                0.0,
                pos.maxScrollExtent,
              );
          scroll.animateTo(
            offset,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
          );
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: LayoutBuilder(
      builder: (context, bounds) {
        final wide = bounds.maxWidth >= 940;
        final phone = bounds.maxWidth < 600;
        final compact = bounds.maxHeight < 350;
        final theme = Theme.of(context);
        final colors = theme.colorScheme;
        final size = (phone ? 18.0 : 20.0) + sizeStep * 2;
        final body = theme.textTheme.bodyLarge!.copyWith(
          fontSize: size,
          height: 1.5,
          color: colors.onSurface,
        );
        final label = body.copyWith(
          fontSize: size - 2,
          fontWeight: FontWeight.w600,
          color: colors.primary,
        );
        final space = SizedBox(height: phone ? 12 : 18);
        final language = (widget.exercise['course'] ?? 'en-de') == 'en-de'
            ? 'English'
            : 'German';

        Widget section(String title, String value, {bool emphasis = false}) =>
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(title, style: label),
                const SizedBox(height: 4),
                SelectableText(
                  value,
                  style: emphasis
                      ? body.copyWith(
                          fontSize: size + 2,
                          fontWeight: FontWeight.w500,
                        )
                      : body,
                ),
              ],
            );
        final reference = Card(
          margin: EdgeInsets.zero,
          elevation: 0,
          color: colors.surfaceContainerLowest,
          shape: RoundedRectangleBorder(
            side: BorderSide(color: colors.outlineVariant),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Padding(
            padding: EdgeInsets.all(phone ? 16 : 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                section(
                  'Original',
                  widget.exercise['question'],
                  emphasis: true,
                ),
                if (widget.answer.isNotEmpty) ...[
                  const Divider(height: 32),
                  section('Your answer', widget.answer),
                ],
                const Divider(height: 32),
                section(
                  'Example translation',
                  widget.exercise['referenceAnswer'],
                ),
              ],
            ),
          ),
        );
        Widget exchange(DiscussionData turn) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              decoration: BoxDecoration(
                color: colors.primaryContainer.withValues(alpha: .55),
                borderRadius: BorderRadius.circular(14),
              ),
              padding: EdgeInsets.symmetric(
                horizontal: phone ? 14 : 20,
                vertical: 14,
              ),
              child: SelectableText(
                turn['question'],
                style: body.copyWith(
                  fontWeight: FontWeight.w600,
                  color: colors.onPrimaryContainer,
                ),
              ),
            ),
            space,
            section('Coach', turn['reply']),
            space,
          ],
        );

        final conversation = Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: SingleChildScrollView(
                controller: scroll,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!wide) ...[reference, space],
                    Text(
                      'Discussion',
                      style: body.copyWith(
                        fontSize: size + 5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Replies in $language. Questions use your ChatGPT plan and leave your score unchanged.',
                      style: body.copyWith(
                        fontSize: size - 3,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    space,
                    for (final turn in widget.turns)
                      KeyedSubtree(
                        key: identical(turn, widget.turns.last) && error == null
                            ? newest
                            : null,
                        child: exchange(turn),
                      ),
                    if (waiting) const LinearProgressIndicator(),
                    if (error != null)
                      Text(
                        error!,
                        key: newest,
                        style: body.copyWith(color: colors.error),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextField(
                    controller: input,
                    readOnly: waiting,
                    maxLength: 600,
                    minLines: 1,
                    maxLines: compact ? 1 : 3,
                    style: body.copyWith(height: 1.3),
                    decoration: InputDecoration(
                      labelText: 'Ask a question',
                      labelStyle: body.copyWith(color: colors.onSurfaceVariant),
                      hintText: 'Could I also say …?',
                      filled: true,
                      fillColor: colors.surfaceContainerLowest,
                      counterText: input.text.length < 500 ? '' : null,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onChanged: (_) => setState(() => error = null),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: waiting || input.text.trim().isEmpty
                      ? null
                      : submit,
                  tooltip: 'Send question',
                  icon: const Icon(Icons.send),
                  style: IconButton.styleFrom(minimumSize: const Size(50, 54)),
                ),
              ],
            ),
          ],
        );

        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1440),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                phone ? 12 : 28,
                compact ? 0 : 6,
                phone ? 12 : 28,
                compact ? 4 : 16,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            onPressed: widget.close,
                            icon: const Icon(Icons.arrow_back),
                            label: Text(
                              'Back to exercise',
                              style: TextStyle(fontSize: phone ? 16 : 18),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Smaller text',
                        onPressed: sizeStep <= -1
                            ? null
                            : () => setState(() => sizeStep--),
                        icon: const Icon(Icons.text_decrease),
                      ),
                      IconButton(
                        tooltip: 'Larger text',
                        onPressed: sizeStep >= 3
                            ? null
                            : () => setState(() => sizeStep++),
                        icon: const Icon(Icons.text_increase),
                      ),
                    ],
                  ),
                  if (!compact) const SizedBox(height: 10),
                  Expanded(
                    child: wide
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                flex: 43,
                                child: SingleChildScrollView(child: reference),
                              ),
                              const SizedBox(width: 32),
                              Expanded(flex: 57, child: conversation),
                            ],
                          )
                        : Align(
                            alignment: Alignment.topCenter,
                            child: conversation,
                          ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}
