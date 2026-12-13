import 'package:material_ui/material_ui.dart';

import '../../design/components/phase_placeholder.dart';

class CommunityScreen extends StatelessWidget {
  const CommunityScreen({super.key});

  static const path = '/community';

  @override
  Widget build(BuildContext context) {
    return const PhasePlaceholder(
      icon: Icons.groups_outlined,
      headline: 'Community',
      body:
          'Opt-in group challenges measured in steps, active minutes or '
          'workouts. No public experience-point leaderboard.',
      phase: 'Phase 7',
    );
  }
}
