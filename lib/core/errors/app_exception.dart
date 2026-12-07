sealed class AppException implements Exception {
  const AppException(this.code, this.message);

  final String code;
  final String message;

  @override
  String toString() => '$code: $message';
}

class InvalidInputException extends AppException {
  const InvalidInputException(String message) : super('INVALID_ARGUMENT', message);
}

class EngineUnavailableException extends AppException {
  const EngineUnavailableException(String message) : super('UNAVAILABLE', message);
}

class OperationFailedException extends AppException {
  const OperationFailedException(String message) : super('FAILED', message);
}

class OperationTimeoutException extends AppException {
  const OperationTimeoutException(String message) : super('TIMEOUT', message);
}

class SensorException extends AppException {
  const SensorException(String message) : super('SENSOR', message);
}
