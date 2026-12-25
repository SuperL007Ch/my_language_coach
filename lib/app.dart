import 'package:material_ui/material_ui.dart';

import 'correction/correction_model.dart';

import 'features/coach/coach_page.dart';
import 'learning/learning_store.dart';
import 'learning/subjects.dart';
import 'learning/practice_page.dart';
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
  final pages = [
    const CoachPage(),
    PracticePage(
      store: LearningStore.shared,
      request: LocalChatGptService().practice,
    ),
    const _StatsPage(),
    const _SettingsPage(),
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

class _StatsPage extends StatefulWidget {
  const _StatsPage();
  @override
  State<_StatsPage> createState() => _StatsPageState();
}

class _StatsPageState extends State<_StatsPage> {
  String range = 'All time';
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: LearningStore.shared,
    builder: (context, _) {
      final s = LearningStore.shared;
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
                _metric('Words in Write', '$words'),
                _metric(
                  'Words in Practice',
                  tracked.isEmpty && attempts.isNotEmpty
                      ? '—'
                      : '${tracked.fold<int>(0, (a, b) => a + b)}',
                ),
                _metric('Grammar mistakes', '$mistakes'),
                _metric('Mistakes per 100 words', ratio.toStringAsFixed(1)),
                _metric('Exercises completed', '${attempts.length}'),
                _metric('Correct answers', '$right / ${attempts.length}'),
                _metric('Learning topics', '${counts.length}'),
                _metric(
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
                    'Vocabulary counts correctly used words in every scored answer, even if the sentence has mistakes. Haus and Häuser count once. Missing data from earlier answers cannot be reconstructed.',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Grammar categories',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            ...categories.map(
              (category) => ListTile(
                title: Text(category),
                subtitle: Text('${counts[category] ?? 0} observed mistake(s)'),
                trailing: Text(
                  'Attempts: ${attempts.where((a) => a['category'] == category).length}',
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
  bool busy = false;
  Future<void> manage(String action) async {
    final store = LearningStore.shared;
    final account = store.account;
    if (account == null || busy || !store.ready) return;
    setState(() => busy = true);
    var message = 'Could not open history. Check the backend and reload.';
    try {
      message = await service.history(account, action);
      if (account == store.account && message.startsWith('Merged.')) {
        await store.openFor(account);
      }
    } catch (_) {
      message = 'History unavailable. Reload before continuing.';
    } finally {
      if (mounted) {
        setState(() => busy = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(message)));
      }
    }
  }

  List<Map<String, String>> models = [];
  String? selected;
  bool loaded = false;
  @override
  void initState() {
    super.initState();
    if (LocalChatGptService.remote) return;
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
          AnimatedBuilder(
            animation: store,
            builder: (context, _) => ListTile(
              leading: const Icon(Icons.lock_outline),
              title: Text(
                store.account == null
                    ? 'Sign in on Write'
                    : 'Connected through official ChatGPT sign-in',
              ),
              subtitle: const Text('No API billing fallback.'),
            ),
          ),
          if (!LocalChatGptService.remote) ...[
            ListTile(
              leading: const Icon(Icons.devices),
              title: const Text('Connected devices'),
              subtitle: const Text('Pair a phone or revoke access'),
              onTap: () => showDialog<void>(
                context: context,
                builder: (_) => const _Devices(),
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
                decoration: const InputDecoration(
                  labelText: 'Correction model',
                ),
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
          ] else
            ListTile(
              leading: const Icon(Icons.refresh),
              title: const Text('Reload shared history'),
              onTap: service.reconnect,
            ),
          const SizedBox(height: 18),
          SubjectPicker(store),
          const SizedBox(height: 12),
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
              'Exercise sets, topics and results are saved on the host PC in SQLite with local backups. Practice sends topic labels and submitted answers to ChatGPT. Use fictional examples.',
            ),
          ),
          if (!LocalChatGptService.remote) ...[
            ListTile(
              title: const Text('Delete learning history'),
              trailing: const Icon(Icons.delete_outline),
              onTap: () async {
                final yes = await showDialog<bool>(
                  context: context,
                  builder: (c) => AlertDialog(
                    title: const Text('Delete learning history?'),
                    content: const Text(
                      'This removes local history, automatic backups and legacy data in this browser for this account. Other profiles and exported files are separate.',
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
            if (busy) const LinearProgressIndicator(),
            ListTile(
              title: const Text('Export history'),
              subtitle: const Text(
                'Download a private JSON backup for this account.',
              ),
              onTap: busy ? null : () => manage('export'),
            ),
            ListTile(
              title: const Text('Import backup'),
              subtitle: const Text(
                'Merge records from a saved JSON file without replacing current answers.',
              ),
              onTap: busy ? null : () => manage('import'),
            ),
            ListTile(
              title: const Text('Recover browser history'),
              subtitle: const Text(
                'Open this app in the original browser profile first. Only records for the signed-in account are merged.',
              ),
              onTap: busy ? null : () => manage('browser'),
            ),
          ],
        ],
      ),
    );
  }
}

class _Devices extends StatefulWidget {
  const _Devices();
  @override
  State<_Devices> createState() => _DevicesState();
}

class _DevicesState extends State<_Devices> {
  final api = LocalChatGptService();
  String? code, error, origin;
  bool busy = false;
  List devices = [];
  @override
  void initState() {
    super.initState();
    load('list');
  }

  Future<void> load(String action, [String? id]) async {
    setState(() {
      busy = true;
      error = null;
      code = null;
    });
    try {
      final result = await api.devices(action, id);
      if (!mounted) return;
      setState(() {
        code = result['code'] as String?;
        origin = result['origin'] as String? ?? origin;
        devices = result['devices'] as List? ?? devices;
      });
    } on CorrectionException catch (e) {
      if (mounted) setState(() => error = e.message);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Connected devices'),
    scrollable: true,
    content: SizedBox(
      width: 420,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (busy) const LinearProgressIndicator(),
          if (error != null) Text(error!),
          if (origin != null) ...[
            const Text('Open this address on your own Tailscale device.'),
            SelectableText(origin!),
            const SizedBox(height: 12),
            const Text(
              'Pairing grants access to your learning history and ChatGPT plan for up to 12 hours or until the server restarts.',
            ),
            if (code != null) ...[
              SelectableText(
                code!,
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const Text('One use · valid for two minutes'),
            ],
            FilledButton(
              onPressed: busy ? null : () => load('code'),
              child: const Text('Create code'),
            ),
            if (devices.isEmpty)
              const Text('No paired devices. Refresh after pairing.'),
            for (final d in devices)
              ListTile(
                title: Text(d['name'] as String),
                subtitle: Text(
                  'Until ${DateTime.fromMillisecondsSinceEpoch(d['expires'] as int).toLocal()}',
                ),
                trailing: TextButton(
                  onPressed: busy
                      ? null
                      : () => load('revoke', d['id'] as String),
                  child: const Text('Revoke'),
                ),
              ),
          ],
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: busy ? null : () => load('list'),
        child: const Text('Refresh'),
      ),
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Close'),
      ),
    ],
  );
}
