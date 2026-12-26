class CorrectionException implements Exception {
  const CorrectionException(this.message);
  final String message;
}

class CorrectionResult {
  const CorrectionResult({
    required this.correctedText,
    required this.improvedText,
    required this.polishedText,
    required this.mistakes,
    required this.styleSuggestions,
    required this.vocabulary,
    required this.exercises,
    this.selectedModel = 'Unknown',
    this.backendMs = 0,
  });
  final String correctedText, improvedText, polishedText;
  final List<GrammarMistake> mistakes;
  final List<StyleSuggestion> styleSuggestions;
  final List<VocabularyItem> vocabulary;
  final List<LearningExercise> exercises;
  final String selectedModel;
  final int backendMs;

  factory CorrectionResult.fromJson(Object? value) {
    if (value is! Map<String, dynamic>) {
      throw const CorrectionException('The service returned invalid data.');
    }
    try {
      return CorrectionResult(
        correctedText: _string(value, 'correctedText'),
        improvedText: _string(value, 'improvedText'),
        polishedText: _string(value, 'polishedText'),
        mistakes: _list(value, 'mistakes', GrammarMistake.fromJson),
        styleSuggestions: _list(
          value,
          'styleSuggestions',
          StyleSuggestion.fromJson,
        ),
        vocabulary: _optionalList(value, 'vocabulary', VocabularyItem.fromJson),
        exercises: _optionalList(value, 'exercises', LearningExercise.fromJson),
        selectedModel: value['selectedModel'] is String
            ? value['selectedModel'] as String
            : 'Unknown',
        backendMs: value['backendMs'] is int ? value['backendMs'] as int : 0,
      );
    } on FormatException {
      throw const CorrectionException('The service returned invalid data.');
    }
  }
}

List<T> _optionalList<T>(
  Map<String, dynamic> map,
  String key,
  T Function(Object?) parse,
) {
  if (!map.containsKey(key)) return const [];
  return _list(map, key, parse);
}

String _string(Map<String, dynamic> map, String key) {
  final value = map[key];
  if (value is! String) throw FormatException('Invalid $key');
  return value;
}

List<T> _list<T>(
  Map<String, dynamic> map,
  String key,
  T Function(Object?) parse,
) {
  final value = map[key];
  if (value is! List) throw FormatException('Invalid $key');
  return value.map(parse).toList(growable: false);
}

Map<String, dynamic> _object(Object? value) {
  if (value is Map<String, dynamic>) return value;
  throw const FormatException('Invalid item');
}

class GrammarMistake {
  const GrammarMistake({
    required this.original,
    required this.correction,
    required this.category,
    required this.explanation,
    required this.grammarRule,
  });
  final String original, correction, category, explanation, grammarRule;
  factory GrammarMistake.fromJson(Object? value) {
    final m = _object(value);
    return GrammarMistake(
      original: _string(m, 'original'),
      correction: _string(m, 'correction'),
      category: _string(m, 'category'),
      explanation: _string(m, 'explanation'),
      grammarRule: _string(m, 'grammarRule'),
    );
  }
}

class StyleSuggestion {
  const StyleSuggestion({
    required this.original,
    required this.suggestion,
    required this.explanation,
  });
  final String original, suggestion, explanation;
  factory StyleSuggestion.fromJson(Object? value) {
    final m = _object(value);
    return StyleSuggestion(
      original: _string(m, 'original'),
      suggestion: _string(m, 'suggestion'),
      explanation: _string(m, 'explanation'),
    );
  }
}

class VocabularyItem {
  const VocabularyItem({
    required this.word,
    required this.englishMeaning,
    required this.exampleSentence,
  });
  final String word, englishMeaning, exampleSentence;
  factory VocabularyItem.fromJson(Object? value) {
    final m = _object(value);
    return VocabularyItem(
      word: _string(m, 'word'),
      englishMeaning: _string(m, 'englishMeaning'),
      exampleSentence: _string(m, 'exampleSentence'),
    );
  }
}

class LearningExercise {
  const LearningExercise({
    required this.type,
    required this.question,
    required this.exampleAnswer,
    required this.explanation,
  });
  final String type, question, exampleAnswer, explanation;
  factory LearningExercise.fromJson(Object? value) {
    final m = _object(value);
    return LearningExercise(
      type: _string(m, 'type'),
      question: _string(m, 'question'),
      exampleAnswer: _string(m, 'exampleAnswer'),
      explanation: _string(m, 'explanation'),
    );
  }
}
