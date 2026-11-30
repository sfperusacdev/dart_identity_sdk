import 'dart:async';

import 'package:dart_identity_sdk/widgets/query/query_controller.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final fails in [false, true]) {
    test('ignores pending ${fails ? 'error' : 'result'} after close', () async {
      final initial = Completer<int>();
      final pending = Completer<int>();
      var calls = 0;
      var updates = 0;
      var decisions = 0;
      final controller = QueryController<int, void>(
        fetchCallback: (_) => ++calls == 1 ? initial.future : pending.future,
        onDataLoadDecision: (_) {
          decisions++;
          return true;
        },
        onUpdate: (_) => updates++,
      );
      final request = controller.refresh();
      await controller.close();
      initial.complete(1);
      if (fails) {
        pending.completeError(StateError('late failure'));
      } else {
        pending.complete(2);
      }
      await request;
      await controller.refresh(silent: false);
      expect(calls, 2);
      expect(updates, 0);
      expect(decisions, 0);
    });
  }

  test('only the latest request updates data', () async {
    final first = Completer<int>();
    final second = Completer<int>();
    var calls = 0;
    final updates = <int>[];
    final controller = QueryController<int, void>(
      fetchCallback: (_) => ++calls == 1 ? first.future : second.future,
      onUpdate: updates.add,
    );
    addTearDown(controller.close);
    final request = controller.refresh();
    second.complete(2);
    await request;
    first.complete(1);
    await Future<void>.value();
    expect(controller.data, 2);
    expect(updates, [2]);
  });

  test('load decision may close the controller', () async {
    final pending = Completer<int>();
    var updates = 0;
    late QueryController<int, void> controller;
    controller = QueryController<int, void>(
      fetchCallback: (_) => pending.future,
      onDataLoadDecision: (_) {
        controller.close();
        return true;
      },
      onUpdate: (_) => updates++,
    );
    final request = controller.refresh();
    pending.complete(1);
    await request;
    expect(controller.isClosed, isTrue);
    expect(updates, 0);
  });
}
