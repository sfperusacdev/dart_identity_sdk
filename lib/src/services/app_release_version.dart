class AppReleaseVersion implements Comparable<AppReleaseVersion> {
  final List<BigInt> _base;
  final int _stage;
  final BigInt _sequence;

  AppReleaseVersion._(this._base, this._stage, this._sequence);

  static final _pattern = RegExp(
    r'^v?(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)(?:-(beta|rc)\.([1-9][0-9]*))?(?:\+[0-9]+)?$',
  );

  factory AppReleaseVersion.parse(String value) {
    final match = _pattern.firstMatch(value);
    if (match == null || match.end != value.length) {
      throw FormatException('Versión de aplicación no válida', value);
    }
    return AppReleaseVersion._(
      [for (var i = 1; i <= 3; i++) BigInt.parse(match.group(i)!)],
      match.group(4) == 'beta' ? 0 : (match.group(4) == 'rc' ? 1 : 2),
      BigInt.parse(match.group(5) ?? '0'),
    );
  }

  @override
  int compareTo(AppReleaseVersion other) {
    for (var i = 0; i < _base.length; i++) {
      final result = _base[i].compareTo(other._base[i]);
      if (result != 0) return result;
    }
    final stage = _stage.compareTo(other._stage);
    return stage != 0 ? stage : _sequence.compareTo(other._sequence);
  }
}
