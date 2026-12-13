import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:streax/app/app.dart';

void main() {
  testWidgets('shell starts on Today and shows the five destinations', (
    tester,
  ) async {
    await tester.pumpWidget(const StreaxApp());
    await tester.pumpAndSettle();

    expect(find.text('Today'), findsWidgets);
    expect(find.byType(NavigationBar), findsOneWidget);

    for (final label in ['Today', 'Quests', 'Progress', 'Plans', 'Community']) {
      expect(find.text(label), findsWidgets, reason: '$label destination');
    }
  });

  testWidgets('tapping a destination swaps the branch', (tester) async {
    await tester.pumpWidget(const StreaxApp());
    await tester.pumpAndSettle();

    expect(find.textContaining('contribution heatmap'), findsNothing);

    await tester.tap(find.text('Progress'));
    await tester.pumpAndSettle();

    expect(find.textContaining('contribution heatmap'), findsOneWidget);
  });

  testWidgets('settings opens above the shell', (tester) async {
    await tester.pumpWidget(const StreaxApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();

    expect(find.text('Health data'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });
}
