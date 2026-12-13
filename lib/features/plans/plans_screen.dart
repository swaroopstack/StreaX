import 'package:material_ui/material_ui.dart';

import '../../design/components/phase_placeholder.dart';

class PlansScreen extends StatelessWidget {
  const PlansScreen({super.key});

  static const path = '/plans';

  @override
  Widget build(BuildContext context) {
    return const PhasePlaceholder(
      icon: Icons.map_outlined,
      headline: 'Plans',
      body:
          'Multi-week plans, including the export-edit-import loop with your '
          'own AI assistant. Plans are validated before they touch the database.',
      phase: 'Phase 5',
    );
  }
}
