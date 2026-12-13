import 'package:material_ui/material_ui.dart';

import '../app/router.dart';
import '../design/theme.dart';

/// Root widget. One app, two bootstraps: [main.dart] for devices and
/// [main_preview.dart] for the web review harness.
class StreaxApp extends StatefulWidget {
  const StreaxApp({super.key, this.previewMode = false});

  /// When true the shell shows a preview badge and no data is read from a
  /// database or network source.
  final bool previewMode;

  @override
  State<StreaxApp> createState() => _StreaxAppState();
}

class _StreaxAppState extends State<StreaxApp> {
  late final RouterConfig<Object> _router = buildRouter(
    previewMode: widget.previewMode,
  );

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'StreaX',
      debugShowCheckedModeBanner: false,
      theme: StreaxTheme.light(),
      darkTheme: StreaxTheme.dark(),
      themeMode: ThemeMode.system,
      routerConfig: _router,
    );
  }
}
