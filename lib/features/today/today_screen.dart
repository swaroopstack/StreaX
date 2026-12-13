import 'package:material_ui/material_ui.dart';

import '../../design/components/phase_placeholder.dart';

class TodayScreen extends StatelessWidget {
  const TodayScreen({super.key});

  static const path = '/';

  @override
  Widget build(BuildContext context) {
    return const PhasePlaceholder(
      icon: Icons.today_outlined,
      headline: 'Today',
      body:
          'Daily quests, today\'s XP and the current streak will appear here '
          'once the quest engine is in place.',
      phase: 'Phase 3',
    );
  }
}
