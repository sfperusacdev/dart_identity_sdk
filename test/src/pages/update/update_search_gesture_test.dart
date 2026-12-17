import 'package:dart_identity_sdk/src/pages/update/update_search_gesture.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('tap searches; three second hold reveals without searching',
      (tester) async {
    var searches = 0;
    var reveals = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: UpdateSearchGesture(
          onReveal: () => reveals++,
          child: OutlinedButton(
            onPressed: () => searches++,
            child: const Text('Buscar nuevamente'),
          ),
        ),
      ),
    ));
    final button = find.text('Buscar nuevamente');
    await tester.tap(button);
    expect(searches, 1);
    final gesture = await tester.startGesture(tester.getCenter(button));
    await tester.pump(const Duration(milliseconds: 2999));
    expect(reveals, 0);
    await tester.pump(const Duration(milliseconds: 1));
    expect(reveals, 1);
    await tester.pump(const Duration(seconds: 3));
    expect(reveals, 1);
    await gesture.up();
    await tester.pump();
    expect(searches, 1);
  });

  testWidgets('cancelled hold never reveals', (tester) async {
    var reveals = 0;
    await tester.pumpWidget(MaterialApp(
      home: UpdateSearchGesture(
        onReveal: () => reveals++,
        child: const SizedBox(width: 100, height: 100),
      ),
    ));
    final gesture = await tester.startGesture(const Offset(10, 10));
    await tester.pump(const Duration(seconds: 2));
    await gesture.cancel();
    await tester.pump(const Duration(seconds: 2));
    expect(reveals, 0);
  });
}
