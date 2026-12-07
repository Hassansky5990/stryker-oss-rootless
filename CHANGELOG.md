# Changelog

All notable changes to this project are documented here.
The format follows [Keep a Changelog](https://keepachangelog.com/) and the
project uses [Semantic Versioning](https://semver.org/).

## [1.0.0] - 2026-12-06

### Added

- Rootless Flutter app for Android with Material 3 light/dark themes.
- Onboarding with authorization acknowledgment.
- Dashboard with device capabilities, storage, engine availability and recent activity.
- Module catalog: device audit, host discovery, TCP port scanner, HTTP inspector,
  workspace audit, terminal and remote Wi-Fi sensor.
- Remote Wi-Fi sensor: monitor-mode capture and frame injection through a
  companion Linux agent (`tools/wifi_sensor`), keeping the phone rootless.
- Android platform bridge (`MethodChannel` + `EventChannel`) with:
  - app sandbox engine (allowlisted binaries, no shell),
  - optional proot and QEMU engines when user-provided files exist,
  - bounded host discovery and TCP connect scanning,
  - process timeout/cancellation and streaming output.
- Local history and settings via `SharedPreferences`.
- Unit and widget tests, GitHub Actions CI.

### Security

- No root, no `su`, no bundled binaries.
- Path canonicalization for the private workspace.
- Input validation for CIDR, hosts, ports, URLs and command lines.
