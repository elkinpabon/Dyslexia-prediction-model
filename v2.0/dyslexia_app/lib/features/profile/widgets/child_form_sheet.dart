import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/models/child_profile.dart';
import '../../../shared/widgets/widgets.dart';

/// Datos devueltos por el formulario de alta/edición de un niño.
class ChildFormData {
  final String name;
  final int age;

  /// 'Male' | 'Female' — se usa como feature demográfica del modelo ML.
  final String gender;

  /// El español es su lengua materna (feature de mayor peso del modelo ML).
  final bool nativeLang;

  /// Habla otro idioma además del español (feature del modelo ML).
  final bool otherLang;

  /// Consentimiento informado del tutor (obligatorio).
  final bool consent;
  final DateTime? dateOfBirth;
  final String? notes;

  const ChildFormData({
    required this.name,
    required this.age,
    required this.gender,
    required this.nativeLang,
    required this.otherLang,
    required this.consent,
    this.dateOfBirth,
    this.notes,
  });
}

/// Bottom sheet de alta/edición de perfil de niño.
///
/// Devuelve un [ChildFormData] validado, o `null` si se cancela.
/// Pensado para landscape: contenido centrado con ancho máximo y
/// scroll interno cuando aparece el teclado.
class ChildFormSheet extends StatefulWidget {
  /// Niño a editar; `null` para crear uno nuevo.
  final ChildProfile? child;

  const ChildFormSheet({super.key, this.child});

  static Future<ChildFormData?> show(BuildContext context,
      {ChildProfile? child}) {
    return showModalBottomSheet<ChildFormData>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => ChildFormSheet(child: child),
    );
  }

  @override
  State<ChildFormSheet> createState() => _ChildFormSheetState();
}

class _ChildFormSheetState extends State<ChildFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController =
      TextEditingController(text: widget.child?.name ?? '');
  late final TextEditingController _ageController =
      TextEditingController(text: widget.child?.age.toString() ?? '');
  late final TextEditingController _notesController =
      TextEditingController(text: widget.child?.notes ?? '');
  late DateTime? _selectedDate = widget.child?.dateOfBirth;
  late String _gender = widget.child?.gender ?? 'Male';
  late bool _nativeLang = widget.child?.nativeLang ?? true;
  late bool _otherLang = widget.child?.otherLang ?? false;
  late bool _consent = widget.child?.consent ?? false;
  bool _consentError = false;

  bool get _isEditing => widget.child != null;

  @override
  void dispose() {
    _nameController.dispose();
    _ageController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  String? _validateName(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Por favor ingresa el nombre';
    }
    return null;
  }

  String? _validateAge(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Por favor ingresa la edad';
    }
    final age = int.tryParse(value.trim());
    if (age == null || age <= 0) {
      return 'La edad debe ser un número válido';
    }
    return null;
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
      builder: (context, child) {
        final media = MediaQuery.of(context);
        // El calendario vuelve a limitar la escala del encabezado. En Flutter,
        // anidar ese límite con el escalador no lineal de Android puede fallar
        // cuando ambos límites coinciden. Conservamos la escala efectiva del
        // usuario con un escalador lineal solo dentro del diálogo.
        return MediaQuery(
          data: media.copyWith(
            textScaler: TextScaler.linear(media.textScaler.scale(14) / 14),
          ),
          child: child!,
        );
      },
    );
    if (picked != null && mounted) {
      setState(() => _selectedDate = picked);
    }
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    // El consentimiento del tutor es obligatorio: sin él no se registran
    // datos del niño.
    if (!_consent) {
      setState(() => _consentError = true);
      return;
    }
    final notes = _notesController.text.trim();
    Navigator.pop(
      context,
      ChildFormData(
        name: _nameController.text.trim(),
        age: int.parse(_ageController.text.trim()),
        gender: _gender,
        nativeLang: _nativeLang,
        otherLang: _otherLang,
        consent: _consent,
        dateOfBirth: _selectedDate,
        notes: notes.isEmpty ? null : notes,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xxl,
          vertical: AppSpacing.xxl,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    _isEditing ? 'Editar perfil' : 'Crear nuevo perfil',
                    style: theme.textTheme.headlineSmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.xxl),
                  AppTextField(
                    controller: _nameController,
                    label: 'Nombre del niño',
                    prefixIcon: Icons.child_care_rounded,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    validator: _validateName,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  AppTextField(
                    controller: _ageController,
                    label: 'Edad',
                    prefixIcon: Icons.cake_rounded,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.next,
                    validator: _validateAge,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  _GenderSelector(
                    value: _gender,
                    onChanged: (g) => setState(() => _gender = g),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  _LanguageToggle(
                    icon: Icons.record_voice_over_rounded,
                    label: 'El español es su lengua materna',
                    value: _nativeLang,
                    onChanged: (v) => setState(() => _nativeLang = v),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  _LanguageToggle(
                    icon: Icons.translate_rounded,
                    label: 'Habla otro idioma además del español',
                    value: _otherLang,
                    onChanged: (v) => setState(() => _otherLang = v),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  _DateField(date: _selectedDate, onTap: _pickDate),
                  const SizedBox(height: AppSpacing.lg),
                  AppTextField(
                    controller: _notesController,
                    label: 'Notas (opcional)',
                    prefixIcon: Icons.notes_rounded,
                    maxLines: 3,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  _ConsentCheckbox(
                    value: _consent,
                    showError: _consentError,
                    onChanged: (v) => setState(() {
                      _consent = v;
                      if (v) _consentError = false;
                    }),
                  ),
                  const SizedBox(height: AppSpacing.xxl),
                  Row(
                    children: [
                      Expanded(
                        child: AppButton.outline(
                          label: 'Cancelar',
                          expanded: true,
                          onPressed: () => Navigator.pop(context),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: AppButton(
                          label: _isEditing ? 'Guardar' : 'Crear',
                          icon: _isEditing
                              ? Icons.check_rounded
                              : Icons.add_rounded,
                          expanded: true,
                          onPressed: _submit,
                        ),
                      ),
                    ],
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

/// Selector de género con dos opciones grandes (niño / niña).
class _GenderSelector extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;

  const _GenderSelector({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _GenderOption(
            label: 'Niño',
            icon: Icons.face_rounded,
            selected: value == 'Male',
            onTap: () => onChanged('Male'),
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: _GenderOption(
            label: 'Niña',
            icon: Icons.face_3_rounded,
            selected: value == 'Female',
            onTap: () => onChanged('Female'),
          ),
        ),
      ],
    );
  }
}

class _GenderOption extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _GenderOption({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return TapScale(
      onTap: onTap,
      child: AnimatedContainer(
        duration: AppMotion.base,
        curve: AppMotion.standard,
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.primary.withValues(alpha: 0.1)
              : colors.surfaceAlt,
          borderRadius: AppRadius.mdAll,
          border: Border.all(
            color: selected ? AppColors.primary : colors.border,
            width: selected ? 2 : 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              color: selected ? AppColors.primary : colors.textSecondary,
              size: 24,
            ),
            const SizedBox(width: AppSpacing.sm),
            Text(
              label,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color:
                        selected ? AppColors.primary : colors.textSecondary,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Consentimiento informado del tutor: obligatorio para registrar los
/// datos del niño (se almacenan localmente y se usan para el cribado).
class _ConsentCheckbox extends StatelessWidget {
  final bool value;
  final bool showError;
  final ValueChanged<bool> onChanged;

  const _ConsentCheckbox({
    required this.value,
    required this.showError,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.colors;
    final borderColor = showError
        ? AppColors.error
        : (value ? AppColors.primary : colors.border);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TapScale(
          onTap: () => onChanged(!value),
          child: Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: colors.surfaceAlt,
              borderRadius: AppRadius.mdAll,
              border: Border.all(color: borderColor),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Checkbox(
                  value: value,
                  onChanged: (v) => onChanged(v ?? false),
                  visualDensity: VisualDensity.compact,
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.sm),
                    child: Text(
                      'Como tutor/a, autorizo el registro de estos datos y su '
                      'uso para el cribado orientativo de dislexia. Entiendo '
                      'que el resultado NO es un diagnóstico.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (showError)
          Padding(
            padding: const EdgeInsets.only(
              top: AppSpacing.xs,
              left: AppSpacing.md,
            ),
            child: Text(
              'Debes aceptar el consentimiento para crear el perfil',
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppColors.error,
              ),
            ),
          ),
      ],
    );
  }
}

/// Interruptor de idioma (lengua materna / otro idioma). Estos valores son
/// features demográficas del modelo ML: deben reflejar al niño real.
class _LanguageToggle extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _LanguageToggle({
    required this.icon,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: colors.surfaceAlt,
        borderRadius: AppRadius.mdAll,
        border: Border.all(color: colors.border),
      ),
      child: Row(
        children: [
          Icon(icon, color: AppColors.primary, size: 22),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}

/// Campo de solo lectura para la fecha de nacimiento (abre el date picker).
class _DateField extends StatelessWidget {
  final DateTime? date;
  final VoidCallback onTap;

  const _DateField({required this.date, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.colors;

    return TapScale(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.lg,
        ),
        decoration: BoxDecoration(
          color: colors.surfaceAlt,
          borderRadius: AppRadius.mdAll,
          border: Border.all(color: colors.border),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.calendar_today_rounded,
              color: AppColors.primary,
              size: 22,
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(
                date != null
                    ? 'Fecha: ${date!.day}/${date!.month}/${date!.year}'
                    : 'Seleccionar fecha de nacimiento',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: date != null
                      ? colors.textPrimary
                      : colors.textSecondary,
                ),
              ),
            ),
            Icon(
              Icons.expand_more_rounded,
              color: colors.textSecondary,
              size: 22,
            ),
          ],
        ),
      ),
    );
  }
}
