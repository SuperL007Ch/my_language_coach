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
  bool waiting = false;
  String? error;

  @override
  void dispose() {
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
      if (mounted) setState(() => waiting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: widget.close,
                    icon: const Icon(Icons.arrow_back),
                    label: const Text('Back to exercise'),
                  ),
                ),
                Expanded(
                  child: ListView(
                    reverse: true,
                    children: [
                      if (error != null)
                        Text(
                          error!,
                          style: TextStyle(color: theme.colorScheme.error),
                        ),
                      if (waiting) const LinearProgressIndicator(),
                      for (final turn in widget.turns.reversed)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                turn['question'],
                                style: theme.textTheme.titleMedium?.copyWith(
                                  color: theme.colorScheme.primary,
                                ),
                              ),
                              const SizedBox(height: 6),
                              SelectableText(turn['reply']),
                            ],
                          ),
                        ),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(widget.exercise['question']),
                              if (widget.answer.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                SelectableText(
                                  'Your answer · ${widget.answer}',
                                ),
                              ],
                              const SizedBox(height: 8),
                              SelectableText(
                                'Example · ${widget.exercise["referenceAnswer"]}',
                              ),
                            ],
                          ),
                        ),
                      ),
                      const Text(
                        'Ask in English or German. Replies are in English. Each question uses your ChatGPT plan and leaves your score unchanged.',
                      ),
                    ],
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
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'Ask a question',
                          hintText: 'Could I also say …?',
                          border: OutlineInputBorder(),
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
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
