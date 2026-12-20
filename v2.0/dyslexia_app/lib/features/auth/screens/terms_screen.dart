import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/widgets.dart';

class TermsScreen extends StatelessWidget {
  const TermsScreen({super.key});

  static const version = '1.0';

  static const _sections = [
    (
      'Uso de la aplicación',
      'DyslexiaApp ofrece actividades de práctica y un cribado orientativo. '
          'El resultado no diagnostica ni descarta la dislexia y puede equivocarse. '
          'No debe usarse para calificar, etiquetar o decidir apoyos escolares '
          'por sí solo. Si hay dudas, consulta a un profesional cualificado.',
      Icons.auto_stories_rounded,
    ),
    (
      'Quién puede usarla',
      'La cuenta es para una persona adulta. Los niños usan las actividades '
          'con supervisión. Si eres docente, sigue el protocolo de tu centro '
          'y obtén la autorización del representante legal antes de registrar '
          'al niño. Aceptar estos términos no sustituye esa autorización.',
      Icons.family_restroom_rounded,
    ),
    (
      'Qué datos se tratan y para qué',
      'La cuenta usa nombre, edad, usuario y correo para identificarte y '
          'gestionar el acceso. Los perfiles pueden incluir nombre, edad, '
          'género, idiomas, fecha de nacimiento y notas. Se registran '
          'respuestas y resultados para elaborar el cribado y consultar el '
          'historial. Usa solo los datos necesarios; evita documentos, '
          'diagnósticos y otros datos sensibles en las notas.',
      Icons.folder_shared_rounded,
    ),
    (
      'Dónde se guardan y quién puede acceder',
      'Algunos datos se guardan en el dispositivo. Los perfiles y resultados '
          'del cribado se sincronizan por internet con el servicio en Azure '
          'y su base de datos TiDB Cloud. El personal autorizado que administra '
          'el servicio puede tener acceso. Las instrucciones de voz se generan '
          'con ElevenLabs a partir de los textos de las actividades. No '
          'compartas tu contraseña ni dejes abierta la cuenta en un equipo compartido.',
      Icons.cloud_done_rounded,
    ),
    (
      'Consultar, corregir o eliminar datos',
      'Puedes revisar los resultados, editar o eliminar un perfil desde '
          'Perfiles de niños, o solicitar la eliminación de la cuenta desde '
          'Mi perfil. Si usas la app con un centro, consulta con el responsable '
          'del tratamiento del centro para resolver dudas o retirar la autorización. '
          'El borrado de la app no solicita el borrado de los datos del servidor.',
      Icons.manage_accounts_rounded,
    ),
    (
      'Conexión y disponibilidad',
      'El acceso a la cuenta, la sincronización, el audio y el procesamiento '
          'del cribado dependen de la disponibilidad del servicio. Si la '
          'conexión falla, sigue las indicaciones de la app para reintentar.',
      Icons.wifi_rounded,
    ),
  ];

  static const _colors = [
    AppColors.primary,
    AppColors.secondary,
    AppColors.info,
    AppColors.activityVisual,
    AppColors.warning,
    AppColors.accent,
  ];

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return AppScaffold(
      appBar: AppBar(
        title: const Text('Términos y condiciones'),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: AppSpacing.lg),
            child: ThemeToggleButton(),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: ListView(
            padding: AppSpacing.screen,
            children: [
              FadeSlideIn(
                child: AppCard(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: Row(
                    children: [
                      Container(
                        width: 54,
                        height: 54,
                        decoration: BoxDecoration(
                          gradient: AppColors.primaryGradient,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: const Icon(
                          Icons.description_rounded,
                          color: Colors.white,
                          size: 28,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.lg),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Condiciones de uso y datos',
                              style: text.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              'Versión $version',
                              style: text.bodySmall?.copyWith(
                                color: context.colors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              for (final (index, section) in _sections.indexed) ...[
                FadeSlideIn.staggered(
                  index: index + 1,
                  child: AppCard(
                    padding: const EdgeInsets.all(AppSpacing.xl),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: _colors[index % _colors.length].withValues(
                              alpha: 0.12,
                            ),
                            borderRadius: AppRadius.mdAll,
                          ),
                          child: Icon(
                            section.$3,
                            color: _colors[index % _colors.length],
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                section.$1,
                                style: text.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                section.$2,
                                style: text.bodyMedium?.copyWith(height: 1.45),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
