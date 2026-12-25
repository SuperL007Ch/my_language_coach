import 'package:material_ui/material_ui.dart';

import 'learning_store.dart';

const subjects = [
  'Daily life',
  'Politics',
  'Sport',
  'Economics',
  'Technology',
  'My technical field',
];

List<String> selection(LearningStore store) {
  final saved = store.data['preferences']?['subjects'];
  if (saved is List) {
    // In the five-subject version Technology meant the user's own field.
    final selected = saved.whereType<String>().toSet();
    if (store.data['preferences']?['subjectVersion'] != 2 &&
        selected.remove('Technology')) {
      selected.add('My technical field');
      if (selected.length == 5) selected.add('Technology');
    }
    final valid = subjects.where(selected.contains).toList();
    if (valid.isNotEmpty) return valid;
  }
  return [...subjects];
}

Map<String, dynamic> subjectRequest(LearningStore store, {String? current}) {
  final prefs = store.data['preferences'];
  final chosen = current == null ? selection(store) : [current];
  final field = prefs?['technicalField'];
  return {
    'subjects': chosen,
    'rotation': prefs?['subjectRotation'] ?? 0,
    if (chosen.contains('My technical field') &&
        field is String &&
        field.trim().isNotEmpty)
      'technicalField': field.trim(),
  };
}

class SubjectPicker extends StatelessWidget {
  const SubjectPicker(this.store, {super.key, this.enabled = true});
  final LearningStore store;
  final bool enabled;

  Future<void> edit(BuildContext context) async {
    final revision = store.revision;
    final prefs = store.data['preferences'] as Map<String, dynamic>;
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) =>
          _Choices(selection(store), prefs['technicalField'] as String? ?? ''),
    );
    if (result == null ||
        !store.ready ||
        store.revision != revision ||
        !context.mounted) {
      return;
    }
    final changed =
        selection(store).join(',') != (result['subjects'] as List).join(',');
    final before = Map<String, dynamic>.from(prefs);
    prefs.addAll(result);
    if (changed) prefs['subjectRotation'] = 0;
    try {
      await store.save();
    } catch (_) {
      prefs
        ..clear()
        ..addAll(before);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not save your subjects. Reload and try again.',
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: store,
    builder: (context, _) {
      final choices = selection(store);
      return Card(
        child: ListTile(
          leading: const Icon(Icons.public),
          title: const Text('Practice subjects'),
          subtitle: Text(choices.join(' · ')),
          trailing: const Icon(Icons.edit_outlined),
          onTap: enabled && store.ready && store.account != null
              ? () => edit(context)
              : null,
        ),
      );
    },
  );
}

class _Choices extends StatefulWidget {
  const _Choices(this.initial, this.field);
  final List<String> initial;
  final String field;
  @override
  State<_Choices> createState() => _ChoicesState();
}

class _ChoicesState extends State<_Choices> {
  late final selected = widget.initial.toSet();
  late final field = TextEditingController(text: widget.field);
  @override
  void dispose() {
    field.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final all = selected.length == subjects.length;
    return AlertDialog(
      scrollable: true,
      title: const Text('Practice subjects'),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Choose the settings for your next five English-to-German translations. Your grammar goals stay the same.',
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final name in subjects)
                  FilterChip(
                    label: Text(name),
                    selected: selected.contains(name),
                    onSelected: (on) => setState(() {
                      if (on) {
                        selected.add(name);
                      } else {
                        selected.remove(name);
                      }
                    }),
                  ),
              ],
            ),
            TextButton(
              onPressed: () => setState(() {
                if (all) {
                  selected.clear();
                } else {
                  selected.addAll(subjects);
                }
              }),
              child: Text(all ? 'Clear selection' : 'Select all'),
            ),
            Text(switch (selected.length) {
              0 => 'Select at least one subject.',
              1 => 'All five exercises will focus on ${selected.first}.',
              6 => 'Five subjects per session. The one left out comes first next time.',
              5 => 'One exercise per subject.',
              _ => 'Each subject appears at least once. Extra turns rotate between sessions.',
            }),
            if (selected.contains('Technology')) ...[
              const SizedBox(height: 10),
              const Text(
                'Technology explores AI, robotics, consumer devices and new inventions.',
              ),
            ],
            if (selected.contains('My technical field')) ...[
              const SizedBox(height: 18),
              TextField(
                controller: field,
                maxLength: 100,
                decoration: const InputDecoration(
                  labelText: 'My technical field (optional)',
                  hintText: 'Automotive engineering',
                  border: OutlineInputBorder(),
                ),
              ),
              const Text(
                'Use a general field only. This text is sent to ChatGPT for technical exercises.',
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: selected.isEmpty
              ? null
              : () => Navigator.pop(context, <String, dynamic>{
                  'subjectVersion': 2,
                  'subjects': subjects.where(selected.contains).toList(),
                  'technicalField': field.text.trim(),
                }),
          child: const Text('Save'),
        ),
      ],
    );
  }
}
