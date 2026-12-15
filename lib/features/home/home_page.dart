import 'package:flutter/material.dart';

import '../../core/config/app_controller.dart';
import '../../dynamic_ui/section_registry.dart';

/// Built completely from the "home" list in the config.
class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final sections = AppScope.of(context).config!.home;
    if (sections.isEmpty) {
      return const Center(child: Text('Nothing here yet'));
    }
    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 12),
      itemCount: sections.length,
      itemBuilder: (_, i) => buildSection(sections[i]),
    );
  }
}
