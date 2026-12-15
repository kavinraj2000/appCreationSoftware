import 'package:flutter/material.dart';

import 'core/config/app_controller.dart';
import 'core/env.dart';
import 'features/feature_registry.dart';
import 'shared/widgets.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  String _current = 'home';
  final Set<String> _opened = {}; // build a tab only when first opened

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final config = app.config!;
    final all = navFeatures(config);

    // A bottom bar fits 5 tabs, so extra ones go under "More".
    final tabs = all.length <= 5
        ? all
        : [
            ...all.take(4),
            AppFeature('more', 'More', Icons.menu,
                (_) => _MorePage(all.skip(4).toList())),
          ];

    // If admin removed the open tab, go back to the first one.
    var index = tabs.indexWhere((f) => f.key == _current);
    if (index < 0) index = 0;
    _opened.add(tabs[index].key);

    final search = enabledFeature(config, 'search');
    final showSwitcher =
        Env.allowDemo && Env.configUrl.isEmpty && config.apiBase.isEmpty;

    return Scaffold(
      appBar: AppBar(
        title: config.logoUrl.isEmpty
            ? Text(config.appName)
            : SizedBox(
                height: 32,
                child: Image.network(config.logoUrl,
                    semanticLabel: config.appName,
                    errorBuilder: (_, __, ___) => Text(config.appName)),
              ),
        actions: [
          if (search != null && !config.nav.contains('search'))
            IconButton(
              tooltip: 'Search',
              icon: const Icon(Icons.search),
              onPressed: () => openFeature(context, search),
            ),
          if (showSwitcher)
            PopupMenuButton<String>(
              tooltip: 'Switch brand (demo only)',
              icon: const Icon(Icons.palette_outlined),
              onSelected: app.start,
              itemBuilder: (_) => [
                for (final c in Env.demoClients)
                  PopupMenuItem(value: c, child: Text(c)),
              ],
            ),
        ],
      ),
      body: IndexedStack(
        index: index,
        children: [
          for (final f in tabs)
            KeyedSubtree(
              key: ValueKey(f.key),
              child: _opened.contains(f.key)
                  ? f.page(context)
                  : const SizedBox.shrink(),
            ),
        ],
      ),
      bottomNavigationBar: tabs.length < 2
          ? null
          : NavigationBar(
              selectedIndex: index,
              onDestinationSelected: (i) =>
                  setState(() => _current = tabs[i].key),
              destinations: [
                for (final f in tabs)
                  NavigationDestination(icon: Icon(f.icon), label: f.title),
              ],
            ),
    );
  }
}

class _MorePage extends StatelessWidget {
  const _MorePage(this.features);
  final List<AppFeature> features;

  @override
  Widget build(BuildContext context) => ListView(
        children: [
          for (final f in features)
            ListTile(
              leading: Icon(f.icon),
              title: Text(f.title),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => openFeature(context, f),
            ),
        ],
      );
}

/// First screen: loading, error, update needed, or the app.
class AppGate extends StatelessWidget {
  const AppGate({super.key, required this.onUpdate});
  final void Function(BuildContext context, String url) onUpdate;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final config = app.config;
    if (config == null) {
      return Scaffold(
        body: app.error == null
            ? const Center(child: CircularProgressIndicator())
            : ErrorRetry(
                error: 'Could not start the app. Check your internet.',
                onRetry: app.start,
              ),
      );
    }
    if (app.needsUpdate) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Please update the app to continue'),
              const SizedBox(height: 16),
              if (config.updateUrl.isNotEmpty)
                AppButton('Update',
                    onPressed: () => onUpdate(context, config.updateUrl)),
            ],
          ),
        ),
      );
    }
    return AppShell(key: ValueKey(config.client));
  }
}
