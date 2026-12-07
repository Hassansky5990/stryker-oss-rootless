#!/usr/bin/env python3
"""Wi-Fi sensor agent for Stryker Rootless.

The Android app stays rootless: this agent runs on a Linux machine that owns a
monitor-mode / injection capable Wi-Fi adapter and speaks a small JSON-lines
protocol over TCP.

Requires: Python 3.9+, scapy, iw, iproute2 and root on THIS machine.

Authorized testing only. Capturing or injecting traffic on networks you do not
own or have written permission to test may be illegal.
"""

from __future__ import annotations

import argparse
import hmac
import json
import os
import queue
import re
import shlex
import socket
import socketserver
import subprocess
import sys
import threading
import time

try:
    from scapy.all import RadioTap, sendp, sniff
except ImportError:  # pragma: no cover - depends on the host
    sys.exit("scapy is required on the sensor: pip install scapy")

IFACE_RE = re.compile(r"^[A-Za-z0-9_.:-]{1,32}$")
MAX_LINE = 65536
MAX_FRAME = 4096
MAX_COUNT = 100
QUEUE_SIZE = 1024
MIN_TOKEN_LENGTH = 16


def log(message: str) -> None:
    print(f"[sensor] {message}", flush=True)


def run(command: list[str], check: bool = True) -> subprocess.CompletedProcess:
    log(" ".join(shlex.quote(part) for part in command))
    return subprocess.run(command, check=check, capture_output=True, text=True)


class Sensor:
    """Owns the radio: monitor mode, channel and frame injection."""

    def __init__(self, iface: str, initial_channel: int | None) -> None:
        if not IFACE_RE.match(iface):
            raise ValueError("Invalid interface name")
        self.iface = iface
        self.channel = initial_channel
        self.monitor = False
        self._subscribers: set[queue.Queue] = set()
        self._lock = threading.Lock()
        self._stop = threading.Event()
        self._sniff_thread: threading.Thread | None = None

    def subscribe(self) -> queue.Queue:
        subscriber: queue.Queue = queue.Queue(maxsize=QUEUE_SIZE)
        with self._lock:
            self._subscribers.add(subscriber)
        return subscriber

    def unsubscribe(self, subscriber: queue.Queue) -> None:
        with self._lock:
            self._subscribers.discard(subscriber)

    def broadcast(self, event: dict) -> None:
        with self._lock:
            subscribers = list(self._subscribers)
        for subscriber in subscribers:
            try:
                subscriber.put_nowait(event)
            except queue.Full:
                pass  # A slow client drops frames instead of growing memory.

    def start_monitor(self, channel: int | None) -> None:
        if self.monitor:
            if channel:
                self.set_channel(channel)
            return
        run(["ip", "link", "set", self.iface, "down"])
        run(["iw", self.iface, "set", "type", "monitor"])
        run(["ip", "link", "set", self.iface, "up"])
        if channel:
            run(["iw", self.iface, "set", "channel", str(channel)])
            self.channel = channel
        self.monitor = True
        self._stop.clear()
        self._sniff_thread = threading.Thread(target=self._sniff_loop, daemon=True)
        self._sniff_thread.start()
        self.broadcast(
            {
                "type": "status",
                "message": f"Monitor mode enabled on {self.iface}",
                "monitor": True,
                "channel": self.channel,
            }
        )

    def stop_monitor(self) -> None:
        if not self.monitor:
            return
        self._stop.set()
        if self._sniff_thread is not None:
            self._sniff_thread.join(timeout=5)
            self._sniff_thread = None
        self.monitor = False
        run(["ip", "link", "set", self.iface, "down"], check=False)
        run(["iw", self.iface, "set", "type", "managed"], check=False)
        run(["ip", "link", "set", self.iface, "up"], check=False)
        self.broadcast({"type": "status", "message": "Monitor mode disabled", "monitor": False})

    def set_channel(self, channel: int) -> None:
        if not 1 <= channel <= 196:
            raise ValueError("Channel must be between 1 and 196")
        run(["iw", self.iface, "set", "channel", str(channel)])
        self.channel = channel
        self.broadcast({"type": "status", "message": f"Channel set to {channel}", "channel": channel})

    def inject(self, frame_hex: str, count: int, channel: int | None) -> int:
        if not self.monitor:
            raise RuntimeError("Start monitor mode before injecting frames")
        raw = bytes.fromhex(frame_hex)
        if not raw or len(raw) > MAX_FRAME:
            raise ValueError(f"Frame must be 1..{MAX_FRAME} bytes")
        if not 1 <= count <= MAX_COUNT:
            raise ValueError(f"Count must be between 1 and {MAX_COUNT}")
        if channel is not None and channel != self.channel:
            self.set_channel(channel)
        packet = RadioTap() / raw
        for _ in range(count):
            sendp(packet, iface=self.iface, verbose=False)
        self.broadcast({"type": "inject_ok", "count": count})
        return count

    def _sniff_loop(self) -> None:
        def handle(packet) -> None:
            try:
                raw = bytes(packet)
                if packet.haslayer(RadioTap):
                    raw = bytes(packet[RadioTap].payload)
                if not raw:
                    return
                raw = raw[:MAX_FRAME]
                rssi = getattr(packet, "dBm_AntSignal", None)
                self.broadcast(
                    {
                        "type": "frame",
                        "ts": time.time(),
                        "channel": self.channel or 0,
                        "rssi": int(rssi) if isinstance(rssi, (int, float)) else None,
                        "len": len(raw),
                        "data": raw.hex(),
                    }
                )
            except Exception as error:  # pragma: no cover - defensive
                log(f"frame handler error: {error}")

        sniff(
            iface=self.iface,
            prn=handle,
            store=False,
            stop_filter=lambda _: self._stop.is_set(),
        )


class SensorRequestHandler(socketserver.StreamRequestHandler):
    def handle(self) -> None:
        sensor: Sensor = self.server.sensor  # type: ignore[attr-defined]
        token: str = self.server.token  # type: ignore[attr-defined]
        self.connection.settimeout(15)

        hello = self._read_message()
        if hello is None or hello.get("type") != "hello":
            self._write({"type": "error", "message": "Expected a hello message"})
            return
        supplied = hello.get("token")
        if not isinstance(supplied, str) or not hmac.compare_digest(supplied, token):
            self._write({"type": "error", "message": "Authentication failed"})
            return
        self.connection.settimeout(None)
        self._write(
            {
                "type": "hello_ok",
                "iface": sensor.iface,
                "monitor": True,
                "injection": True,
                "channels": list(range(1, 15)),
            }
        )
        log(f"client connected from {self.client_address[0]}")

        subscriber = sensor.subscribe()
        sender = threading.Thread(target=self._send_loop, args=(subscriber,), daemon=True)
        sender.start()
        try:
            while True:
                message = self._read_message()
                if message is None:
                    break
                try:
                    self._handle_message(sensor, message)
                except (ValueError, RuntimeError, subprocess.CalledProcessError) as error:
                    self._write({"type": "error", "message": str(error)})
        finally:
            sensor.unsubscribe(subscriber)
            log(f"client disconnected: {self.client_address[0]}")

    def _handle_message(self, sensor: Sensor, message: dict) -> None:
        kind = message.get("type")
        if kind == "ping":
            self._write({"type": "pong"})
        elif kind == "monitor_start":
            channel = message.get("channel")
            iface = message.get("iface")
            if iface is not None and iface != sensor.iface:
                raise ValueError("This sensor is bound to a different interface")
            sensor.start_monitor(channel if isinstance(channel, int) else None)
        elif kind == "monitor_stop":
            sensor.stop_monitor()
        elif kind == "set_channel":
            channel = message.get("channel")
            if not isinstance(channel, int):
                raise ValueError("channel must be an integer")
            sensor.set_channel(channel)
        elif kind == "inject":
            frame = message.get("frame")
            if not isinstance(frame, str):
                raise ValueError("frame must be a hex string")
            count = message.get("count", 1)
            if not isinstance(count, int):
                raise ValueError("count must be an integer")
            channel = message.get("channel")
            sensor.inject(frame, count, channel if isinstance(channel, int) else None)
        else:
            raise ValueError(f"Unknown command: {kind}")

    def _read_message(self) -> dict | None:
        try:
            line = self.rfile.readline(MAX_LINE + 1)
        except (OSError, socket.timeout):
            return None
        if not line:
            return None
        if len(line) > MAX_LINE or not line.endswith(b"\n"):
            self._write({"type": "error", "message": "Message too large or incomplete"})
            return None
        try:
            parsed = json.loads(line)
        except json.JSONDecodeError:
            self._write({"type": "error", "message": "Invalid JSON"})
            return None
        return parsed if isinstance(parsed, dict) else None

    def _write(self, message: dict) -> None:
        try:
            self.wfile.write((json.dumps(message, separators=(",", ":")) + "\n").encode())
            self.wfile.flush()
        except OSError:
            pass

    def _send_loop(self, subscriber: queue.Queue) -> None:
        while True:
            try:
                event = subscriber.get(timeout=1)
            except queue.Empty:
                continue
            self._write(event)


class SensorServer(socketserver.ThreadingTCPServer):
    allow_reuse_address = True
    daemon_threads = True

    def __init__(self, address: tuple[str, int], sensor: Sensor, token: str) -> None:
        self.sensor = sensor
        self.token = token
        super().__init__(address, SensorRequestHandler)


def main() -> int:
    parser = argparse.ArgumentParser(description="Wi-Fi sensor agent for Stryker Rootless")
    parser.add_argument("--host", default="0.0.0.0", help="listen address (default 0.0.0.0)")
    parser.add_argument("--port", type=int, default=8765, help="listen port (default 8765)")
    parser.add_argument("--iface", required=True, help="monitor-mode capable interface, e.g. wlan1")
    parser.add_argument("--channel", type=int, default=None, help="initial channel")
    parser.add_argument(
        "--token",
        default=os.environ.get("SENSOR_TOKEN"),
        help="shared token (or set SENSOR_TOKEN); at least 16 characters",
    )
    args = parser.parse_args()

    token = args.token or ""
    if len(token) < MIN_TOKEN_LENGTH:
        parser.error(f"--token (or SENSOR_TOKEN) must be at least {MIN_TOKEN_LENGTH} characters")

    try:
        sensor = Sensor(args.iface, args.channel)
    except ValueError as error:
        parser.error(str(error))

    if os.geteuid() != 0:
        log("warning: this agent usually needs root to control the Wi-Fi adapter")

    server = SensorServer((args.host, args.port), sensor, token)
    log(f"listening on {args.host}:{args.port} for interface {args.iface}")
    log("The phone stays rootless; this machine owns the radio.")
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        log("shutting down")
    finally:
        try:
            sensor.stop_monitor()
        finally:
            server.server_close()
    return 0


if __name__ == "__main__":
    sys.exit(main())
