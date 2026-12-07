import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'data/preferences_repository.dart';
import 'models/app_preferences.dart';
import 'providers/providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final sharedPreferences = await SharedPreferences.getInstance();
  final saved = await PreferencesRepository(sharedPreferences).load();
  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(sharedPreferences),
        initialPreferencesProvider.overrideWithValue(saved ?? const AppPreferences()),
      ],
      child: const StrykerApp(),
    ),
  );
}
