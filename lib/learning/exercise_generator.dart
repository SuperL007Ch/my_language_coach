import 'learning_store.dart';

/// Builds only internally consistent, constrained exercises from known topics.
/// Legacy free-form rows are deliberately ignored because their fields may have
/// been produced by older, mismatched generation code.
class ExerciseGenerator {
  static List<PracticeExercise> fromTopics(List<Map<String, dynamic>> topics) {
    final result = <PracticeExercise>[];
    for (final topic in topics) {
      final category = topic['category']?.toString() ?? '';
      final spec = _templates[category];
      if (spec == null) continue;
      final id =
          '${topic['id']}-${result.length}-${DateTime.now().microsecondsSinceEpoch}';
      result.add(
        PracticeExercise(
          id: id,
          topicId: topic['id'].toString(),
          type: 'fill_blank',
          category: category,
          question: spec.question,
          answer: spec.answer,
          alternatives: spec.alternatives,
          hint: spec.hint,
          explanation: spec.explanation,
          completeSentence: spec.completeSentence,
          difficulty: 'B1',
        ),
      );
    }
    return result;
  }
}

class _Template {
  const _Template(
    this.question,
    this.answer,
    this.completeSentence,
    this.explanation,
    this.hint,
  );
  final String question, answer, completeSentence, explanation, hint;
  final List<String> alternatives = const [];
}

const _templates = <String, _Template>{
  'Verb conjugation': _Template(
    'Complete the sentence using arbeiten in Präteritum.\n\nGestern ___ wir gemeinsam an dem Projekt.',
    'arbeiteten',
    'Gestern arbeiteten wir gemeinsam an dem Projekt.',
    'Arbeiten is a regular verb. The first-person plural Präteritum form is arbeiteten.',
    'Use the regular Präteritum stem arbeit- with the wir ending -en.',
  ),
  'Tenses': _Template(
    'Complete the sentence using arbeiten in Präteritum.\n\nGestern ___ wir gemeinsam an dem Projekt.',
    'arbeiteten',
    'Gestern arbeiteten wir gemeinsam an dem Projekt.',
    'Arbeiten is a regular verb. The first-person plural Präteritum form is arbeiteten.',
    'Use the regular Präteritum stem arbeit- with the wir ending -en.',
  ),
  'Articles and gender': _Template(
    'Complete the sentence with the feminine accusative article.\n\nIch sehe ___ neue Idee.',
    'eine',
    'Ich sehe eine neue Idee.',
    'Idee is feminine. As the direct object, it takes the accusative article eine.',
    'Idee is feminine and is the direct object of sehe.',
  ),
  'Dativ': _Template(
    'Complete the sentence with the dative article for Nachbar.\n\nWir helfen ___ freundlichen Nachbarn.',
    'dem',
    'Wir helfen dem freundlichen Nachbarn.',
    'Helfen takes the dative. Nachbar is masculine, so the article is dem and the noun takes -n.',
    'Helfen takes the dative; Nachbar is masculine.',
  ),
  'Akkusativ': _Template(
    'Complete the sentence with the masculine accusative article.\n\nSie bestellt ___ warmen Tee.',
    'einen',
    'Sie bestellt einen warmen Tee.',
    'Tee is masculine and is the direct object, so it takes einen.',
    'Tee is masculine and the object of bestellt.',
  ),
  'Word order': _Template(
    'Put the separable verb anrufen in the correct position.\n\nMorgen ___ ich meine Kollegin an.',
    'rufe',
    'Morgen rufe ich meine Kollegin an.',
    'In a main clause the conjugated verb is second; the separable prefix an goes to the end.',
    'After the fronted time word, put the conjugated verb second.',
  ),
};
