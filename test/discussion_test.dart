import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:my_language_coach/learning/practice_page.dart';
import 'package:my_language_coach/learning/learning_store.dart';

import 'learning_store_test.dart' show MemoryPersistence;

void main() {
  testWidgets(
    'phone discussion follows up without grading or saving messages',
    (t) async {
      t.view.physicalSize = const Size(375, 780);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final store = LearningStore(persistence: MemoryPersistence());
      await store.openFor('personal');
      await store.savePractice({
        'format': 'en-de-v1',
        'index': 0,
        'items': [
          {
            'id': 'a',
            'category': 'Word choice',
            'question': 'Residents are worried.',
            'learningObjective': 'Choose a noun',
            'instructions': 'Translate',
            'referenceAnswer': 'Die Anwohner sind besorgt.',
            'explanation': 'People nearby.',
          },
        ],
      });
      final calls = <Json>[];
      await t.pumpWidget(
        MaterialApp(
          home: PracticePage(
            store: store,
            request: (action, body) async {
              calls.add({'action': action, ...body});
              return {'reply': 'People living nearby.'};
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

      await tap('Show solution');
      await tap('Discuss this exercise');
      for (final q in ['Why not Bewohner?', 'What about a house?']) {
        await t.enterText(find.byType(TextField), q);
        await t.pump();
        await t.tap(find.byTooltip('Send question'));
        await t.pumpAndSettle();
      }
      expect(calls.first['action'], 'evaluate');
      expect(calls.first['mode'], 'discuss');
      expect(calls.first['account'], 'personal');
      expect(calls.last['history'], [
        {'question': 'Why not Bewohner?', 'reply': 'People living nearby.'},
      ]);
      await tap('Back to exercise');
      expect(find.text('One possible solution'), findsOneWidget);
      expect(store.attempts, isEmpty);
      expect(store.data.toString(), isNot(contains('Why not Bewohner?')));
    },
  );
}
