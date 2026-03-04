// File: test/core/utils/ema_smoother_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:emotion_scanner/core/utils/ema_smoother.dart';

void main() {
  group('EmaSmoother', () {
    test('alpha=1.0 → output equals input (no smoothing)', () {
      final s = EmaSmoother(alpha: 1.0, length: 3);
      final r = s.update([0.2, 0.5, 0.3]);
      expect(r[0], closeTo(0.2, 1e-9));
      expect(r[1], closeTo(0.5, 1e-9));
      expect(r[2], closeTo(0.3, 1e-9));
    });

    test('converges towards constant input over many steps', () {
      final s = EmaSmoother(alpha: 0.3, length: 2);
      for (int i = 0; i < 50; i++) s.update([1.0, 0.0]);
      final r = s.update([1.0, 0.0]);
      expect(r[0], greaterThan(0.99));
      expect(r[1], lessThan(0.01));
    });

    test('reset returns state to uniform distribution', () {
      final s = EmaSmoother(alpha: 1.0, length: 4);
      s.update([1.0, 0.0, 0.0, 0.0]);
      s.reset();
      // After reset, state is [0.25, 0.25, 0.25, 0.25].
      // With alpha=1 the next update returns raw input exactly.
      final r = s.update([0.25, 0.25, 0.25, 0.25]);
      for (final v in r) expect(v, closeTo(0.25, 1e-9));
    });

    test('intermediate alpha blends old and new values', () {
      final s = EmaSmoother(alpha: 0.5, length: 2);
      // State starts at [0.5, 0.5]; apply [1.0, 0.0] once.
      // Expected: 0.5*1 + 0.5*0.5 = 0.75 and 0.5*0 + 0.5*0.5 = 0.25
      final r = s.update([1.0, 0.0]);
      expect(r[0], closeTo(0.75, 1e-9));
      expect(r[1], closeTo(0.25, 1e-9));
    });

    test('returned list is unmodifiable', () {
      final s = EmaSmoother(alpha: 1.0, length: 2);
      final r = s.update([0.6, 0.4]);
      expect(() => (r as dynamic).add(0.0), throwsUnsupportedError);
    });
  });
}
