import 'package:material_ui/material_ui.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  static const path = '/settings';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          _sectionHeader(context, 'Privacy'),
          const ListTile(
            leading: Icon(Icons.favorite_outline),
            title: Text('Health data'),
            subtitle: Text(
              'Reads steps, active minutes and workouts from Health Connect. '
              'Only daily totals sync, and only with your consent.',
            ),
            trailing: Icon(Icons.chevron_right),
            enabled: false,
          ),
          const ListTile(
            leading: Icon(Icons.cloud_sync_outlined),
            title: Text('Sync'),
            subtitle: Text('Not configured yet.'),
            trailing: Icon(Icons.chevron_right),
            enabled: false,
          ),
          const Divider(),
          _sectionHeader(context, 'App'),
          const ListTile(
            leading: Icon(Icons.notifications_outlined),
            title: Text('Reminders'),
            subtitle: Text('Off by default.'),
            trailing: Icon(Icons.chevron_right),
            enabled: false,
          ),
          const ListTile(
            leading: Icon(Icons.straighten),
            title: Text('Units'),
            subtitle: Text('Metric'),
            trailing: Icon(Icons.chevron_right),
            enabled: false,
          ),
          const ListTile(
            leading: Icon(Icons.delete_outline),
            title: Text('Delete my data'),
            subtitle: Text('Removes server data and stops sync.'),
            trailing: Icon(Icons.chevron_right),
            enabled: false,
          ),
          const SizedBox(height: 24),
          Center(
            child: Text(
              'StreaX 0.1.0 — preview build',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _sectionHeader(BuildContext context, String label) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Text(
        label.toUpperCase(),
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
          color: Theme.of(context).colorScheme.primary,
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}
