import 'package:devops_quiz/widgets/whats_new_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final size in [const Size(320, 568), const Size(900, 900)]) {
    testWidgets('release sheet shows only 1.10.6 highlights at $size', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showWhatsNew(context),
                child: const Text('Open highlights'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open highlights'));
      await tester.pumpAndSettle();

      expect(find.text('DevOps Quiz 1.10.6'), findsOneWidget);
      const highlights = [
        'Festival welcome screens',
        'Seasonal Android icons',
        'National-day flags',
        'More puzzle levels',
        'Achievement milestones',
      ];
      expect(
        tester.widget<ListView>(find.byType(ListView)).semanticChildCount,
        highlights.length,
      );
      for (final title in highlights) {
        await tester.scrollUntilVisible(
          find.text(title),
          180,
          scrollable: find.byType(Scrollable).last,
        );
        expect(find.text(title), findsOneWidget);
        expect(tester.takeException(), isNull);
      }

      await tester.tap(find.text('Got it'));
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
