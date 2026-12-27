import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:my_language_coach/learning/course.dart';
import 'package:my_language_coach/learning/course_statistics.dart';
import 'package:my_language_coach/learning/learning_store.dart';
import 'package:my_language_coach/learning/practice_page.dart';

import 'learning_store_test.dart' show MemoryPersistence;

Future<void> choose(WidgetTester t, Course c) async {
  final picker = find.byType(DropdownButton<Course>);
  await t.ensureVisible(picker);
  await t.pumpAndSettle();
  await t.tap(picker);
  await t.pumpAndSettle();
  await t.tap(find.text(c.label).last);
  await t.pumpAndSettle();
}

void main() {
  testWidgets(
    'phone switches courses, keeps drafts and saves five separate sessions',
    (t) async {
      t.view.physicalSize = const Size(375, 780);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final s = LearningStore(persistence: MemoryPersistence());
      await s.openFor('a');
      await s.addCorrection(
        words: 4,
        mistakes: 1,
        topics: [
          {'category': 'case'},
        ],
      );
      final calls = <Json>[];
      await t.pumpWidget(
        MaterialApp(
          home: PracticePage(
            store: s,
            request: (action, body) async {
              calls.add(body);
              if (action == 'evaluate') {
                return {
                  'verdict': 'incorrect',
                  'explanation': 'Feedback',
                  'suggestion': 'Example',
                  'lemmaIds': ['abc'],
                };
              }
              return {
                'exercises': List.generate(
                  5,
                  (i) => {
                    'course': body['course'],
                    'id': 'q$i',
                    'type': 'Translation',
                    'category': 'Grammar',
                    'question': '${body['course']} $i',
                    'instructions': 'Translate',
                    'learningObjective': 'Meaning',
                    'referenceAnswer': 'Solution',
                    'hint': 'Think',
                    'explanation': 'Explanation',
                    'evaluationCriteria': ['Meaning'],
                  },
                ),
              };
            },
          ),
        ),
      );
      Future<void> tap(String label) async {
        final f = find.text(label);
        await t.ensureVisible(f);
        await t.pumpAndSettle();
        await t.tap(f);
        await t.pumpAndSettle();
      }

      for (final c in Course.values) {
        if (!c.original) await choose(t, c);
        await tap('Start daily practice');
        expect(calls.last['course'], c.id);
        expect(calls.last['topics'], c.original ? ['case'] : []);
        expect(find.text('${c.id} 0'), findsOneWidget);
        await t.enterText(find.byType(TextField), 'draft ${c.id}');
        await t.pump();
        if (!c.original) {
          await tap('Check answer');
          expect(calls.last['course'], c.id);
          expect(s.attempts.where(c.includes), hasLength(1));
        }
      }
      await choose(t, Course.englishGerman);
      expect(find.text('draft en-de'), findsOneWidget);
      expect(s.attempts, hasLength(4));
      await s.openFor('a');
      await t.pumpAndSettle();
      for (final c in Course.values) {
        expect(s.data[c.sessionKey]['items'][0]['course'], c.id);
      }
      expect(s.data.toString(), isNot(contains('draft en-de')));
    },
  );
  testWidgets(
    'statistics direction is independent from Practice and respects dates',
    (t) async {
      t.view.physicalSize = const Size(375, 800);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final s = LearningStore(persistence: MemoryPersistence());
      await s.openFor('a');
      s.selectCourse(Course.germanLatin);
      final now = DateTime.now();
      s.data['attempts'] = [
        {
          'id': 'old',
          'date': now.toIso8601String(),
          'category': 'legacy',
          'correct': false,
        },
        for (final c in Course.values.where((c) => !c.original))
          {
            'id': c.id,
            'course': c.id,
            'date': now.toIso8601String(),
            'category': c.id,
            'correct': true,
            'lemmaIds': ['x'],
          },
        {
          'id': 'older',
          'course': 'de-fr',
          'date': now.subtract(const Duration(days: 45)).toIso8601String(),
          'category': 'older',
          'correct': false,
        },
      ];
      await t.pumpWidget(MaterialApp(home: CourseStatistics(s)));
      expect(find.text('0 / 1'), findsOneWidget);
      for (final c in Course.values.where((c) => !c.original)) {
        await choose(t, c);
        expect(
          find.text(c == Course.germanFrench ? '1 / 2' : '1 / 1'),
          findsOneWidget,
        );
        expect(find.text('Words in Write'), findsNothing);
        expect(s.practiceCourse, Course.germanLatin);
      }
      await t.ensureVisible(find.text('All time'));
      await t.pumpAndSettle();
      await t.tap(find.text('All time'));
      await t.pumpAndSettle();
      await t.tap(find.text('Last 7 days').last);
      await t.pumpAndSettle();
      expect(find.text('1 / 1'), findsOneWidget);
    },
  );
}
