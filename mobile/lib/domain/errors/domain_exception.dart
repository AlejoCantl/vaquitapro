/// Domain-level exceptions independent of storage or UI frameworks.
class DomainException implements Exception {
  const DomainException(this.message);

  final String message;

  @override
  String toString() => 'DomainException: $message';
}

class EntityNotFoundException extends DomainException {
  const EntityNotFoundException(super.message);
}

class InvalidSplitException extends DomainException {
  const InvalidSplitException(super.message);
}
