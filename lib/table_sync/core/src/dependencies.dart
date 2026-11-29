typedef SyncPost = Future<Object?> Function({
  required String path,
  required Object? payload,
  required String serviceID,
});

class TableSyncLogger {
  final void Function(Object) printInfo;
  final void Function(Object) printWarn;
  final void Function(Object) printError;

  const TableSyncLogger({
    this.printInfo = _discard,
    this.printWarn = _discard,
    this.printError = _discard,
  });

  static void _discard(Object message) {}
}
