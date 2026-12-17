import 'package:dart_identity_sdk/kdialogs/kdialogs.dart';
import 'package:dart_identity_sdk/widgets/text/common.dart';
import 'package:dart_identity_sdk/widgets/text/simple_text_select.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final required in [true, false]) {
    for (final value in ['', '   ', 'Grupo A']) {
      testWidgets('required=$required con valor "$value"', (tester) async {
        final formKey = GlobalKey<FormState>();
        final controller = TextEditingCController.withText(value);
        await tester.pumpWidget(MaterialApp(
          home: Scaffold(
            body: Form(
              key: formKey,
              child: CustomBasicSelectFormField<StringOption>(
                controller: controller,
                options: const [StringOption('Grupo A')],
                required: required,
              ),
            ),
          ),
        ));

        expect(
          formKey.currentState!.validate(),
          !required || value.trim().isNotEmpty,
        );
        await tester.pump();
      });
    }
  }
}
