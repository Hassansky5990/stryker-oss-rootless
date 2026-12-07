# Security policy

## Supported versions

The latest `main` branch is supported.

## Reporting a vulnerability

Please do not open a public issue for a security problem. Report it privately
through GitHub's *Security → Report a vulnerability* flow on this repository,
including:

- a description of the issue and its impact,
- steps to reproduce, ideally a proof of concept,
- the app version, Android version and device ABI.

You will get an acknowledgment as soon as possible. Please give reasonable time
for a fix before public disclosure.

## Scope

In scope:

- path traversal or escaping the app-private workspace,
- command injection through the terminal parser or the platform bridge,
- privilege escalation (anything that ends up running as another UID),
- data exposure through logs, history or exported files,
- denial of service through unbounded input or output.

Out of scope:

- features that intentionally require root (they are not implemented),
- results of scanning third-party systems without authorization,
- vulnerabilities in optional user-supplied proot/QEMU binaries, kernels or
  rootfs images.

## Design principles

- The app never requests root and never calls `su`.
- Network probes are bounded in range, concurrency and timeout.
- The terminal does not invoke a shell.
- All persisted data stays in the app's private storage.
