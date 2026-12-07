import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/router.dart';
import 'providers/providers.dart';
import 'theme/app_theme.dart';

class StrykerApp extends ConsumerWidget {
  const StrykerApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final preferences = ref.watch(appPreferencesProvider);
    final router = ref.watch(routerProvider);
    return MaterialApp.router(
      title: 'Stryker Rootless',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: preferences.materialThemeMode,
      routerConfig: router,
    );
  }
}
