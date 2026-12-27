import 'package:material_ui/material_ui.dart';
import 'course.dart';
import 'topic_names.dart';
import 'learning_store.dart';
import 'proficiency.dart';

// Rebuild on demand from existing records. No extra analytics data or requests.
class ProgressTrends extends StatelessWidget {
  const ProgressTrends(this.store, this.course, {super.key});
  final LearningStore store;
  final Course course;

  @override
  Widget build(BuildContext context) => ExpansionTile(
    tilePadding: EdgeInsets.zero,
    title: const Text('Last four weeks · all levels'),
    children: [_Weeks(store, course)],
  );
}

class _Weeks extends StatelessWidget {
  const _Weeks(this.store, this.course);
  final LearningStore store;
  final Course course;
  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final dates = List.generate(5, (i) => DateTime(now.year, now.month, now.day-27+7*i));
    final practice = store.attempts.where(course.includes).toList();
    final write = store.corrections.where(course.includes).toList();
    final terms = <String>{};
    final quality = <double?>[], mistakes = <double?>[], vocabulary = <double?>[];
    final solo = <double?>[], help = <double?>[];
    final topics = <String, List<double?>>{};
    DateTime? day(RecordMap row) => DateTime.tryParse(row['date'].toString())?.toLocal();
    void credit(RecordMap row) {
      final list = row['lemmaIds'];
      if (list is List) { terms.addAll(list.whereType<String>()); }
    }
    for (final row in practice) {
      if (day(row)?.isBefore(dates.first) == true) { credit(row); }
    }
    for (var i=0; i<4; i++) {
      bool within(RecordMap row) {
        final d = day(row);
        return d != null && !d.isBefore(dates[i]) && d.isBefore(dates[i+1]);
      }
      final week = practice.where(within).toList();
      final p = Profile(week.where((row) => row['independent'] == true && row['assisted'] == false).toList());
      quality.add(p.count == 0 ? null : p.total);
      solo.add(week.where((row) => row['independent'] == true && row['assisted'] == false).length.toDouble());
      help.add(week.where((row) => row['assisted'] == true).length.toDouble());
      for (final row in week) {
        credit(row);
        if (row['correct'] == false && row['category'] is String) {
          final series = topics.putIfAbsent(topicName(row['category']), () => List<double?>.filled(4, 0));
          series[i] = series[i]! + 1;
        }
      }
      vocabulary.add(terms.isEmpty ? null : terms.length.toDouble());
      var words = 0, errors = 0;
      for (final row in write.where(within)) {
        words += row['words'] as int;
        errors += row['mistakes'] as int;
      }
      mistakes.add(words == 0 ? null : errors*100/words);
    }
    double sum(List<double?> a) => a.fold<double>(0, (v,n) => v+(n??0.0));
    final common = topics.entries.toList()..sort((a,b) => sum(b.value).compareTo(sum(a.value)));
    Widget chart(String name, List<double?> values, {double? max}) {
      final scale = max ?? values.fold<double>(1, (a,b) => (b??0)>a ? b! : a);
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(name, style: Theme.of(context).textTheme.titleMedium),
          for (var i=0; i<4; i++)
            Row(children: [
              SizedBox(width: 64, child: Text('${dates[i].day}/${dates[i].month}')),
              Expanded(child: LinearProgressIndicator(value: (values[i]??0)/scale)),
              SizedBox(width: 72, child: Text(values[i]?.toStringAsFixed(max == null ? 0 : 1) ?? '—', textAlign: TextAlign.end)),
            ]),
        ]),
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Each date starts a seven-day period. A dash means no rating or word data.'),
      chart('Independent quality (%)', quality, max: 100),
      chart('Distinct base words to date (estimate)', vocabulary),
      chart('Independent translations', solo),
      chart('Answers with help', help),
      if (mistakes.any((n) => n != null))
        chart('Write mistakes per 100 words', mistakes, max: mistakes.fold<double>(1,(a,b) => (b??0)>a ? b! : a)),
      for (final entry in common.take(3))
        chart('Practice errors · ${entry.key}', entry.value),
    ]);
  }
}
