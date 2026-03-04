// File: lib/core/result.dart
//
// FIX: The original used an `extension ResultX<T> on Result<T>` for
// isOk/isErr/unwrap/errMessage. Dart's extension resolution can silently
// fail to find the extension when the concrete type argument is `void`
// (as in Result<void>) — which is exactly how CameraService and
// EmotionModelService return their results.
//
// Moving the getters into the sealed class hierarchy as abstract members
// makes them unconditionally available on every Result<T>, regardless of T.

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
