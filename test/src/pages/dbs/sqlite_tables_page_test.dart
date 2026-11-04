import 'package:dart_identity_sdk/sqlite/connection.dart';
import 'package:dart_identity_sdk/src/pages/dbs/sqlite_tables_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    LiteConnection.setDatabaseConfig(LiteDatabaseConfig.memory());
  });

  setUp(() async {
    final db = await LiteConnection.connect('sqlite_tables_test');
    await db.execute('CREATE TABLE entries (id INTEGER PRIMARY KEY, name TEXT)');
    final batch = db.batch();
    for (var i = 0; i < 60; i++) {
      batch.insert('entries', {'name': 'row-$i'});
    }
    await batch.commit(noResult: true);
  });

  tearDown(() => LiteConnection.closeIfConnected());

  testWidgets('searches across all rows and paginates 50 at a time', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SqliteTablesPage()));
    await _waitForDatabase(tester);
    await tester.tap(find.text('entries'));
    await _waitForDatabase(tester);

    expect(find.text('1 - 50 de 60'), findsOneWidget);
    expect(find.text('Pagina 1 de 2'), findsOneWidget);
    expect(find.byType(DataTable), findsNothing);
    await tester.tap(find.text('Siguiente'));
    await _waitForDatabase(tester);
    expect(find.text('51 - 60 de 60'), findsOneWidget);
    await tester.tap(find.text('Anterior'));
    await _waitForDatabase(tester);
    expect(find.text('1 - 50 de 60'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('sqlite-records-search-button')));
    await _waitForDatabase(tester);
    await tester.enterText(
      find.byKey(const ValueKey('sqlite-records-search-field')),
      'row-59',
    );
    await tester.pump(const Duration(milliseconds: 350));
    await _waitForDatabase(tester);

    expect(
      find.byWidgetPredicate((widget) => widget is Text && widget.data == 'row-59'),
      findsOneWidget,
    );
    expect(find.text('1 - 1 de 1'), findsOneWidget);
    expect(find.text('Pagina 1 de 1'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('sqlite-records-search-field')),
      'not-found',
    );
    await tester.pump(const Duration(milliseconds: 350));
    await _waitForDatabase(tester);
    expect(find.text('No se encontraron registros'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('sqlite-records-search-button')));
    await _waitForDatabase(tester);
    expect(find.text('1 - 50 de 60'), findsOneWidget);
  });
}

Future<void> _waitForDatabase(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 50));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
  }
  await tester.pump();
}
