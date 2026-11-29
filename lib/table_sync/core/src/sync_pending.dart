import 'dart:math';

class SyncPending {
  SyncPending._();

  static final Random _random = Random.secure();

  static int newValue() {
    // 53 bits remain exact in JavaScript as well as SQLite integers.
    // Random markers make collisions unlikely, not impossible.
    int value;
    do {
      value = _random.nextInt(1 << 26) * 134217728 + _random.nextInt(1 << 27);
    } while (value == 0);
    return value;
  }
}
