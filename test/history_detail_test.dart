import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:my_language_coach/learning/course.dart';
import 'package:my_language_coach/learning/course_statistics.dart';
import 'package:my_language_coach/learning/learning_store.dart';

import 'learning_store_test.dart' show MemoryPersistence;
import 'course_test.dart' show choose;

void main() {
  final item = <String, dynamic>{
    'course': 'de-fr',
    'id': 'e',
    'type': 'Translation',
    'category': 'Food',
    'instructions': 'Translate',
    'question': 'Das Brot',
    'learningObjective': 'Nouns',
    'hint': 'Article',
    'referenceAnswer': 'Le pain',
    'explanation': 'Masculine',
    'evaluationCriteria': ['Meaning'],
    'stage': 'word',
  };
  final row = <String, dynamic>{
    'course': 'de-fr',
    'id': 'e',
    'category': 'Food',
    'date': DateTime.now().toIso8601String(),
    'correct': false,
  };
  test(
    'legacy rows are matched by direction and exact ID before session removal',
    () async {
      final s = LearningStore(persistence: MemoryPersistence());
      await s.openFor('a');
      s.data['attempts'] = [
        row,
        {...row, 'course': 'en-de'},
        {...row, 'id': 'missing'},
      ];
      s.data['session:de-fr'] = {
        'items': [item],
      };
      await s.savePractice(null, course: Course.germanFrench);
      await s.openFor('a');
      expect(s.attempts.first['exercise'], item);
      expect(s.attempts.skip(1).every((a) => a['exercise'] == null), isTrue);
    },
  );
  testWidgets(
    'phone repeats from history without changing active session or original grade',
    (t) async {
      t.view.physicalSize = const Size(375, 780);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final s = LearningStore(persistence: MemoryPersistence());
      await s.openFor('a');
      s.data['attempts'] = [
        {...row, 'id': 'missing', 'correct': true, 'date': '2020-01-01'},
        {...row, 'course': 'en-de'},
      ];
      await s.savePractice(
        {
          'items': [item],
        },
        attempt: row,
        course: Course.germanFrench,
      );
      await s.savePractice({
        'items': [
          {...item, 'id': 'next', 'question': 'Das Wasser'},
        ],
      }, course: Course.germanFrench);
      await s.openFor('a');
      final before = jsonEncode(s.data);
      final requests = <Map<String, dynamic>>[];
      await t.pumpWidget(
        MaterialApp(
          home: CourseStatistics(
            s,
            request: (action, body) async {
              expect(action, 'evaluate');
              requests.add(body);
              return {
                'verdict': 'correct',
                'explanation': 'Good choice',
                'suggestion': 'Le pain',
              };
            },
          ),
        ),
      );
      Future<void> tap(String label) async {
        final f = find.text(label).first;
        await t.ensureVisible(f);
        await t.pumpAndSettle();
        await t.tap(f);
        await t.pumpAndSettle();
      }

      await choose(t, Course.germanFrench);
      await tap('Exercises completed');
      expect(find.text('2 exercises · 1 available to repeat'), findsOneWidget);
      expect(
        find.textContaining('Original exercise unavailable'),
        findsOneWidget,
      );
      await tap('Needs practice');
      expect(find.text('1 exercise · 1 available to repeat'), findsOneWidget);
      await tap('Repeat');
      expect(find.text('Das Brot'), findsOneWidget);
      expect(find.text('Le pain'), findsNothing);
      await t.enterText(find.byType(TextField), 'pain');
      await t.pump();
      await tap('Check answer');
      expect(requests.single['exercise'], item);
      expect(requests.single['course'], 'de-fr');
      expect(requests.single['account'], 'a');
      expect(find.text('Good choice'), findsOneWidget);
      await tap('Try again');
      expect(find.text('Le pain'), findsNothing);
      await tap('Back to history');
      expect(jsonEncode(s.data), before);
      await s.openFor('b');
      await t.pumpAndSettle();
      expect(find.text('Das Brot'), findsNothing);
    },
  );
}
