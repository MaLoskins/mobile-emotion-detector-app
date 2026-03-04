// File: lib/core/utils/stopwatch_utils.dart

/// Convenience wrapper — start a stopwatch, do work, call stop() to get ms.
class Timing {
  Timing() : _sw = Stopwatch()..start();
  final Stopwatch _sw;

  /// Returns elapsed milliseconds as a double and stops the watch.
  double stop() {
    _sw.stop();
    return _sw.elapsedMicroseconds / 1000.0;
  }
}
