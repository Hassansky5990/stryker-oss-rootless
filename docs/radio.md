# Radio capabilities: monitor mode and injection

## The hard constraint

Android apps run unprivileged. Monitor mode, channel control and raw 802.11
injection need kernel capabilities the app cannot obtain:

- `CAP_NET_ADMIN` for NL80211 (`iw`-style) driver control,
- `CAP_NET_RAW` for raw sockets and packet injection,
- a driver and firmware that actually implement monitor mode.

Without root there is no supported way to get these on the phone's built-in
Wi-Fi chip. Rooted Android can, but this project deliberately does not use root.
The same applies to the optional proot/QEMU engines: proot does not add kernel
capabilities, and a QEMU guest does not get the phone's Wi-Fi hardware.

## The rootless design: an external sensor

The radio work is moved to a machine that can do it: a Linux box with a
monitor-mode adapter. The phone becomes a controller and viewer.

```
┌────────────────────────────┐        TCP JSON lines        ┌─────────────────────────────┐
│ Phone                      │  ────────────────────────>   │ Sensor host (Linux, root)   │
│  Stryker Rootless          │                              │  sensor_agent.py            │
│  · UI, frame list          │  <────────────────────────    │  · monitor mode / channel   │
│  · inject command          │         frames, status       │  · sniff + inject via scapy │
│  · no radio access         │                              │  · USB Wi-Fi adapter        │
└────────────────────────────┘                              └─────────────────────────────┘
```

The companion agent lives in [`tools/wifi_sensor`](../tools/wifi_sensor/README.md).

## What the app can and cannot do

| Capability | Phone alone | With external sensor |
| --- | --- | --- |
| Capture 802.11 frames | No | Yes (sensor radio) |
| Set channel / monitor mode | No | Yes (sensor radio) |
| Inject frames | No | Yes (sensor radio) |
| Host discovery / port scan | Yes (normal sockets) | – |
| HTTP inspection | Yes | – |

## Security model

- Shared-token authentication, plain TCP by default. Use a trusted LAN or an
  SSH tunnel; the agent should bind to localhost when tunnelled.
- The agent drops frames for slow clients and bounds frame size and injection
  count.
- Nothing is captured or transmitted unless the user connects and starts it.
- The phone stores no sensor token on disk.

## Legal

Intercepting or injecting Wi-Fi traffic is only legal on networks you own or
are explicitly authorized to test. You are responsible for complying with the
laws of your jurisdiction.
