import 'package:material_ui/material_ui.dart';

import 'app/app.dart';

/// Entry point for the review harness.
///
/// Served on web so the shell can be inspected in the side panel without an
/// emulator. It deliberately avoids the native database and PowerSync: those
/// are wired in the production bootstrap only (see `main.dart` and plan §2.2).
void main() {
  runApp(const StreaxApp(previewMode: true));
}
