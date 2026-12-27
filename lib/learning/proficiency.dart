import 'course.dart';
import 'course_levels.dart';
import 'learning_store.dart';
import 'subjects.dart';

typedef RecordMap = Map<String, dynamic>;
const levels = ['A1', 'A2', 'B1', 'B2', 'C1', 'C2'];
const measures = [
  'Grammar', 'Vocabulary', 'Sentence structure', 'Meaning and nuance',
  'Natural expression', 'Spelling and punctuation',
];
const advice = [
  'Check agreement, verb forms and case before submitting.',
  'Choose words that fit the context, especially verbs and fixed expressions.',
  'Practise connecting clauses and vary sentence openings.',
  'Check for lost qualifiers, negation, implied meaning and changes in tone.',
  'Read your answer aloud. Rephrase anything that follows the source too literally.',
  'Check accents, capitals, word endings and commas.',
];
const weights = [20, 15, 15, 25, 15, 10];

bool validRatings(dynamic scores) =>
    scores is List && scores.length == 6 &&
    scores.every((v) => v is int && v >= 0 && v <= 4);

String questionKey(dynamic text) => text is String
    ? text.toLowerCase().replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' ').trim()
    : '';

class Profile {
  Profile(List rows) {
    for (final row in rows) {
      if (row is! Map || !validRatings(row['skills'])) { continue; }
      for (var i = 0; i < 6; i++) {
        sums[i] += row['skills'][i] as int;
      }
      count++;
    }
  }
  int count = 0;
  final sums = List<int>.filled(6, 0);
  double at(int i) => count == 0 ? 0 : sums[i] * 25 / count;
  double get total => count == 0 ? 0 :
      List.generate(6, (i) => sums[i] * weights[i]).reduce((a,b) => a+b) / (4*count);
  int get weakest => sums.indexOf(sums.reduce((a,b) => a < b ? a : b));
  bool get passed => count == 15 && total >= 75 && at(3) >= 70;
}

class ProgressReport {
  ProgressReport(this.store, this.course) : level = courseLevel(store, course) {
    final ordered = store.attempts.where(course.includes).toList()
      ..sort((a,b) => a['date'].toString().compareTo(b['date'].toString()));
    for (final row in ordered) {
      final item = row['exercise'];
      if (item is! Map) { continue; }
      final key = questionKey(item['question']);
      if (key.isEmpty || !seen.add(key)) { continue; }
      final when = DateTime.tryParse(row['date'].toString());
      if (row['independent'] != true ||
          row['assisted'] != false || row['correct'] is! bool ||
          item['stage'] == 'word' || when == null ||
          !validRatings(row['skills'])) { continue; }
      if (row['taskLevel'] == level) { eligible.add(row); }
      if (next != null && row['taskLevel'] == next) { harder.add(row); }
    }
    recent = eligible.reversed.take(50).toList();
    for (final row in recent) {
      days.add(DateTime.parse(row['date']).toLocal().toIso8601String().split('T').first);
      final topic = row['exercise']['subject'];
      if (topic is String && subjects.contains(topic)) { coverage.add(topic); }
    }
    profile = Profile(recent);
  }
  final LearningStore store;
  final Course course;
  final String level;
  final seen = <String>{}, days = <String>{}, coverage = <String>{};
  final harder = <RecordMap>[];
  Profile get higher => Profile(harder.reversed.take(50).toList());
  final eligible = <RecordMap>[];
  late final List<RecordMap> recent;
  late final Profile profile;

  String? get next {
    final i = levels.indexOf(level);
    return i < 0 || i == levels.length-1 ? null : levels[i+1];
  }
  bool get ready => next != null && recent.length == 50 && days.length >= 10 &&
      coverage.length >= 4 && profile.total >= 85 && profile.at(profile.weakest) >= 70;
  String get key => 'assessment-v1:${course.id}:$level';
  RecordMap? get active => store.data[key] as RecordMap?;
  List get results => store.data['$key:results'] as List? ?? const [];
  bool get passed => results.isNotEmpty && Profile(results.last['rows']).passed;
  bool get adaptive => store.data['preferences']['adaptive:${course.id}'] != false;
  int get stretch {
    if (!adaptive || next == null || level == 'A1') { return 0; }
    if (passed) { return 3; }
    if (ready) { return 2; }
    if (recent.length < 10 || profile.total < 75) { return 0; }
    final rotation = store.data['preferences'][course.rotationKey] as int? ?? 0;
    return (profile.total >= 85 ? 1 : 0) + rotation % 2;
  }
  String? get focus => profile.count >= 5 && profile.at(profile.weakest) < 95
      ? measures[profile.weakest] : null;
}
