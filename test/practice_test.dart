import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:my_language_coach/learning/practice_page.dart';
import 'package:my_language_coach/learning/learning_store.dart';

import 'learning_store_test.dart' show MemoryPersistence;

void main() {
  for (final n in [0, 1, 4]) {
    testWidgets('Practice with $n unrestricted topics, resume and regrade', (
      t,
    ) async {
      t.view.physicalSize = Size(n == 4 ? 375 : 1100, 800);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final db = MemoryPersistence();
      final store = LearningStore(persistence: db);
      await store.openFor('personal');
      await store.addCorrection(
        words: 10,
        mistakes: n,
        topics: List.generate(
          n,
          (i) => {'category': 'new topic $i', 'answer': 'private'},
        ),
      );
      await store.savePractice({
        'items': [
          {'question': 'Old rewrite'},
        ],
        'index': 0,
      });
      final calls = <String>[];
      Future<Json> send(String action, Json body) async {
        calls.add(action);
        expect(body['account'], 'personal');
        if (action == 'generate') {
          expect(body['topics'], hasLength(n));
          expect(body.toString(), isNot(contains('private')));
          return {
            'exercises': List.generate(
              5,
              (i) => {
                'id': 'item$i',
                'type': 'Translation',
                'category': 'Word order',
                'instructions': 'Translate',
                'question': 'Sentence $i',
                'learningObjective': 'Time first',
                'referenceAnswer': 'Gestern war ich dort.',
                'explanation': 'Verb second',
                'evaluationCriteria': ['Meaning'],
                'hint': 'Time',
              },
            ),
          };
        }
        expect(body['answer'], 'Ich war gestern dort.');
        return {
          'verdict': body['mode'] == 'challenge' ? 'style' : 'incorrect',
          'explanation': 'Feedback',
          'suggestion': 'An alternative',
        };
      }

      Future<void> tap(String label) async {
        final f = find.text(label);
        await t.ensureVisible(f);
        await t.pumpAndSettle();
        await t.tap(f);
        await t.pumpAndSettle();
      }

      await t.pumpWidget(
        MaterialApp(
          home: PracticePage(store: store, request: send),
        ),
      );
      expect(find.text('Old rewrite'), findsNothing);
      await tap('Start daily practice');
      expect(find.text('Sentence 0'), findsOneWidget);
      expect(find.text('Gestern war ich dort.'), findsNothing);
      await t.enterText(find.byType(TextField), 'Ich war gestern dort.');
      await t.pump();
      await tap('Check answer');
      expect(store.attempts.single['correct'], false);
      await tap('Challenge feedback');
      await tap('Recheck');
      expect(store.attempts.single['correct'], true);
      await tap('Next exercise');
      await store.openFor('another');
      await t.pumpAndSettle();
      expect(find.text('Sentence 1'), findsNothing);
      await store.openFor('personal');
      await t.pumpAndSettle();
      expect(find.text('Sentence 1'), findsOneWidget);
      expect(calls, ['generate', 'evaluate', 'evaluate']);
      expect(store.attempts, hasLength(1));
      await store.delete();
      await t.pumpAndSettle();
      expect(store.data['session'], isNull);
      await store.addCorrection(words: 1, mistakes: 0, topics: []);
      expect(store.corrections, hasLength(1));
    });
  }
}
