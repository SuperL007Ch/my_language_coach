import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:my_language_coach/learning/practice_page.dart';
import 'package:my_language_coach/learning/learning_store.dart';

import 'package:my_language_coach/learning/subjects.dart';

import 'learning_store_test.dart' show MemoryPersistence;

void main() {
  test('old technical focus is retained and a new technology choice stays separate', () async {
    final store = LearningStore(persistence: MemoryPersistence());
    await store.openFor('personal');
    final prefs = store.data['preferences'] as Json;
    prefs['subjects'] = ['Technology'];
    prefs['technicalField'] = 'automotive';
    expect(selection(store), ['My technical field']);
    expect(subjectRequest(store)['technicalField'], 'automotive');
    prefs['subjectVersion'] = 2;
    await store.save();
    await store.openFor('personal');
    expect(selection(store), ['Technology']);
    expect(subjectRequest(store).containsKey('technicalField'), isFalse);
  });
  test('count correct words across grades and ignore legacy surface forms', () {
    expect(
      vocabularyCount([
        {
          'correct': true,
          'wordIds': ['old'],
        },
        {
          'correct': true,
          'lemmaIds': ['x', 'y'],
        },
        {
          'correct': true,
          'lemmaIds': ['x', 'z'],
        },
        {
          'correct': false,
          'lemmaIds': ['q'],
        },
      ]),
      4,
    );
    expect(hasVocabulary({'correct': false, 'lemmaIds': []}), isTrue);
    expect(hasVocabulary({'correct': false}), isFalse);
  });
  test('practice words include repeated forms and exclude punctuation', () {
    expect(practiceWords('Häuser, Häuser und E-Mails! 2026'), 4);
  });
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
          expect(body['rotation'], 0);
          expect(
            body['subjects'],
            n == 4
                ? ['Sport']
                : [
                    'Daily life',
                    'Politics',
                    'Sport',
                    'Economics',
                    'Technology',
                    'My technical field',
                  ],
          );
          expect(body.toString(), isNot(contains('private')));
          return {
            'exercises': List.generate(
              5,
              (i) => {
                'id': 'item$i',
                'type': 'Translation',
                'subject': n == 4 ? 'Sport' : 'Daily life',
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
        if (body['mode'] == 'vocabulary') {
          return {
            'lemmaIds': ['a', 'b'],
          };
        }
        return {
          'verdict': body['mode'] == 'challenge' ? 'style' : 'incorrect',
          if (n != 4)
            'lemmaIds': body['mode'] == 'challenge' ? ['a', 'b'] : ['a'],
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
      if (n == 4) {
        await tap('Practice subjects');
        await tap('Clear selection');
        expect(
          t
              .widget<FilledButton>(find.widgetWithText(FilledButton, 'Save'))
              .onPressed,
          isNull,
        );
        await tap('Sport');
        await tap('Save');
        await store.openFor('personal');
        await t.pumpAndSettle();
        expect(find.text('Sport'), findsOneWidget);
      }
      await tap('Start daily practice');
      expect(find.text(n == 4 ? 'Sport' : 'Daily life'), findsOneWidget);
      expect(store.data['preferences']['subjectRotation'], 1);
      expect(find.text('Sentence 0'), findsOneWidget);
      expect(find.text('Gestern war ich dort.'), findsNothing);
      await t.enterText(find.byType(TextField), 'Ich war gestern dort.');
      await t.pump();
      await tap('Hint');
      await tap('Check answer');
      expect(store.attempts.single['correct'], false);
      expect(store.attempts.single['practiceWords'], 4);
      if (n == 4) {
        expect(vocabularyCount(store.attempts), 0);
        await tap('Retry vocabulary');
        expect(find.text('Retry vocabulary'), findsNothing);
      }
      expect(store.attempts.single['correct'], false);
      expect(vocabularyCount(store.attempts), n == 4 ? 2 : 1);
      await tap('Challenge feedback');
      await tap('Recheck');
      expect(store.attempts.single['practiceWords'], 4);
      expect(store.attempts.single['correct'], true);
      await tap('Next exercise');
      expect(store.attempts.single['assisted'], true);
      expect(vocabularyCount(store.attempts), 2);
      await t.enterText(find.byType(TextField), 'Draft');
      await t.pump();
      await tap('Previous exercise');
      expect(find.text('Feedback'), findsOneWidget);
      expect(find.text('Ich war gestern dort.'), findsOneWidget);
      expect(
        t.getCenter(find.text('Next exercise')).dy,
        closeTo(t.getCenter(find.text('Try again · unscored')).dy, 1),
      );
      final similar = t.getCenter(find.text('Similar exercise'));
      final retry = t.getCenter(find.text('Try again · unscored'));
      expect(similar.dy, closeTo(retry.dy, 1));
      expect(similar.dx, greaterThan(retry.dx));
      await tap('Try again · unscored');
      await t.enterText(find.byType(TextField), 'Ich war gestern dort.');
      await t.pump();
      await tap('Check answer');
      expect(store.attempts.single['correct'], true);
      expect(vocabularyCount(store.attempts), 2);
      await tap('Next exercise');
      expect(find.text('Draft'), findsOneWidget);
      expect(store.data.toString(), isNot(contains('Draft')));
      await store.openFor('another');
      await t.pumpAndSettle();
      expect(find.text('Sentence 1'), findsNothing);
      await store.openFor('personal');
      await t.pumpAndSettle();
      expect(find.text('Sentence 1'), findsOneWidget);
      await tap('Previous exercise');
      expect(find.text('Check answer'), findsNothing);
      await tap('Next exercise');
      for (var i = 0; i < 3; i++) {
        await tap('Skip');
      }
      await tap('Skip and finish');
      await tap('Reopen last exercise');
      expect(find.text('Sentence 4'), findsOneWidget);
      await tap('Previous exercise');
      expect(find.text('Sentence 3'), findsOneWidget);
      expect(find.text('Check answer'), findsOneWidget);
      expect(calls, [
        'generate',
        'evaluate',
        'evaluate',
        if (n == 4) 'evaluate',
        'evaluate',
      ]);
      expect(store.attempts.single['practiceWords'], 4);
      expect(vocabularyCount(store.attempts), 2);
      expect(store.attempts, hasLength(1));
      await store.delete();
      await t.pumpAndSettle();
      expect(store.data['session'], isNull);
      await store.addCorrection(words: 1, mistakes: 0, topics: []);
      expect(store.corrections, hasLength(1));
    });
  }
}
