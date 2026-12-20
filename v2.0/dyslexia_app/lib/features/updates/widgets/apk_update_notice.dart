import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_motion.dart';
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

  Future<void> _openUpdate(ApkRelease release) async {
    final launched = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _ApkInstallDialog(release: release, service: _service),
    );
    if (launched == true && mounted) {
      // Espera a que termine la animación de cierre del panel de detalles
      // para mostrar únicamente el estado de instalación.
      await Future<void>.delayed(AppMotion.base);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => const _InstallingDialog(),
      );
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
                  onPressed: () => _openUpdate(release),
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

class _ApkInstallDialogState extends State<_ApkInstallDialog>
    with WidgetsBindingObserver {
  static const _permissionMessage =
      'Aún no has habilitado la instalación desde DyslexiaApp. Actívala en '
      'Ajustes para continuar.';

  File? _apk;
  bool _working = false;
  bool _checkingPermission = true;
  bool _needsPermission = false;
  double _progress = 0;
  String? _message;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_refreshPermission());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_working) {
      unawaited(_refreshPermission(fromSettings: _needsPermission));
    }
  }

  Future<bool> _canInstall() async {
    try {
      return await widget.service.canInstall();
    } catch (_) {
      return false;
    }
  }

  Future<void> _refreshPermission({bool fromSettings = false}) async {
    final allowed = await _canInstall();
    if (!mounted) return;
    setState(() {
      _checkingPermission = false;
      final wasNeeded = _needsPermission;
      _needsPermission = !allowed;
      if (allowed && (fromSettings || wasNeeded)) {
        _error = null;
        _message = 'Permiso habilitado. Ya puedes instalar la actualización.';
      }
    });
  }

  Future<void> _install() async {
    if (_working || _checkingPermission) return;
    setState(() {
      _working = true;
      _error = null;
      _message = null;
    });
    try {
      if (!await _canInstall()) {
        if (mounted) {
          setState(() {
            _needsPermission = true;
            _message = null;
          });
        }
        return;
      }
      if (!mounted) return;
      setState(() => _needsPermission = false);
      final apk =
          _apk ??
          await widget.service.download(widget.release, (progress) {
            if (mounted) setState(() => _progress = progress);
          });
      if (!mounted) return;
      setState(() => _apk = apk);
      final opened = await widget.service.install(apk, widget.release);
      if (!mounted) return;
      if (!opened) {
        setState(() {
          _needsPermission = true;
          _message = null;
        });
        return;
      }
      if (mounted) {
        setState(() => _working = false);
        Navigator.of(context).pop(true);
      }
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
      if (mounted && _working) setState(() => _working = false);
    }
  }

  Future<void> _settings() async {
    setState(() => _error = null);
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
    final colors = Theme.of(context).colorScheme;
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
            if (_needsPermission) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colors.errorContainer.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: colors.error.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.lock_outline_rounded, color: colors.error),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Instalación desde esta app no habilitada',
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 4),
                          const Text(_permissionMessage),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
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
              Semantics(
                liveRegion: true,
                child: Text(
                  _error ?? _message!,
                  style: _error == null
                      ? null
                      : TextStyle(color: colors.error),
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: _working ? null : () => Navigator.pop(context),
            child: const Text('Después'),
          ),
          if (_needsPermission)
            FilledButton.icon(
              onPressed: _working ? null : _settings,
              icon: const Icon(Icons.settings_rounded),
              label: const Text('Abrir ajustes'),
            )
          else
            FilledButton(
              onPressed: _working || _checkingPermission ? null : _install,
              child: Text(_apk == null ? 'Descargar e instalar' : 'Instalar'),
            ),
        ],
      ),
    );
  }
}

class _InstallingDialog extends StatefulWidget {
  const _InstallingDialog();

  @override
  State<_InstallingDialog> createState() => _InstallingDialogState();
}

class _InstallingDialogState extends State<_InstallingDialog>
    with WidgetsBindingObserver {
  bool _leftApp = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _leftApp = true;
    } else if (state == AppLifecycleState.resumed && _leftApp && mounted) {
      _leftApp = false;
      Navigator.of(context).maybePop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PopScope(
      canPop: false,
      child: AlertDialog(
        scrollable: true,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 56,
              height: 56,
              child: CircularProgressIndicator(strokeWidth: 5),
            ),
            const SizedBox(height: 20),
            Text(
              'Instalando…',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 10),
            const Text(
              'Sigue las indicaciones de Android. La app se cerrará '
              'automáticamente al finalizar.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
