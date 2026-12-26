import 'package:flutter_test/flutter_test.dart';
import 'package:my_language_coach/correction/correction_model.dart';

const valid = {
  'correctedText': 'Guten Tag.',
  'improvedText': 'Guten Tag.',
  'polishedText': 'Guten Tag.',
  'mistakes': <Object>[],
  'styleSuggestions': <Object>[],
};

void main() {
  test('parses the local ChatGPT correction response', () {
    final result = CorrectionResult.fromJson(valid);
    expect(result.correctedText, 'Guten Tag.');
    expect(result.mistakes, isEmpty);
    expect(result.vocabulary, isEmpty);
    expect(result.exercises, isEmpty);
  });

  test('parses grammar mistakes and style suggestions', () {
    final result = CorrectionResult.fromJson({
      ...valid,
      'correctedText': 'Heute habe ich eine App entwickelt.',
      'mistakes': [
        {
          'original': 'ein App',
          'correction': 'eine App',
          'category': 'Gender and case',
          'explanation': 'App is feminine, so it takes eine here.',
          'grammarRule': 'Feminine nouns use eine in the accusative.',
        },
      ],
      'styleSuggestions': [
        {
          'original': 'helfen, Deutsch zu lernen',
          'suggestion': 'beim Deutschlernen helfen',
          'explanation': 'This is a more concise professional phrasing.',
        },
      ],
    });
    expect(result.mistakes.single.correction, 'eine App');
    expect(
      result.styleSuggestions.single.suggestion,
      'beim Deutschlernen helfen',
    );
  });

  test('rejects invalid response shapes', () {
    expect(
      () => CorrectionResult.fromJson({
        ...valid,
        'mistakes': [{}],
      }),
      throwsA(isA<CorrectionException>()),
    );
  });
}
