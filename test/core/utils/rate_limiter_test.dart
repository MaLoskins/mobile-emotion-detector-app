// File: test/core/utils/rate_limiter_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:emotion_scanner/core/utils/rate_limiter.dart';

void main() {
  group('RateLimiter', () {
    test('allows the very first call', () {
      final limiter = RateLimiter(maxPerSecond: 10);
      expect(limiter.tryAcquire(), isTrue);
    });

    test('blocks calls that arrive too soon', () {
      final limiter = RateLimiter(maxPerSecond: 10);
      limiter.tryAcquire(); // first → OK
      expect(limiter.tryAcquire(), isFalse); // immediate retry → blocked
    });

    test('reset allows next call immediately', () {
      final limiter = RateLimiter(maxPerSecond: 10);
      limiter.tryAcquire();
      expect(limiter.tryAcquire(), isFalse);
      limiter.reset();
      expect(limiter.tryAcquire(), isTrue);
    });

    test('allows a second call after the interval elapses', () async {
      final limiter = RateLimiter(maxPerSecond: 100); // 10 ms interval
      limiter.tryAcquire();
      await Future.delayed(const Duration(milliseconds: 15));
      expect(limiter.tryAcquire(), isTrue);
    });
  });
}
