import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ordering/core/widgets/base_screen.dart';

// On a small phone the keyboard makes the window shorter than BaseScreen's
// full-height layout's minimum: the header scrolls away. Text typed in the
// screen (Staff, Stock, Edit Menu, searches; all ListViews) must survive that,
// and the keyboard closing again.
void main() {
  testWidgets('full-height BaseScreen keeps typed text when the window gets short and tall again',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Future<void> height(double h) async {
      tester.view.physicalSize = Size(400, h);
      await tester.pumpAndSettle();
    }

    await height(800);
    await tester.pumpWidget(MaterialApp(
      home: BaseScreen(
        title: 'Staff',
        expandToFullHeight: true,
        child: ListView(children: const [TextField()]),
      ),
    ));
    await tester.enterText(find.byType(TextField), 'QA Helper');
    expect(find.text('Staff'), findsOneWidget);

    await height(400); // keyboard up: short layout
    expect(find.text('QA Helper'), findsOneWidget);
    expect(tester.getSize(find.byType(ListView)).height, greaterThan(300));
    await height(800); // keyboard down
    expect(find.text('QA Helper'), findsOneWidget);
    expect(tester.getTopLeft(find.text('Staff')).dy, lessThan(tester.getTopLeft(find.byType(ListView)).dy));
  });
}
