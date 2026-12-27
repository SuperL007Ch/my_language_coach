import 'package:material_ui/material_ui.dart';
import 'package:web/web.dart' as web;

import 'correction/correction_model.dart';

import 'features/coach/coach_page.dart';
import 'learning/course_statistics.dart';
import 'learning/course_levels.dart';
import 'learning/learning_store.dart';
import 'learning/subjects.dart';
import 'learning/practice_page.dart';
import 'correction/local_coach_service.dart';

class GermanCoachApp extends StatelessWidget {
  const GermanCoachApp({super.key});
  static final navigation = ValueNotifier<int>(0);
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Language Coach',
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
    CourseStatistics(
      LearningStore.shared,
      request: LocalChatGptService().practice,
    ),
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
          CourseLevels(store),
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
                final latest = store.data['preferences'];
                latest['dailyTarget'] =
                    (latest['dailyTarget'] as int? ?? 5) + 1;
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
          const SizedBox(height: 18),
          Text('About', style: Theme.of(context).textTheme.titleLarge),
          const ListTile(
            leading: Icon(Icons.language),
            title: Text('Language Coach'),
            subtitle: Text(
              'Free and open-source language learning\nCopyright © 2026 SuperL007Ch\nLicensed under GNU AGPL v3.0 only',
            ),
          ),
          _AboutLink(
            label: 'GitHub repository',
            url: 'https://github.com/SuperL007Ch/my_language_coach',
            icon: Icons.open_in_new,
          ),
          _AboutLink(
            label: 'Source code',
            url: 'https://github.com/SuperL007Ch/my_language_coach/tree/v0.1.0-beta.1',
            icon: Icons.code,
          ),
          _AboutLink(
            label: 'Licence',
            url: 'https://github.com/SuperL007Ch/my_language_coach/blob/main/LICENSE',
            icon: Icons.description_outlined,
          ),
          _AboutLink(
            label: 'Privacy documentation',
            url: 'https://github.com/SuperL007Ch/my_language_coach/blob/main/PRIVACY.md',
            icon: Icons.privacy_tip_outlined,
          ),
          _AboutLink(
            label: 'Contribution guidelines',
            url: 'https://github.com/SuperL007Ch/my_language_coach/blob/main/CONTRIBUTING.md',
            icon: Icons.handshake_outlined,
          ),
          _AboutLink(
            label: 'Report an issue',
            url: 'https://github.com/SuperL007Ch/my_language_coach/issues/new/choose',
            icon: Icons.feedback_outlined,
          ),
          if (LocalChatGptService.desktop)
            ListTile(
              leading: const Icon(Icons.power_settings_new),
              title: const Text('Quit Language Coach'),
              subtitle: const Text('Stop the local application on this computer.'),
              onTap: () async {
                final yes = await showDialog<bool>(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Text('Quit Language Coach?'),
                    content: const Text(
                      'Learning changes are saved as you work. This will stop the local application on this computer. Paired devices will disconnect.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('Cancel'),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.pop(context, true),
                        child: const Text('Quit'),
                      ),
                    ],
                  ),
                );
                if (yes != true || !context.mounted) return;
                try {
                  await service.quit();
                  if (context.mounted) {
                    await showDialog<void>(
                      context: context,
                      barrierDismissible: false,
                      builder: (context) => AlertDialog(
                        title: const Text('Language Coach is stopping'),
                        content: const Text(
                          'Your saved learning history remains on this computer. You can close this browser tab.',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(context),
                            child: const Text('Close'),
                          ),
                        ],
                      ),
                    );
                  }
                } on CorrectionException catch (error) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(error.message)),
                    );
                  }
                }
              },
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

class _AboutLink extends StatelessWidget {
  const _AboutLink({
    required this.label,
    required this.url,
    required this.icon,
  });

  final String label;
  final String url;
  final IconData icon;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: Icon(icon),
    title: Text(label),
    trailing: const Icon(Icons.arrow_outward, size: 18),
    onTap: () => web.window.open(url, '_blank', 'noopener,noreferrer'),
  );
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
