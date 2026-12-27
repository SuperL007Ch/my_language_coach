import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:my_language_coach/learning/course.dart';
import 'package:my_language_coach/learning/learning_store.dart';
import 'package:my_language_coach/learning/proficiency.dart';
import 'package:my_language_coach/learning/topic_names.dart';
import 'package:my_language_coach/learning/translation_summary.dart';
import 'learning_store_test.dart' show MemoryPersistence;
import 'proficiency_test.dart' show example;

void main() {
  test('Normalise topic labels only on display copies', () {
    final original = {'category':'Wortwahl','topics':[{'category':'Rechtschreibung'}]};
    final copy = displayRecord(original);
    expect(copy['category'], 'Word choice');
    expect(copy['topics'].first['category'], 'Spelling');
    expect(topicName('Kasus und Artikel'), topicName('Case and articles'));
    expect(original['category'], 'Wortwahl');
    expect((original['topics'] as List).first['category'], 'Rechtschreibung');
  });

  test('Show activity and percentage gaps independently', () async {
    final store = LearningStore(persistence: MemoryPersistence());
    await store.openFor('a');
    store.data['attempts'] = List.generate(45,example);
    final r = ProgressReport(store,Course.englishGerman);
    expect(remaining(r),'5 more translations  ·  1 more practice day');
    expect(gapTo(81,85),'4.0 points short');
    expect(gapTo(85,85),'Target met');
    expect(r.higher.count,0);
  });

  testWidgets('Only fresh, independent C1 translations rank C1 skills on a phone', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(375,812);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final store = LearningStore(persistence: MemoryPersistence());
    await store.openFor('a');
    store.data['attempts'] = [
      ...List.generate(10,example),
      for (var i=10;i<16;i++)
        {...example(i),'taskLevel':'C1','assisted':i==15,'skills':[3,4,3,3,2,3]},
      {...example(10),'taskLevel':'C1'},
    ];
    final r = ProgressReport(store,Course.englishGerman);
    expect(r.profile.count,10);
    expect(r.higher.count,5);
    await t.pumpWidget(MaterialApp(home:Scaffold(
      body:SingleChildScrollView(child: TranslationSummary(r)),
    )));
    expect(find.text('C1 · Practise first'),findsOneWidget);
    expect(find.textContaining('Natural expression  50.0%'),findsOneWidget);
    expect(find.textContaining('Vocabulary  100.0%'),findsOneWidget);
    expect(t.takeException(),isNull);
  });
}
