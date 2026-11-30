import 'package:dart_identity_sdk/dart_identity_sdk.dart';
import 'package:dart_identity_sdk/src/pages/dbs/database_manager_page.dart';
import 'package:dart_identity_sdk/src/pages/dbs/sqlite_tables_page.dart';
import 'package:dart_identity_sdk/src/pages/login/login_page.dart';
import 'package:dart_identity_sdk/src/pages/update/app_update_page.dart';
import 'package:go_router/go_router.dart';

abstract class IdentityRoutes {
  List<RouteBase> routes();
}

final _routers = Expando<GoRouter>();

class ApplicationRouterManager {
  final IdentityRoutes _routes;
  const ApplicationRouterManager(this._routes);

  GoRouter router() {
    final cached = _routers[_routes];
    if (cached != null) return cached;
    final routes = List<RouteBase>.of(_routes.routes());
    _asserts(routes);
    routes.add(
      GoRoute(
        path: LoginPage.path,
        builder: (context, state) => const LoginPage(),
      ),
    );
    routes.add(
      GoRoute(
        path: TableSyncPage.path,
        builder: (context, state) => const TableSyncPage(),
      ),
    );
    routes.add(
      GoRoute(
        path: AppUpdatePage.path,
        builder: (context, state) => const AppUpdatePage(),
      ),
    );
    routes.add(
      GoRoute(
        path: DatabaseManagerPage.path,
        builder: (context, state) => const DatabaseManagerPage(),
      ),
    );
    routes.add(
      GoRoute(
        path: SqliteTablesPage.path,
        builder: (context, state) => const SqliteTablesPage(),
      ),
    );
    final router = GoRouter(
      initialLocation: _getInitialRoute(),
      routes: routes,
    );
    _routers[_routes] = router;
    return router;
  }

  String _getInitialRoute() {
    final hasValidSession = SessionManagerSDK.hasValidSession();
    if (hasValidSession) {
      final empresa = SessionManagerSDK.getCompanyCode();
      AppPreferences.setUpDomain(empresa);
      return "/home";
    }
    return LoginPage.path;
  }

  void _asserts(List<RouteBase> routes) {
    assert(() {
      for (var r in routes) {
        if (r is GoRoute && r.path == LoginPage.path) return false;
      }
      return true;
    }(), "the path ${LoginPage.path} are reserved");
    assert(() {
      for (var r in routes) {
        if (r is GoRoute && r.path == TableSyncPage.path) return false;
      }
      return true;
    }(), "the path ${TableSyncPage.path} are reserved");
    assert(() {
      var homefound = false;
      for (var r in routes) {
        if (r is GoRoute && r.path == "/home") homefound = true;
      }
      return homefound;
    }(), "the /home path is requiered");
  }
}
