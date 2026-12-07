# Wi-Fi sensor agent

The Android app is rootless, so it cannot put the phone's Wi-Fi chip into
monitor mode or inject frames. This agent runs on a Linux machine (Raspberry
Pi, laptop, Orange Pi…) that owns a monitor-mode capable USB Wi-Fi adapter and
does the radio work. The phone connects over TCP, shows captured frames and
sends injection commands.

```
phone (rootless) ── TCP JSON lines ──> sensor agent (Linux, root) ──> Wi-Fi adapter
```

## Hardware

- A Wi-Fi adapter that supports monitor mode and packet injection
  (for example Atheros AR9271, RTL8812AU, MT7612U).
- A Linux host with `iw`, `ip` and root access.

## Install

```bash
sudo apt install iw aircrack-ng python3-pip
pip install scapy
```

## Run

```bash
# On the sensor machine (root owns the radio):
sudo python3 sensor_agent.py --iface wlan1 --channel 6 --token 'a-long-random-shared-token'

# Or via environment variable:
export SENSOR_TOKEN='a-long-random-shared-token'
sudo -E python3 sensor_agent.py --iface wlan1
```

Then in the app: **Modules → Remote Wi-Fi sensor**, enter the sensor's IP,
port `8765` and the same token, and connect.

For remote use, do not expose port 8765 to the internet. Prefer an SSH tunnel:

```bash
ssh -L 8765:127.0.0.1:8765 user@sensor-machine
# run the agent with --host 127.0.0.1 and point the app at 127.0.0.1 via the tunnel
```

## Protocol

JSON objects, one per line:

| Direction | Example |
| --- | --- |
| app → sensor | `{"type":"hello","token":"…","version":1}` |
| sensor → app | `{"type":"hello_ok","iface":"wlan1","monitor":true,"injection":true,"channels":[1,…]}`
| app → sensor | `{"type":"monitor_start","channel":6}` |
| app → sensor | `{"type":"monitor_stop"}` |
| app → sensor | `{"type":"set_channel","channel":11}` |
| app → sensor | `{"type":"inject","frame":"4000…","count":1}` |
| sensor → app | `{"type":"frame","channel":6,"rssi":-42,"len":128,"data":"8000…"}` |
| sensor → app | `{"type":"status","message":"…","monitor":true,"channel":6}` |
| sensor → app | `{"type":"error","message":"…"}` |

Lines are limited to 64 KiB; frames to 4096 bytes; injection count to 100.
Slow clients drop frames instead of growing memory.

## Security notes

- Plain TCP with a shared token: use it on a trusted LAN or through an SSH tunnel.
- The agent runs with privileges over the radio. Only run it on a machine you control.
- Captured frames may contain other people's traffic. Store and share responsibly.

## Limitations

- One adapter per agent instance; no channel hopping (set the channel yourself).
- No 5 GHz band steering; the adapter and `iw` decide what is supported.
- The agent does not decrypt traffic; frames are captured as they are on air.

Authorized testing only.
