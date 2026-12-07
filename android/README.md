# Android platform layer

The Android side is a single Flutter plugin-less bridge implemented in Kotlin.
It runs everything as the app UID and never calls `su`.

## Channels

| Channel | Type | Name |
| --- | --- | --- |
| Engine | `MethodChannel` | `com.strykeross.rootless/engine` |
| Execution | `EventChannel` | `com.strykeross.rootless/execution` |

## Engine method channel

| Method | Arguments | Result |
| --- | --- | --- |
| `getCapabilities` | – | `sdkInt`, `abi`, `deviceModel`, `manufacturer`, `androidVersion`, `freeBytes`, `totalBytes`, `workspacePath`, `engines` |
| `execute` | `id`, `command`, `arguments`, `engine`, `timeoutSeconds` | `id`, `exitCode`, `output`, `durationMs`, `engine` |
| `stopExecution` | `id` | `Boolean` |
| `discoverHosts` | `cidr`, `timeoutMs` | `hosts`: list of `address`, `hostName?`, `latencyMs?`, `reachable` |
| `probePorts` | `host`, `ports`, `timeoutMs` | `results`: list of `host`, `port`, `open`, `latencyMs?`, `service?` |
| `prepareWorkspace` | – | `workspacePath`, `directories` |
| `resetWorkspace` | – | `null` |
| `openExternalUrl` | `url` | `Boolean` (https only) |

Errors use the codes `INVALID_ARGUMENT`, `UNAVAILABLE`, `DENIED`, `TIMEOUT`
and `FAILED`.

## Execution event channel

Events are maps:

```json
{
  "id": "uuid",
  "stream": "stdout",
  "text": "line of output\n",
  "exitCode": 0,
  "timestamp": 1765000000000
}
```

`stream` is `stdout` or `status`. `exitCode` is present on status events.
Events are delivered on the main thread; output is capped at 256k characters
per execution.

## Engines

- **sandbox** – allowlisted system binaries or executables in `workspace/bin`.
  No shell, no globbing, no metacharacter expansion.
- **proot** – requires `runtime/proot` (executable) and `rootfs/`.
- **qemu** – requires `runtime/qemu-system-aarch64`, `vm/kernel`, `vm/disk.img`.
  It boots the VM and streams the serial console; command arguments are not
  forwarded into the guest.

## Layout

All files live under the app's private `filesDir`:

```
filesDir/
├── workspace/        # cwd for every execution; bin/ and output/
├── runtime/          # user-provided proot / qemu binaries
├── rootfs/           # optional proot rootfs
└── vm/               # optional kernel + disk image
```

## Build

```bash
flutter build apk --debug
flutter build apk --release
```

The APK is written to `../build/app/outputs/flutter-apk/`.

## Tests

```bash
./gradlew :app:testDebugUnitTest   # PathSafety + NetworkProbe CIDR parsing
```

## Permissions

Only `INTERNET`. No storage, location, Bluetooth, SMS, overlay or root
permission is requested. Cleartext HTTP is enabled because the HTTP inspector
explicitly supports `http://` endpoints during authorized testing.
