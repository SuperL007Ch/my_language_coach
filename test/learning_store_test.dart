import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_language_coach/learning/exercise_generator.dart';
import 'package:my_language_coach/learning/learning_store.dart';
import 'package:my_language_coach/learning/learning_persistence.dart';

class MemoryPersistence implements LearningPersistence {
  final Map<String, String> values = {};
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async {
    values[key] = value;
  }

  @override
  Future<void> remove(String key) async {
    values.remove(key);
  }
}

void main() {
  test(
    'reported generic sentence can never inherit unrelated email answer',
    () {
      final exercises = ExerciseGenerator.fromTopics([
        {
          'id': 'verb', 'category': 'Verb conjugation',
          // Reproduce incompatible legacy fields seen in IndexedDB.
          'examples': [
            {
              'practice': 'Gestern ___ wir gemeinsam an dem Projekt.',
              'answer': 'meine E-Mails',
              'explanation': 'The correct spelling is E-Mail.',
            },
          ],
        },
      ]);
      final exercise = exercises.single;
      expect(
        exercise.question,
        contains('Gestern ___ wir gemeinsam an dem Projekt.'),
      );
      expect(exercise.answer, 'arbeiteten');
      expect(
        exercise.completeSentence,
        'Gestern arbeiteten wir gemeinsam an dem Projekt.',
      );
      expect(exercise.explanation, contains('regular verb'));
      expect(exercise.explanation, isNot(contains('E-Mail')));
      expect(exercise.topicId, 'verb');
    },
  );

  test(
    'three corrections, including correct text, survive store recreation',
    () async {
      final db = MemoryPersistence();
      final store = LearningStore(persistence: db);
      await store.openFor('account-a');
      for (var i = 0; i < 3; i++) {
        await store.addCorrection(
          id: 'text-$i',
          words: i == 0 ? 4 : 7,
          mistakes: i == 0 ? 1 : 0,
          topics: i == 0
              ? [
                  {'category': 'Verb conjugation'},
                ]
              : [],
        );
      }
      expect(store.corrections, hasLength(3));
      expect(
        store.corrections.fold<int>(0, (n, row) => n + row['words'] as int),
        18,
      );
      expect(
        store.corrections.fold<int>(0, (n, row) => n + row['mistakes'] as int),
        1,
      );
      final afterReload = LearningStore(persistence: db);
      await afterReload.openFor('account-a');
      expect(afterReload.corrections, hasLength(3));
      expect(afterReload.topics, hasLength(1));
    },
  );

  test('attempt updates immediately, duplicate submissions are ignored, accounts are isolated', () async {
    final db = MemoryPersistence();
    final first = LearningStore(persistence: db);
    await first.openFor('one');
    await first.addAttempt('exercise-1', true, 'Verb conjugation');
    await first.addAttempt('exercise-1', false, 'Verb conjugation');
    expect(first.attempts, hasLength(1));
    final otherAccount = LearningStore(persistence: db);
    await otherAccount.openFor('two');
    expect(otherAccount.attempts, isEmpty);
    final reload = LearningStore(persistence: db);
    await reload.openFor('one');
    expect(reload.attempts.single['correct'], isTrue);
  });

  test(
    'account payload is valid JSON and includes today in local 30 day window',
    () async {
      final db = MemoryPersistence();
      final store = LearningStore(persistence: db);
      await store.openFor('account');
      await store.addCorrection(words: 2, mistakes: 0, topics: []);
      final saved =
          jsonDecode(db.values['account:account']!) as Map<String, dynamic>;
      final row = (saved['corrections'] as List).single as Map<String, dynamic>;
      final date = DateTime.parse(row['date'] as String).toLocal();
      final today = DateTime.now();
      expect(
        date.year == today.year &&
            date.month == today.month &&
            date.day == today.day,
        isTrue,
      );
    },
  );
}
