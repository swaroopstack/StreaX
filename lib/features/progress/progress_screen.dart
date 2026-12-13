import 'package:material_ui/material_ui.dart';

import '../../design/components/phase_placeholder.dart';

class ProgressScreen extends StatelessWidget {
  const ProgressScreen({super.key});

  static const path = '/progress';

  @override
  Widget build(BuildContext context) {
    return const PhasePlaceholder(
      icon: Icons.insights_outlined,
      headline: 'Progress',
      body:
          'A year-long contribution heatmap and step and active-minute trends, '
          'drawn from daily aggregates.',
      phase: 'Phase 4',
    );
  }
}
