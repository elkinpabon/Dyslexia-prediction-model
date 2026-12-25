import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/services/api_service.dart';
import '../../../shared/widgets/widgets.dart';
import '../../updates/widgets/apk_update_notice.dart';

/// Acerca de: versión de la app y del modelo, disclaimer clínico completo,
/// privacidad y citación del dataset. Transparencia exigible en un sistema
/// que emite predicciones sobre menores.
class AboutScreen extends StatefulWidget {
  const AboutScreen({super.key});

  @override
  State<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends State<AboutScreen> {
  String _appVersion = '—';
  String _modelVersion = '—';
  String _modelType = '—';

  @override
  void initState() {
    super.initState();
    _loadInfo();
  }

  Future<void> _loadInfo() async {
    // Capturar el servicio ANTES de los await (lint del BuildContext).
    final apiService = context.read<ApiService>();

    try {
      final info = await PackageInfo.fromPlatform();
      if (mounted) {
        setState(() => _appVersion = '${info.version}+${info.buildNumber}');
      }
    } catch (_) {
      // Sin versión disponible (p. ej. en tests): se muestra el guion.
    }

    try {
      final modelInfo = await apiService.getModelInfo();
      if (mounted && modelInfo != null) {
        setState(() {
          _modelVersion = modelInfo['version']?.toString() ?? '—';
          _modelType = modelInfo['model_type']?.toString() ?? '—';
        });
      }
    } catch (_) {
      // Backend no disponible: la pantalla funciona igual sin conexión.
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AppScaffold(
      appBar: AppBar(
        title: const Text('Acerca de'),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: AppSpacing.lg),
            child: ThemeToggleButton(),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: AppSpacing.screen,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const ApkUpdateNotice(showCheckButton: true),
                FadeSlideIn(
                  child: AppCard(
                    child: Column(
                      children: [
                        Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.12),
                            borderRadius: AppRadius.lgAll,
                          ),
                          child: const Icon(
                            Icons.menu_book_rounded,
                            color: AppColors.primary,
                            size: 32,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          'DyslexiaApp',
                          style: theme.textTheme.headlineSmall,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'Cribado orientativo de dislexia infantil',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: context.colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                FadeSlideIn.staggered(
                  index: 1,
                  child: AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Versiones', style: theme.textTheme.titleMedium),
                        const SizedBox(height: AppSpacing.md),
                        _InfoRow(label: 'Aplicación', value: _appVersion),
                        _InfoRow(
                          label: 'Modelo de cribado',
                          value: 'v$_modelVersion',
                        ),
                        _InfoRow(label: 'Tipo de modelo', value: _modelType),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                FadeSlideIn.staggered(
                  index: 2,
                  child: AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Aviso importante',
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          'El resultado de la prueba de cribado es ORIENTATIVO y '
                          'NO constituye un diagnóstico de dislexia. El '
                          'diagnóstico solo puede realizarlo un profesional '
                          'especializado mediante una evaluación completa. '
                          'Esta aplicación busca facilitar la detección '
                          'temprana para que las familias consulten a tiempo.',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: context.colors.textSecondary,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                FadeSlideIn.staggered(
                  index: 3,
                  child: AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Privacidad', style: theme.textTheme.titleMedium),
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          'Los perfiles y resultados se almacenan en este '
                          'dispositivo. El registro de un niño requiere el '
                          'consentimiento de su tutor/a, y eliminar un perfil '
                          'elimina también todos sus resultados. La app no '
                          'captura audio del niño (no usa el micrófono). Para '
                          'evaluar el cribado, las métricas de desempeño se '
                          'envían de forma segura al servidor del modelo.',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: context.colors.textSecondary,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                FadeSlideIn.staggered(
                  index: 4,
                  child: AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Créditos', style: theme.textTheme.titleMedium),
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          'Proyecto de titulación de Ingeniería de Software. '
                          'El modelo fue entrenado con el dataset público '
                          'Dytective (Rello et al.), con métricas de '
                          'desempeño en mini-juegos de niños de 7 a 17 años. '
                          'Tipografía Lexend, optimizada para lectura.',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: context.colors.textSecondary,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;

  const _InfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: context.colors.textSecondary,
            ),
          ),
          Text(
            value,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
