import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:my_language_coach/correction/correction_model.dart';
import 'package:my_language_coach/features/coach/writing.dart';
import 'package:my_language_coach/learning/course.dart';
import 'package:my_language_coach/learning/learning_store.dart';

import 'learning_store_test.dart' show MemoryPersistence;

void main() {
  test('Only the second article changed', () {
    final edits = changes('Eine App und ein App', 'Eine App und eine App');
    expect(edits.where((x) => x.edit == Edit.added).single.text, 'eine');
    expect(edits.where((x) => x.edit == Edit.removed).single.text, 'ein');
    expect(
      changes('Die App und der Plan', 'Die App und die App').first.text,
      'Die App und ',
    );
  });
  test('Both versions survive punctuation, accents, insertions, deletions and long edits', () {
    for (final pair in [
      ('Je pense que oui', 'Je pense que oui.'),
      ('Rōma est est', 'Rōma est'),
      ('J’ai ecrit.', 'J’ai écrit.'),
      ('Hallo,\nGrüsse', 'Hallo\nGrüsse!'),
      ('x ${'eins ' * 5200}a', 'y ${'eins ' * 5200}b'),
    ]) {
      final parts = changes(pair.$1, pair.$2);
      expect(
        parts.where((x) => x.edit != Edit.added).map((x) => x.text).join(),
        pair.$1,
      );
      expect(
        parts.where((x) => x.edit != Edit.removed).map((x) => x.text).join(),
        pair.$2,
      );
    }
  });
  test('All versions are parsed separately', () {
    final r = CorrectionResult.fromJson(<String, dynamic>{
      'correctedText': 'A',
      'improvedText': 'B',
      'polishedText': 'C',
      'mistakes': [],
      'styleSuggestions': [],
    });
    expect([r.correctedText, r.improvedText, r.polishedText], ['A', 'B', 'C']);
  });
  test('Four writing languages keep separate totals and practice topics after reload', () async {
    final store = LearningStore(persistence: MemoryPersistence());
    await store.openFor('a');
    for (final language in WritingLanguage.values) {
      await store.addCorrection(
        words: language.index + 1,
        mistakes: 1,
        topics: [
          {'category': language.code},
        ],
        course: language.course,
      );
    }
    await store.openFor('a');
    for (final language in WritingLanguage.values) {
      expect(
        store.corrections.where(language.course.includes).single['words'],
        language.index + 1,
      );
      expect(
        store.writingTopics(language.course).single['category'],
        language.code,
      );
    }
    expect(store.writingTopics(Course.latinGerman), isEmpty);
    expect(store.topics.single['category'], 'de');
  });
  testWidgets('phone shows comparison on demand and keeps copy clean', (
    t,
  ) async {
    t.view.physicalSize = const Size(375, 780);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    String? copy;
    const corrected = 'Ich sehe den Hund.';
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WritingCard(
            title: 'Corrected German',
            subtitle: 'Necessary edits',
            original: 'Ich sehe der Hund.',
            text: corrected,
            onCopy: () => copy = corrected,
          ),
        ),
      ),
    );
    expect(find.text(corrected), findsOneWidget);
    expect(find.text('Ich sehe der Hund.'), findsNothing);
    await t.tap(find.text('Show original wording'));
    await t.pumpAndSettle();
    expect(find.text('Ich sehe der Hund.'), findsOneWidget);
    expect(find.text(corrected), findsOneWidget);
    await t.tap(find.byTooltip('Copy Corrected German'));
    expect(copy, corrected);
    expect(t.takeException(), isNull);
  });
}
