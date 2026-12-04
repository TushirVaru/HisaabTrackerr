/// Base sealed failure type for structured domain and service error handling.
sealed class Failure {
  final String message;
  const Failure(this.message);
}

/// Network/connection failures
class NetworkFailure extends Failure {
  const NetworkFailure(super.message);
}

/// Authentication failures
class AuthFailure extends Failure {
  const AuthFailure(super.message);
}

/// Database/storage failures
class StorageFailure extends Failure {
  const StorageFailure(super.message);
}

/// Validation failures
class ValidationFailure extends Failure {
  const ValidationFailure(super.message);
}

/// Permission failures
class PermissionFailure extends Failure {
  const PermissionFailure(super.message);
}

/// Generic unknown failures
class UnknownFailure extends Failure {
  const UnknownFailure(super.message);
}
