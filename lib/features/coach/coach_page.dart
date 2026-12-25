import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../correction/correction_model.dart';
import '../../correction/local_coach_service.dart';
import '../../learning/learning_store.dart';
import '../../app.dart';

class CoachPage extends StatefulWidget {
  const CoachPage({super.key});

  @override
  State<CoachPage> createState() => _CoachPageState();
}

class _CoachPageState extends State<CoachPage> {
  final _service = LocalChatGptService();
  final _controller = TextEditingController();
  ChatGptAccountStatus? _account;
  CorrectionResult? _result;
  bool _checkingAccount = true;
  bool _authLoading = false;
  bool _correcting = false;
  bool _welcomeVisible = false;
  int? _visibleMs;
  int? _totalMs;
  String? _preview;
  String? _professional;
  int _run = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    final params = Uri.parse(_service.currentUrl).queryParameters;
    if (params['auth'] == 'error') {
      _error = switch (params['reason']) {
        'permission' => 'ChatGPT plan usage permission was not granted. Sign in again and approve use of your ChatGPT plan.',
        'consent' => 'ChatGPT sign-in was cancelled. Continue with ChatGPT when you are ready.',
        _ => 'ChatGPT sign-in could not be completed. Please try again.',
      };
    }
    if (params.containsKey('auth')) _service.clearUrlQuery();
    _loadAccount(preserveError: true);
  }

  Future<void> _loadAccount({bool preserveError = false}) async {
    setState(() {
      _checkingAccount = true;
      if (!preserveError) _error = null;
    });
    try {
      final account = await _service.status();
      if (mounted) {
        setState(() => _account = account);
        await LearningStore.shared.openFor(
          account.connected && account.planUsageEnabled
              ? account.accountId
              : null,
        );
        if (account.welcomePending) _showWelcomeOnce();
      }
    } on CorrectionException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'History could not be opened. Saving is paused. Check the backend and reload.',
        );
      }
    } finally {
      if (mounted) setState(() => _checkingAccount = false);
    }
  }

  void _showWelcomeOnce() {
    if (_welcomeVisible) return;
    _welcomeVisible = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _showUsageWelcome();
    });
  }

  Future<void> _showUsageWelcome() async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('You’re using your ChatGPT plan'),
        content: const Text(
          'Eligible corrections in German Learning Coach use your ChatGPT plan or credits when permitted by your ChatGPT usage settings. Manage app limits and credit use in ChatGPT Settings → Usage.',
        ),
        actions: [
          TextButton(
            onPressed: _service.openUsageSettings,
            child: const Text('Manage usage'),
          ),
          FilledButton(
            onPressed: () async {
              try {
                await _service.dismissWelcome();
              } on CorrectionException catch (error) {
                if (mounted) setState(() => _error = error.message);
              }
              if (context.mounted) Navigator.pop(context);
            },
            child: const Text('Got it'),
          ),
        ],
      ),
    );
  }

  Future<void> _signIn() async {
    setState(() {
      _authLoading = true;
      _error = null;
    });
    try {
      if (LocalChatGptService.remote) {
        _service.reconnect();
        return;
      }
      await _service.startSignIn();
    } on CorrectionException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _authLoading = false);
    }
  }

  Future<void> _correct() async {
    final timer = Stopwatch()..start();
    final run = ++_run;
    final owner = LearningStore.shared.data;
    bool active() =>
        mounted && run == _run && identical(owner, LearningStore.shared.data);
    var firstScheduled = false;
    void measureFrame() {
      if (firstScheduled) return;
      firstScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (active() && (_preview != null || _result != null)) {
          setState(() => _visibleMs = timer.elapsedMilliseconds);
        }
      });
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _correcting = true;
      _visibleMs = _totalMs = null;
      _preview = _professional = null;
      _error = null;
      _result = null;
    });
    try {
      final original = _controller.text;
      final result = await _service.correct(
        original,
        onPreview: (corrected, improved) {
          if (!active()) return;
          setState(() {
            _preview = corrected;
            _professional = improved;
          });
          measureFrame();
        },
      );
      if (!active()) return;
      setState(() {
        _result = result;
        _preview = _professional = null;
        _totalMs = timer.elapsedMilliseconds;
      });
      measureFrame();
      final words = RegExp(
        r"[\p{L}]+",
        unicode: true,
      ).allMatches(original).length;
      final topics = result.mistakes
          .map(
            (m) => {
              'category': m.category.trim().isEmpty
                  ? 'Other grammar'
                  : m.category.trim(),
              'isGrammar': true,
            },
          )
          .toList();
      try {
        await LearningStore.shared.addCorrection(
          words: words,
          mistakes: result.mistakes.length,
          topics: topics,
        );
      } catch (_) {
        if (active()) {
          setState(
            () => _error = 'Correction complete, but history was not saved. Reload before continuing.',
          );
        }
      }
    } on CorrectionException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'The correction could not be completed. Please try again.',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _correcting = false;
          _preview = _professional = null;
        });
      }
    }
  }

  Future<void> _logout() async {
    setState(() => _authLoading = true);
    try {
      final remoteRevocationConfirmed = await _service.logout();
      await LearningStore.shared.openFor(null);
      _controller.clear();
      if (LocalChatGptService.remote) {
        _service.reconnect();
        return;
      }
      if (mounted) {
        setState(() {
          _account = const ChatGptAccountStatus(
            connected: false,
            email: null,
            accountId: null,
            planUsageEnabled: false,
            welcomePending: false,
          );
          _result = null;
          if (!remoteRevocationConfirmed) {
            _error = 'Signed out locally, but OpenAI did not confirm token revocation. You can disconnect German Learning Coach in ChatGPT Settings → Security and login → Sign in with ChatGPT.';
          }
        });
      }
    } on CorrectionException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _authLoading = false);
    }
  }

  void _showSettings() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('ChatGPT plan usage'),
        content: const Text(
          'Corrections use your authorised ChatGPT plan. There is no API-key or separately billed fallback. In ChatGPT Settings → Usage, switch off “Allow apps to use credits after reaching your usage limit”. Under App limits, set German Learning Coach below 100% (or turn off plan usage for this app) to prevent it using credits after included usage. Also check automatic credit purchases separately.',
        ),
        actions: [
          TextButton(
            onPressed: _service.openUsageSettings,
            child: const Text('Open usage settings'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _copy(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Copied to clipboard.')));
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final connected =
        _account?.connected == true && _account?.planUsageEnabled == true;
    return Scaffold(
      appBar: AppBar(
        title: const Text('German Learning Coach'),
        actions: [
          IconButton(
            tooltip: 'Settings',
            onPressed: _showSettings,
            icon: const Icon(Icons.settings_outlined),
          ),
          if (connected)
            IconButton(
              tooltip: LocalChatGptService.remote
                  ? 'Disconnect this device'
                  : 'Log out of ChatGPT',
              onPressed: _authLoading || _correcting ? null : _logout,
              icon: const Icon(Icons.logout),
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              _AccountBanner(
                checking: _checkingAccount,
                connected: connected,
                email: _account?.email,
                loading: _authLoading,
                onSignIn: _signIn,
              ),
              const SizedBox(height: 22),
              Text(
                'Correct your German',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 8),
              const Text(
                'Your text is sent directly to the authorised Responses API using your ChatGPT plan.',
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _controller,
                readOnly: _correcting,
                minLines: 6,
                maxLines: 14,
                maxLength: 12000,
                decoration: const InputDecoration(
                  labelText: 'German text',
                  alignLabelWithHint: true,
                  hintText: 'Enter the text you want corrected…',
                  border: OutlineInputBorder(),
                ),
                onChanged: (_) {
                  setState(() => _result = null);
                },
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton.icon(
                    onPressed: _correcting || _controller.text.isEmpty
                        ? null
                        : () => setState(() {
                            _controller.clear();
                            _result = null;
                            _error = null;
                          }),
                    icon: const Icon(Icons.clear),
                    label: const Text('Clear'),
                  ),
                  const SizedBox(width: 12),
                  FilledButton.icon(
                    onPressed:
                        !connected ||
                            _correcting ||
                            _checkingAccount ||
                            !LearningStore.shared.ready
                        ? null
                        : _correct,
                    icon: _correcting
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.auto_fix_high),
                    label: Text(
                      _correcting ? 'Correcting…' : 'Correct my German',
                    ),
                  ),
                ],
              ),
              if (_error != null) ...[
                const SizedBox(height: 16),
                _ErrorBanner(message: _error!),
              ],
              if (_preview case final text?) ...[
                const SizedBox(height: 16),
                const LinearProgressIndicator(),
                const Text('Preview · Checking grammar and style…'),
                _TextResultCard(
                  title: 'Corrected German',
                  text: text,
                  mistakes: const [],
                  onCopy: () => _copy(text),
                ),
                if (_professional case final improved?)
                  _TextResultCard(
                    title: 'Professional German',
                    text: improved,
                    mistakes: const [],
                    onCopy: () => _copy(improved),
                  ),
              ],
              if (_result case final result?) ...[
                const SizedBox(height: 24),
                _TextResultCard(
                  title: 'Corrected German',
                  text: result.correctedText,
                  mistakes: result.mistakes,
                  onCopy: () => _copy(result.correctedText),
                ),
                _TextResultCard(
                  title: 'Professional German',
                  text: result.improvedText,
                  mistakes: const [],
                  onCopy: () => _copy(result.improvedText),
                ),
                _MistakesCard(mistakes: result.mistakes),
                _StyleCard(suggestions: result.styleSuggestions),
                FilledButton.icon(
                  onPressed: () => GermanCoachApp.navigation.value = 1,
                  icon: const Icon(Icons.school_outlined),
                  label: const Text('Practise my mistakes'),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    "Model: ${result.selectedModel} · First correction frame: ${_visibleMs ?? '…'} ms · Complete response: ${_totalMs ?? '…'} ms",
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _AccountBanner extends StatelessWidget {
  const _AccountBanner({
    required this.checking,
    required this.connected,
    required this.email,
    required this.loading,
    required this.onSignIn,
  });
  final bool checking;
  final bool connected;
  final String? email;
  final bool loading;
  final VoidCallback onSignIn;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Icon(connected ? Icons.verified_user : Icons.account_circle_outlined),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  checking
                      ? 'Checking ChatGPT connection…'
                      : connected
                      ? 'Connected account'
                      : 'Not connected',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                if (connected && email != null) Text(email!),
                if (connected) const Text('Using your ChatGPT plan'),
              ],
            ),
          ),
          if (!checking && !connected)
            FilledButton(
              onPressed: loading ? null : onSignIn,
              child: Text(
                loading
                    ? 'Opening…'
                    : LocalChatGptService.remote
                    ? 'Reconnect device'
                    : 'Continue with ChatGPT',
              ),
            ),
        ],
      ),
    ),
  );
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});
  final String message;
  @override
  Widget build(BuildContext context) => Card(
    color: Theme.of(context).colorScheme.errorContainer,
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          const Icon(Icons.error_outline),
          const SizedBox(width: 12),
          Expanded(child: Text(message)),
        ],
      ),
    ),
  );
}

class _TextResultCard extends StatelessWidget {
  const _TextResultCard({
    required this.title,
    required this.text,
    required this.mistakes,
    required this.onCopy,
  });
  final String title;
  final String text;
  final List<GrammarMistake> mistakes;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              IconButton(
                tooltip: 'Copy $title',
                onPressed: onCopy,
                icon: const Icon(Icons.content_copy),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SelectableText.rich(_highlighted(text, mistakes, context)),
        ],
      ),
    ),
  );

  TextSpan _highlighted(
    String value,
    List<GrammarMistake> mistakes,
    BuildContext context,
  ) {
    final ranges = <({int start, int end})>[];
    for (final mistake in mistakes) {
      if (mistake.correction.isEmpty) continue;
      final start = value.indexOf(mistake.correction);
      if (start >= 0 &&
          !ranges.any(
            (range) =>
                start < range.end &&
                start + mistake.correction.length > range.start,
          )) {
        ranges.add((start: start, end: start + mistake.correction.length));
      }
    }
    ranges.sort((a, b) => a.start.compareTo(b.start));
    if (ranges.isEmpty) return TextSpan(text: value);
    final spans = <TextSpan>[];
    var cursor = 0;
    for (final range in ranges) {
      if (range.start > cursor) {
        spans.add(TextSpan(text: value.substring(cursor, range.start)));
      }
      spans.add(
        TextSpan(
          text: value.substring(range.start, range.end),
          style: TextStyle(
            backgroundColor: Theme.of(context).colorScheme.tertiaryContainer,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
      cursor = range.end;
    }
    if (cursor < value.length) {
      spans.add(TextSpan(text: value.substring(cursor)));
    }
    return TextSpan(children: spans);
  }
}

class _MistakesCard extends StatelessWidget {
  const _MistakesCard({required this.mistakes});
  final List<GrammarMistake> mistakes;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Grammar, spelling and punctuation',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          if (mistakes.isEmpty)
            const Text('No genuine mistakes found.')
          else
            ...mistakes.map(
              (mistake) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${mistake.original}  →  ${mistake.correction}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    Text(mistake.category),
                    const SizedBox(height: 3),
                    Text(mistake.explanation),
                    Text('Rule: ${mistake.grammarRule}'),
                  ],
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

class _StyleCard extends StatelessWidget {
  const _StyleCard({required this.suggestions});
  final List<StyleSuggestion> suggestions;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Optional style suggestions',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          if (suggestions.isEmpty)
            const Text('No optional style changes suggested.')
          else
            ...suggestions.map(
              (item) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(
                  '${item.original}  →  ${item.suggestion}\n${item.explanation}',
                ),
              ),
            ),
        ],
      ),
    ),
  );
}
