import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:my_language_coach/learning/course.dart';
import 'package:my_language_coach/learning/course_levels.dart';
import 'package:my_language_coach/learning/learning_store.dart';
import 'package:my_language_coach/learning/level_panel.dart';
import 'package:my_language_coach/learning/proficiency.dart';
import 'package:my_language_coach/learning/subjects.dart';
import 'learning_store_test.dart' show MemoryPersistence;

RecordMap example(int n) => {
  'id': 'id$n', 'date': DateTime(2026,1,1+n~/5).toIso8601String(),
  'independent': true, 'assisted': false, 'course':'en-de', 'taskLevel':'B2',
  'exercise': {'question':'Question $n', 'subject': subjects[n%4]},
  'correct': true, 'skills':[4,4,4,4,4,4],
};

void main() {
  const course = Course.englishGerman;
  late LearningStore store;
  ProgressReport report() => ProgressReport(store, course);
  setUp(() async {
    store = LearningStore(persistence: MemoryPersistence());
    await store.openFor('a');
    store.data['attempts'] = List.generate(50, example);
  });

  test('weighted ratings, including exact threshold and minimum meaning', () {
    expect(Profile([{'skills':[4,0,0,0,0,0]}]).total,20);
    expect(Profile(List.filled(15,{'skills':[3,3,3,3,3,3]})).passed,isTrue);
    expect(Profile(List.filled(15,{'skills':[4,4,4,2,4,4]})).passed,isFalse);
    expect(Profile([{'skills':[3,3,3,3,3,8]}]).count,0);
  });

  test('first attempts only, separate directions, legacy and assisted answers excluded', () async {
    expect(report().ready,isTrue);
    final rows = store.data['attempts'] as List;
    rows[0]['assisted']=true;
    rows[1]['independent']=false;
    rows[2].remove('skills');
    rows[3]['taskLevel']='C1';
    rows[4]['course']='de-en';
    rows[5]['exercise']['stage']='word';
    rows[6]['exercise']['question']='QUESTION 7!';
    await store.save();
    await store.openFor('a');
    expect(report().profile.count,43);
    expect(report().ready,isFalse);
    expect(store.attempts.length,50);
    await store.openFor('b');
    expect(report().profile.count,0);
  });

  test('checks days, breadth, individual skills, opt-out and C2 ceiling', () {
    expect(report().stretch,2);
    store.data['preferences']['adaptive:en-de']=false;
    expect(report().stretch,0);
    final rows = store.data['attempts'] as List;
    for (final row in rows) {
      row['skills']=[4,4,4,4,2,4];
    }
    expect(report().profile.total,greaterThan(85));
    expect(report().ready,isFalse);
    expect(report().focus,'Natural expression');
    for (final row in rows) {
      row['skills']=[4,4,4,4,4,4];
      row['exercise']['subject']='Technology';
    }
    expect(report().ready,isFalse);
    for (var i=0;i<50;i++) {
      rows[i]['exercise']['subject']=subjects[i%4];
      rows[i]['date']=rows.first['date'];
    }
    expect(report().ready,isFalse);
    store.data['preferences']['level']='C2';
    expect(report().next,isNull);
  });

  testWidgets('assessment survives reopening, hides solutions and requires explicit promotion', (t) async {
    t.view.physicalSize = const Size(1000,1800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    var n=0;
    Future<RecordMap> request(String action, RecordMap body) async {
      expect(body['level'],'C1');
      if (action=='generate') {
        expect(body['assessment'],isTrue);
        return {'exercises': List.generate(5,(i) => {
          'id':'task${++n}', 'question':'Translate $n', 'course':'en-de',
          'subject':subjects[i], 'taskLevel':'C1', 'type':'Translation',
          'category':'Syntax', 'learningObjective':'Meaning', 'instructions':'Translate',
          'referenceAnswer':'Hidden answer', 'hint':'Secret clue', 'explanation':'Why',
          'evaluationCriteria':['Meaning'],
        })};
      }
      return {'verdict':'correct','skills':[4,4,4,4,4,4],'explanation':'Good'};
    }
    Future<void> tap(String label) async {
      await t.ensureVisible(find.text(label));
      await t.pumpAndSettle();
      await t.tap(find.text(label));
      await t.pumpAndSettle();
    }
    await t.pumpWidget(MaterialApp(home: Scaffold(body: AnimatedBuilder(
      animation:store, builder: (context,_) => SingleChildScrollView(child:LevelPanel(store,course,request)),
    ))));
    await tap('Start C1 assessment');
    for (var i=0;i<15;i++) {
      if (i==1) {
        await t.pageBack();
        await t.pumpAndSettle();
        await store.openFor('a');
        await t.pumpAndSettle();
        await tap('Resume C1 assessment');
      }
      if (i==5 || i==10) await tap('Prepare next set');
      expect(find.text('Hidden answer'),findsNothing);
      expect(find.text('Secret clue'),findsNothing);
      await t.enterText(find.byType(TextField),'private answer');
      await tap('Submit translation');
    }
    await tap('Return to Statistics');
    expect(report().passed,isTrue);
    expect(store.data.toString(),isNot(contains('private answer')));
    expect(store.attempts.length,50);
    expect(courseLevel(store,course),'B2');
    await tap('Move to C1 for new sets');
    expect(courseLevel(store,course),'C1');
  });
  testWidgets('preview works with no history and leaves the learner unchanged', (t) async {
    t.view.physicalSize = const Size(1000,1800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    store.data['attempts'] = <RecordMap>[];
    final before = store.data.toString();
    var n=0;
    Future<RecordMap> request(String action, RecordMap body) async {
      expect(body['level'],'C1');
      if (action=='generate') {
        expect(body['assessment'],isTrue);
        return {'exercises': List.generate(5,(i) => {
          'id':'task${++n}', 'question':'Translate $n', 'course':'en-de',
          'subject':subjects[i], 'taskLevel':'C1', 'type':'Translation',
          'category':'Syntax', 'learningObjective':'Meaning', 'instructions':'Translate',
          'referenceAnswer':'Hidden answer', 'hint':'Secret clue', 'explanation':'Why',
          'evaluationCriteria':['Meaning'],
        })};
      }
      return {'verdict':'correct','skills':[4,4,4,4,4,4],'explanation':'Good'};
    }
    Future<void> tap(String label) async {
      await t.ensureVisible(find.text(label));
      await t.pumpAndSettle();
      await t.tap(find.text(label));
      await t.pumpAndSettle();
    }
    await t.pumpWidget(MaterialApp(home: Scaffold(body: AnimatedBuilder(
      animation:store, builder: (context,_) => SingleChildScrollView(child:LevelPanel(store,course,request)),
    ))));
    expect(find.text('Start C1 assessment'), findsNothing);
    await tap('Try C1 assessment now');
    for (var i=0;i<15;i++) {
      if (i==5 || i==10) await tap('Prepare next set');
      expect(find.text('Hidden answer'),findsNothing);
      expect(find.text('Secret clue'),findsNothing);
      await t.enterText(find.byType(TextField),'private answer');
      await tap('Submit translation');
    }
    expect(find.textContaining('100.0% · Ready for C1 practice'), findsOneWidget);
    await tap('Return to Statistics');
    expect(store.data.toString(), before);
    expect(report().passed, isFalse);
    expect(report().active, isNull);
    expect(courseLevel(store,course), 'B2');
  });
}
