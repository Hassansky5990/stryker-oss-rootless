# Stryker Rootless

[![CI](https://github.com/Hassansky5990/stryker-oss-rootless/actions/workflows/ci.yml/badge.svg)](https://github.com/Hassansky5990/stryker-oss-rootless/actions/workflows/ci.yml)

**A rootless, mobile-first security toolkit for authorized testing.**

Stryker Rootless is an unofficial, independent Flutter app inspired by
[StrykerOSS](https://github.com/zalexdev/strykerapp). It keeps the
"security toolkit in your pocket" idea, but deliberately drops the hardest
requirement of the original: **root**.

Everything runs as the normal Android app user (`u0_a...`). There is no `su`,
no Magisk/KernelSU dependency, no privileged helper and no hidden shell.

> **Authorized use only.** Use this app only on systems you own or have explicit
> written permission to test. You are responsible for complying with all
> applicable laws.

---

## What it does

| Module | Description |
| --- | --- |
| **Device audit** | Shows Android build, ABI, storage and which runtime engines are available. |
| **Host discovery** | Finds reachable IPv4 hosts in a CIDR range (`/24`–`/32`, max 254 addresses) using ICMP plus TCP fallback. |
| **TCP port scanner** | TCP-connect scan of up to 100 ports on one host, with latency. |
| **HTTP inspector** | Passive GET request that reviews status, redirects and common browser security headers. |
| **Workspace audit** | Prepares/resets the app-private workspace and runs `du` through the sandbox engine. |
| **Terminal** | Runs allowlisted system binaries or your own files in the private workspace. Supports an optional proot userland. |
| **Remote Wi-Fi sensor** | Connects to a companion Linux agent for monitor-mode capture and frame injection. The phone stays rootless; the radio lives on the sensor. |

Each operation is saved locally in history (optional) and can be reviewed later.

## What the phone itself does **not** do

These features need privileged kernel access on the phone, so the app never
pretends to do them locally:

- Wi-Fi monitor mode, packet injection or channel control on the phone's own radio
- USB HID / gadget attacks
- Raw sockets, ARP spoofing or packet crafting
- Anything that requires `su`

Monitor mode and injection *are* available through the **Remote Wi-Fi sensor**
module when you run the companion agent on a Linux machine with a suitable
adapter. See [docs/radio.md](docs/radio.md) and
[tools/wifi_sensor](tools/wifi_sensor/README.md).

## Engines

Stryker Rootless uses a small engine abstraction. All engines run as the app UID.

| Engine | Requires | Status |
| --- | --- | --- |
| **App sandbox** | Nothing | Always available. Allowlisted binaries, no shell. |
| **proot userland** | User-provided `proot` binary + rootfs in private storage | Optional |
| **QEMU VM** | User-provided `qemu-system-aarch64`, kernel and disk image | Optional |

Nothing is bundled. The app only enables an engine when the files exist in its
private directory. See [docs/engines.md](docs/engines.md) for the exact layout
and security model.

## Screens

- **Onboarding** – one-time authorization acknowledgment
- **Dashboard** – device/storage status, engine availability, quick actions, recent activity
- **Modules** – filterable catalog
- **History** – saved operation output
- **Settings** – theme, default engine, timeouts, history, workspace, licenses

## Architecture

```
lib/
├── app.dart / app/router.dart      App shell and go_router configuration
├── models/                        Immutable domain models and JSON codecs
├── data/                          SharedPreferences-backed repositories
├── services/                      Platform engine bridge + HTTP inspector
├── providers/                     Riverpod providers and controllers
├── screens/                       Feature screens and module views
├── shell/                         Bottom-navigation shell
├── theme/                         Material 3 theme
├── widgets/                       Reusable UI components
└── core/                          Errors, validators, formatters
android/                           Kotlin MethodChannel/EventChannel engine
test/                              Unit and widget tests
docs/                              Architecture, engine setup, security notes
```

The Flutter UI talks to Android through one `MethodChannel`
(`com.strykeross.rootless/engine`) and receives streaming output through an
`EventChannel` (`com.strykeross.rootless/execution`).

More details: [docs/architecture.md](docs/architecture.md).

## Requirements

- Android 8.0+ (API 26)
- Flutter 3.27+ / Dart 3.6+ for building
- No root

## Build and run

```bash
flutter pub get
flutter analyze
flutter test
flutter run
```

Release build:

```bash
flutter build apk --release
```

The APK is written to `build/app/outputs/flutter-apk/`.

Every green CI run also publishes the debug APK as the
`stryker-rootless-debug-apk` artifact on the Actions run page.

## Testing

```bash
flutter test                      # unit + widget tests
flutter analyze                   # static analysis with flutter_lints
dart format --output=none --set-exit-if-changed . # formatting
```

## Privacy

- No analytics, telemetry or crash reporting.
- No account, no ads, no tracking.
- History and settings stay in the app's private `SharedPreferences`.
- Network probes go only to the addresses you enter.

## License

MIT. See [LICENSE](LICENSE).

Stryker Rootless is **not affiliated with, endorsed by or derived from the code
of StrykerOSS**. The name is used descriptively to describe the inspiration.
