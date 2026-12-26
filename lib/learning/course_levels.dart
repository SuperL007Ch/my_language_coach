import 'package:material_ui/material_ui.dart';

import 'learning_store.dart';
import 'course.dart';

String courseLevel(LearningStore store, Course course) =>
    store.data['preferences']?[course.levelKey] ??
    (course.original ? 'B2' : 'A2');

class LevelField extends StatelessWidget {
  const LevelField(this.store, this.course, {super.key, this.enabled = true});
  final LearningStore store;
  final Course course;
  final bool enabled;
  @override
  Widget build(BuildContext context) {
    final level = courseLevel(store, course);
    return DropdownButtonFormField<String>(
      key: ValueKey('${course.id}-$level'),
      initialValue: level,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: course.label,
        border: const OutlineInputBorder(),
      ),
      items: [
        for (final v in ['A1', 'A2', 'B1', 'B2', 'C1', 'C2'])
          DropdownMenuItem(value: v, child: Text(v)),
      ],
      onChanged: !enabled || !store.ready || store.account == null
          ? null
          : (v) async {
              if (v == null || v == level) return;
              final messenger = ScaffoldMessenger.of(context);
              final prefs = store.data['preferences'] as Map<String, dynamic>;
              prefs[course.levelKey] = v;
              try {
                await store.save();
              } catch (_) {
                prefs[course.levelKey] = level;
                if (messenger.mounted) {
                  messenger.showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Could not save your level. Reload the page.',
                      ),
                    ),
                  );
                }
              }
            },
    );
  }
}

class CourseLevels extends StatelessWidget {
  const CourseLevels(this.store, {super.key});
  final LearningStore store;
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: store,
    builder: (context, _) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Practice levels', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        const Text(
          'Changes apply to new sets. For all directions except English → German, A1 starts with word cards. Latin levels are approximate.',
        ),
        for (final course in Course.values) ...[
          const SizedBox(height: 16),
          LevelField(store, course),
        ],
      ],
    ),
  );
}
