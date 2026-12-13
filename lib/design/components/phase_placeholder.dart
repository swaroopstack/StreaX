import 'package:material_ui/material_ui.dart';

/// Honest empty state for screens whose behaviour lands in a later phase.
class PhasePlaceholder extends StatelessWidget {
  const PhasePlaceholder({
    super.key,
    required this.icon,
    required this.headline,
    required this.body,
    required this.phase,
  });

  final IconData icon;
  final String headline;
  final String body;
  final String phase;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: scheme.secondaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 34, color: scheme.onSecondaryContainer),
              ),
              const SizedBox(height: 20),
              Text(
                headline,
                style: theme.textTheme.titleLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                body,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              Chip(
                avatar: const Icon(Icons.construction_outlined, size: 16),
                label: Text(phase),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
