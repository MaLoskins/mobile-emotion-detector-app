// File: lib/core/logger.dart
import 'package:flutter/foundation.dart';

/// Minimal tagged logger. Replace with your preferred logging package if needed.
class AppLogger {
  const AppLogger(this._tag);
  final String _tag;

  void d(String msg) {
    if (kDebugMode) debugPrint('[$_tag] $msg');
  }

  void i(String msg) => debugPrint('[$_tag] INFO  $msg');
  void w(String msg) => debugPrint('[$_tag] WARN  $msg');

  void e(String msg, [Object? err, StackTrace? st]) {
    debugPrint('[$_tag] ERROR $msg${err != null ? " — $err" : ""}');
    if (st != null && kDebugMode) debugPrint(st.toString());
  }
}
