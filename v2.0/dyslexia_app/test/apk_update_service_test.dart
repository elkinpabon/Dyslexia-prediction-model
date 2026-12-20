import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dyslexia_app/data/services/api_exception.dart';
import 'package:dyslexia_app/features/updates/models/apk_release.dart';
import 'package:dyslexia_app/features/updates/services/apk_update_service.dart';
import 'package:dyslexia_app/features/updates/widgets/apk_update_notice.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final bytes = utf8.encode('contenido de descarga simulado');
  final release = ApkRelease(
    versionCode: 12,
    versionName: '1.1.2',
    byteSize: bytes.length,
    sha256: sha256.convert(bytes).toString(),
    notes: 'Flujo corregido',
  );
  final manifest = jsonEncode({
    'success': true,
    'data': {
      'version_code': release.versionCode,
      'version_name': release.versionName,
      'byte_size': release.byteSize,
      'sha256': release.sha256,
      'notes': release.notes,
    },
  });

  test('solo ofrece una compilación mayor que la instalada', () async {
    final client = MockClient((_) async => http.Response(manifest, 200));
    expect(
      (await ApkUpdateService(
        client: client,
        installedVersion: () async => 11,
      ).check())?.versionCode,
      12,
    );
    expect(
      await ApkUpdateService(
        client: client,
        installedVersion: () async => 12,
      ).check(),
      isNull,
    );
    expect(
      await ApkUpdateService(
        client: client,
        installedVersion: () async => 13,
      ).check(),
      isNull,
    );
  });

  test(
    'descarga el APK sin enviar cabeceras de la API a Azure y prepara el instalador',
    () async {
      final cache = await Directory.systemTemp.createTemp('apk-test-');
      addTearDown(() => cache.delete(recursive: true));
      final progress = <double>[];
      final client = MockClient((request) async {
        if (request.url.path.endsWith('/download')) {
          expect(request.headers.containsKey('x-api-key'), isTrue);
          return http.Response(
            '',
            302,
            headers: {
              'location': 'https://storage.example.test/verified/file?read=1',
            },
          );
        }
        expect(request.url.host, 'storage.example.test');
        expect(request.headers.containsKey('x-api-key'), isFalse);
        return http.Response.bytes(bytes, 200);
      });
      final service = ApkUpdateService(
        client: client,
        cacheDirectory: () async => cache,
      );
      final apk = await service.download(release, progress.add);
      expect(await apk.readAsBytes(), bytes);
      expect(progress.last, 1);
      const channel = MethodChannel('dyslexia_app/apk_installer');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (request) async {
        expect(request.method, 'install');
        expect(request.arguments, {'path': apk.path, 'versionCode': 12});
        return false; // Android todavía no autoriza instalar desde la app.
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      expect(await service.install(apk, release), isFalse);
    },
  );

  testWidgets('muestra la actualización sin bloquear ni instalar por sí sola', (
    tester,
  ) async {
    final client = MockClient((request) async {
      expect(request.url.path, endsWith('/app/updates/android'));
      return http.Response(manifest, 200);
    });
    final service = ApkUpdateService(
      client: client,
      installedVersion: () async => 11,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: ApkUpdateNotice(service: service)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Actualización disponible · 1.1.2'), findsOneWidget);
    await tester.tap(find.text('Ver actualización'));
    await tester.pumpAndSettle();
    expect(find.text('Flujo corregido'), findsOneWidget);
    expect(find.text('Descargar e instalar'), findsOneWidget);
    await tester.tap(find.text('Después'));
    await tester.pumpAndSettle();
    expect(find.text('Descargar e instalar'), findsNothing);
    expect(find.text('Actualización disponible · 1.1.2'), findsOneWidget);
  });

  testWidgets(
    'avisa antes de instalar si falta habilitar apps desconocidas',
    (tester) async {
      const channel = MethodChannel('dyslexia_app/apk_installer');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final calls = <String>[];
      messenger.setMockMethodCallHandler(channel, (request) async {
        calls.add(request.method);
        if (request.method == 'canInstall') return false;
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      final service = ApkUpdateService(
        client: MockClient((_) async => http.Response(manifest, 200)),
        installedVersion: () async => 11,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: ApkUpdateNotice(service: service)),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ver actualización'));
      await tester.pumpAndSettle();

      expect(
        find.text('Instalación desde esta app no habilitada'),
        findsOneWidget,
      );
      expect(find.textContaining('Aún no has habilitado'), findsOneWidget);
      expect(find.text('Descargar e instalar'), findsNothing);
      expect(find.text('Instalar'), findsNothing);

      await tester.tap(find.text('Abrir ajustes'));
      await tester.pumpAndSettle();
      expect(calls, contains('settings'));
    },
  );

  testWidgets(
    'al iniciar la instalación cierra el panel y muestra solo Instalando…',
    (tester) async {
      final cache = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('apk-flow-'),
      ))!;
      addTearDown(() async {
        if (await cache.exists()) await cache.delete(recursive: true);
      });
      const channel = MethodChannel('dyslexia_app/apk_installer');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final calls = <String>[];
      messenger.setMockMethodCallHandler(channel, (request) async {
        calls.add(request.method);
        if (request.method == 'canInstall') return true;
        if (request.method == 'install') return true;
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      final client = MockClient((request) async {
        if (request.url.path.endsWith('/download')) {
          return http.Response(
            '',
            302,
            headers: {
              'location': 'https://storage.example.test/verified/file?read=1',
            },
          );
        }
        if (request.url.host == 'storage.example.test') {
          return http.Response.bytes(bytes, 200);
        }
        return http.Response(manifest, 200);
      });
      final service = ApkUpdateService(
        client: client,
        cacheDirectory: () async => cache,
        installedVersion: () async => 11,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: ApkUpdateNotice(service: service)),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ver actualización'));
      await tester.pumpAndSettle();
      expect(find.text('Descargar e instalar'), findsOneWidget);

      await tester.tap(find.text('Descargar e instalar'));
      for (var i = 0; i < 40; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 100));
        if (find.text('Instalando…').evaluate().isNotEmpty) break;
      }

      expect(find.text('Instalando…'), findsOneWidget);
      expect(find.text('Descargar e instalar'), findsNothing);
      expect(find.text('Actualizar a 1.1.2'), findsNothing);
      expect(calls, containsAllInOrder(['canInstall', 'install']));
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'descarta un archivo del tamaño correcto con contenido alterado',
    () async {
      final cache = await Directory.systemTemp.createTemp('apk-integrity-');
      addTearDown(() => cache.delete(recursive: true));
      final client = MockClient((request) async {
        if (request.url.path.endsWith('/download')) {
          return http.Response(
            '',
            302,
            headers: {'location': 'https://storage.example.test/verified/apk'},
          );
        }
        return http.Response.bytes(List.filled(bytes.length, 42), 200);
      });
      final service = ApkUpdateService(
        client: client,
        cacheDirectory: () async => cache,
      );
      await expectLater(
        service.download(release, (_) {}),
        throwsA(isA<ApiException>()),
      );
      expect(
        await cache
            .list(recursive: true)
            .where((entry) => entry is File)
            .toList(),
        isEmpty,
      );
    },
  );
}
