// File: lib/core/utils/rate_limiter.dart
//
// Token-bucket-lite: allows at most [maxPerSecond] calls through.
// All other calls return false (drop the frame / request).
class RateLimiter {
  RateLimiter({required this.maxPerSecond})
      : _intervalUs = (1000000 / maxPerSecond).round();

  final int maxPerSecond;
  final int _intervalUs; // minimum gap between acquisitions in microseconds

  int _lastPassedUs = 0;

  /// Returns true and records the timestamp if enough time has elapsed.
  /// Returns false (caller must drop work) if called too soon.
  bool tryAcquire() {
    final nowUs = DateTime.now().microsecondsSinceEpoch;
    if (nowUs - _lastPassedUs >= _intervalUs) {
      _lastPassedUs = nowUs;
      return true;
    }
    return false;
  }

  void reset() => _lastPassedUs = 0;
}
