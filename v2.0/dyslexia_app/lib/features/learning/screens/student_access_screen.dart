import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/round_data.dart';
import '../../../data/services/api_exception.dart';
import '../../../data/services/audio/audio_service.dart';
import '../../../data/services/auth/student_session_client.dart';
import '../../../shared/widgets/widgets.dart';
import '../../activities/dictation/text_rounds_screen.dart';
import '../../activities/memory/memory_rounds_screen.dart';
import '../../activities/shared/assigned_activity_scope.dart';
import '../../activities/sound_letter/sequence_rounds_screen.dart';
import '../../activities/spelling/speed_rounds_screen.dart';
import '../../activities/visual_discrimination/visual_discrimination_screen.dart';
import '../../screening/screens/screening_test_screen.dart';
import '../models/student_activity.dart';
import '../services/student_activity_repository.dart';

class StudentAccessScreen extends StatefulWidget {
  final String? initialCode;
  final StudentActivityRepository? repository;
  const StudentAccessScreen({super.key, this.initialCode, this.repository});

  @override
  State<StudentAccessScreen> createState() => _StudentAccessScreenState();
}

class _StudentAccessScreenState extends State<StudentAccessScreen> {
  late final _repository = widget.repository ?? StudentActivityRepository();
  final _code = TextEditingController();
  StudentActivity? _activity;
  String? _error;
  bool _working = false;
  bool _playing = false;
  bool _delivered = false;
  Future<void>? _syncing;
  Timer? _heartbeat;

  @override
  void initState() {
    super.initState();
    if (widget.initialCode != null) {
      _code.text = widget.initialCode!;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _enter();
      });
    } else if (StudentSessionClient.shared.token != null) {
      unawaited(_run(() async => _setActivity(await _repository.restore())));
    }
  }

  @override
  void dispose() {
    _heartbeat?.cancel();
    _code.dispose();
    super.dispose();
  }

  void _setActivity(StudentActivity activity) {
    if (!mounted) return;
    setState(() {
      _activity = activity;
      _delivered = activity.submitted;
    });
  }

  Future<void> _run(Future<void> Function() work) async {
    if (_working) return;
    setState(() {
      _working = true;
      _error = null;
    });
    try {
      await work();
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'No se pudo continuar. Pide ayuda al adulto.');
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  void _storeProgress(List<RoundData> rounds, int elapsed) {
    final activity = _activity?.withProgress(rounds, elapsed);
    if (activity == null) return;
    _activity = activity;
    unawaited(
      _repository.save(activity).catchError((Object _) {
        if (mounted) {
          setState(
            () => _error = 'No se pudo guardar el avance en este equipo.',
          );
        }
      }),
    );
    _sendProgress();
  }

  void _sendProgress() {
    final activity = _activity;
    if (_syncing != null ||
        activity == null ||
        !activity.started ||
        _delivered) {
      return;
    }
    _syncing = _repository
        .sync(activity)
        .then<void>(
          (_) {
            if (mounted && _error != null) setState(() => _error = null);
          },
          onError: (Object error, StackTrace _) {
            if (!mounted) return;
            setState(
              () => _error = error is ApiException && error.statusCode == 401
                  ? error.message
                  : 'El último avance todavía no se ha enviado.',
            );
          },
        )
        .whenComplete(() => _syncing = null);
  }

  Future<void> _submit() async {
    final activity = _activity;
    if (activity == null) return;
    await _syncing;
    await _repository.save(activity);
    await _repository.submit(activity);
    if (mounted) setState(() => _delivered = true);
  }

  Future<void> _play() async {
    if (_playing || _working) return;
    await _run(() async {
      StudentActivity activity;
      try {
        activity = await _repository.start();
      } on ApiException catch (error) {
        final local = _activity;
        if (local == null || !local.started || error.statusCode != null) {
          rethrow;
        }
        activity = local;
      }
      if (!mounted) return;
      _setActivity(activity);
      if (activity.submitted) return;
      if (activity.rounds.length == activity.expectedRounds) {
        await _submit();
        return;
      }
      final screen = _game(activity);
      if (screen == null) {
        throw const ApiException('Actualiza la app para abrir esta actividad.');
      }
      setState(() => _playing = true);
      _heartbeat = Timer.periodic(
        const Duration(seconds: 12),
        (_) => _sendProgress(),
      );
      unawaited(_openGame(screen, activity));
    });
  }

  Future<void> _openGame(Widget screen, StudentActivity activity) async {
    final result = await Navigator.of(context).push<ActivityRoundResult>(
      AppPageRoute(
        builder: (routeContext) => AssignedActivityScope(
          rounds: activity.rounds,
          elapsedSeconds: activity.elapsedSeconds,
          onProgress: _storeProgress,
          onFinish: (result) => Navigator.pop(routeContext, result),
          child: screen,
        ),
      ),
    );
    _heartbeat?.cancel();
    if (!mounted) return;
    setState(() => _playing = false);
    if (result != null) {
      _storeProgress(result.rounds, result.totalDuration.inSeconds);
      await _run(_submit);
    }
  }

  Widget? _game(StudentActivity activity) {
    final id = activity.id;
    return switch (activity.activity) {
      'screening_test' => ScreeningTestScreen(
        userId: 'estudiante',
        childId: id,
      ),
      'visual_discrimination' => VisualDiscriminationActivityScreen(
        userId: 'estudiante',
        childId: id,
      ),
      'sound_letter_correspondence' => SequenceRoundsActivityScreen(
        userId: 'estudiante',
        childId: id,
      ),
      'sequential_memory' => MemoryRoundsActivityScreen(
        userId: 'estudiante',
        childId: id,
      ),
      'audio_dictation' => TextRoundsActivityScreen(
        userId: 'estudiante',
        childId: id,
      ),
      'spelling_error_detection' => SpeedRoundsActivityScreen(
        userId: 'estudiante',
        childId: id,
      ),
      _ => null,
    };
  }

  Future<void> _leave({required bool returnToLogin}) async {
    await _run(() async {
      await _syncing;
      await AudioService().stopSpeaking();
      await _repository.clear(keepProgress: !_delivered);
      if (!mounted) return;
      if (returnToLogin) {
        Navigator.of(
          context,
        ).pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
      } else {
        setState(() => _activity = null);
      }
    });
  }

  void _enter() {
    final code = _code.text.trim();
    if (!RegExp(r'^[0-9]{4}$').hasMatch(code)) {
      setState(() => _error = 'Escribe los cuatro números del código.');
      return;
    }
    FocusScope.of(context).unfocus();
    unawaited(
      _run(() async {
        _setActivity(await _repository.redeem(code));
        if (mounted) _code.clear();
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final activity = _activity;
    final finished =
        activity != null && activity.rounds.length == activity.expectedRounds;
    return AppScaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: AppSpacing.screen,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 500),
            child: AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    _delivered
                        ? '¡Terminaste!'
                        : activity == null
                        ? 'Soy estudiante'
                        : 'Tu actividad',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  if (_delivered)
                    const Text(
                      'Entregaste la actividad. Devuelve el dispositivo al adulto.',
                    )
                  else if (activity == null) ...[
                    const Text('Escribe el código que te dio el adulto.'),
                    const SizedBox(height: AppSpacing.md),
                    AppTextField(
                      controller: _code,
                      label: 'Código de 4 dígitos',
                      enabled: !_working,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(4),
                      ],
                      onSubmitted: (_) => _enter(),
                    ),
                  ] else
                    Text(
                      'Completaste ${activity.rounds.length} de ${activity.expectedRounds} rondas.',
                    ),
                  if (_error != null) ...[
                    const SizedBox(height: AppSpacing.md),
                    StatusBanner(
                      type: StatusBannerType.warning,
                      message: _error!,
                    ),
                  ],
                  const SizedBox(height: AppSpacing.lg),
                  AppButton.primary(
                    label: _delivered
                        ? 'Salir'
                        : activity == null
                        ? 'Entrar'
                        : finished
                        ? 'Entregar actividad'
                        : 'Empezar o continuar',
                    isLoading: _working,
                    onPressed: _working || _playing
                        ? null
                        : _delivered
                        ? () => _leave(returnToLogin: true)
                        : activity == null
                        ? _enter
                        : () => finished ? _run(_submit) : _play(),
                  ),
                  if (!_delivered)
                    TextButton(
                      onPressed: _working
                          ? null
                          : () => _leave(returnToLogin: activity == null),
                      child: Text(
                        activity == null
                            ? 'Volver al acceso de adultos'
                            : 'Usar otro código',
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
