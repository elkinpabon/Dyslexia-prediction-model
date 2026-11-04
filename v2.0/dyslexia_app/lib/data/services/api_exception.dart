/// Error apto para la interfaz; nunca incluye tokens ni credenciales.
class ApiException implements Exception {
  final String message;
  final int? statusCode;
  final String? errorCode;
  const ApiException(this.message, {this.statusCode, this.errorCode});
  @override
  String toString() => message;
}
