import 'package:flutter/material.dart';

import '../../ui_kit/ui_kit.dart';

/// Temporary visual-only test page.
/// All sample data, UI rendering, scrolling and drag/reorder demo behavior
/// are owned by the reusable UI Kit developer gallery, not by this page.
///
/// Delete this wrapper and unlink the Test menu action when it is no longer
/// needed. No API, database, business state or navigation logic lives here.
class TestPage extends StatelessWidget {
  const TestPage({super.key});

  @override
  Widget build(BuildContext context) => const UiKitDeveloperGallery();
}
