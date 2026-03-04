// File: lib/core/utils/ema_smoother.dart
//
// Exponential Moving Average smoother over a probability vector.
//
//   smoothed[i] = alpha * raw[i] + (1 - alpha) * smoothed[i-1]
//
//   alpha = 1.0  →  output == input (no smoothing, instant response)
//   alpha → 0.0  →  output barely changes (fully smoothed, high latency)
class EmaSmoother {
  EmaSmoother({required this.alpha, required int length})
      : _state = List.filled(length, 1.0 / length);

  /// Smoothing factor — mutable so the UI slider can adjust at runtime.
  double alpha;

  final List<double> _state;

  /// Feed a new raw probability vector; returns the smoothed version.
  /// The returned list is unmodifiable; a new one is allocated each call.
  List<double> update(List<double> raw) {
    assert(raw.length == _state.length,
        'EmaSmoother: length mismatch ${raw.length} vs ${_state.length}');
    for (int i = 0; i < _state.length; i++) {
      _state[i] = alpha * raw[i] + (1.0 - alpha) * _state[i];
    }
    return List.unmodifiable(_state);
  }

  /// Reset state to uniform distribution.
  void reset() {
    final v = 1.0 / _state.length;
    for (int i = 0; i < _state.length; i++) {
      _state[i] = v;
    }
  }
}
