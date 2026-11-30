import 'package:dart_identity_sdk/src/managers/application_preferences.dart';
import 'package:dart_identity_sdk/src/router.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Routes extends IdentityRoutes {
  final bool freshList;
  final List<RouteBase> entries = List.unmodifiable([
    GoRoute(path: '/home', builder: (_, __) => const SizedBox()),
  ]);

  _Routes({this.freshList = false});

  @override
  List<RouteBase> routes() => freshList ? List.of(entries) : entries;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppPreferences.initialize();
  });

  for (final freshList in [false, true]) {
    test('router is stable with freshList=$freshList', () {
      final config = _Routes(freshList: freshList);
      final manager = ApplicationRouterManager(config);
      final router = manager.router();
      addTearDown(router.dispose);

      expect(manager.router(), same(router));
      expect(ApplicationRouterManager(config).router(), same(router));
      expect(config.entries, hasLength(1));
      expect(router.configuration.routes, hasLength(6));
    });
  }

  test('different configurations have independent routers', () {
    final first = ApplicationRouterManager(_Routes()).router();
    final second = ApplicationRouterManager(_Routes()).router();
    addTearDown(first.dispose);
    addTearDown(second.dispose);
    expect(first, isNot(same(second)));
  });
}
