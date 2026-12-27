import 'package:material_ui/material_ui.dart';

import 'course.dart';
import 'course_levels.dart';
import 'learning_store.dart';
import 'practice_page.dart';
import 'proficiency.dart';
import 'subjects.dart';
import 'translation_summary.dart';
import 'progress_trends.dart';

class LevelPanel extends StatelessWidget {
  const LevelPanel(this.store, this.course, this.request, {super.key});
  final LearningStore store;
  final Course course;
  final PracticeRequest? request;

  Future<void> preference(BuildContext context, String key, Object value) async {
    final prefs = store.data['preferences'] as RecordMap;
    final old = prefs[key];
    try {
      prefs[key] = value;
      await store.save();
    } catch (_) {
      prefs[key] = old;
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save. Reload before continuing.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = ProgressReport(store, course);
    final p = r.profile;
    final next = r.next;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TranslationSummary(r),
          if (next != null && !r.passed && selection(store).length < 4 && r.coverage.length < 4)
            const Text('Select at least four subjects in Practice to cover enough topics.'),
          if (next != null) ...[
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Adaptive practice'),
              subtitle: Text('Next set · ${5-r.stretch} × ${r.level}'
                  '${r.stretch > 0 ? " and ${r.stretch} × $next" : ""}'),
              value: r.adaptive,
              onChanged: (v) => preference(context, 'adaptive:${course.id}', v),
            ),
            if (r.passed)
              FilledButton(
                onPressed: () => preference(context, course.levelKey, next),
                child: Text('Move to $next for new sets'),
              )
            else if ((r.ready || r.active != null) && request != null) ...[
              const Text('15 fresh translations across subjects. Uses your ChatGPT plan. '
                  'You can pause after any submission. Your practice set stays open.'),
              FilledButton(
                onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => _Assessment(r, request!),
                )),
                child: Text(r.active == null ? 'Start $next assessment' : 'Resume $next assessment'),
              ),
            ],
            if (request != null) ...[
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => _Assessment(r, request!, preview: true),
                )),
                child: Text('Try $next assessment now'),
              ),
              const Text('Preview · 15 translations using your ChatGPT plan. '
                  'See your score without changing your level or history. Leaving ends the preview.'),
            ],
          ],
          ProgressTrends(store, course),
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: const Text('Quality over time'),
            children: [
              const Text('Weights · Grammar 20%, vocabulary 15%, structure 15%, meaning 25%, natural expression 15%, spelling 10%.'),
              if (p.count == 0) const Text('No eligible answers yet.'),
              for (var i=0; i<p.count; i+=10)
                ListTile(
                  title: Text('Latest answers ${i+1}–${i+10 > p.count ? p.count : i+10}'),
                  trailing: Text('${Profile(r.recent.skip(i).take(10).toList()).total.toStringAsFixed(1)}%'),
                ),
              for (final result in r.results.reversed)
                ListTile(
                  title: Text('$next · ${result["date"].toString().split("T").first}'),
                  trailing: Text('${Profile(result["rows"]).total.toStringAsFixed(1)}%'),
                ),
            ],
          ),
        ]),
      ),
    );
  }
}

class _Assessment extends StatefulWidget {
  const _Assessment(this.report, this.request, {this.preview = false});
  final bool preview;
  final ProgressReport report;
  final PracticeRequest request;
  @override
  State<_Assessment> createState() => _AssessmentState();
}

class _AssessmentState extends State<_Assessment> {
  ProgressReport get r => widget.report;
  LearningStore get store => r.store;
  late final int version;
  final input = TextEditingController();
  String? busy, error;
  Profile? finished;
  final feedback = <String>[];
  bool get current => mounted && store.ready && store.revision == version &&
      courseLevel(store, r.course) == r.level;
  RecordMap? temporary;
  RecordMap? get session => widget.preview ? temporary : r.active;
  List get rows => session?['rows'] ?? const [];
  List get queue => session?['queue'] ?? const [];

  @override
  void initState() {
    super.initState();
    version = store.revision;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (current && queue.isEmpty) { run(); }
    });
  }

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  Future<Json> send(String action, Json body) => widget.request(action, {
    'course': r.course.id, 'account': store.account, 'level': r.next, ...body,
  });

  Future<void> persist(List answers, List remaining, List skipped) async {
    if (!current) { return; }
    if (widget.preview) {
      temporary = {'rows': answers, 'queue': remaining, 'skipped': skipped};
      if (answers.length == 15) {
        finished = Profile(answers);
      }
      return;
    }
    final data = store.data;
    final previous = r.active;
    final results = r.results;
    final end = answers.length == 15;
    if (end) {
      data['${r.key}:results'] = [...results, {
        'date': DateTime.now().toIso8601String(), 'rows': answers, 'skipped': skipped,
      }];
      data.remove(r.key);
    } else {
      data[r.key] = <String,dynamic>{'rows': answers, 'queue': remaining, 'skipped': skipped};
    }
    try {
      await store.save();
    } catch (_) {
      data[r.key] = previous;
      data['${r.key}:results'] = results;
      rethrow;
    }
    if (end && current) { finished = Profile(answers); }
  }

  Future<void> run() async {
    if (busy != null || !current || finished != null) { return; }
    final creating = queue.isEmpty;
    final answer = input.text.trim();
    if (!creating && answer.isEmpty) { return; }
    setState(() {
      error = null;
      busy = creating ? 'Preparing a fresh set…' : 'Checking your translation…';
    });
    try {
      final skipped = (session?['skipped'] as List?) ?? const [];
      if (creating) {
        final seen = {...r.seen, ...skipped.whereType<String>()};
        for (final result in [...r.results, if (r.active != null) r.active, if (temporary != null) temporary]) {
          for (final row in result['rows']) {
            seen.add(questionKey(row['question']));
          }
          for (final item in (result['queue'] as List? ?? const [])) {
            seen.add(questionKey(item['question']));
          }
          seen.addAll((result['skipped'] as List? ?? const []).whereType<String>());
        }
        final batch = await send('generate', {
          ...subjectRequest(store), 'subjects': subjects, 'assessment': true,
          'rotation': rows.length ~/ 5 + r.results.length,
        });
        if (!current) { return; }
        final items = (batch['exercises'] as List).map(readItem).where((item) =>
            item['course'] == r.course.id && item['taskLevel'] == r.next &&
            seen.add(questionKey(item['question']))).take(15-rows.length).toList();
        if (items.isEmpty) { throw const FormatException(); }
        await persist(rows, items, skipped);
      } else {
        final item = queue.first as Json;
        final grade = await send('evaluate', {'exercise':item, 'mode':'grade', 'answer':answer});
        if (!current) { return; }
        final remaining = queue.skip(1).toList();
        if (score(grade['verdict']) == null || !validRatings(grade['skills'])) {
          await persist(rows, remaining, [...skipped, questionKey(item['question'])]);
          error = 'This task could not be scored reliably. It was excluded. Continue with a fresh task.';
        } else {
          await persist([...rows, {
            'skills':grade['skills'], 'subject':item['subject'], 'question':item['question'],
          }], remaining, skipped);
          feedback.add('${item["question"]}\n${grade["explanation"]}');
        }
        if (mounted) { input.clear(); }
      }
    } catch (_) {
      error = 'Could not complete the request. Check the connection and try again.';
    } finally {
      if (mounted) { setState(() => busy = null); }
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: store,
    builder: (context, _) => Scaffold(
      appBar: AppBar(title: Text('${r.next} assessment')),
      body: !current ? const Center(child: Text('Session changed. Return to Statistics.')) :
        Center(child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: ListView(padding: const EdgeInsets.all(22), children: [
            Text(r.course.label),
            if (widget.preview)
              const Text('Preview · No progress saved. Leaving ends this session.'),
            const SizedBox(height: 14),
            if (finished case final result?) ...[
              Text('${result.total.toStringAsFixed(1)}% · ${result.passed ? "Ready for ${r.next} practice" : "Keep practising ${r.level}"}',
                  style: Theme.of(context).textTheme.headlineSmall),
              const Text('Target 75% overall and 70% for meaning.'),
              SkillView(result, r.next!),
              FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Return to Statistics')),
              const Text('Feedback from this sitting'),
              for (final text in feedback)
                Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: SelectableText(text)),
            ] else ...[
              LinearProgressIndicator(value: rows.length/15),
              Text('${rows.length} of 15 submitted · No hints'),
              const SizedBox(height: 18),
              if (error != null) Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              if (queue.isNotEmpty) ...[
                Text(queue.first['instructions']),
                const SizedBox(height: 12),
                SelectableText(queue.first['question'], style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 20),
                TextField(controller: input, enabled: busy == null, minLines: 3, maxLines: 9,
                  maxLength: 2000, decoration: const InputDecoration(labelText:'Your translation', border: OutlineInputBorder())),
              ],
              FilledButton(onPressed: busy == null ? run : null,
                child: Text(busy ?? (queue.isEmpty ? 'Prepare next set' : 'Submit translation'))),
              if (!widget.preview) const Text('Only submitted progress is saved. Answers stay out of your history. Feedback appears at the end for this sitting.'),
            ],
          ]),
        )),
    ),
  );
}
