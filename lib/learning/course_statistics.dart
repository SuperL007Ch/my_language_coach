import 'package:material_ui/material_ui.dart';

import 'course.dart';
import 'topic_names.dart';
import 'level_panel.dart';
import 'history_detail.dart';
import 'learning_store.dart';
import 'practice_page.dart';

class CourseStatistics extends StatefulWidget {
  const CourseStatistics(this.store, {super.key, this.request});
  final PracticeRequest? request;
  final LearningStore store;
  @override
  State<CourseStatistics> createState() => CourseStatisticsState();
}

class CourseStatisticsState extends State<CourseStatistics> {
  Course course = Course.englishGerman;
  String range = 'All time';
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: widget.store,
    builder: (context, _) {
      final s = widget.store;
      if (!s.ready || s.account == null) {
        return const Center(
          child: Text(
            'History unavailable. Check your account and local backend on Write.',
          ),
        );
      }
      final now = DateTime.now();
      final days = switch (range) {
        'Last 7 days' => 7,
        'Last 90 days' => 90,
        _ => 30,
      };
      final since = range == 'All time'
          ? null
          : DateTime(
              now.year,
              now.month,
              now.day,
            ).subtract(Duration(days: days - 1));
      bool inRange(Map<String, dynamic> row) {
        final parsed = DateTime.tryParse(row['date']?.toString() ?? '');
        if (parsed == null) return false;
        final local = parsed.toLocal();
        return since == null || !local.isBefore(since);
      }

      final corrections = s.corrections
          .where(course.includes)
          .where(inRange)
          .map(displayRecord)
          .toList();
      final attempts = s.attempts
          .where(course.includes)
          .where(inRange)
          .map(displayRecord)
          .toList();
      final showWriting = course.original || s.corrections.any(course.includes);
      final words = corrections.fold<int>(
        0,
        (a, e) => a + (e['words'] as int? ?? 0),
      );
      final mistakes = corrections.fold<int>(
        0,
        (a, e) => a + (e['mistakes'] as int? ?? 0),
      );
      final right = attempts.where((e) => e['correct'] == true).length;
      final tracked = attempts
          .map((a) => a['practiceWords'])
          .whereType<int>()
          .toList();
      final analysed = attempts.where(hasVocabulary).length;
      final counts = <String, int>{};
      for (final row in corrections) {
        for (final topic
            in (row['topics'] as List? ?? const []).whereType<Map>()) {
          final key = topic['category'].toString();
          counts[key] = (counts[key] ?? 0) + 1;
        }
      }
      final categories = {
        ...counts.keys,
        ...attempts.map((a) => a['category'].toString()),
      };
      final ratio = words == 0 ? 0.0 : mistakes * 100 / words;
      void open(String title, {String? category}) {
        final revision = s.revision;
        final direction = course;
        final period = range;
        final request =
            widget.request ??
            (_, _) async => throw StateError('Practice unavailable');
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => HistoryDetail(
              store: s,
              revision: revision,
              course: direction,
              period: period,
              title: title,
              category: category,
              attempts: attempts,
              corrections: corrections,
              request: request,
            ),
          ),
        );
      }

      Widget metric(String label, String value) =>
          _metric(label, value, () => open(label));
      return Scaffold(
        appBar: AppBar(
          title: const Text('Learning statistics'),
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(14),
          child: Center(child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1050),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            CoursePicker(course, (value) => setState(() => course = value)),
            const SizedBox(height: 12),
            LevelPanel(s, course, widget.request, key: ValueKey((s.revision, course))),
            const SizedBox(height: 20),
            Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text('Activity', style: Theme.of(context).textTheme.headlineSmall),
            DropdownButton<String>(
              value: range,
              items: [
                'Last 7 days',
                'Last 30 days',
                'Last 90 days',
                'All time',
              ].map((x) => DropdownMenuItem(value: x, child: Text(x))).toList(),
              onChanged: (v) => setState(() => range = v!),
            ),
              ],
            ),
            if (corrections.isEmpty && attempts.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'No recorded activity for this direction and period.',
                  ),
                ),
              ),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                if (showWriting)
                  metric('Texts reviewed', '${corrections.length}'),
                if (showWriting) metric('Words in Write', '$words'),
                metric(
                  'Words in Practice',
                  tracked.isEmpty && attempts.isNotEmpty
                      ? '—'
                      : '${tracked.fold<int>(0, (a, b) => a + b)}',
                ),
                if (showWriting) metric('Grammar mistakes', '$mistakes'),
                if (showWriting)
                  metric('Mistakes per 100 words', ratio.toStringAsFixed(1)),
                metric('Exercises completed', '${attempts.length}'),
                metric('Correct answers', '$right / ${attempts.length}'),
                metric('Learning topics', '${categories.length}'),
                metric(
                  'Used a hint',
                  '${attempts.where((e) => e['assisted'] == true).length}',
                ),
              ],
            ),
            Card(
              child: ExpansionTile(
                title: const Text('Practice vocabulary'),
                subtitle: Text(
                  analysed == 0
                      ? 'No base words recorded · 0 of ${attempts.length} scored answers analysed'
                      : '${vocabularyCount(attempts)} unique base words (estimate) · $analysed of ${attempts.length} scored answers analysed',
                ),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                children: [
                  Text(
                    'Practice word totals cover ${tracked.length} of ${attempts.length} scored answers, including incorrect answers. Repeated words count each time. Unscored retries are excluded.',
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Vocabulary counts correctly used words in every scored answer, even if the sentence has mistakes. Inflected forms count once within the selected direction. Missing data from earlier answers cannot be reconstructed.',
                  ),
                ],
              ),
            ),
            if (categories.isNotEmpty)
              Card(child: ExpansionTile(
                title: Text('Grammar topics · ${categories.length}'),
                subtitle: const Text('Open a topic to review or repeat exercises.'),
                children: [
                  for (final category in categories.toList()..sort())
                    ListTile(
                      title: Text(category),
                      onTap: () => open(category, category: category),
                      subtitle: Text([
                        if (showWriting) 'Write mistakes · ${counts[category] ?? 0}',
                        'Practice attempts · ${attempts.where((a) => a["category"] == category).length}',
                      ].join('   /   ')),
                      trailing: const Icon(Icons.chevron_right),
                    ),
                ],
              )),
            ]),
          )),
        ),
      );
    },
  );
  Widget _metric(String label, String value, VoidCallback onTap) => SizedBox(
    width: 235,
    child: Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      value,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    Text(label, style: Theme.of(context).textTheme.bodyLarge),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right,
                color: Theme.of(context).colorScheme.primary,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
