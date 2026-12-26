import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:my_language_coach/learning/discussion.dart';

void main() {
  for (final width in [1400, 375]) {
    testWidgets('Discussion starts at the top and resizes at width $width', (
      t,
    ) async {
      t.view.physicalSize = Size(width.toDouble(), 840);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ExerciseDiscussion(
              exercise: const {
                'question': 'Prices fell.',
                'referenceAnswer': 'Die Preise sanken.',
              },
              answer: 'Sie sanken.',
              feedback: null,
              turns: [
                {'question': 'Why?', 'reply': 'Past tense.'},
              ],
              ask: (_) async => {'reply': 'More details. ' * 60},
              close: () {},
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      final top = t.getTopLeft(find.text('Original'));
      final discussion = t.getTopLeft(find.text('Discussion'));
      expect(
        top.dy - t.getBottomLeft(find.text('Back to exercise')).dy,
        inInclusiveRange(0, 95),
      );
      if (width > 900) {
        expect(discussion.dx, greaterThan(top.dx + 350));
        expect(discussion.dy, lessThan(105));
      } else {
        expect(discussion.dy, greaterThan(top.dy));
      }
      double? size() =>
          t.widget<EditableText>(find.text('Past tense.')).style.fontSize;
      final initial = width > 900 ? 20.0 : 18.0;
      expect(size(), initial);
      await t.tap(find.byTooltip('Larger text'));
      await t.pumpAndSettle();
      expect(size(), initial + 2);
      await t.enterText(find.byType(TextField), 'How?');
      await t.pump();
      await t.tap(find.byTooltip('Send question'));
      await t.pumpAndSettle();
      expect(find.text('How?').hitTestable(), findsOneWidget);
      expect(find.byType(TextField).hitTestable(), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }
}
