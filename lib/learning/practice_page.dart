import 'package:material_ui/material_ui.dart';

import '../correction/correction_model.dart';
import 'course.dart';
import 'course_levels.dart';
import 'discussion.dart';
import 'learning_store.dart';
import 'subjects.dart';
import 'proficiency.dart';

typedef Json = Map<String, dynamic>;
typedef PracticeRequest = Future<Json> Function(String action, Json body);

int practiceWords(String text) =>
    RegExp(r"\p{L}+(?:[-’']\p{L}+)*", unicode: true).allMatches(text).length;

bool hasVocabulary(Json attempt) =>
    attempt['correct'] is bool && attempt['lemmaIds'] is List;

int vocabularyCount(Iterable<Map<String, dynamic>> attempts) {
  final ids = <String>{};
  for (final attempt in attempts) {
    final words = attempt['lemmaIds'];
    if (attempt['correct'] is bool && words is List) {
      ids.addAll(words.whereType<String>().where((id) => id.isNotEmpty));
    }
  }
  return ids.length;
}

const labels = {
  'correct': 'Correct',
  'style': 'Correct · optional improvement',
  'partial': 'Partly correct',
  'incorrect': 'Needs correction',
  'objective': 'Grammatical · task incomplete',
  'defective': 'Flawed exercise · unscored',
  'uncertain': 'Unable to judge · unscored',
};
bool? score(String? verdict) => switch (verdict) {
  'correct' || 'style' => true,
  'partial' || 'incorrect' || 'objective' => false,
  _ => null,
};

Json readItem(dynamic value) {
  if (value is! Json ||
      value['type'] != 'Translation' ||
      [
        'id',
        'question',
        'instructions',
        'category',
        'type',
        'learningObjective',
        'referenceAnswer',
        'explanation',
        'hint',
      ].any(
        (k) => value[k] is! String || (value[k] as String).trim().isEmpty,
      ) ||
      value['evaluationCriteria'] is! List ||
      (value['evaluationCriteria'] as List).isEmpty) {
    throw const FormatException();
  }
  return value;
}

class PracticePage extends StatelessWidget {
  const PracticePage({required this.store, required this.request, super.key});
  final LearningStore store;
  final PracticeRequest request;
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: store,
    builder: (context, _) => Scaffold(
      appBar: AppBar(title: const Text('Personal practice')),
      body: !store.ready || store.account == null
          ? const Center(
              child: Text('Connect ChatGPT on the Write screen to practise.'),
            )
          : IndexedStack(
              key: ValueKey(store.revision),
              index: store.practiceCourse.index,
              children: [
                for (final course in Course.values)
                  _Session(course: course, store: store, request: request),
              ],
            ),
    ),
  );
}

class _Session extends StatefulWidget {
  const _Session({
    required this.course,
    required this.store,
    required this.request,
  });
  final Course course;
  final LearningStore store;
  final PracticeRequest request;
  @override
  State<_Session> createState() => _SessionState();
}

class _SessionState extends State<_Session> {
  final answer = TextEditingController();
  final scroll = ScrollController();
  LearningStore get store => widget.store;
  late final int version;
  bool get current => mounted && version == store.revision;
  Json? get session {
    final saved = store.data[course.sessionKey] as Json?;
    return saved?['format'] == '${course.id}-v1' ? saved : null;
  }

  int get index => session?['index'] ?? 0;
  List get items => session?['items'] ?? [];
  Json get item => items[index] as Json;
  Course get course => widget.course;
  Iterable<Json> get courseAttempts => store.attempts.where(course.includes);
  List<Json> get topicsForCourse => store.writingTopics(course);
  String get level => courseLevel(store, course);
  bool get beginner => !course.original && level == 'A1';
  bool get hasCards => session?['cards'] is List;
  int get cardIndex => session?['study'] ?? -1;

  Future<void> study(int position) => run('Saving…', () async {
    await saveSession({...session!, 'study': position});
    if (current && scroll.hasClients) scroll.jumpTo(0);
  });

  Widget studyCard(BuildContext context) {
    final cards = session!['cards'] as List;
    final card = cards[cardIndex];
    final lastCard = cardIndex == cards.length - 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'A1 · Wort ${cardIndex + 1} von ${cards.length}',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Text(course.source),
                SelectableText(
                  card['source'],
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const Divider(height: 36),
                Text(course.target),
                SelectableText(
                  card['target'],
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'Lies beide Wörter laut. Danach übersetzt du die drei Wörter und zwei kurze Sätze.',
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: free ? () => study(lastCard ? -1 : cardIndex + 1) : null,
          child: Text(
            lastCard
                ? (session!['review'] == true
                      ? 'Zurück zur Übung'
                      : 'Jetzt üben')
                : 'Nächstes Wort',
          ),
        ),
        if (cardIndex > 0)
          TextButton(
            onPressed: free ? () => study(cardIndex - 1) : null,
            child: const Text('Vorheriges Wort'),
          ),
        if (session!['review'] == true && !lastCard)
          TextButton(
            onPressed: free ? () => study(-1) : null,
            child: const Text('Zurück zur Übung'),
          ),
      ],
    );
  }

  Future<void> saveSession(
    Json? session, {
    Json? attempt,
    bool replace = false,
  }) => store.savePractice(
    session,
    attempt: attempt,
    replace: replace,
    course: course,
  );
  Json courseItem(dynamic value) {
    final parsed = readItem(value);
    if (!course.includes(parsed)) throw const FormatException();
    return parsed;
  }

  final discussions = <String, List<Json>>{};
  bool discussing = false;
  Json? feedback;
  String? detail, busy, error;
  VoidCallback? retry;
  bool hinted = false, revealed = false, second = false;
  // Keep private drafts and feedback only for the lifetime of this account view.
  final drafts = <String, Json>{};
  Json? finished;
  bool get free => busy == null;
  @override
  void initState() {
    super.initState();
    version = store.revision;
    if (session != null) restore();
  }

  @override
  void dispose() {
    scroll.dispose();
    answer.dispose();
    super.dispose();
  }

  void clear() {
    answer.clear();
    feedback = null;
    detail = null;
    error = null;
    retry = null;
    hinted = false;
    revealed = false;
    second = false;
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  Future<Json> send(String action, Json data) => widget.request(action, {
    'account': store.account,
    ...data,
    'course': course.id,
  });
  Future<void> run(String label, Future<void> Function() work) async {
    if (!free || !current) return;
    setState(() {
      busy = label;
      error = null;
      retry = null;
    });
    try {
      await work();
    } catch (e) {
      if (current) {
        error = e is CorrectionException
            ? e.message
            : e is FormatException
            ? 'Invalid practice response. Please retry.'
            : 'Could not complete the action. Check the connection and browser storage.';
        retry = () => run(label, work);
      }
    } finally {
      if (current) setState(() => busy = null);
    }
  }

  Future<void> help({bool solution = false}) => run('Saving…', () async {
    final hints = <String>{...?session!['hints']?.cast<String>(), item['id']};
    await saveSession({...session!, 'hints': hints.toList(), if (solution) 'done': true});
    if (current) {
      hinted = true;
      revealed = solution;
    }
  });

  Future<void> start() => run(
    'Preparing your personalised exercises…',
    () async {
      final report = ProgressReport(store, course);
      final requestedLevel = level;
      final withCards = beginner;
      final topics = topicsForCourse
          .map((e) => e['category'].toString().trim())
          .where((e) => e.isNotEmpty)
          .toSet()
          .toList();
      final request = subjectRequest(store);
      request['rotation'] = store.data['preferences'][course.rotationKey] ?? 0;
      final result = await send('generate', {
        'level': level,
        'topics': topics,
        'stretch': report.stretch,
        if (report.adaptive && report.focus != null) 'focus': report.focus,
        ...request,
      });
      if (!current) return;
      final list = result['exercises'];
      if (list is! List || list.length != 5) throw const FormatException();
      final batch = list.map(courseItem).toList();
      if (batch.map((e) => e['id']).toSet().length != 5) {
        throw const FormatException();
      }
      if (withCards &&
          (batch.take(3).any((x) => x['stage'] != 'word') ||
              batch.skip(3).any((x) => x['stage'] != 'sentence'))) {
        throw const FormatException();
      }
      final prefs = store.data['preferences'] as Json;
      final rotation = request['rotation'] as int;
      prefs[course.rotationKey] = rotation + 1;
      try {
        await saveSession({
          'format': '${course.id}-v1',
          'level': requestedLevel,
          if (withCards) ...{
            'cards': [
              for (final word in batch.take(3))
                {'source': word['question'], 'target': word['referenceAnswer']},
            ],
            'study': 0,
          },
          'items': batch,
          'index': 0,
        });
      } catch (_) {
        prefs[course.rotationKey] = rotation;
        rethrow;
      }
      if (current) {
        finished = null;
        drafts.clear();
        clear();
      }
    },
  );

  Future<void> mark([String mode = 'grade', String reason = '']) async {
    if (answer.text.trim().isEmpty) return;
    final text = answer.text.trim();
    final id = item['id'];
    await run(
      mode == 'grade' ? 'Checking your answer…' : 'Reviewing your answer…',
      () async {
        final result = await send('evaluate', {
          'exercise': item,
          'level': item['taskLevel'] ?? session?['level'],
          'answer': text,
          'mode': mode,
          'reason': reason,
        });
        if (!current || item['id'] != id) return;
        final verdict = result['verdict'];
        if (!labels.containsKey(verdict) ||
            result['explanation'] is! String ||
            result['suggestion'] is! String) {
          throw const FormatException();
        }
        if (mode == 'explain') {
          detail = "${result['explanation']}\n${result['suggestion']}";
          return;
        }
        final correct = score(verdict);
        if (!second && (correct != null || verdict == 'defective')) {
          await saveSession(
            {...session!, 'done': true},
            attempt: {
              'id': id,
              'exerciseId': id,
              'category': item['category'],
              'correct': correct,
              'verdict': verdict,
              'assisted': hinted,
              'taskLevel': item['taskLevel'] ?? session?['level'],
              'independent': !hinted && !revealed && item['similar'] != true,
              if (validRatings(result['skills'])) 'skills': result['skills'],
              'practiceWords': practiceWords(text),
              if (correct != null && result['lemmaIds'] is List)
                'lemmaIds': result['lemmaIds'],
              'date': DateTime.now().toIso8601String(),
            },
            replace: mode == 'challenge',
          );
        }
        if (!current) return;
        if (mode == 'challenge' && verdict == 'uncertain') {
          detail = 'Review inconclusive. The original result is unchanged.';
          return;
        }
        feedback = result;
        detail = !second && correct != null && item['stage'] != 'word' &&
                !validRatings(result['skills'])
            ? 'Graded, but skill ratings were unavailable. This answer does not affect readiness.'
            : null;
      },
    );
  }

  bool get missingVocabulary =>
      !second &&
      score(feedback?['verdict']) != null &&
      courseAttempts.any(
        (row) => row['id'] == item['id'] && !hasVocabulary(row),
      );

  Future<void> analyseWords() => run('Checking vocabulary…', () async {
    final id = item['id'];
    final result = await send('evaluate', {
      'mode': 'vocabulary',
      'exercise': item,
      'answer': answer.text.trim(),
    });
    if (!current || item['id'] != id) return;
    final row = courseAttempts.where((e) => e['id'] == id).firstOrNull;
    if (row == null || row['correct'] is! bool) return;
    final updated = {...row, 'lemmaIds': result['lemmaIds']};
    if (!hasVocabulary(updated)) {
      throw CorrectionException(
        'No base words identified. Your score is unchanged.',
      );
    }
    await saveSession(session, attempt: updated, replace: true);
  });

  Future<void> challenge() async {
    String reason = '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Recheck my answer'),
        content: TextField(
          maxLength: 500,
          maxLines: 3,
          onChanged: (v) => reason = v,
          decoration: const InputDecoration(
            hintText: 'Why might it be valid? (optional)',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Recheck'),
          ),
        ],
      ),
    );
    if (ok == true && current) await mark('challenge', reason.trim());
  }

  Future<void> similar() => run('Preparing a related exercise…', () async {
    final fresh = courseItem(
      await send('similar', {
        'exercise': item,
        'level': item['taskLevel'] ?? session?['level'] ?? level,
        ...subjectRequest(store, current: item['subject'] as String?),
      }),
    );
    if (!current) return;
    fresh['similar'] = true;
    fresh['taskLevel'] = item['taskLevel'] ?? session?['level'];
    final list = [...items]..insert(index + 1, fresh);
    await move(index + 1, list);
  });

  Future<void> move(int target, List list) async {
    final id = item['id'] as String;
    drafts[id] = {
      'text': answer.text,
      'feedback': feedback,
      'detail': detail,
      'hinted': hinted,
      'revealed': revealed,
      'second': second,
    };
    final locked = <String>{
      ...?session!['locked']?.cast<String>(),
      if (session!['done'] == true || revealed || second) id,
    };
    final hints = <String>{
      ...?session!['hints']?.cast<String>(),
      if (hinted) id,
    };
    final finish = target == list.length;
    final position = finish ? index : target;
    final nextId = list[position]['id'];
    final state = <String, dynamic>{
      ...session!,
      'items': list,
      'index': position,
      'locked': locked.toList(),
      'hints': hints.toList(),
      'done':
          locked.contains(nextId) ||
          courseAttempts.any((a) => a['id'] == nextId),
    };
    await saveSession(finish ? null : state);
    if (!current) return;
    if (finish) {
      finished = state;
      clear();
    } else {
      restore();
    }
  }

  void restore() {
    clear();
    final draft = drafts[item['id']];
    answer.text = draft?['text'] ?? '';
    feedback = draft?['feedback'];
    detail = draft?['detail'];
    hinted =
        draft?['hinted'] ??
        (session!['hints'] as List?)?.contains(item['id']) ??
        false;
    revealed = draft?['revealed'] ?? false;
    second = draft?['second'] ?? false;
  }

  Future<void> reopen() => run('Opening…', () async {
    await saveSession(finished!);
    if (current) {
      finished = null;
      restore();
    }
  });

  Future<void> next() => run('Saving…', () async {
    final finish = index + 1 == items.length;
    final ids = items.map((e) => e['id']).toSet();
    final attempts = courseAttempts
        .where((e) => ids.contains(e['id']))
        .toList();
    await move(index + 1, items);
    if (!current) return;
    if (finish && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Session complete. ${attempts.where((e) => e["correct"] == true).length} correct out of ${attempts.length} scored.',
          ),
        ),
      );
    }
  });

  @override
  Widget build(BuildContext context) {
    if (discussing && session != null) {
      return ExerciseDiscussion(
        exercise: item,
        answer: answer.text.trim(),
        feedback: feedback,
        turns: discussions.putIfAbsent(item['id'], () => <Json>[]),
        ask: (body) => send('evaluate', body),
        close: () => setState(() => discussing = false),
      );
    }
    final theme = Theme.of(context);
    final gap = const SizedBox(height: 16);
    final show =
        feedback != null || revealed || (!second && session?['done'] == true);
    final last = index + 1 == items.length;
    final report = session == null && course == store.practiceCourse
        ? ProgressReport(store, course) : null;
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: SingleChildScrollView(
          controller: scroll,
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CoursePicker(course, free ? store.selectCourse : null),
              gap,
              if (session != null &&
                  (session!['level'] != level &&
                      (session!['level'] != null || beginner))) ...[
                Text(
                  'Level changed to $level. Finish this set or replace it. Scored answers are saved.',
                ),
                OutlinedButton(
                  onPressed: free ? start : null,
                  child: Text('Start new $level set'),
                ),
                gap,
              ],
              if (session == null) ...[
                Text(
                  beginner
                      ? 'A1 · Drei Wörter und zwei kurze Sätze'
                      : 'Five translations · $level',
                  style: theme.textTheme.headlineSmall,
                ),
                gap,
                LevelField(store, course, enabled: free),
                if (report != null && (report.ready || report.passed || report.active != null))
                  Text(report.passed
                      ? 'Ready for ${report.next} practice. Open Statistics to move up.'
                      : 'Your ${report.next} assessment is available in Statistics.',
                      style: theme.textTheme.titleMedium)
                else if (store.data['preferences']['adaptive:${course.id}'] != false)
                  const Text('Difficulty adapts to your recent results. See Statistics for level recommendations.'),
                gap,
                SubjectPicker(store, enabled: free),
                gap,
                Text(
                  topicsForCourse.isEmpty
                      ? 'Translate into ${course.target}. Feedback in ${course.original ? 'English' : 'German'}.'
                      : 'Based on ${topicsForCourse.length} grammar topics from your corrections.',
                ),
                gap,
                Wrap(
                  spacing: 6,
                  children: [
                    for (final t in topicsForCourse.take(8))
                      Chip(label: Text(t['category'].toString())),
                  ],
                ),
                gap,
                const Text(
                  'Starting a session and checking answers use your connected ChatGPT plan. Use fictional details in your answers.',
                ),
                gap,
                if (finished != null)
                  OutlinedButton(
                    onPressed: free ? reopen : null,
                    child: const Text('Reopen last exercise'),
                  ),
                FilledButton.icon(
                  onPressed: free ? start : null,
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('Start daily practice'),
                ),
              ] else if (hasCards && cardIndex >= 0) ...[
                studyCard(context),
              ] else ...[
                if (hasCards)
                  TextButton.icon(
                    onPressed: free
                        ? () => run('Saving…', () async {
                            await saveSession({
                              ...session!,
                              'study': 0,
                              'review': true,
                              if (!show) 'hints': [
                                ...?(session!['hints'] as List?),
                                item['id'],
                              ],
                            });
                            if (current && !show) hinted = true;
                          })
                        : null,
                    icon: const Icon(Icons.style_outlined),
                    label: const Text('Wörter wiederholen'),
                  ),
                LinearProgressIndicator(
                  value: (index + (show ? 1 : 0)) / items.length,
                ),
                gap,
                if (index > 0)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: free
                          ? () => run('Saving…', () => move(index - 1, items))
                          : null,
                      icon: const Icon(Icons.arrow_back),
                      label: const Text('Previous exercise'),
                    ),
                  ),
                if (item['taskLevel'] != null && item['taskLevel'] != session?['level'])
                  Text('Stretch exercise · ${item["taskLevel"]}'),
                if (item['subject'] case final String subject)
                  Text(
                    subject,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: theme.colorScheme.primary,
                    ),
                  ),
                Text(
                  'Exercise ${index + 1} of ${items.length}  ·  ${item["category"]}',
                  style: theme.textTheme.labelLarge,
                ),
                gap,
                Text(
                  item['learningObjective'],
                  style: theme.textTheme.titleMedium,
                ),
                Text(item['instructions']),
                gap,
                SelectableText(
                  item['question'],
                  style: theme.textTheme.titleLarge,
                ),
                gap,
                if (hinted) ...[Text('Hint · ${item["hint"]}'), gap],
                if (!show || answer.text.isNotEmpty)
                  TextField(
                    controller: answer,
                    readOnly: !free || show,
                    minLines: item['stage'] == 'word' ? 1 : 2,
                    maxLines: 6,
                    maxLength: 2000,
                    onChanged: (_) => setState(() {
                      error = null;
                      retry = null;
                    }),
                    decoration: InputDecoration(
                      labelText: item['stage'] == 'word'
                          ? 'Your ${course.target} word'
                          : 'Your ${course.target} translation',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                if (!show)
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      FilledButton(
                        onPressed: free && answer.text.trim().isNotEmpty
                            ? () => mark()
                            : null,
                        child: const Text('Check answer'),
                      ),
                      OutlinedButton(
                        onPressed: free
                            ? () => help()
                            : null,
                        child: const Text('Hint'),
                      ),
                      TextButton(
                        onPressed: free
                            ? () => help(solution: true)
                            : null,
                        child: const Text('Show solution'),
                      ),
                      TextButton(
                        onPressed: free ? next : null,
                        child: Text(last ? 'Skip and finish' : 'Skip'),
                      ),
                    ],
                  ),
                if (show) ...[
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (feedback != null) ...[
                            Text(
                              labels[feedback!['verdict']]!,
                              style: theme.textTheme.titleLarge,
                            ),
                            gap,
                            Text(feedback!['explanation']),
                            gap,
                            SelectableText(feedback!['suggestion']),
                            if (missingVocabulary) ...[
                              const Text(
                                'Answer saved. Word analysis was unavailable. Retrying uses your ChatGPT plan.',
                              ),
                              TextButton(
                                onPressed: free ? analyseWords : null,
                                child: const Text('Retry vocabulary'),
                              ),
                            ],
                            gap,
                          ],
                          if (feedback?['verdict'] != 'defective') ...[
                            Text(
                              'One possible solution',
                              style: theme.textTheme.labelLarge,
                            ),
                            SelectableText(item['referenceAnswer']),
                            gap,
                            Text(item['explanation']),
                          ],
                          if (detail != null) ...[gap, Text(detail!)],
                          gap,
                          OutlinedButton.icon(
                            onPressed: free
                                ? () => setState(() => discussing = true)
                                : null,
                            icon: const Icon(Icons.chat_bubble_outline),
                            label: const Text('Discuss this exercise'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  gap,
                  Row(
                    children: [
                      Expanded(
                        flex: 5,
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 10,
                            ),
                          ),
                          onPressed: free ? next : null,
                          child: Text(
                            last ? 'Finish' : 'Next exercise',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 6,
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 10,
                            ),
                          ),
                          onPressed: free
                              ? () => setState(() {
                                  clear();
                                  second = true;
                                  hinted = true;
                                })
                              : null,
                          child: const Text(
                            'Try again · unscored',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 5,
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 10,
                            ),
                          ),
                          onPressed: free ? similar : null,
                          child: const Text(
                            'Similar exercise',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (feedback != null) ...[
                        OutlinedButton(
                          onPressed: free ? () => mark('explain') : null,
                          child: const Text('Explain in more detail'),
                        ),
                        if (!second)
                          OutlinedButton(
                            onPressed: free ? challenge : null,
                            child: const Text('Challenge feedback'),
                          ),
                      ],
                    ],
                  ),
                ],
              ],
              if (busy != null) ...[
                gap,
                const LinearProgressIndicator(),
                Text(busy!),
              ],
              if (error != null) ...[
                gap,
                Text(error!, style: TextStyle(color: theme.colorScheme.error)),
                TextButton(onPressed: retry, child: const Text('Retry')),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
