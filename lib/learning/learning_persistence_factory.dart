import 'learning_persistence.dart';
import 'learning_persistence_stub.dart'
    if (dart.library.js_interop) 'learning_persistence_web.dart'
    as platform;

LearningPersistence createLearningPersistence() => platform.createPersistence();
