import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nodyslexia/customwigdets/keyboard_expanding_field.dart';

void main() {
  testWidgets('Only the focused field expands above the keyboard', (
    tester,
  ) async {
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                KeyboardExpandingField(
                  reservedHeight: 100,
                  child: TextField(key: Key('first'), obscureText: true),
                ),
                KeyboardExpandingField(
                  reservedHeight: 100,
                  child: TextField(key: Key('second')),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    final first = find.byKey(const Key('first'));
    final second = find.byKey(const Key('second'));
    final initialFirstHeight = tester.getSize(first).height;
    final initialSecondHeight = tester.getSize(second).height;

    await tester.enterText(first, 'password');
    tester.view.viewInsets = FakeViewPadding(
      bottom: 250 * tester.view.devicePixelRatio,
    );
    await tester.pumpAndSettle();

    expect(tester.getSize(first).height, greaterThan(initialFirstHeight));
    expect(tester.getSize(second).height, initialSecondHeight);
    expect(tester.widget<TextField>(first).maxLines, 1);

    await tester.enterText(second, 'search');
    await tester.pumpAndSettle();
    expect(tester.getSize(first).height, initialFirstHeight);
    expect(tester.getSize(second).height, greaterThan(initialSecondHeight));

    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    expect(tester.getSize(second).height, initialSecondHeight);
    expect(find.text('search'), findsOneWidget);
  });
}
