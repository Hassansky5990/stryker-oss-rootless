import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stryker_rootless/models/app_preferences.dart';
import 'package:stryker_rootless/providers/providers.dart';
import 'package:stryker_rootless/screens/onboarding_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('onboarding requires an authorization acknowledgment', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(preferences),
          initialPreferencesProvider.overrideWithValue(const AppPreferences()),
        ],
        child: const MaterialApp(home: OnboardingScreen()),
      ),
    );

    FilledButton button() => tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Get started'));

    expect(button().onPressed, isNull);

    await tester.tap(find.byType(CheckboxListTile));
    await tester.pump();

    expect(button().onPressed, isNotNull);
  });
}
