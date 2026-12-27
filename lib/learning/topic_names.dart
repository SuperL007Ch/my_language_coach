// Display aliases only. Never change stored labels or the original exercise.
String topicName(dynamic raw) {
  final label = raw?.toString().trim() ?? '';
  return switch (label.toLowerCase()) {
    'wortwahl' || 'word choice' => 'Word choice',
    'kasus und artikel' || 'case and articles' => 'Case and articles',
    'rechtschreibung' || 'spelling' => 'Spelling',
    'zeichensetzung' || 'interpunktion' || 'punctuation' => 'Punctuation',
    'grammatik' || 'grammar' => 'Grammar',
    'wortstellung' || 'word order' => 'Word order',
    'satzbau' || 'sentence structure' => 'Sentence structure',
    '' => 'Other',
    _ => label,
  };
}

Map<String,dynamic> displayRecord(Map<String,dynamic> source) => {
  ...source,
  if (source.containsKey('category')) 'category': topicName(source['category']),
  if (source['topics'] is List)
    'topics': [
      for (final topic in (source['topics'] as List).whereType<Map>())
        {...Map<String,dynamic>.from(topic), 'category':topicName(topic['category'])},
    ],
};
