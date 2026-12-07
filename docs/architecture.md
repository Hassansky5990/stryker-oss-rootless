# Architecture

## Goals

1. **Rootless by construction** – every process runs as the Android app UID.
2. **Capability honesty** – an engine is reported available only when its files exist.
3. **Small trusted surface** – one platform bridge, explicit allowlists, bounded inputs.
4. **Offline-friendly** – no backend, account or telemetry.

## Layers

```
┌──────────────────────────────────────────────┐
│ Flutter UI (screens, widgets, go_router)      │
├──────────────────────────────────────────────┤
│ Riverpod providers / controllers             │
│  · appPreferencesProvider                    │
│  · capabilitiesProvider                      │
│  · executionControllerProvider               │
│  · historyProvider                           │
├──────────────────────────────────────────────┤
│ Services                                     │
│  · PlatformEngineClient (abstract)            │
│  · AndroidPlatformEngine (MethodChannel)      │
│  · WebInspectorClient (package:http)          │
├──────────────────────────────────────────────┤
│ Android (Kotlin)                             │
│  · RootlessEngineHost                        │
│  · ExecutionRepository → app-private dirs    │
│  · NetworkProbe → sockets, bounded workers    │
└──────────────────────────────────────────────┘
```

## Data flow

### Command execution

1. A module builds an immutable `OperationRequest`.
2. `ExecutionController` sets the UI state to *running* and calls `execute`.
3. `AndroidPlatformEngine` subscribes to the execution `EventChannel`, then
   invokes the `execute` method on the `MethodChannel`.
4. Kotlin validates the request, resolves the engine, starts the process in
   the app-private workspace and streams stdout/stderr events.
5. The controller appends chunks to the UI state, stores the final
   `ExecutionRecord` and (optionally) persists it to history.

### Network probes

Host discovery and port scanning go through dedicated bridge methods. The
Kotlin side validates the CIDR/host/ports, caps concurrency at 16 workers,
applies timeouts and returns structured results. No shell is involved.

The HTTP inspector is implemented in Dart with `package:http` because it does
not need any Android-specific capability.

## State management

Riverpod `Notifier`s hold mutable state; repositories are stateless wrappers
around `SharedPreferences`. Everything is injected through providers, which
makes tests able to override the platform bridge with a fake.

## Error model

`AppException` is sealed with `InvalidInputException`,
`EngineUnavailableException`, `OperationTimeoutException` and
`OperationFailedException`. The Android side maps to stable codes:
`INVALID_ARGUMENT`, `UNAVAILABLE`, `TIMEOUT`, `FAILED`.

## Why no root?

Root would unlock monitor mode, raw sockets and HID gadget emulation, but it
also makes the app device-specific, fragile and a much larger security risk.
The rootless design trades those low-level capabilities for portability and a
much smaller attack surface. Modules that would need root are simply not
included.
