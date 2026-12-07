import 'package:flutter/material.dart';

import 'engine_id.dart';

enum AppThemeMode { system, light, dark }

class AppPreferences {
  const AppPreferences({
    this.onboardingComplete = false,
    this.authorizationAcknowledged = false,
    this.themeMode = AppThemeMode.system,
    this.defaultEngine = EngineId.sandbox,
    this.scanTimeoutMs = 700,
    this.keepHistory = true,
  });

  final bool onboardingComplete;
  final bool authorizationAcknowledged;
  final AppThemeMode themeMode;
  final EngineId defaultEngine;
  final int scanTimeoutMs;
  final bool keepHistory;

  ThemeMode get materialThemeMode => switch (themeMode) {
        AppThemeMode.system => ThemeMode.system,
        AppThemeMode.light => ThemeMode.light,
        AppThemeMode.dark => ThemeMode.dark,
      };

  AppPreferences copyWith({
    bool? onboardingComplete,
    bool? authorizationAcknowledged,
    AppThemeMode? themeMode,
    EngineId? defaultEngine,
    int? scanTimeoutMs,
    bool? keepHistory,
  }) {
    return AppPreferences(
      onboardingComplete: onboardingComplete ?? this.onboardingComplete,
      authorizationAcknowledged:
          authorizationAcknowledged ?? this.authorizationAcknowledged,
      themeMode: themeMode ?? this.themeMode,
      defaultEngine: defaultEngine ?? this.defaultEngine,
      scanTimeoutMs: scanTimeoutMs ?? this.scanTimeoutMs,
      keepHistory: keepHistory ?? this.keepHistory,
    );
  }

  Map<String, Object?> toJson() => {
        'onboardingComplete': onboardingComplete,
        'authorizationAcknowledged': authorizationAcknowledged,
        'themeMode': themeMode.name,
        'defaultEngine': defaultEngine.name,
        'scanTimeoutMs': scanTimeoutMs,
        'keepHistory': keepHistory,
      };

  factory AppPreferences.fromJson(Map<String, Object?> json) {
    final storedTimeout = json['scanTimeoutMs'];
    final timeout = storedTimeout is int ? storedTimeout : 700;
    return AppPreferences(
      onboardingComplete: json['onboardingComplete'] == true,
      authorizationAcknowledged: json['authorizationAcknowledged'] == true,
      themeMode: AppThemeMode.values.firstWhere(
        (mode) => mode.name == json['themeMode'],
        orElse: () => AppThemeMode.system,
      ),
      defaultEngine: EngineId.fromWire(
        json['defaultEngine'] is String ? json['defaultEngine'] as String : 'sandbox',
      ),
      scanTimeoutMs: timeout.clamp(100, 2000).toInt(),
      keepHistory: json['keepHistory'] != false,
    );
  }
}
