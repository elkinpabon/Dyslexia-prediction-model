enum LocalAuthFailure {
  accountNotFound,
  ambiguousUsername,
  invalidStoredCredentials,
  storageUnavailable,
}

/// Separa un problema de persistencia de una contraseña que no coincide.
class LocalAuthException implements Exception {
  final LocalAuthFailure reason;
  const LocalAuthException(this.reason);

  String get message => switch (reason) {
    LocalAuthFailure.accountNotFound =>
      'No se encontró esta cuenta en este dispositivo. Comprueba el usuario y que estás usando el mismo emulador o móvil donde te registraste.',
    LocalAuthFailure.ambiguousUsername =>
      'Hay usuarios con nombres similares. Escribe tu usuario con las mayúsculas originales.',
    LocalAuthFailure.invalidStoredCredentials =>
      'No se puede verificar la contraseña guardada. Usa Recuperar contraseña para restablecerla sin borrar tus perfiles.',
    LocalAuthFailure.storageUnavailable =>
      'No se pudo acceder a la base de datos local. Tus datos no se han borrado. Cierra la app y vuelve a intentarlo.',
  };

  @override
  String toString() => message;
}
