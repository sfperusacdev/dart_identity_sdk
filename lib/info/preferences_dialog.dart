import 'package:dart_identity_sdk/info/preferences_page.dart';
import 'package:flutter/material.dart';

Future<void> showDomainPreferencesDialog(BuildContext context) async {
  await Navigator.of(context).push<void>(
    MaterialPageRoute(builder: (_) => const PreferencesPage()),
  );
}
