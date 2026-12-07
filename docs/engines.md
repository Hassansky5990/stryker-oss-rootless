# Engines

All engines run as the Android app user. Stryker Rootless never invokes `su`.

## 1. App sandbox (always available)

The default engine. It runs an allowlisted binary from the system or from
`<filesDir>/workspace/bin`.

- No shell is spawned, so `|`, `;`, `&&`, `$()` and glob expansion do not happen.
- Arguments are passed as an argv array.
- Working directory is always `<filesDir>/workspace`.
- Output and runtime are bounded; a process tree is destroyed on timeout or stop.

Allowlisted system binaries:
`echo, pwd, ls, cat, date, id, env, uname, ip, ping, which, stat, df, du, whoami, printenv, getprop, ps`.

## 2. proot userland (optional)

proot is a user-space `chroot` implementation. It does not grant root, but it
lets you run a Linux userland with a fake root filesystem.

Expected layout in the app's private directory:

```
<filesDir>/
├── runtime/
│   └── proot                 # executable, arm64
├── rootfs/                   # Debian/Alpine/etc. aarch64 rootfs
└── workspace/                # shared with the rootfs at /workspace
```

The bridge invokes:

```
proot --rootfs=<filesDir>/rootfs \
      --bind=<filesDir>/workspace:/workspace \
      -w /workspace \
      <command> <args...>
```

Install the files yourself (for example via `adb push` to the app's private
directory or an in-app import flow you add). No binaries or rootfs are bundled.

## 3. QEMU virtual machine (optional)

A full emulated Linux guest, used only when all of these exist:

```
<filesDir>/runtime/qemu-system-aarch64
<filesDir>/vm/kernel
<filesDir>/vm/disk.img
```

QEMU is launched headless (`-nographic`) with a virtio disk. It is slower than
proot but isolates the guest kernel. When started from the terminal, the VM's
serial console is streamed to the app; typed command arguments are not
forwarded into the guest.

## Security rules

- Engines never write outside the app-private directory.
- Workspace paths are canonicalized and must stay under `<filesDir>`.
- A binary outside the allowlist must live inside the workspace or runtime dir.
- No engine receives host environment secrets.
- Nothing is downloaded automatically.

## Honest limitations

- No monitor mode, packet injection, HID gadget or raw sockets.
- proot is not a security boundary against malicious binaries: only run
  software you trust.
- QEMU performance on phones is limited, especially without KVM.
