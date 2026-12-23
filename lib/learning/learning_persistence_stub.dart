import 'learning_persistence.dart';

LearningPersistence createPersistence() => _MemoryPersistence();

class _MemoryPersistence implements LearningPersistence {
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
