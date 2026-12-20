import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../data/services/api_exception.dart';
import '../models/apk_release.dart';
import '../services/apk_update_service.dart';

class ApkUpdateNotice extends StatefulWidget {
  final bool showCheckButton;
  final ApkUpdateService? service;

  const ApkUpdateNotice({
    super.key,
    this.showCheckButton = false,
    this.service,
  });

  @override
  State<ApkUpdateNotice> createState() => _ApkUpdateNoticeState();
}

class _ApkUpdateNoticeState extends State<ApkUpdateNotice>
    with WidgetsBindingObserver {
  late final _service = widget.service ?? ApkUpdateService.shared;
  bool _checking = false;
  ApkRelease? _release;
  String? _checkMessage;

  bool get _supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  void initState() {
    super.initState();
    if (_supported) {
      WidgetsBinding.instance.addObserver(this);
      unawaited(_check());
    }
  }

  @override
  void dispose() {
    if (_supported) WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        ModalRoute.of(context)?.isCurrent == true) {
      unawaited(_check());
    }
  }

  Future<void> _check({bool manual = false}) async {
    if (_checking) return;
    _checking = true;
    if (manual) setState(() => _checkMessage = 'Buscando actualizaciones…');
    try {
      final release = await _service.check();
      if (!mounted) return;
      setState(() {
        _release = release;
        _checkMessage = manual && release == null
            ? 'Tienes la versión más reciente.'
            : null;
      });
    } catch (_) {
      if (manual && mounted) {
        setState(
          () => _checkMessage =
              'No se pudo comprobar. Intenta de nuevo más tarde.',
        );
      }
    } finally {
      _checking = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_supported) return const SizedBox.shrink();
    final release = _release;
    if (release != null) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Wrap(
              spacing: 12,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Icon(Icons.system_update_outlined),
                Text('Actualización disponible · ${release.versionName}'),
                FilledButton(
                  onPressed: () => showDialog<void>(
                    context: context,
                    barrierDismissible: false,
                    builder: (_) =>
                        _ApkInstallDialog(release: release, service: _service),
                  ),
                  child: const Text('Ver actualización'),
                ),
              ],
            ),
          ),
        ),
      );
    }
    if (!widget.showCheckButton) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        OutlinedButton.icon(
          onPressed: () => _check(manual: true),
          icon: const Icon(Icons.system_update_outlined),
          label: const Text('Buscar actualizaciones'),
        ),
        if (_checkMessage != null)
          Semantics(liveRegion: true, child: Text(_checkMessage!)),
      ],
    );
  }
}

class _ApkInstallDialog extends StatefulWidget {
  final ApkRelease release;
  final ApkUpdateService service;
  const _ApkInstallDialog({required this.release, required this.service});

  @override
  State<_ApkInstallDialog> createState() => _ApkInstallDialogState();
}

class _ApkInstallDialogState extends State<_ApkInstallDialog> {
  File? _apk;
  bool _working = false;
  bool _needsPermission = false;
  double _progress = 0;
  String? _message;
  String? _error;

  Future<void> _install() async {
    if (_working) return;
    setState(() {
      _working = true;
      _error = null;
      _message = null;
    });
    try {
      final apk =
          _apk ??
          await widget.service.download(widget.release, (progress) {
            if (mounted) setState(() => _progress = progress);
          });
      if (!mounted) return;
      setState(() => _apk = apk);
      final opened = await widget.service.install(apk, widget.release);
      if (!mounted) return;
      setState(() {
        _needsPermission = !opened;
        _message = opened
            ? 'Confirma la instalación en Android. Si cancelas, puedes volver a intentarlo aquí.'
            : 'Autoriza la instalación desde DyslexiaApp en Ajustes. Luego vuelve y toca Instalar.';
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = error is ApiException
              ? error.message
              : 'No se pudo instalar la actualización.';
          _apk = null;
        });
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _settings() async {
    try {
      await widget.service.openInstallSettings();
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error is ApiException
              ? error.message
              : 'No se pudieron abrir los ajustes.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final release = widget.release;
    return PopScope(
      canPop: !_working,
      child: AlertDialog(
        scrollable: true,
        title: Text('Actualizar a ${release.versionName}'),
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${(release.byteSize / (1024 * 1024)).toStringAsFixed(1)} MiB · Conserva tus datos y perfiles',
            ),
            if (release.notes.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(release.notes),
            ],
            if (_working) ...[
              const SizedBox(height: 16),
              LinearProgressIndicator(
                value: _apk == null ? _progress : null,
                semanticsLabel: _apk == null
                    ? 'Descarga del APK'
                    : 'Comprobando instalación',
              ),
            ],
            if (_message != null || _error != null) ...[
              const SizedBox(height: 12),
              Semantics(liveRegion: true, child: Text(_error ?? _message!)),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: _working ? null : () => Navigator.pop(context),
            child: const Text('Después'),
          ),
          if (_needsPermission)
            TextButton(
              onPressed: _working ? null : _settings,
              child: const Text('Abrir ajustes'),
            ),
          FilledButton(
            onPressed: _working ? null : _install,
            child: Text(_apk == null ? 'Descargar e instalar' : 'Instalar'),
          ),
        ],
      ),
    );
  }
}
