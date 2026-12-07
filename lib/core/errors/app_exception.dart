sealed class AppException implements Exception {
  const AppException(this.code, this.message);

  final String code;
  final String message;

  @override
  String toString() => '$code: $message';
}

class InvalidInputException extends AppException {
  const InvalidInputException(super.message)
      : super('INVALID_ARGUMENT');
}

class EngineUnavailableException extends AppException {
  const EngineUnavailableException(super.message)
      : super('UNAVAILABLE');
}

class OperationFailedException extends AppException {
  const OperationFailedException(super.message) : super('FAILED');
}

class OperationTimeoutException extends AppException {
  const OperationTimeoutException(super.message) : super('TIMEOUT');
}
