/// Exceção base de domínio para o sistema de Prestação de Contas.
class AppException implements Exception {
  const AppException(this.message, {this.cause});

  final String message;
  final Object? cause;

  @override
  String toString() => message;
}

class ValidationException extends AppException {
  const ValidationException(super.message, {super.cause});
}

class DatabaseAppException extends AppException {
  const DatabaseAppException(super.message, {super.cause});
}

class EmptyReportException extends AppException {
  const EmptyReportException(
    super.message, {
    super.cause,
  });
}

class FileOperationException extends AppException {
  const FileOperationException(super.message, {super.cause});
}

