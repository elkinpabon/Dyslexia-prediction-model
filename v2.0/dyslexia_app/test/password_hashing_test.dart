import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:dyslexia_app/data/services/db/database_service.dart';

/// Convierte bytes a hex para comparar con los vectores publicados.
String _hex(List<int> bytes) =>
    bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

void main() {
  group('PBKDF2-HMAC-SHA256 (RFC 2898)', () {
    // Vectores de prueba publicados (equivalentes RFC 6070 para SHA-256).
    test('vector oficial con 1 iteracion', () {
      final derived = DatabaseService.pbkdf2Sha256(
        utf8.encode('password'),
        utf8.encode('salt'),
        1,
      );
      expect(
        _hex(derived),
        '120fb6cffcf8b32c43e7225256c4f837a86548c92ccc35480805987cb70be17b',
      );
    });

    test('vector oficial con 2 iteraciones', () {
      final derived = DatabaseService.pbkdf2Sha256(
        utf8.encode('password'),
        utf8.encode('salt'),
        2,
      );
      expect(
        _hex(derived),
        'ae4d0c95af6b46d32d0adff928f06dd02a303f8ef3c251dfd6e2d85a95474c43',
      );
    });

    test('vector oficial con 4096 iteraciones', () {
      final derived = DatabaseService.pbkdf2Sha256(
        utf8.encode('password'),
        utf8.encode('salt'),
        4096,
      );
      expect(
        _hex(derived),
        'c5e478d59288c841aa530db6845c4c8d962893a001ce4e11a4963873aa98134a',
      );
    });
  });

  group('Verificación de contraseñas', () {
    String buildStoredHash(String password, {int iterations = 10000}) {
      final salt = utf8.encode('un-salt-de-16-b!');
      final derived = DatabaseService.pbkdf2Sha256(
        utf8.encode(password),
        salt,
        iterations,
      );
      return 'pbkdf2:$iterations:${base64Encode(salt)}:${base64Encode(derived)}';
    }

    test('acepta la contraseña correcta sin pedir re-hash', () {
      final stored = buildStoredHash('miClave123');
      final check = DatabaseService.checkPassword('miClave123', stored);
      expect(check.ok, isTrue);
      expect(check.needsRehash, isFalse);
    });

    test('rechaza una contraseña incorrecta', () {
      final stored = buildStoredHash('miClave123');
      expect(DatabaseService.checkPassword('otraClave', stored).ok, isFalse);
    });

    test('texto plano heredado: acepta y marca para migración', () {
      final check = DatabaseService.checkPassword('legacy', 'legacy');
      expect(check.ok, isTrue);
      expect(check.needsRehash, isTrue);
    });

    test('hash malformado: rechaza sin lanzar', () {
      expect(
        DatabaseService.checkPassword('x', 'pbkdf2:no-numerico:AA==:AA==').ok,
        isFalse,
      );
    });

    test('hashes históricos respetan sus iteraciones guardadas', () {
      // Vector calculado independientemente con HMAC-SHA256 de Python.
      const stored =
          'pbkdf2:2000:c2FsdC10ZXN0LWN1ZW50YQ==:rLGKjzVySZwPcyT3Chjz/hoZXKbHyMQ8r1nDRP8AAmc=';
      final check = DatabaseService.checkPassword('ClaveDePrueba123!', stored);
      expect(check.ok, isTrue);
      expect(check.needsRehash, isTrue);
    });

    test('rechaza salt y hash ilegibles o incompletos sin excepciones', () {
      for (final stored in [
        'pbkdf2:10000:@@@:@@@',
        'pbkdf2:10000::',
        'pbkdf2:10000:AA==:AA==',
        'pbkdf2:0:AA==:AA==',
        'pbkdf2:999999999:AA==:AA==',
        'pbkdf2:10000',
      ]) {
        expect(DatabaseService.checkPassword('clave', stored).ok, isFalse);
      }
    });
  });
}
