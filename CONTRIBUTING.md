# Contributing

Thanks for helping! This project is a rootless security toolkit, so capability
honesty and safety matter more than feature count.

## Setup

```bash
flutter pub get
flutter analyze
flutter test
```

## Guidelines

- **Keep it rootless.** Do not add `su`, root shell helpers or privileged
  daemons. If a feature requires root, it does not belong here.
- **Be honest about capabilities.** Never report an engine or tool as available
  unless it really is.
- **Validate at boundaries.** CIDR, hosts, ports, URLs, command lines and paths
  are untrusted input.
- **Bound everything.** Timeouts, concurrency, output size and argument counts.
- **No shell interpolation.** Pass argv arrays instead.
- **Tests.** Add unit tests for parsers/validators and widget tests for new UI
  states. `flutter analyze` and `flutter test` must pass.
- **Style.** `dart format .` and the existing Material 3 patterns.

## Pull request checklist

- [ ] `flutter analyze` is clean
- [ ] `flutter test` passes
- [ ] `dart format --output=none --set-exit-if-changed .` is clean
- [ ] No new permission unless strictly necessary
- [ ] No secrets, no telemetry, no bundled binaries

## Module additions

1. Add an entry to `assets/modules.json`.
2. Add a `ModuleKind` value and a view in `lib/screens/modules/`.
3. If it needs native work, add a validated method to the platform bridge and
   document it in `android/README.md`.
