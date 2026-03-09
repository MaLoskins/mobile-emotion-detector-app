// File: lib/core/result.dart
//
// Lightweight Result type for fallible operations. Accessors (isOk, isErr,
// unwrap, errMessage) are abstract members on the sealed class — not
// extensions — so they work for all type arguments including Result<void>.

sealed class Result<T> {
  const Result();

  bool   get isOk;
  bool   get isErr;
  T      get unwrap;
  String get errMessage;
}

final class Ok<T> extends Result<T> {
  const Ok(this.value);
  final T value;

  @override bool   get isOk       => true;
  @override bool   get isErr      => false;
  @override T      get unwrap     => value;
  @override String get errMessage =>
      throw StateError('Called errMessage on an Ok result');
}

final class Err<T> extends Result<T> {
  const Err(this.message, [this.error, this.stackTrace]);
  final String      message;
  final Object?     error;
  final StackTrace? stackTrace;

  @override bool   get isOk       => false;
  @override bool   get isErr      => true;
  @override T      get unwrap     =>
      throw StateError('Called unwrap on an Err: $message');
  @override String get errMessage => message;
}
