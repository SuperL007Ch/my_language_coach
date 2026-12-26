import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:my_language_coach/learning/course.dart';
import 'package:my_language_coach/learning/course_levels.dart';
import 'package:my_language_coach/learning/practice_page.dart';
import 'package:my_language_coach/learning/learning_store.dart';

import 'learning_store_test.dart' show MemoryPersistence;

void main() {
  testWidgets(
    'phone settings save independently, study cards resume and recall hides answers',
    (t) async {
      t.view.physicalSize = const Size(375, 780);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final s = LearningStore(persistence: MemoryPersistence());
      await s.openFor('learner');
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(body: SingleChildScrollView(child: CourseLevels(s))),
        ),
      );
      expect(find.byType(LevelField), findsNWidgets(5));
      final picker = find.byKey(const ValueKey('de-fr-A2'));
      await t.ensureVisible(picker);
      await t.tap(picker);
      await t.pumpAndSettle();
      await t.tap(find.text('A1').last);
      await t.pumpAndSettle();
      await s.openFor('learner');
      await t.pumpAndSettle();
      expect(courseLevel(s, Course.germanFrench), 'A1');
      expect(courseLevel(s, Course.germanLatin), 'A2');
      expect(courseLevel(s, Course.englishGerman), 'B2');
      s.selectCourse(Course.germanFrench);
      final calls = <Json>[];
      await t.pumpWidget(
        MaterialApp(
          home: PracticePage(
            store: s,
            request: (action, body) async {
              calls.add(body);
              return {
                'exercises': List.generate(
                  5,
                  (i) => {
                    'stage': i < 3 ? 'word' : 'sentence',
                    'course': 'de-fr',
                    'id': 'id$i',
                    'type': 'Translation',
                    'category': 'Wortschatz',
                    'learningObjective': 'Lernen',
                    'question': 'Wort $i',
                    'instructions': 'Übersetze',
                    'referenceAnswer': 'Solution $i',
                    'hint': 'Tipp',
                    'explanation': 'Regel',
                    'evaluationCriteria': ['Meaning'],
                  },
                ),
              };
            },
          ),
        ),
      );
      Future<void> tap(String label) async {
        final element = find.text(label);
        await t.ensureVisible(element);
        await t.pumpAndSettle();
        await t.tap(element);
        await t.pumpAndSettle();
      }

      await tap('Start daily practice');
      expect(calls.single['level'], 'A1');
      expect(find.text('Solution 0'), findsOneWidget);
      expect(find.text('Check answer'), findsNothing);
      await tap('Nächstes Wort');
      await s.openFor('learner');
      s.selectCourse(Course.germanFrench);
      await t.pumpAndSettle();
      expect(find.text('Solution 1'), findsOneWidget);
      await tap('Nächstes Wort');
      await tap('Jetzt üben');
      expect(find.text('Check answer'), findsOneWidget);
      expect(find.text('Solution 0'), findsNothing);
      await tap('Wörter wiederholen');
      await tap('Zurück zur Übung');
      for (int i = 0; i < 3; i++) {
        await tap('Skip');
      }
      expect(find.text('Wort 3'), findsOneWidget);
      expect(s.attempts, isEmpty);
      expect(calls, hasLength(1));
    },
  );
}
