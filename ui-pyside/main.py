#!/usr/bin/env python3
"""Small PySide6 + QML front-end for the local org.clevo.CC daemon.

The UI never touches the EC directly.  Reads come from the daemon's D-Bus
properties and JSON methods; fan/performance writes use the daemon's methods,
so PolicyKit and the daemon's persistence still apply.
"""

from __future__ import annotations

import json
import os
import sys
from datetime import datetime
from pathlib import Path

from PySide6.QtCore import QCoreApplication, Property, QObject, QTimer, QUrl, Signal, Slot
from PySide6.QtDBus import QDBusConnection, QDBusInterface, QDBusMessage
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine

BASE_DIR = Path(__file__).resolve().parent
PLATFORM_DIR = Path("/sys/devices/platform/CLV0001:00")
FAN_MODE_FILE = PLATFORM_DIR / "fan_mode"
PERF_MODE_FILE = PLATFORM_DIR / "perf_mode"

FAN_MODE_LABELS = {
    "auto": "Auto",
    "quiet": "Quiet",
    "maxq": "MaxQ",
    "max": "Max",
    "custom": "Custom",
}
PERF_MODE_LABELS = {
    "quiet": "Quiet",
    "pwrsaving": "Power Saver",
    "performance": "Performance",
    "entertainment": "Entertainment",
}


def read_text(path: Path, default: str = "") -> str:
    try:
        return path.read_text().strip() or default
    except OSError:
        return default


def as_int(value, default: int = 0) -> int:
    try:
        return int(value)
    except (TypeError, ValueError):
        return default


class Backend(QObject):
    dataChanged = Signal()
    errorChanged = Signal()
    busyChanged = Signal()

    def __init__(self, parent=None):
        super().__init__(parent)
        self._data = {
            "cpuRpm": 0,
            "gpuRpm": 0,
            "cpuTemp": 0,
            "gpuTemp": 0,
            "fanMode": 0,
            "fanModeName": "unknown",
            "perfMode": 255,
            "perfModeName": "unknown",
            "batteryPercent": 0,
            "batteryStatus": "--",
            "acOnline": False,
            "healthPercent": None,
            "thresholdEnabled": False,
            "thresholdStart": None,
            "thresholdEnd": None,
            "rgbAvailable": False,
            "rgbType": 0,
            "rgbReason": "",
            "curveText": "",
            "fanCount": 0,
            "writable": False,
            "curveWritable": False,
            "quietSupported": False,
            "powerSavingSupported": False,
            "performanceSupported": False,
            "entertainmentSupported": False,
            "daemonOk": False,
            "lastUpdate": "--",
        }
        self._error = ""
        self._busy = False
        self._iface = QDBusInterface(
            "org.clevo.CC",
            "/org/clevo/CC",
            "org.clevo.CC",
            QDBusConnection.systemBus(),
        )
        if not self._iface.isValid():
            self._set_error("org.clevo.CC 不可用，请确认 clevod 正在运行")
        self._timer = QTimer(self)
        self._timer.setInterval(1500)
        self._timer.timeout.connect(self.refresh)
        self._timer.start()
        self.refresh()

    @Property("QVariantMap", notify=dataChanged)
    def data(self):
        return self._data

    @Property(str, notify=errorChanged)
    def error(self):
        return self._error

    @Property(bool, notify=busyChanged)
    def busy(self):
        return self._busy

    def _set_error(self, message: str):
        message = message.strip()
        if self._error != message:
            self._error = message
            self.errorChanged.emit()

    def _set_busy(self, value: bool):
        if self._busy != value:
            self._busy = value
            self.busyChanged.emit()

    def _call(self, method: str, *args):
        if not self._iface.isValid():
            raise RuntimeError("D-Bus 接口不可用")
        reply = self._iface.call(method, *args)
        if reply.type() == QDBusMessage.MessageType.ErrorMessage:
            raise RuntimeError(reply.errorMessage() or "D-Bus 调用失败")
        return reply.arguments()

    def _prop(self, name: str, default=None):
        try:
            value = self._iface.property(name)
            return default if value is None else value
        except Exception:
            return default

    @Slot()
    def refresh(self):
        if not self._iface.isValid():
            self._data["daemonOk"] = False
            self.dataChanged.emit()
            return
        try:
            power = json.loads(self._call("GetPower")[0])
            caps = json.loads(self._call("GetCapabilities")[0])
            try:
                curve = json.loads(self._call("GetCurve")[0])
            except Exception:
                curve = {}
            try:
                keyboard = json.loads(self._call("GetKeyboard")[0])
            except Exception:
                keyboard = {}

            battery = next(
                (b for b in power.get("batteries", []) if b.get("present")),
                {},
            )
            thresholds = battery.get("thresholds") or {}
            power_modes = caps.get("power_modes") or {}

            fan_mode = read_text(FAN_MODE_FILE)
            if not fan_mode:
                fan_mode = {0: "auto", 1: "max", 2: "quiet", 3: "maxq", 4: "custom"}.get(
                    as_int(self._prop("FanMode", 0)), "unknown"
                )
            perf_mode = read_text(PERF_MODE_FILE)
            if not perf_mode:
                perf_mode = {0: "quiet", 1: "pwrsaving", 2: "performance", 3: "entertainment"}.get(
                    as_int(self._prop("PerfMode", 255), 255), "unknown"
                )

            def points(fan):
                return " · ".join(f"{int(t)}°C/{int(d)}%" for t, d in fan)

            curve_text = ""
            if curve:
                curve_text = (
                    f"CPU  {points(curve.get('cpu', []))}\n"
                    f"GPU1 {points(curve.get('gpu1', []))}"
                )

            health = battery.get("health_percent")
            self._data = {
                "cpuRpm": as_int(self._prop("CpuRpm", 0)),
                "gpuRpm": as_int(self._prop("GpuRpm", 0)),
                "cpuTemp": as_int(self._prop("CpuTempC", 0)),
                "gpuTemp": as_int(self._prop("GpuTempC", 0)),
                "fanMode": as_int(self._prop("FanMode", 0)),
                "fanModeName": fan_mode,
                "perfMode": as_int(self._prop("PerfMode", 255), 255),
                "perfModeName": perf_mode,
                "batteryPercent": as_int(battery.get("capacity", 0)),
                "batteryStatus": battery.get("status") or "--",
                "acOnline": bool(power.get("ac_online", False)),
                "healthPercent": round(float(health), 1) if health is not None else None,
                "thresholdEnabled": bool(thresholds.get("enabled", False)),
                "thresholdStart": thresholds.get("start"),
                "thresholdEnd": thresholds.get("end"),
                "rgbAvailable": bool(keyboard.get("available", False)),
                "rgbType": as_int(keyboard.get("firmware_kb_type", 0)),
                "rgbReason": keyboard.get("reason") or "",
                "curveText": curve_text,
                "fanCount": as_int(curve.get("fan_count", 0)),
                "writable": bool(self._prop("Writable", False)),
                "curveWritable": bool(self._prop("CurveWritable", False)),
                "quietSupported": bool(power_modes.get("quiet", False)),
                "powerSavingSupported": bool(power_modes.get("power_saving", False)),
                "performanceSupported": bool(power_modes.get("performance", False)),
                "entertainmentSupported": bool(power_modes.get("entertainment", False)),
                "daemonOk": True,
                "lastUpdate": datetime.now().strftime("%H:%M:%S"),
            }
            self.dataChanged.emit()
            self._set_error("")
        except Exception as exc:
            self._data["daemonOk"] = False
            self.dataChanged.emit()
            self._set_error(str(exc))

    def _write(self, method: str, value: str):
        if self._busy:
            return
        self._set_busy(True)
        self._set_error("")
        QCoreApplication.processEvents()
        try:
            self._call(method, value)
            self.refresh()
        except Exception as exc:
            self._set_error(str(exc))
        finally:
            self._set_busy(False)

    @Slot(str)
    def setFanMode(self, mode: str):
        self._write("SetFanMode", mode)

    @Slot(str)
    def setPerfMode(self, mode: str):
        self._write("SetPerfMode", mode)


def smoke_test() -> int:
    app = QCoreApplication(sys.argv)
    backend = Backend()
    backend.refresh()
    print(json.dumps(backend.data, indent=2, ensure_ascii=False))
    print("error:", backend.error)
    return 0 if backend.data.get("daemonOk") else 1


def main() -> int:
    if "--smoke-test" in sys.argv:
        return smoke_test()

    app = QGuiApplication(sys.argv)
    app.setApplicationName("Clevo Control")
    app.setOrganizationName("local")

    backend = Backend()
    engine = QQmlApplicationEngine()
    engine.rootContext().setContextProperty("backend", backend)
    engine.load(QUrl.fromLocalFile(os.fspath(BASE_DIR / "Main.qml")))
    if not engine.rootObjects():
        print("QML failed to load", file=sys.stderr)
        return 1

    screenshot_path = None
    if "--screenshot" in sys.argv:
        index = sys.argv.index("--screenshot")
        if index + 1 < len(sys.argv):
            screenshot_path = sys.argv[index + 1]

    if screenshot_path:
        def capture():
            roots = engine.rootObjects()
            if roots:
                screen = QGuiApplication.primaryScreen()
                if screen is not None:
                    pixmap = screen.grabWindow(roots[0].winId())
                    pixmap.save(screenshot_path)
            app.quit()

        QTimer.singleShot(1500, capture)
    elif "--smoke-ui" in sys.argv:
        QTimer.singleShot(1500, app.quit)

    return app.exec()


if __name__ == "__main__":
    raise SystemExit(main())
