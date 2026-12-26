import 'package:material_ui/material_ui.dart';

import 'course.dart';
import 'learning_store.dart';
import 'practice_page.dart';

String _date(Json row) =>
    DateTime.parse(row['date']).toLocal().toString().substring(0, 16);

class HistoryDetail extends StatefulWidget {
  const HistoryDetail({
    super.key,
    required this.store,
    required this.revision,
    required this.course,
    required this.period,
    required this.title,
    required this.category,
    required this.attempts,
    required this.corrections,
    required this.request,
  });
  final LearningStore store;
  final int revision;
  final Course course;
  final String period, title;
  final String? category;
  final List<Json> attempts, corrections;
  final PracticeRequest request;
  bool get active =>
      store.ready && store.revision == revision && store.account != null;
  @override
  State<HistoryDetail> createState() => _HistoryDetailState();
}

class _HistoryDetailState extends State<HistoryDetail> {
  late String filter =
      widget.category == null && widget.title == 'Correct answers'
      ? 'Correct'
      : 'All';
  late final items = widget.store.sessionExercises(widget.course);

  Json? exercise(Json row) {
    final id = row['exerciseId'] ?? row['id'];
    final item = row['exercise'] ?? items[id];
    if (item is! Json || item['id'] != id || !widget.course.includes(item)) {
      return null;
    }
    try {
      return readItem(item);
    } on FormatException {
      return null;
    }
  }

  Widget attempt(Json row) {
    final item = exercise(row);
    final passed = row['correct'] == true;
    final verdict =
        labels[row['verdict']] ?? (passed ? 'Correct' : 'Needs correction');
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${_date(row)}   ·   ${row["category"] ?? "Practice"}',
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(height: 8),
            if (item != null)
              SelectableText(
                item['question'],
                style: Theme.of(context).textTheme.titleLarge,
              )
            else
              const Text(
                'Original exercise unavailable. Only the result was saved.',
              ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 12,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  verdict,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: passed
                        ? Theme.of(context).colorScheme.primary
                        : Theme.of(context).colorScheme.error,
                  ),
                ),
                if (row['assisted'] == true) const Text('Used a hint'),
                if (row['practiceWords'] != null)
                  Text('${row["practiceWords"]} words'),
                if (item != null)
                  FilledButton.tonalIcon(
                    icon: const Icon(Icons.replay),
                    label: const Text('Repeat'),
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => _Repeat(widget, item),
                        ),
                      );
                    },
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: widget.store,
    builder: (context, _) {
      if (!widget.active) return const _Expired();
      final category = widget.category;
      final title = widget.title;
      final topics = category == null && title == 'Learning topics';
      final writing =
          category == null &&
          const [
            'Texts reviewed',
            'Words in Write',
            'Grammar mistakes',
            'Mistakes per 100 words',
          ].contains(title);
      List<String> tags(Json r) => (r['topics'] as List? ?? [])
          .whereType<Map>()
          .map((e) => e['category'].toString())
          .toList();
      final corrections = widget.corrections
          .where(
            (r) => category != null
                ? tags(r).contains(category)
                : writing && (title != 'Grammar mistakes' || r['mistakes'] > 0),
          )
          .toList();
      final rows = widget.attempts
          .where(
            (r) => category != null
                ? r['category'] == category
                : !writing &&
                      (title != 'Used a hint' || r['assisted'] == true) &&
                      (title != 'Words in Practice' ||
                          r['practiceWords'] is int),
          )
          .toList();
      final names = {
        for (final r in widget.corrections) ...tags(r),
        for (final r in rows) r['category'].toString(),
      }.toList()..sort();
      final visible = rows
          .where(
            (r) => filter == 'All' || r['correct'] == (filter == 'Correct'),
          )
          .toList();
      final records =
          [
            for (final r in visible) (row: r, practice: true),
            for (final r in corrections) (row: r, practice: false),
          ]..sort(
            (a, b) =>
                DateTime.parse(b.row['date'])
                    .compareTo(DateTime.parse(a.row['date'])),
          );
      final words = corrections.fold<int>(0, (n, r) => n + (r['words'] as int));
      final mistakes = corrections.fold<int>(
        0,
        (n, r) => n + (r['mistakes'] as int),
      );
      return Scaffold(
        appBar: AppBar(title: Text(title)),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 920),
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: 1 + (topics ? names.length : records.length),
              itemBuilder: (context, index) {
                if (index == 0) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${widget.course.label}   ·   ${widget.period}',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      if (!topics &&
                          !writing &&
                          category == null &&
                          rows.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          children: [
                            for (final f in [
                              'All',
                              'Needs practice',
                              'Correct',
                            ])
                              ChoiceChip(
                                label: Text(f),
                                selected: filter == f,
                                onSelected: (_) => setState(() => filter = f),
                              ),
                          ],
                        ),
                      ],
                      if (!topics && !writing)
                        Text(
                          '${visible.length} ${visible.length == 1 ? 'exercise' : 'exercises'} · ${visible.where((r) => exercise(r) != null).length} available to repeat',
                        ),
                      if (writing || corrections.isNotEmpty)
                        const Text(
                          'Write keeps counts and grammar topics only. Original messages are private.',
                        ),
                      if (category == null && title == 'Mistakes per 100 words')
                        Text(
                          '$mistakes mistakes in $words words · ${words == 0 ? "—" : (100 * mistakes / words).toStringAsFixed(1)} per 100 words',
                        ),
                      if (topics ? names.isEmpty : records.isEmpty)
                        const Padding(
                          padding: EdgeInsets.only(top: 24),
                          child: Text(
                            'No matching records for this selection.',
                          ),
                        ),
                      const SizedBox(height: 12),
                    ],
                  );
                }
                if (topics) {
                  final name = names[index - 1];
                  return ListTile(
                    title: Text(name),
                    subtitle: Text(
                      '${rows.where((r) => r["category"] == name).length} exercises',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => HistoryDetail(
                          store: widget.store,
                          revision: widget.revision,
                          course: widget.course,
                          period: widget.period,
                          title: name,
                          category: name,
                          attempts: widget.attempts,
                          corrections: widget.corrections,
                          request: widget.request,
                        ),
                      ),
                    ),
                  );
                }
                final record = records[index - 1];
                final r = record.row;
                if (record.practice) return attempt(r);
                return Card(
                  child: ListTile(
                    title: Text('Write · ${_date(r)}'),
                    subtitle: Text(
                      [
                        '${r["words"]} words · ${r["mistakes"]} mistakes',
                        ...tags(r),
                      ].join('\n'),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      );
    },
  );
}

class _Expired extends StatelessWidget {
  const _Expired();
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(),
    body: const Center(child: Text('History has changed. Reopen Statistics.')),
  );
}

class _Repeat extends StatefulWidget {
  const _Repeat(this.history, this.item);
  final HistoryDetail history;
  final Json item;
  @override
  State<_Repeat> createState() => _RepeatState();
}

class _RepeatState extends State<_Repeat> {
  final answer = TextEditingController();
  bool busy = false;
  Json? result;
  String? error;
  @override
  void dispose() {
    answer.dispose();
    super.dispose();
  }

  Future<void> check() async {
    final h = widget.history;
    final text = answer.text.trim();
    if (!h.active || busy || text.isEmpty || result != null) return;
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final reply = await h.request('evaluate', {
        'account': h.store.account,
        'course': h.course.id,
        'exercise': widget.item,
        'answer': text,
        'mode': 'grade',
        'reason': '',
      });
      if (!mounted || !h.active) return;
      if (!labels.containsKey(reply['verdict']) ||
          reply['explanation'] is! String ||
          reply['suggestion'] is! String) {
        throw const FormatException();
      }
      result = reply;
    } catch (_) {
      error = 'Unable to check your answer. Please try again.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final h = widget.history;
    final item = widget.item;
    return AnimatedBuilder(
      animation: h.store,
      builder: (context, _) {
        if (!h.active) return const _Expired();
        final theme = Theme.of(context);
        return Scaffold(
          appBar: AppBar(title: const Text('Repeat exercise')),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 840),
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Text(h.course.label, style: theme.textTheme.titleMedium),
                  const Text(
                    'Unscored · Checking uses your ChatGPT plan. Your original result stays unchanged.',
                  ),
                  const SizedBox(height: 24),
                  Text(item['instructions'], style: theme.textTheme.bodyLarge),
                  const SizedBox(height: 10),
                  SelectableText(
                    item['question'],
                    style: theme.textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: answer,
                    maxLength: 2000,
                    minLines: 2,
                    maxLines: 6,
                    readOnly: busy || result != null,
                    style: const TextStyle(fontSize: 19),
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: 'Your ${h.course.target} answer',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  if (error != null)
                    Text(
                      error!,
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                  if (result == null)
                    FilledButton(
                      onPressed: busy || answer.text.trim().isEmpty
                          ? null
                          : check,
                      child: Text(busy ? 'Checking…' : 'Check answer'),
                    )
                  else ...[
                    Text(
                      labels[result!['verdict']]!,
                      style: theme.textTheme.titleLarge,
                    ),
                    Text(
                      result!['explanation'],
                      style: theme.textTheme.bodyLarge,
                    ),
                    SelectableText(
                      result!['suggestion'],
                      style: theme.textTheme.bodyLarge,
                    ),
                    if (result!['verdict'] != 'defective') ...[
                      const SizedBox(height: 16),
                      const Text('One possible solution'),
                      SelectableText(
                        item['referenceAnswer'],
                        style: theme.textTheme.titleLarge,
                      ),
                    ],
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: () => setState(() {
                        answer.clear();
                        result = null;
                      }),
                      child: const Text('Try again'),
                    ),
                  ],
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Back to history'),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
