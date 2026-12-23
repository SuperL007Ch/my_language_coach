import 'package:flutter_test/flutter_test.dart';
import 'package:my_language_coach/learning/learning_store.dart';
import 'learning_store_test.dart' show MemoryPersistence;

void main() {
  test('unreadable history cannot be overwritten by an empty save', () async {
    final db = MemoryPersistence();
    db.values['account:one'] = '{broken';
    final store = LearningStore(persistence: db);
    await expectLater(store.openFor('one'), throwsFormatException);
    expect(store.ready, isFalse);
    await expectLater(store.save(), throwsStateError);
    expect(db.values['account:one'], '{broken');
    await store.openFor('two');
    await store.addCorrection(words: 4, mistakes: 0, topics: []);
    expect(store.corrections, hasLength(1));
    expect(db.values['account:one'], '{broken');
  });
}
