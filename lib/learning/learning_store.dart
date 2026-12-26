import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'course.dart';
import 'learning_persistence.dart';
import 'learning_persistence_factory.dart';

class LearningStore extends ChangeNotifier {
  LearningStore({LearningPersistence? persistence})
    : _persistence = persistence ?? createLearningPersistence();
  static final shared = LearningStore();
  final LearningPersistence _persistence;
  String? _accountKey;
  String? get account => _accountKey?.substring('account:'.length);
  Course practiceCourse = Course.englishGerman;
  void selectCourse(Course course) {
    practiceCourse = course;
    notifyListeners();
  }

  int revision = 0;
  bool ready = false;

  Map<String, dynamic> _data = {};
  Map<String, dynamic> get data => _data;

  Future<void> openFor(String? account) async {
    final key = account == null || account.isEmpty ? null : 'account:$account';
    practiceCourse = Course.englishGerman;
    final version = ++revision;
    ready = false;
    notifyListeners();
    _accountKey = key;
    _data = {
      'corrections': <dynamic>[],
      'topics': <dynamic>[],
      'attempts': <dynamic>[],
      'preferences': <String, dynamic>{
        'level': 'B2',
        'variant': 'Swiss Standard German',
        'sessionLength': 5,
        'dailyTarget': 5,
      },
    };
    if (key != null) {
      final raw = await _persistence.read(key);
      if (version != revision) return;
      if (raw != null) {
        _data = jsonDecode(raw) as Map<String, dynamic>;
      }
      _data.putIfAbsent('corrections', () => <dynamic>[]);
      _data.putIfAbsent('topics', () => <dynamic>[]);
      _data.putIfAbsent('attempts', () => <dynamic>[]);
      _data.putIfAbsent(
        'preferences',
        () => <String, dynamic>{
          'level': 'B2',
          'variant': 'Swiss Standard German',
          'sessionLength': 5,
          'dailyTarget': 5,
        },
      );
    }
    ready = true;
    notifyListeners();
  }

  Future<void> save() async {
    final key = _accountKey;
    if (!ready || key == null) throw StateError('History is unavailable.');
    try {
      await _persistence.write(key, jsonEncode(_data));
    } catch (_) {
      if (_accountKey == key) {
        ready = false;
        notifyListeners();
      }
      rethrow;
    }
    notifyListeners();
  }

  Future<void> delete() async {
    final key = _accountKey;
    if (key != null) await _persistence.remove(key);
    await openFor(account);
  }

  List<Map<String, dynamic>> get corrections => _rows('corrections');
  List<Map<String, dynamic>> get topics => _rows('topics');
  List<Map<String, dynamic>> get attempts => _rows('attempts');
  List<Map<String, dynamic>> _rows(String key) =>
      ((data[key] as List?) ?? const [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();

  Future<void> addCorrection({
    required int words,
    required int mistakes,
    required List<Map<String, dynamic>> topics,
    String? id,
    Course course = Course.englishGerman,
  }) async {
    final correctionRows = (data['corrections'] as List)
        .cast<Map<String, dynamic>>();
    if (id != null && correctionRows.any((row) => row['id'] == id)) return;
    correctionRows.add({
      'course': course.id,
      'id': id ?? DateTime.now().microsecondsSinceEpoch.toString(),
      'date': DateTime.now().toIso8601String(),
      'words': words,
      'mistakes': mistakes,
      'topics': topics,
    });
    if (!course.original) {
      await save();
      return;
    }
    final learningRows = (data['topics'] as List).cast<Map<String, dynamic>>();
    for (final item in topics) {
      final category = item['category']?.toString() ?? 'Other';
      final existing = learningRows
          .where((e) => e['category'] == category)
          .firstOrNull;
      if (existing == null) {
        learningRows.add({
          'id': item['topicId'] ?? category,
          'category': category,
          'count': 1,
          'examples': [item],
        });
      } else {
        existing['count'] = (existing['count'] as int? ?? 0) + 1;
        (existing['examples'] as List).add(item);
      }
    }
    await save();
  }

  List<Map<String, dynamic>> writingTopics(Course course) {
    if (course.original) return topics;
    final names = <String>{};
    for (final row in corrections.where(course.includes)) {
      for (final topic in (row['topics'] as List? ?? []).whereType<Map>()) {
        if (topic['category'] is String) names.add(topic['category']);
      }
    }
    return [
      for (final name in names) {'category': name},
    ];
  }

  bool hasSavedWords(Map<String, dynamic> row) =>
      row['correct'] is bool && row['lemmaIds'] is List;

  // Older scores can only be linked while their exact session still exists.
  Map<String, Map<String, dynamic>> sessionExercises(
    Course course, [
    Map<String, dynamic>? next,
  ]) {
    final result = <String, Map<String, dynamic>>{};
    for (final state in [data[course.sessionKey], next]) {
      if (state is! Map || state['items'] is! List) continue;
      for (final item
          in (state['items'] as List).whereType<Map<String, dynamic>>()) {
        if (course.includes(item) &&
            item['id'] is String &&
            item['question'] is String) {
          result[item['id']] = item;
        }
      }
    }
    return result;
  }

  // Save the generated exercise with its score, never the learner's answer.
  Future<void> savePractice(
    Map<String, dynamic>? session, {
    Map<String, dynamic>? attempt,
    bool replace = false,
    Course course = Course.englishGerman,
  }) async {
    final owner = data;
    final old = owner[course.sessionKey];
    final previous = owner['attempts'];
    final items = sessionExercises(course, session);
    final rows = attempts;
    if (attempt != null) {
      attempt = {...attempt, 'course': course.id};

      final index = rows.indexWhere(
        (r) => course.includes(r) && r['id'] == attempt!['id'],
      );
      if (index < 0) {
        if (attempt['correct'] != null) rows.add(attempt);
      } else if (replace) {
        if (attempt['correct'] == null) {
          rows.removeAt(index);
        } else {
          rows[index] = {
            ...attempt,
            if (hasSavedWords(rows[index]) && !hasSavedWords(attempt))
              'lemmaIds': rows[index]['lemmaIds'],
            'date': rows[index]['date'],
            'assisted': rows[index]['assisted'],
          };
        }
      }
    }
    for (final row in rows) {
      if (!course.includes(row) || row['exercise'] != null) continue;
      final item = items[row['exerciseId'] ?? row['id']];
      if (item != null) row['exercise'] = item;
    }
    owner['attempts'] = rows;
    owner[course.sessionKey] = session;
    try {
      await save();
    } catch (_) {
      owner[course.sessionKey] = old;
      owner['attempts'] = previous;
      rethrow;
    }
  }

  Future<void> addAttempt(
    String exerciseId,
    bool correct,
    String category,
  ) async {
    final rows = (data['attempts'] as List).cast<Map<String, dynamic>>();
    if (rows.any((row) => row['id'] == exerciseId)) return;
    rows.add({
      'id': exerciseId,
      'exerciseId': exerciseId,
      'correct': correct,
      'category': category,
      'date': DateTime.now().toIso8601String(),
    });
    await save();
  }
}

class PracticeExercise {
  const PracticeExercise({
    required this.id,
    required this.topicId,
    required this.type,
    required this.category,
    required this.question,
    required this.answer,
    required this.alternatives,
    required this.hint,
    required this.explanation,
    required this.completeSentence,
    required this.difficulty,
  });
  final String id,
      topicId,
      type,
      category,
      question,
      answer,
      hint,
      explanation,
      completeSentence;
  final List<String> alternatives;
  final String difficulty;
  bool accepts(String value) => [
    answer,
    ...alternatives,
  ].any((a) => a.trim().toLowerCase() == value.trim().toLowerCase());
  Map<String, dynamic> toJson() => {
    'id': id,
    'topicId': topicId,
    'type': type,
    'category': category,
    'question': question,
    'answer': answer,
    'alternatives': alternatives,
    'hint': hint,
    'explanation': explanation,
    'completeSentence': completeSentence,
    'difficulty': difficulty,
  };
}
