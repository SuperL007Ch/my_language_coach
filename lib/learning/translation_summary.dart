import 'package:material_ui/material_ui.dart';
import 'proficiency.dart';

String percent(double value) => '${value.toStringAsFixed(1)}%';

String gapTo(double actual, int target) {
  if (actual >= target) { return 'Target met'; }
  final gap = target - actual;
  return '${gap < 0.1 ? "<0.1" : gap.toStringAsFixed(1)} points short';
}

List<int> ranked(Profile p) => List<int>.generate(6, (i) => i)
  ..sort((a,b) {
    final order = p.sums[a].compareTo(p.sums[b]);
    return order == 0 ? a.compareTo(b) : order;
  });

String remaining(ProgressReport r) {
  final list = <String>[];
  void add(int amount, String label) {
    if (amount > 0) { list.add('$amount more $label${amount == 1 ? "" : "s"}'); }
  }
  add(50-r.profile.count,'translation');
  add(10-r.days.length,'practice day');
  add(4-r.coverage.length,'subject');
  return list.isEmpty ? 'Activity goals met' : list.join('  ·  ');
}

class TranslationSummary extends StatelessWidget {
  const TranslationSummary(this.r, {super.key});
  final ProgressReport r;

  @override
  Widget build(BuildContext context) {
    final p = r.profile;
    final next = r.next;
    final ThemeData theme = Theme.of(context);
    final colors = theme.colorScheme;
    final last = r.results.isEmpty ? null : Profile(r.results.last['rows']);
    final stretch = r.higher;
    final direct = last ?? stretch;
    final unlocked = r.ready || r.active != null || r.passed;
    final title = next == null ? 'C2 · Highest practice level'
        : r.passed ? 'Ready for $next practice'
        : r.active != null ? '$next assessment in progress'
        : r.ready ? '$next assessment unlocked'
        : '${r.level} → $next  ·  What’s left?';
    final below = ranked(p).where((i) => p.at(i)<70).toList();
    final count = p.count;
    final body = theme.textTheme.bodyLarge?.copyWith(height: 1.4);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      DecoratedBox(
        decoration: BoxDecoration(color: colors.primaryContainer, borderRadius: BorderRadius.circular(16)),
        child: Padding(padding: const EdgeInsets.all(18), child: Column(
          crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700, color: colors.onPrimaryContainer)),
            const SizedBox(height:8),
            if (next != null && !unlocked)
              Text(remaining(r), style: body),
            if (r.active != null)
              Text('${(r.active!["rows"] as List).length} of 15 submitted. Resume below.', style: body),
            if (count > 0) ...[
              const SizedBox(height:8),
              Text('${r.level} quality  ${percent(p.total)}${next == null || unlocked ? "" : "  /  85% goal · ${gapTo(p.total,85)}"}', style: body),
              if (!unlocked && next != null)
                Text(below.isEmpty ? 'All six skills meet the 70% minimum.'
                    : 'Below 70% · ${below.map((i) => "${measures[i]} ${percent(p.at(i))}").join(", ")}', style: body),
            ],
            const SizedBox(height:8),
            Text('$count / 50 independent ${r.level} translations · across all dates'),
            if (r.course.id.contains('la')) const Text('Latin levels are approximate.'),
            if (count == 0)
              const Text('Complete a fresh translation without hints. Older scores without skill ratings stay in Activity.'),
          ],
        )),
      ),
      if (next != null && direct.count > 0) ...[
        const SizedBox(height:14),
        Text(last != null ? 'Latest $next assessment' : '$next practice · ${direct.count} rated translations',
          style: theme.textTheme.titleLarge),
        Text(last == null ? '${percent(direct.total)} overall · These harder tasks give an early indication only.'
            : 'Overall ${percent(last.total)} / 75% · ${gapTo(last.total,75)}\nMeaning ${percent(last.at(3))} / 70% · ${gapTo(last.at(3),70)}', style:body),
        SkillView(direct, next),
      ] else if (next != null && !r.passed) ...[
        const SizedBox(height:12),
        Text('No saved $next ratings yet. ${r.level} scores show when you can take the assessment. '
            'Only $next tasks show how you perform at $next.', style: body),
      ],
      if (count > 0 && direct.count < 5) ...[
        const SizedBox(height:12),
        SkillView(p, r.level),
      ] else if (count > 0)
        ExpansionTile(tilePadding: EdgeInsets.zero, title: Text('Compare with ${r.level} practice'),
          children: [SkillView(p, r.level)]),
      if (next != null && !unlocked)
        ExpansionTile(tilePadding: EdgeInsets.zero, title: Text('How to unlock the $next assessment'),
          children: [
            Text('$count/50 translations · ${r.days.length}/10 days · ${r.coverage.length}/4 subjects. '
              'Aim for 85% overall and 70% in every skill. Hints, repeats, single words and similar exercises are excluded. '
              'Passing requires 75% overall and 70% for meaning on 15 new $next tasks. These are app targets for written translation only.'),
          ]),
    ]);
  }
}

class SkillView extends StatelessWidget {
  const SkillView(this.p, this.level, {super.key});
  final Profile p;
  final String level;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final order = ranked(p);
    final low = order.first, high = order.last;
    final tied = p.sums[low] == p.sums[high];
    Widget insight(int index, String label, bool focus) {
      final names = order.where((i) => p.sums[i]==p.sums[index]).map((i) => measures[i]).join(' · ');
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(14),
          color: focus ? colors.tertiaryContainer : colors.secondaryContainer),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('$level · $label', style: theme.textTheme.titleMedium),
          const SizedBox(height:6),
          Text('$names  ${percent(p.at(index))}', style: theme.textTheme.titleLarge),
          if (focus) ...[
            const SizedBox(height:6),
            Text(advice[index], style: theme.textTheme.bodyLarge),
          ],
        ]),
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SizedBox(height:8),
      if (p.count<5)
        Text('Complete ${5-p.count} more independent $level translations to compare strengths and weaknesses.')
      else if (tied)
        Text('All six $level skills are tied at ${percent(p.total)}. No single weakness stands out.')
      else
        LayoutBuilder(builder: (context, bounds) {
          final first = insight(low, p.at(low)>=85 ? 'Lowest score' : 'Practise first',true);
          final second = insight(high, 'Strongest score',false);
          if (bounds.maxWidth < 650) {
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [first, const SizedBox(height:10), second]);
          }
          return IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [Expanded(child:first), const SizedBox(width:12), Expanded(child:second)]));
        }),
      ExpansionTile(tilePadding: EdgeInsets.zero, title: Text('All six $level skills · lowest first'),
        children: [
          for (final i in order) Padding(padding: const EdgeInsets.only(bottom:12),
            child: Column(children: [
              Row(children: [Expanded(child:Text(measures[i], style:theme.textTheme.bodyLarge)),
                Text(percent(p.at(i)), style:theme.textTheme.titleMedium)]),
              const SizedBox(height:4),
              LinearProgressIndicator(value:p.at(i)/100,minHeight:7),
            ])),
        ]),
    ]);
  }
}
