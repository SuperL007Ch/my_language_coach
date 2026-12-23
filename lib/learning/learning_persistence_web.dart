import 'dart:js_interop';

import 'learning_persistence.dart';

@JS('coachDb.load')
external JSPromise<JSString> _dbLoad(JSString key);
@JS('coachDb.save')
external JSPromise<JSBoolean> _dbSave(JSString key, JSString value);
@JS('coachDb.remove')
external JSPromise<JSBoolean> _dbRemove(JSString key);

LearningPersistence createPersistence() => _IndexedDbPersistence();

class _IndexedDbPersistence implements LearningPersistence {
  @override
  Future<String?> read(String key) async {
    final value = (await _dbLoad(key.toJS).toDart).toDart;
    return value.isEmpty ? null : value;
  }

  @override
  Future<void> write(String key, String value) async {
    await _dbSave(key.toJS, value.toJS).toDart;
  }

  @override
  Future<void> remove(String key) async {
    await _dbRemove(key.toJS).toDart;
  }
}
