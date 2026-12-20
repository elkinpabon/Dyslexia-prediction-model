import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/feedback/teacher_help_button.dart';
import '../../../shared/widgets/widgets.dart';

class MainMenuCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final String description;
  final IconData icon;
  final Gradient gradient;
  final Color shadowColor;
  final String actionLabel;
  final TeacherHelp helpTopic;
  final VoidCallback onTap;

  const MainMenuCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.description,
    required this.icon,
    required this.gradient,
    required this.shadowColor,
    required this.onTap,
    required this.helpTopic,
    required this.actionLabel,
  });

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return GradientCard(
      gradient: gradient,
      shadowColor: shadowColor,
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 32, color: Colors.white),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  title,
                  style: text.titleLarge?.copyWith(color: Colors.white),
                ),
              ),
              TeacherHelpButton(topic: helpTopic, color: Colors.white),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(subtitle, style: text.labelLarge?.copyWith(color: Colors.white)),
          const SizedBox(height: AppSpacing.xs),
          Text(
            description,
            style: text.bodyMedium?.copyWith(color: Colors.white),
          ),
          const SizedBox(height: AppSpacing.lg),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: const Color(0xFF171923),
            ),
            onPressed: onTap,
            child: Text(actionLabel),
          ),
        ],
      ),
    );
  }
}
