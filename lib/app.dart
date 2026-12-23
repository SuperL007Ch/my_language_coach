import 'package:material_ui/material_ui.dart';

import 'features/coach/coach_page.dart';
import 'learning/learning_store.dart';
import 'learning/exercise_generator.dart';
import 'correction/local_coach_service.dart';

class GermanCoachApp extends StatelessWidget {
  const GermanCoachApp({super.key});
  static final navigation = ValueNotifier<int>(0);
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'German Learning Coach',
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff176b62)),
      useMaterial3: true,
    ),
    home: const _Shell(),
  );
}

class _Shell extends StatefulWidget {
  const _Shell();
  @override
  State<_Shell> createState() => _ShellState();
}

class _ShellState extends State<_Shell> {
  int index = 0;
  final pages = const [
    CoachPage(),
    _PracticePage(),
    _StatsPage(),
    _SettingsPage(),
  ];
  static const labels = ['Write', 'Practice', 'Statistics', 'Settings'];
  static const icons = [
    Icons.edit_note,
    Icons.school_outlined,
    Icons.insights,
    Icons.settings_outlined,
  ];
  @override
  Widget build(BuildContext context) {
    final mobile = MediaQuery.sizeOf(context).width < 700;
    return ValueListenableBuilder<int>(
      valueListenable: GermanCoachApp.navigation,
      builder: (context, index, _) => Scaffold(
        body: Row(
          children: [
            if (!mobile)
              NavigationRail(
                selectedIndex: index,
                onDestinationSelected: (v) =>
                    GermanCoachApp.navigation.value = v,
                labelType: NavigationRailLabelType.all,
                destinations: List.generate(
                  4,
                  (i) => NavigationRailDestination(
                    icon: Icon(icons[i]),
                    label: Text(labels[i]),
                  ),
                ),
              ),
            Expanded(
              child: IndexedStack(index: index, children: pages),
            ),
          ],
        ),
        bottomNavigationBar: mobile
            ? NavigationBar(
                selectedIndex: index,
                onDestinationSelected: (v) =>
                    GermanCoachApp.navigation.value = v,
                destinations: List.generate(
                  4,
                  (i) => NavigationDestination(
                    icon: Icon(icons[i]),
                    label: labels[i],
                  ),
                ),
              )
            : null,
      ),
    );
  }
}

class _PracticePage extends StatefulWidget {
  const _PracticePage();
  @override
  State<_PracticePage> createState() => _PracticePageState();
}

class _PracticePageState extends State<_PracticePage> {
  final store = LearningStore.shared;
  final answer = TextEditingController();
  int at = 0, correct = 0;
  bool active = false, checked = false, saving = false;
  List<PracticeExercise> exercises = [];
  @override
  void dispose() {
    answer.dispose();
    super.dispose();
  }

  void start() {
    exercises = ExerciseGenerator.fromTopics(store.topics);
    if (exercises.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Complete a correction with a supported grammar topic to create a personal exercise.',
          ),
        ),
      );
      return;
    }
    final length = (store.data['preferences']?['sessionLength'] as int?) ?? 5;
    exercises = exercises.take(length).toList();
    at = correct = 0;
    active = true;
    checked = false;
    answer.clear();
    setState(() {});
  }

  Future<void> check() async {
    if (checked || saving || answer.text.trim().isEmpty) return;
    saving = true;
    final exercise = exercises[at];
    final submitted = answer.text.trim();
    final ok = exercise.accepts(submitted);
    await store.addAttempt(exercise.id, ok, exercise.category);
    if (!mounted) return;
    if (ok) correct++;
    saving = false;
    checked = true;
    setState(() {});
  }

  void next() {
    if (at + 1 == exercises.length) {
      active = false;
      setState(() {});
      showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Session complete'),
          content: Text('$correct of ${exercises.length} correct.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('Done'),
            ),
          ],
        ),
      );
    } else {
      at++;
      checked = false;
      answer.clear();
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: store,
    builder: (context, _) => Scaffold(
      appBar: AppBar(title: const Text('Personal practice')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: !active
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.school_outlined, size: 52),
                      const SizedBox(height: 12),
                      Text(
                        '${store.topics.length} learning topics',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Exercises use validated sentence templates for grammar topics found in your corrections.',
                      ),
                      const SizedBox(height: 18),
                      FilledButton.icon(
                        onPressed: start,
                        icon: const Icon(Icons.play_arrow),
                        label: const Text('Start daily practice'),
                      ),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      LinearProgressIndicator(
                        value: (at + (checked ? 1 : 0)) / exercises.length,
                      ),
                      const SizedBox(height: 18),
                      Text('Exercise ${at + 1} of ${exercises.length}'),
                      const SizedBox(height: 18),
                      Text(
                        exercises[at].question,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: answer,
                        enabled: !checked,
                        minLines: 2,
                        maxLines: 4,
                        decoration: const InputDecoration(
                          labelText: 'Your answer',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      if (checked)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                exercises[at].accepts(answer.text)
                                    ? 'Correct.'
                                    : 'Incorrect.',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text('Your answer: ${answer.text}'),
                              Text('Correct answer: ${exercises[at].answer}'),
                              Text(
                                'Complete sentence: ${exercises[at].completeSentence}',
                              ),
                              Text(exercises[at].explanation),
                            ],
                          ),
                        ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 8,
                        children: [
                          if (!checked) ...[
                            FilledButton(
                              onPressed: saving ? null : check,
                              child: Text(saving ? 'Saving…' : 'Check answer'),
                            ),
                            OutlinedButton(
                              onPressed: () => showDialog<void>(
                                context: context,
                                builder: (c) => AlertDialog(
                                  title: const Text('Hint'),
                                  content: Text(exercises[at].hint),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.pop(c),
                                      child: const Text('Close'),
                                    ),
                                  ],
                                ),
                              ),
                              child: const Text('Hint'),
                            ),
                            TextButton(
                              onPressed: next,
                              child: const Text('Skip'),
                            ),
                          ] else
                            FilledButton(
                              onPressed: next,
                              child: Text(
                                at + 1 == exercises.length
                                    ? 'Finish'
                                    : 'Next exercise',
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
          ),
        ),
      ),
    ),
  );
}

class _StatsPage extends StatefulWidget {
  const _StatsPage();
  @override
  State<_StatsPage> createState() => _StatsPageState();
}

class _StatsPageState extends State<_StatsPage> {
  String range = 'Last 30 days';
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: LearningStore.shared,
    builder: (context, _) {
      final s = LearningStore.shared;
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

      final corrections = s.corrections.where(inRange).toList();
      final attempts = s.attempts.where(inRange).toList();
      final words = corrections.fold<int>(
        0,
        (a, e) => a + (e['words'] as int? ?? 0),
      );
      final mistakes = corrections.fold<int>(
        0,
        (a, e) => a + (e['mistakes'] as int? ?? 0),
      );
      final right = attempts.where((e) => e['correct'] == true).length;
      final ratio = words == 0 ? 0.0 : mistakes * 100 / words;
      return Scaffold(
        appBar: AppBar(
          title: const Text('Learning statistics'),
          actions: [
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
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (corrections.isEmpty && attempts.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'Your learning dashboard will fill in after your first correction and practice attempt.',
                  ),
                ),
              ),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _metric('Texts reviewed', '${corrections.length}'),
                _metric('German words', '$words'),
                _metric('Grammar mistakes', '$mistakes'),
                _metric('Mistakes per 100 words', ratio.toStringAsFixed(1)),
                _metric('Exercises completed', '${attempts.length}'),
                _metric('Correct answers', '$right / ${attempts.length}'),
                _metric('Learning topics', '${s.topics.length}'),
                _metric('Due for review', '0'),
              ],
            ),
            const SizedBox(height: 20),
            Text(
              'Grammar categories',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            ...s.topics.map(
              (e) => ListTile(
                title: Text(e['category'].toString()),
                subtitle: Text('${e['count']} observed mistake(s)'),
                trailing: Text(
                  'Attempts: ${attempts.where((a) => a['category'] == e['category']).length}',
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
  Widget _metric(String label, String value) => SizedBox(
    width: 210,
    child: Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(value, style: Theme.of(context).textTheme.headlineSmall),
            Text(label),
          ],
        ),
      ),
    ),
  );
}

class _SettingsPage extends StatefulWidget {
  const _SettingsPage();
  @override
  State<_SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<_SettingsPage> {
  final service = LocalChatGptService();
  List<Map<String, String>> models = [];
  String? selected;
  bool loaded = false;
  @override
  void initState() {
    super.initState();
    service
        .models()
        .then((v) {
          if (mounted) {
            setState(() {
              models = v;
              selected = service.selectedModel;
              loaded = true;
            });
          }
        })
        .catchError((_) {
          if (mounted) setState(() => loaded = true);
        });
  }

  @override
  Widget build(BuildContext context) {
    final store = LearningStore.shared;
    final prefs = store.data['preferences'] as Map<String, dynamic>? ?? {};
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'ChatGPT account',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const ListTile(
            leading: Icon(Icons.lock_outline),
            title: Text('Connected through official ChatGPT sign-in'),
            subtitle: Text(
              'Your authorised ChatGPT plan is used. No API billing fallback.',
            ),
          ),
          Text(
            'Authorised model',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          if (!loaded) const LinearProgressIndicator(),
          if (models.isEmpty && loaded)
            const Text('Sign in to load models available to your account.'),
          if (models.isNotEmpty)
            DropdownButtonFormField<String>(
              initialValue: selected,
              decoration: const InputDecoration(labelText: 'Correction model'),
              items: models
                  .map(
                    (m) => DropdownMenuItem(
                      value: m['slug'],
                      child: Text(m['displayName']!),
                    ),
                  )
                  .toList(),
              onChanged: (v) async {
                if (v != null) {
                  await service.setModel(v);
                  setState(() => selected = v);
                }
              },
            ),
          const SizedBox(height: 18),
          DropdownButtonFormField<String>(
            initialValue: (prefs['level'] as String?) ?? 'B2',
            decoration: const InputDecoration(labelText: 'German proficiency'),
            items: [
              'A1',
              'A2',
              'B1',
              'B2',
              'C1',
              'C2',
            ].map((x) => DropdownMenuItem(value: x, child: Text(x))).toList(),
            onChanged: (v) async {
              prefs['level'] = v;
              store.data['preferences'] = prefs;
              await store.save();
              setState(() {});
            },
          ),
          ListTile(
            title: const Text('German variant'),
            subtitle: Text(
              (prefs['variant'] ?? 'Swiss Standard German').toString(),
            ),
          ),
          ListTile(
            title: const Text('Daily exercise target'),
            subtitle: Text('${prefs['dailyTarget'] ?? 5} exercises'),
            trailing: IconButton(
              icon: const Icon(Icons.add),
              onPressed: () async {
                prefs['dailyTarget'] = (prefs['dailyTarget'] as int? ?? 5) + 1;
                store.data['preferences'] = prefs;
                await store.save();
                setState(() {});
              },
            ),
          ),
          const ListTile(
            title: Text('Privacy'),
            subtitle: Text(
              'Original correspondence is not stored. Anonymous learning topics are stored locally in this browser under your account.',
            ),
          ),
          ListTile(
            title: const Text('Delete learning history'),
            trailing: const Icon(Icons.delete_outline),
            onTap: () async {
              final yes = await showDialog<bool>(
                context: context,
                builder: (c) => AlertDialog(
                  title: const Text('Delete learning history?'),
                  content: const Text(
                    'This removes saved corrections metadata, topics and attempts for this account.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(c, false),
                      child: const Text('Cancel'),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(c, true),
                      child: const Text('Delete'),
                    ),
                  ],
                ),
              );
              if (yes == true) {
                await store.delete();
                setState(() {});
              }
            },
          ),
          const ListTile(
            title: Text('Data export'),
            subtitle: Text(
              'Available through your browser’s IndexedDB tools in this initial local release.',
            ),
          ),
          const ListTile(
            title: Text('Device sync'),
            subtitle: Text(
              'Future computer to iPhone sync requires a secured account-linked cloud repository; browser storage is device-local.',
            ),
          ),
        ],
      ),
    );
  }
}
