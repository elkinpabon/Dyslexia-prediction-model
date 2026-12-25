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
import '../../activities/shared/activity_progress_scope.dart';
import '../../activities/sound_letter/sequence_rounds_screen.dart';
import '../../activities/spelling/speed_rounds_screen.dart';
import '../../activities/visual_discrimination/visual_discrimination_screen.dart';
import '../../games/practice_game.dart';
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
        builder: (routeContext) => ActivityProgressScope(
          attemptId: activity.id,
          rounds: activity.rounds,
          elapsedSeconds: activity.elapsedSeconds,
          onProgress: _storeProgress,
          onFinish: (result) {
            if (ModalRoute.of(routeContext)?.isCurrent == true) {
              Navigator.pop(routeContext, result);
            }
          },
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
    } else {
      await _syncing;
      if (mounted) _sendProgress();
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

  /// Dice cuánto lleva y, si la actividad quedó a medias, dónde continúa.
  static String _progressMessage(StudentActivity activity) {
    final done = activity.rounds.length;
    final total = activity.expectedRounds;
    final screening = activity.activity == 'screening_test';
    final units = screening ? 'tareas' : 'rondas';
    if (!activity.started || done == 0 || done >= total) {
      return 'Completaste $done de $total $units.';
    }
    return 'Llevas $done de $total $units. '
        'Sigues en la ${screening ? 'tarea' : 'ronda'} ${done + 1}.';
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
      body: Stack(
        children: [
          const Positioned.fill(child: BotanicalBackground(intensity: 0.75)),
          Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.xl,
                  AppSpacing.md,
                  AppSpacing.xl,
                  0,
                ),
                child: const Row(
                  children: [_MiniBrand(), Spacer(), ThemeToggleButton()],
                ),
              ),
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.xl,
                      AppSpacing.md,
                      AppSpacing.xl,
                      AppSpacing.xl,
                    ),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 540),
                      child: _delivered
                          ? _ActivityPanel(
                              title: '¡Terminaste!',
                              headerSubtitle: '¡Gran trabajo!',
                              headerIcon: Icons.celebration_rounded,
                              mascotMood: MascotMood.cheer,
                              gradient: const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [Color(0xFF37C97C), Color(0xFF0E9F6E)],
                              ),
                              accent: AppColors.success,
                              message:
                                  'Entregaste la actividad. Devuelve el dispositivo al adulto.',
                              primaryLabel: 'Salir',
                              primaryIcon: Icons.done_rounded,
                              primaryLoading: _working,
                              onPrimary: _working
                                  ? null
                                  : () => _leave(returnToLogin: true),
                              progress: 1,
                            )
                          : activity == null
                          ? _CodePanel(
                              code: _code,
                              working: _working,
                              error: _error,
                              onEnter: _enter,
                              onBack: () => _leave(returnToLogin: true),
                            )
                          : _ActivityPanel(
                              title: activity.activity == 'screening_test'
                                  ? 'Prueba de cribado'
                                  : PracticeGame.values
                                            .where(
                                              (game) =>
                                                  game.id == activity.activity,
                                            )
                                            .firstOrNull
                                            ?.title ??
                                        'Tu actividad',
                              headerSubtitle:
                                  activity.activity == 'screening_test'
                                  ? 'Actividad asignada'
                                  : 'Práctica lúdica asignada',
                              headerIcon: Icons.sports_esports_rounded,
                              gradient: AppColors.primaryGradient,
                              accent: AppColors.primary,
                              message: _progressMessage(activity),
                              progress: activity.expectedRounds == 0
                                  ? 0
                                  : activity.rounds.length /
                                        activity.expectedRounds,
                              error: _error,
                              primaryLabel: finished
                                  ? 'Entregar actividad'
                                  : activity.started
                                  ? 'Continuar actividad'
                                  : 'Empezar actividad',
                              primaryIcon: finished
                                  ? Icons.task_alt_rounded
                                  : Icons.play_arrow_rounded,
                              primaryLoading: _working,
                              onPrimary: _working || _playing
                                  ? null
                                  : () => finished ? _run(_submit) : _play(),
                              secondaryLabel: 'Usar otro código',
                              onSecondary: _working
                                  ? null
                                  : () => _leave(returnToLogin: false),
                            ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniBrand extends StatelessWidget {
  const _MiniBrand();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            gradient: AppColors.primaryGradient,
            borderRadius: BorderRadius.circular(11),
            boxShadow: AppShadows.medium(AppColors.primary),
          ),
          child: const Icon(
            Icons.auto_stories_rounded,
            color: Colors.white,
            size: 19,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Text(
          'DyslexiaApp',
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
        ),
      ],
    );
  }
}

/// Tarjeta principal del acceso estudiantil.
class _PanelShell extends StatelessWidget {
  final Widget header;
  final Widget child;
  final Color accent;

  const _PanelShell({
    required this.header,
    required this.child,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(
          color: accent.withValues(alpha: isDark ? 0.40 : 0.18),
          width: 1.4,
        ),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: isDark ? 0.22 : 0.18),
            blurRadius: 34,
            offset: const Offset(0, 16),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.18 : 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          Padding(padding: const EdgeInsets.all(AppSpacing.xxl), child: child),
        ],
      ),
    );
  }
}

class _PanelHeader extends StatelessWidget {
  final Gradient gradient;
  final IconData icon;
  final String title;
  final String subtitle;
  final MascotMood mood;

  const _PanelHeader({
    required this.gradient,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.mood = MascotMood.happy,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(gradient: gradient),
      child: Stack(
        children: [
          Positioned(
            right: -8,
            top: -14,
            child: Icon(
              Icons.auto_awesome_rounded,
              size: 78,
              color: Colors.white.withValues(alpha: 0.16),
            ),
          ),
          Positioned(
            right: 52,
            bottom: -18,
            child: Icon(
              icon,
              size: 50,
              color: Colors.white.withValues(alpha: 0.14),
            ),
          ),
          Row(
            children: [
              // La mascota acompaña al niño sobre un círculo blanco.
              Container(
                width: 68,
                height: 68,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: KidsMascot(size: 56, mood: mood),
              ),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: textTheme.headlineSmall?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      subtitle,
                      style: textTheme.bodyMedium?.copyWith(
                        color: Colors.white.withValues(alpha: 0.94),
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Panel de ingreso del código temporal de 4 dígitos.
class _CodePanel extends StatelessWidget {
  final TextEditingController code;
  final bool working;
  final String? error;
  final VoidCallback onEnter;
  final VoidCallback onBack;

  const _CodePanel({
    required this.code,
    required this.working,
    required this.error,
    required this.onEnter,
    required this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return _PanelShell(
      accent: AppColors.primary,
      header: const _PanelHeader(
        gradient: AppColors.primaryGradient,
        icon: Icons.pin_rounded,
        title: 'Soy estudiante',
        subtitle: 'Escribe el código que te dio el adulto.',
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppTextField(
            controller: code,
            label: 'Código de 4 dígitos',
            enabled: !working,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w800,
              letterSpacing: 12,
              color: colors.textPrimary,
            ),
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(4),
            ],
            onSubmitted: (_) => onEnter(),
          ),
          const SizedBox(height: AppSpacing.md),
          _CodeProgressDots(controller: code),
          if (error != null) ...[
            const SizedBox(height: AppSpacing.lg),
            StatusBanner(type: StatusBannerType.warning, message: error!),
          ],
          const SizedBox(height: AppSpacing.xl),
          AppButton.primary(
            label: 'Entrar',
            icon: Icons.arrow_forward_rounded,
            size: AppButtonSize.large,
            isLoading: working,
            expanded: true,
            onPressed: working ? null : onEnter,
          ),
          const SizedBox(height: AppSpacing.xs),
          TextButton(
            onPressed: working ? null : onBack,
            child: const Text('Volver al acceso de adultos'),
          ),
        ],
      ),
    );
  }
}

/// Cuatro fichas que se iluminan conforme se escriben los dígitos.
class _CodeProgressDots extends StatelessWidget {
  final TextEditingController controller;

  const _CodeProgressDots({required this.controller});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return ExcludeSemantics(
      child: AnimatedBuilder(
        animation: controller,
        builder: (context, _) {
          final count = controller.text.length.clamp(0, 4);
          return Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < 4; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  child: AnimatedContainer(
                    duration: AppMotion.base,
                    curve: AppMotion.playful,
                    width: i < count ? 30 : 14,
                    height: 10,
                    decoration: BoxDecoration(
                      gradient: i < count ? AppColors.primaryGradient : null,
                      color: i < count ? null : colors.border,
                      borderRadius: AppRadius.pillAll,
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Panel con el avance de la actividad asignada o el cierre al entregarla.
class _ActivityPanel extends StatelessWidget {
  final String title;
  final String headerSubtitle;
  final IconData headerIcon;
  final MascotMood mascotMood;
  final Gradient gradient;
  final Color accent;
  final String message;
  final double progress;
  final String? error;
  final String primaryLabel;
  final IconData primaryIcon;
  final bool primaryLoading;
  final VoidCallback? onPrimary;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  const _ActivityPanel({
    required this.title,
    required this.headerSubtitle,
    required this.headerIcon,
    this.mascotMood = MascotMood.happy,
    required this.gradient,
    required this.accent,
    required this.message,
    required this.progress,
    this.error,
    required this.primaryLabel,
    required this.primaryIcon,
    required this.primaryLoading,
    required this.onPrimary,
    this.secondaryLabel,
    this.onSecondary,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final theme = Theme.of(context);
    final safeProgress = progress.clamp(0.0, 1.0);
    return _PanelShell(
      accent: accent,
      header: _PanelHeader(
        gradient: gradient,
        icon: headerIcon,
        title: title,
        subtitle: headerSubtitle,
        mood: mascotMood,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            message,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium?.copyWith(height: 1.4),
          ),
          const SizedBox(height: AppSpacing.lg),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: safeProgress),
            duration: AppMotion.slow,
            curve: AppMotion.standard,
            builder: (context, value, _) => ClipRRect(
              borderRadius: AppRadius.pillAll,
              child: LinearProgressIndicator(
                value: value,
                minHeight: 12,
                backgroundColor: colors.surfaceAlt,
                valueColor: AlwaysStoppedAnimation(accent),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            '${(safeProgress * 100).round()}% completado',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.textSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (error != null) ...[
            const SizedBox(height: AppSpacing.lg),
            StatusBanner(type: StatusBannerType.warning, message: error!),
          ],
          const SizedBox(height: AppSpacing.xl),
          AppButton.primary(
            label: primaryLabel,
            icon: primaryIcon,
            size: AppButtonSize.large,
            isLoading: primaryLoading,
            expanded: true,
            color: accent,
            onPressed: onPrimary,
          ),
          if (secondaryLabel != null) ...[
            const SizedBox(height: AppSpacing.xs),
            TextButton(onPressed: onSecondary, child: Text(secondaryLabel!)),
          ],
        ],
      ),
    );
  }
}
