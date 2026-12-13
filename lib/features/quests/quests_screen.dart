import 'package:material_ui/material_ui.dart';

import '../../design/components/phase_placeholder.dart';

class QuestsScreen extends StatelessWidget {
  const QuestsScreen({super.key});

  static const path = '/quests';

  @override
  Widget build(BuildContext context) {
    return const PhasePlaceholder(
      icon: Icons.flag_outlined,
      headline: 'Quests',
      body:
          'The quest list, filters and detail views land with the quest DSL '
          'and evaluator.',
      phase: 'Phase 3',
    );
  }
}
