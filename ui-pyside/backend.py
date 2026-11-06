"""Backend for the PySide6/QML control center.

The UI never touches the EC. EC reads and writes go through the local
``org.clevo.CC`` daemon, so PolicyKit authorization and persistence stay in
``clevod``. This module exposes those commands as a QObject the QML layer can
bind to.

Desktop backlight and output volume are host interfaces, not EC features; they
use sysfs/brightnessctl and wpctl/pactl with a graceful read-only fallback.

D-Bus traffic runs on one background thread. A slow PolicyKit prompt therefore
never freezes the window; the UI shows a busy state and receives a signal when
the write finishes.
"""

from __future__ import annotations

import json
import os
import queue
import shutil
import subprocess
import sys
import threading
from datetime import datetime
from pathlib import Path
from typing import Any

from PySide6.QtCore import (
    Property,
    QCoreApplication,
    QLocale,
    QObject,
    QSettings,
    QThread,
    Signal,
    Slot,
    Qt,
)
from PySide6.QtDBus import QDBusConnection, QDBusInterface, QDBusMessage
from PySide6.QtGui import QIcon
from PySide6.QtWidgets import QApplication, QMenu, QStyle, QSystemTrayIcon

from hardware import read_usage, set_backlight, set_volume

BASE_DIR = Path(__file__).resolve().parent

AUTOSTART_PATH = (
    Path(os.environ.get("XDG_CONFIG_HOME") or (Path.home() / ".config"))
    / "autostart"
    / "org.clevo.cc.ui.qt.desktop"
)

STRINGS = json.loads((BASE_DIR / "i18n.json").read_text(encoding="utf-8"))
if set(STRINGS.get("en", {})) != set(STRINGS.get("zh", {})):
    raise RuntimeError("i18n.json: en and zh keys must match")

FAN_MODE_NAMES = {0: "auto", 1: "max", 5: "maxq", 6: "custom", 8: "quiet"}
PERF_MODE_NAMES = {0: "quiet", 1: "pwrsaving", 2: "performance", 3: "entertainment"}

RESOLUTION_PRESETS = {
    "16:9": [
        (568, 320),
        (854, 480),
        (1024, 576),
        (1280, 720),
    ],
    "16:10": [
        (1024, 640),
        (1280, 800),
    ],
}

PALETTE = {
    "primary": [79, 140, 255],
    "secondary": [74, 222, 128],
    "swatches": [
        [239, 68, 68],
        [249, 115, 22],
        [234, 179, 8],
        [34, 197, 94],
        [59, 130, 246],
        [168, 85, 247],
        [236, 72, 153],
    ],
}

DARK_THEME = {
    "dark": True,
    "background": "#0f1115",
    "accent": "#4f8cff",
    "secondary": "#4ade80",
    "accentSoft": "#1e2c44",
    "accentBorder": "#35578f",
    "accentStrong": "#2a4a7a",
    "textPrimary": "#f2f4f7",
    "textSecondary": "#c9ced8",
    "textFaint": "#868d99",
    "border": "#2c313a",
    "divider": "#2c313a",
    "hover": "#1d222a",
    "hoverSoft": "#181c23",
    "selected": "#232a33",
    "surface": "#171a21",
    "modal": "#12151b",
    "tooltip": "#22262e",
    "danger": "#f87171",
    "dangerSoft": "#3a1f22",
    "success": "#4ade80",
    "successSoft": "#1c3328",
    "warning": "#fbbf24",
    "warningSoft": "#3a2f1a",
}

LIGHT_THEME = {
    "dark": False,
    "background": "#f3f4f6",
    "accent": "#2563eb",
    "secondary": "#16a34a",
    "accentSoft": "#dbeafe",
    "accentBorder": "#93c5fd",
    "accentStrong": "#bfdbfe",
    "textPrimary": "#111827",
    "textSecondary": "#4b5563",
    "textFaint": "#9ca3af",
    "border": "#d1d5db",
    "divider": "#e5e7eb",
    "hover": "#eef0f3",
    "hoverSoft": "#f7f8fa",
    "selected": "#e5e7eb",
    "surface": "#ffffff",
    "modal": "#ffffff",
    "tooltip": "#ffffff",
    "danger": "#dc2626",
    "dangerSoft": "#fee2e2",
    "success": "#16a34a",
    "successSoft": "#dcfce7",
    "warning": "#b45309",
    "warningSoft": "#fef3c7",
}

PERF_MODES = (
    ("tray.quiet", "quiet", 0),
    ("tray.pwrsaving", "pwrsaving", 1),
    ("tray.performance", "performance", 2),
    ("tray.entertainment", "entertainment", 3),
)

# QtDBus marshals Python ints as int32, but these daemon methods take D-Bus
# bytes (y). dbus-send can spell the exact signature, so byte writes go there.
BYTE_METHODS = {
    "SetKeyboardBrightness": ("y",),
    "SetKeyboardZone": ("s", "y", "y", "y"),
    "SetKeyboardKey": ("y", "y", "y", "y", "y"),
    "SetChargeThresholds": ("s", "y", "y"),
    "SetChargeWindow": ("s", "y", "y", "b"),
}


class WorkerError(RuntimeError):
    def __init__(self, key: str, detail: str = ""):
        super().__init__(detail or key)
        self.key = key
        self.detail = detail


def _clamp_channel(value: float) -> int:
    return max(0, min(255, round(value)))


def _rgb_from(value: Any) -> list[int] | None:
    if isinstance(value, (list, tuple)) and len(value) >= 3:
        try:
            return [_clamp_channel(float(value[0])), _clamp_channel(float(value[1])), _clamp_channel(float(value[2]))]
        except (TypeError, ValueError):
            return None
    return None


def _parse_curve(raw: Any) -> dict[str, Any] | None:
    if isinstance(raw, str):
        if not raw.strip():
            return None
        try:
            raw = json.loads(raw)
        except ValueError:
            return None
    if not isinstance(raw, dict):
        return None
    curve: dict[str, Any] = {
        "fan_count": int(raw.get("fan_count", 0) or 0),
        "init_mode": int(raw.get("init_mode", 0) or 0),
        "kb_type": int(raw.get("kb_type", 0) or 0),
    }
    for channel in ("cpu", "gpu1", "gpu2"):
        points = []
        for point in raw.get(channel, []) or []:
            if isinstance(point, (list, tuple)) and len(point) >= 2:
                try:
                    points.append([int(point[0]), int(point[1])])
                except (TypeError, ValueError):
                    pass
        curve[channel] = points
    return curve


def _parse_keyboard(raw: Any) -> dict[str, Any]:
    if isinstance(raw, str):
        try:
            raw = json.loads(raw) if raw.strip() else {}
        except ValueError:
            raw = {}
    if not isinstance(raw, dict):
        raw = {}
    keys = raw.get("keys")
    normalised = []
    if isinstance(keys, list):
        for row in keys[:6]:
            if not isinstance(row, list):
                continue
            normalised.append([_rgb_from(entry) or [0, 0, 0] for entry in row[:20]])
    return {
        "available": bool(raw.get("available", False)),
        "writable": bool(raw.get("writable", False)),
        "firmware_kb_type": raw.get("firmware_kb_type"),
        "backend": raw.get("backend") or "none",
        "reason": raw.get("reason") or "",
        "vendor_id": raw.get("vendor_id"),
        "product_id": raw.get("product_id"),
        "mode": raw.get("mode") or "off",
        "modes": raw.get("modes") or ["off", "static"],
        "brightness": int(raw.get("brightness", 0) or 0),
        "keys": normalised,
    }


def _parse_power(raw: Any) -> dict[str, Any]:
    empty = {
        "available": False,
        "ac_online": None,
        "batteries": [],
        "platform_profile": {"driver": None, "current": None, "choices": [], "reason": None},
        "errors": [],
    }
    if isinstance(raw, str):
        try:
            raw = json.loads(raw) if raw.strip() else None
        except ValueError:
            return empty
    return raw if isinstance(raw, dict) else empty


def _empty_usage() -> dict[str, Any]:
    return {
        "cpu_percent": 0,
        "cpu_temp_c": None,
        "cpu_freq_mhz": None,
        "cpu_max_mhz": None,
        "cpu_model": "",
        "gpu_percent": None,
        "gpu_temp_c": None,
        "gpu_freq_mhz": None,
        "gpu_names": [],
        "gpu_available": False,
        "memory_percent": 0,
        "memory_total_mb": 0,
        "swap_percent": 0,
        "disks": [],
        "locks": {"caps": None, "num": None, "scroll": None},
        "backlight": {"percent": 0, "available": False, "writable": False, "device": "", "tool": ""},
        "volume": {
            "percent": 0,
            "muted": False,
            "available": False,
            "writable": False,
            "tool": "",
        },
    }


class DaemonWorker(QThread):
    """One thread owns the D-Bus interface and the hardware sampling state."""

    snapshotReady = Signal(dict)
    writeFinished = Signal(str, bool, str, str)

    def __init__(self) -> None:
        super().__init__()
        self._commands: queue.Queue[tuple[str, str, tuple[Any, ...]] | None] = queue.Queue()
        self._stop = threading.Event()
        self._iface: QDBusInterface | None = None
        self._previous_cpu = None
        self._cycle = 0
        self._forced_curve = True
        self._last_power = _parse_power(None)
        self._last_capabilities: dict[str, Any] = {}
        self._last_curve: dict[str, Any] | None = None
        self._last_factory: dict[str, Any] | None = None
        self._last_keyboard = _parse_keyboard(None)
        self._cpu_history: list[int] = []
        self._gpu_history: list[int] = []

    def enqueue(self, action: str, method: str, args: tuple[Any, ...] = ()) -> None:
        self._commands.put((action, method, args))

    def stop(self) -> None:
        self._stop.set()
        self._commands.put(None)

    def _connect(self) -> bool:
        if self._iface is None:
            self._iface = QDBusInterface(
                "org.clevo.CC",
                "/org/clevo/CC",
                "org.clevo.CC",
                QDBusConnection.systemBus(),
            )
            self._iface.setTimeout(30000)
        return self._iface.isValid()

    def _call(self, method: str, *args: Any) -> list[Any]:
        if self._iface is None:
            raise WorkerError("error.daemon")
        reply = self._iface.call(method, *args)
        if reply.type() == QDBusMessage.MessageType.ErrorMessage:
            raise WorkerError("error.call", reply.errorMessage())
        return list(reply.arguments())

    def _call_bytes(self, method: str, args: tuple[Any, ...], signature: tuple[str, ...]) -> None:
        tool = shutil.which("dbus-send")
        if tool is None:
            raise WorkerError("error.call", "dbus-send not found")
        command = [
            tool,
            "--system",
            "--print-reply",
            "--reply-timeout=65000",
            "--dest=org.clevo.CC",
            "/org/clevo/CC",
            f"org.clevo.CC.{method}",
        ]
        for kind, value in zip(signature, args):
            if kind == "s":
                command.append("string:" + str(value))
            elif kind == "b":
                command.append("boolean:" + ("true" if value else "false"))
            else:
                command.append("byte:" + str(int(value)))
        try:
            result = subprocess.run(command, capture_output=True, text=True, timeout=70, check=False)
        except (OSError, subprocess.SubprocessError) as error:
            raise WorkerError("error.call", str(error)) from error
        if result.returncode != 0:
            detail = (result.stderr or result.stdout).strip()
            raise WorkerError("error.call", detail or "dbus-send failed")

    def _property(self, name: str, default: Any = None) -> Any:
        if self._iface is None:
            return default
        try:
            value = self._iface.property(name)
        except Exception:
            return default
        return default if value is None else value

    def _json(self, method: str) -> Any:
        args = self._call(method)
        return json.loads(args[0]) if args and isinstance(args[0], str) else None

    def run(self) -> None:
        self._safe_publish()
        while not self._stop.is_set():
            command = None
            try:
                command = self._commands.get(timeout=2.0)
            except queue.Empty:
                pass
            if command is None and self._stop.is_set():
                break
            if command is not None:
                action, method, args = command
                self._perform(action, method, args)
            self._safe_publish()
        if self._iface is not None:
            self._iface = None

    def _safe_publish(self) -> None:
        """Keep the polling thread alive if one reading raises unexpectedly."""
        try:
            self._publish()
        except Exception as error:  # noqa: BLE001 - surfaced in the UI
            self.snapshotReady.emit({
                "daemonOk": False,
                "freshness": "unknown",
                "writable": False,
                "curveWritable": False,
                "fanCount": 0,
                "fanMode": 255,
                "fanModeName": "unknown",
                "perfMode": 255,
                "perfModeName": "unknown",
                "cpuRpm": 0,
                "gpuRpm": 0,
                "cpuTemp": None,
                "gpuTemp": None,
                "cpu": {"rpm": 0, "tempC": None, "available": True},
                "gpu1": {"rpm": 0, "tempC": None, "available": True},
                "gpu2": {"rpm": 0, "tempC": None, "available": False},
                "curve": self._last_curve,
                "factoryCurve": self._last_factory,
                "keyboard": self._last_keyboard,
                "power": self._last_power,
                "capabilities": self._last_capabilities,
                "usage": _empty_usage(),
                "cpuHistory": list(self._cpu_history),
                "gpuHistory": list(self._gpu_history),
                "lastUpdate": datetime.now().strftime("%H:%M:%S"),
                "errorKey": "error.call",
                "errorDetail": str(error),
            })

    def _perform(self, action: str, method: str, args: tuple[Any, ...]) -> None:
        try:
            connected = self._connect()
        except Exception as error:  # noqa: BLE001 - surfaced in the UI
            self.writeFinished.emit(action, False, "error.call", str(error))
            return
        if not connected:
            self.writeFinished.emit(action, False, "error.daemon", "")
            return
        try:
            signature = BYTE_METHODS.get(method)
            if signature is not None:
                self._call_bytes(method, args, signature)
            else:
                self._call(method, *args)
        except WorkerError as error:
            self.writeFinished.emit(action, False, error.key, error.detail)
            return
        except Exception as error:  # noqa: BLE001 - shown to the user
            self.writeFinished.emit(action, False, "error.call", str(error))
            return
        if action in ("curve", "fanMode", "poll", "refresh"):
            self._forced_curve = True
        if action not in ("poll", "refresh"):
            self.writeFinished.emit(action, True, "", "")

    def _publish(self) -> None:
        data: dict[str, Any] = {
            "daemonOk": False,
            "freshness": "unknown",
            "writable": False,
            "curveWritable": False,
            "fanCount": 0,
            "fanMode": 255,
            "fanModeName": "unknown",
            "perfMode": 255,
            "perfModeName": "unknown",
            "cpuRpm": 0,
            "gpuRpm": 0,
            "cpuTemp": None,
            "gpuTemp": None,
            "cpu": {"rpm": 0, "tempC": None, "available": True},
            "gpu1": {"rpm": 0, "tempC": None, "available": True},
            "gpu2": {"rpm": 0, "tempC": None, "available": False},
            "curve": self._last_curve,
            "factoryCurve": self._last_factory,
            "keyboard": self._last_keyboard,
            "power": self._last_power,
            "capabilities": self._last_capabilities,
            "usage": _empty_usage(),
            "cpuHistory": list(self._cpu_history),
            "gpuHistory": list(self._gpu_history),
            "lastUpdate": datetime.now().strftime("%H:%M:%S"),
        }
        if not self._connect():
            data["errorKey"] = "error.daemon"
            self.snapshotReady.emit(data)
            return
        self._cycle += 1

        errors: list[str] = []
        power_error = ""
        try:
            self._last_power = _parse_power(self._json("GetPower"))
        except WorkerError as error:
            power_error = error.detail or error.key
            errors.append(power_error)
        if self._cycle == 1 or self._cycle % 15 == 0 or not self._last_capabilities:
            try:
                self._last_capabilities = self._json("GetCapabilities") or {}
            except WorkerError as error:
                errors.append(error.detail or error.key)

        curve = _parse_curve(self._property("FanCurve", ""))
        if curve is None or self._forced_curve:
            try:
                curve = _parse_curve(self._json("GetCurve"))
            except WorkerError as error:
                errors.append(error.detail or error.key)
            self._forced_curve = False
        if curve is not None:
            self._last_curve = curve
        factory = _parse_curve(self._property("FactoryCurve", ""))
        if factory is not None:
            self._last_factory = factory

        keyboard = _parse_keyboard(self._property("KeyboardState", ""))
        if not keyboard["available"] and not keyboard["keys"]:
            try:
                keyboard = _parse_keyboard(self._json("GetKeyboard"))
            except WorkerError as error:
                errors.append(error.detail or error.key)
        self._last_keyboard = keyboard

        fan_mode = int(self._property("FanMode", 255))
        perf_mode = int(self._property("PerfMode", 255))
        cpu_rpm = int(self._property("CpuRpm", 0) or 0)
        gpu_rpm = int(self._property("GpuRpm", 0) or 0)
        cpu_temp_raw = int(self._property("CpuTempC", 0) or 0)
        gpu_temp_raw = int(self._property("GpuTempC", 0) or 0)
        cpu_temp = cpu_temp_raw if cpu_temp_raw > 0 else None
        gpu_temp = gpu_temp_raw if gpu_temp_raw > 0 else None
        fan_count = int(self._property("FanCount", 0) or 0)
        usage, self._previous_cpu = read_usage(
            self._previous_cpu,
            cpu_temp,
            gpu_temp,
            fan_count >= 2,
        )
        self._cpu_history = (self._cpu_history + [cpu_rpm])[-60:]
        self._gpu_history = (self._gpu_history + [gpu_rpm])[-60:]

        data.update(
            {
                "daemonOk": True,
                "freshness": str(self._property("FanFreshness", "unknown")),
                "writable": bool(self._property("Writable", False)),
                "curveWritable": bool(self._property("CurveWritable", False)),
                "fanCount": fan_count,
                "fanMode": fan_mode,
                "fanModeName": FAN_MODE_NAMES.get(fan_mode, "unknown"),
                "perfMode": perf_mode,
                "perfModeName": PERF_MODE_NAMES.get(perf_mode, "unknown"),
                "cpuRpm": cpu_rpm,
                "gpuRpm": gpu_rpm,
                "cpuTemp": cpu_temp,
                "gpuTemp": gpu_temp,
                "cpu": {"rpm": cpu_rpm, "tempC": cpu_temp, "available": True},
                "gpu1": {"rpm": gpu_rpm, "tempC": gpu_temp, "available": True},
                "usage": usage,
                "cpuHistory": list(self._cpu_history),
                "gpuHistory": list(self._gpu_history),
                "powerError": power_error,
            }
        )
        if errors:
            data["warning"] = "; ".join(errors[:3])
        self.snapshotReady.emit(data)


class Backend(QObject):
    dataChanged = Signal()
    appearanceChanged = Signal()
    themeChanged = Signal()
    languageChanged = Signal()
    errorChanged = Signal()
    busyChanged = Signal()
    autostartChanged = Signal()
    trayAvailableChanged = Signal()
    quittingChanged = Signal()
    notified = Signal(str)
    operationFinished = Signal(str, bool, str)

    def __init__(self, start_hidden: bool = False, parent: QObject | None = None) -> None:
        super().__init__(parent)
        self._settings = QSettings("clevo-cc", "ui")
        self._language = self._initial_language()
        self._start_hidden = start_hidden
        self._quitting = False
        self._busy = False
        self._error_key = ""
        self._error_detail = ""
        self._error_raw = ""
        self._error_sticky = False
        self._window = None
        self._tray: QSystemTrayIcon | None = None
        self._tray_menu: QMenu | None = None
        self._tray_available = False
        self._tray_signature: tuple[int, str] | None = None

        self._appearance = self._load_appearance()
        self._theme = self._compute_theme()

        self._autostart = False
        self._autostart_known = False
        self._refresh_autostart_state()

        self._data: dict[str, Any] = {
            "daemonOk": False,
            "freshness": "unknown",
            "writable": False,
            "curveWritable": False,
            "fanCount": 0,
            "fanMode": 255,
            "fanModeName": "unknown",
            "perfMode": 255,
            "perfModeName": "unknown",
            "cpuRpm": 0,
            "gpuRpm": 0,
            "cpuTemp": None,
            "gpuTemp": None,
            "cpu": {"rpm": 0, "tempC": None, "available": True},
            "gpu1": {"rpm": 0, "tempC": None, "available": True},
            "gpu2": {"rpm": 0, "tempC": None, "available": False},
            "curve": None,
            "factoryCurve": None,
            "keyboard": _parse_keyboard(None),
            "power": _parse_power(None),
            "capabilities": {},
            "usage": _empty_usage(),
            "cpuHistory": [],
            "gpuHistory": [],
            "lastUpdate": "--",
        }

        self._worker = DaemonWorker()
        self._worker.snapshotReady.connect(self._on_snapshot)
        self._worker.writeFinished.connect(self._on_write_finished)
        self._worker.start()

    # ---------------------------------------------------------------- properties

    @Property("QVariantMap", notify=dataChanged)
    def data(self) -> dict[str, Any]:
        return self._data

    @Property("QVariantMap", notify=appearanceChanged)
    def appearance(self) -> dict[str, Any]:
        return self._appearance

    @Property("QVariantMap", notify=themeChanged)
    def theme(self) -> dict[str, Any]:
        return self._theme

    @Property("QVariantMap", constant=True)
    def palette(self) -> dict[str, Any]:
        return PALETTE

    @Property(str, notify=languageChanged)
    def language(self) -> str:
        return self._language

    @language.setter
    def language(self, value: str) -> None:
        if value not in STRINGS or value == self._language:
            return
        self._language = value
        self._settings.setValue("language", value)
        self.languageChanged.emit()
        if self._error_key:
            self.errorChanged.emit()
        self._update_tray_menu()

    @Property("QVariantMap", notify=languageChanged)
    def strings(self) -> dict[str, str]:
        return STRINGS[self._language]

    @Property(str, notify=errorChanged)
    def error(self) -> str:
        if not self._error_key:
            return self._error_raw
        message = STRINGS[self._language].get(self._error_key, self._error_key)
        return f"{message}: {self._error_detail}" if self._error_detail else message

    @Property(bool, notify=busyChanged)
    def busy(self) -> bool:
        return self._busy

    @Property(bool, constant=True)
    def startHidden(self) -> bool:
        return self._start_hidden

    @Property(bool, notify=quittingChanged)
    def quitting(self) -> bool:
        return self._quitting

    @Property(bool, notify=trayAvailableChanged)
    def trayAvailable(self) -> bool:
        return self._tray_available

    @Property(bool, notify=autostartChanged)
    def autostart(self) -> bool:
        return self._autostart

    @Property(bool, notify=autostartChanged)
    def autostartKnown(self) -> bool:
        return self._autostart_known

    @Property(int, notify=themeChanged)
    def designHeight(self) -> int:
        return 1000 if self._appearance["aspect"] == "16:10" else 900

    # ------------------------------------------------------------------- helpers

    def _initial_language(self) -> str:
        saved = str(self._settings.value("language", "") or "")
        if saved in STRINGS:
            return saved
        return "zh" if QLocale.system().name().lower().startswith("zh") else "en"

    def _localized(self, key: str, **kwargs: Any) -> str:
        text = STRINGS[self._language].get(key, key)
        return text.format(**kwargs) if kwargs else text

    def _notify(self, text: str) -> None:
        self.notified.emit(text)

    def _set_error_key(self, key: str, detail: str = "", sticky: bool = False) -> None:
        self._error_key = key
        self._error_detail = str(detail).strip()
        self._error_raw = ""
        self._error_sticky = sticky
        self.errorChanged.emit()

    def _set_error_raw(self, message: str, sticky: bool = False) -> None:
        self._error_key = ""
        self._error_detail = ""
        self._error_raw = str(message).strip()
        self._error_sticky = sticky
        self.errorChanged.emit()

    def _clear_error(self) -> None:
        if self._error_key or self._error_raw:
            self._error_key = ""
            self._error_detail = ""
            self._error_raw = ""
            self._error_sticky = False
            self.errorChanged.emit()

    def _set_busy(self, value: bool) -> None:
        if self._busy != value:
            self._busy = value
            self.busyChanged.emit()

    def _app_icon(self) -> QIcon:
        app = QApplication.instance()
        style = app.style() if isinstance(app, QApplication) else None
        return style.standardIcon(QStyle.StandardPixmap.SP_ComputerIcon) if style else QIcon()

    def _refresh_app_icon(self) -> None:
        icon = self._app_icon()
        app = QApplication.instance()
        if isinstance(app, QApplication):
            app.setWindowIcon(icon)
        if self._tray is not None:
            self._tray.setIcon(icon)

    # ---------------------------------------------------------------- appearance

    @staticmethod
    def _default_size(aspect: str) -> tuple[int, int]:
        presets = RESOLUTION_PRESETS.get(aspect, RESOLUTION_PRESETS["16:9"])
        return presets[-1]

    def _load_appearance(self) -> dict[str, Any]:
        def value(key: str, default: Any) -> Any:
            raw = self._settings.value(key, default)
            return default if raw is None else raw

        mode = str(value("mode", "dark"))
        if mode not in ("dark", "light"):
            mode = "dark"
        aspect = str(value("aspect", "16:9"))
        if aspect not in RESOLUTION_PRESETS:
            aspect = "16:9"
        width = int(value("displayWidth", self._default_size(aspect)[0]))
        height = int(value("displayHeight", self._default_size(aspect)[1]))
        if (width, height) not in RESOLUTION_PRESETS[aspect]:
            width, height = self._default_size(aspect)

        return {
            "mode": mode,
            "aspect": aspect,
            "displayWidth": width,
            "displayHeight": height,
        }

    def _store_appearance(self) -> None:
        for key, value in self._appearance.items():
            self._settings.setValue(key, value)

    def _compute_theme(self) -> dict[str, Any]:
        dark = self._appearance["mode"] == "dark"
        theme = dict(DARK_THEME if dark else LIGHT_THEME)
        theme["designHeight"] = self.designHeight
        return theme

    def _theme_dirty(self) -> None:
        self._theme = self._compute_theme()
        self.themeChanged.emit()

    @Slot(str, "QVariant")
    def setAppearance(self, key: str, value: Any) -> None:
        if key != "mode" or value not in ("dark", "light"):
            return
        if self._appearance["mode"] == value:
            return
        self._appearance["mode"] = value
        self._store_appearance()
        self.appearanceChanged.emit()
        self._theme_dirty()

    @Slot(str, int, int)
    def setDisplay(self, aspect: str, width: int, height: int) -> None:
        if aspect not in RESOLUTION_PRESETS:
            return
        presets = RESOLUTION_PRESETS[aspect]
        if (width, height) not in presets:
            width, height = self._default_size(aspect)
        self._appearance["aspect"] = aspect
        self._appearance["displayWidth"] = width
        self._appearance["displayHeight"] = height
        self._store_appearance()
        self.appearanceChanged.emit()
        self._theme_dirty()
        self.applyWindowSize()

    @Slot()
    def resetDisplay(self) -> None:
        self.setDisplay("16:9", *self._default_size("16:9"))

    # -------------------------------------------------------------------- daemon

    def _on_snapshot(self, data: dict[str, Any]) -> None:
        error_key = data.pop("errorKey", "")
        self._data = data
        self.dataChanged.emit()
        if error_key:
            self._set_error_key(error_key, data.get("errorDetail", ""))
        elif data.get("daemonOk") and not self._error_sticky:
            self._clear_error()
        self._update_tray_menu()

    def _on_write_finished(self, action: str, ok: bool, key: str, detail: str) -> None:
        self._set_busy(False)
        if action in ("poll", "refresh"):
            if not ok:
                self._set_error_key(key or "error.call", detail)
            return
        if ok:
            self._clear_error()
        else:
            self._set_error_key(key or "error.call", detail, sticky=True)
        self.operationFinished.emit(action, ok, detail)
        self._update_tray_menu()

    def _enqueue(self, action: str, method: str, args: tuple[Any, ...] = ()) -> None:
        if self._busy:
            return
        self._set_busy(True)
        self._clear_error()
        self._worker.enqueue(action, method, args)

    @Slot()
    def refresh(self) -> None:
        self._worker.enqueue("poll", "Poll")

    @Slot()
    def clearError(self) -> None:
        self._clear_error()

    @Slot(str)
    def setFanMode(self, mode: str) -> None:
        self._enqueue("fanMode", "SetFanMode", (mode,))

    @Slot(str)
    def setPerfMode(self, mode: str) -> None:
        self._enqueue("perfMode", "SetPerfMode", (mode,))

    @Slot("QVariantList", "QVariantList")
    def setFanCurve(self, cpu: list[Any], gpu1: list[Any]) -> None:
        base = self._data.get("curve") or {}

        def points(source: Any) -> list[list[int]]:
            result = []
            for point in source:
                if isinstance(point, (list, tuple)) and len(point) >= 2:
                    result.append([int(point[0]), int(point[1])])
            return result

        payload = {
            "cpu": points(cpu),
            "gpu1": points(gpu1),
            "gpu2": points(base.get("gpu2") or []),
        }
        self._enqueue("curve", "SetCurve", (json.dumps(payload),))

    @Slot(str)
    def setKeyboardMode(self, mode: str) -> None:
        self._enqueue("keyboard", "SetKeyboardMode", (mode,))

    @Slot(int)
    def setKeyboardBrightness(self, level: int) -> None:
        self._enqueue("keyboard", "SetKeyboardBrightness", (max(0, min(100, level)),))

    @Slot(str, "QVariantList")
    def setKeyboardZone(self, zone: str, color: list[Any]) -> None:
        rgb = _rgb_from(color)
        if rgb is None:
            return
        self._enqueue("keyboard", "SetKeyboardZone", (zone, rgb[0], rgb[1], rgb[2]))

    @Slot(int)
    def setScreenBrightness(self, percent: int) -> None:
        if not set_backlight(percent):
            self._set_error_key("error.backlight")

    @Slot(int)
    def setOutputVolume(self, percent: int) -> None:
        if not set_volume(percent):
            self._set_error_key("error.volume")

    @Slot(str, int, int, int)
    def setChargeThresholds(self, battery: str, start: int, end: int, enabled: int) -> None:
        start_value = None if start < 0 else max(0, min(100, start))
        end_value = max(1, min(100, end))
        if enabled >= 0:
            self._enqueue(
                "thresholds",
                "SetChargeWindow",
                (battery, 255 if start_value is None else start_value, end_value, bool(enabled)),
            )
        else:
            self._enqueue(
                "thresholds",
                "SetChargeThresholds",
                (battery, 255 if start_value is None else start_value, end_value),
            )

    @Slot(str)
    def notImplemented(self, feature: str) -> None:
        self._notify(self._localized("toast.notImplemented", feature=feature))

    # ----------------------------------------------------------------- autostart

    @staticmethod
    def _desktop_exec_arg(value: str) -> str:
        quoted = '"'
        for char in value:
            if char in ('"', "$", "`"):
                quoted += "\\"
            if char == "\\":
                quoted += "\\\\"
            elif char == "%":
                quoted += "%%"
            else:
                quoted += char
        return quoted + '"'

    def _refresh_autostart_state(self) -> None:
        try:
            if not AUTOSTART_PATH.exists():
                enabled, known = False, True
            else:
                enabled, known = False, True
                in_entry = False
                has_exec = False
                hidden = False
                for raw in AUTOSTART_PATH.read_text(encoding="utf-8").splitlines():
                    line = raw.strip()
                    if line.startswith("["):
                        in_entry = line == "[Desktop Entry]"
                    elif in_entry and "=" in line:
                        key, value = line.split("=", 1)
                        if key == "Hidden":
                            hidden = value.strip() == "true"
                        elif key == "Exec":
                            has_exec = bool(value.strip())
                enabled = has_exec and not hidden
        except OSError as error:
            enabled, known = False, False
            self._set_error_key("error.autostart", str(error), sticky=True)
        changed = enabled != self._autostart or known != self._autostart_known
        self._autostart = enabled
        self._autostart_known = known
        if known and self._error_key == "error.autostart":
            self._clear_error()
        if changed:
            self.autostartChanged.emit()

    @Slot()
    def refreshAutostart(self) -> None:
        self._refresh_autostart_state()

    @Slot(bool)
    def setAutostart(self, enabled: bool) -> None:
        try:
            if enabled:
                AUTOSTART_PATH.parent.mkdir(parents=True, exist_ok=True)
                command = " ".join(
                    [
                        self._desktop_exec_arg(sys.executable or "python3"),
                        self._desktop_exec_arg(str(BASE_DIR / "main.py")),
                        "--tray",
                    ]
                )
                text = (
                    "[Desktop Entry]\n"
                    "Type=Application\n"
                    "Name=Clevo Control Center (Qt)\n"
                    f"Exec={command}\n"
                    "Terminal=false\n"
                    "StartupNotify=false\n"
                    "Hidden=false\n"
                )
                temporary = AUTOSTART_PATH.with_suffix(".tmp")
                temporary.write_text(text, encoding="utf-8")
                temporary.replace(AUTOSTART_PATH)
            else:
                AUTOSTART_PATH.parent.mkdir(parents=True, exist_ok=True)
                AUTOSTART_PATH.write_text(
                    "[Desktop Entry]\nType=Application\nName=Clevo Control Center (Qt)\nHidden=true\n",
                    encoding="utf-8",
                )
        except OSError as error:
            self._set_error_key("error.autostart", str(error), sticky=True)
            self.autostartChanged.emit()
            return
        self._refresh_autostart_state()
        self._notify(self._localized("notice.saved"))

    # --------------------------------------------------------------------- tray

    def enableTray(self) -> None:
        if self._tray is not None:
            return
        icon = self._app_icon()
        self._refresh_app_icon()
        self._tray_available = QSystemTrayIcon.isSystemTrayAvailable()
        self.trayAvailableChanged.emit()
        if not self._tray_available:
            return
        self._tray = QSystemTrayIcon(icon, self)
        self._tray.setToolTip("Clevo Control Center")
        self._tray_menu = QMenu()
        self._tray.setContextMenu(self._tray_menu)
        self._tray.activated.connect(self._on_tray_activated)
        self._update_tray_menu(force=True)
        self._tray.show()

    def _on_tray_activated(self, reason: QSystemTrayIcon.ActivationReason) -> None:
        if reason in (
            QSystemTrayIcon.ActivationReason.Trigger,
            QSystemTrayIcon.ActivationReason.DoubleClick,
        ):
            self.showWindow()

    def _update_tray_menu(self, force: bool = False) -> None:
        if self._tray_menu is None:
            return
        current = int(self._data.get("perfMode", 255))
        signature = (current, self._language)
        if not force and signature == self._tray_signature:
            return
        self._tray_signature = signature
        self._tray_menu.clear()
        perf_menu = self._tray_menu.addMenu(self._localized("tray.perfMode"))
        for label_key, mode, value in PERF_MODES:
            mark = "▶ " if value == current else "・ "
            action = perf_menu.addAction(mark + self._localized(label_key))
            action.triggered.connect(lambda _checked=False, mode_name=mode: self.setPerfMode(mode_name))
        self._tray_menu.addSeparator()
        show = self._tray_menu.addAction(self._localized("tray.open"))
        show.triggered.connect(self.showWindow)
        quit_action = self._tray_menu.addAction(self._localized("tray.quit"))
        quit_action.triggered.connect(self.quitApp)

    # ------------------------------------------------------------------- window

    def attachWindow(self, window: Any) -> None:
        self._window = window
        self._update_window_title()

    def _update_window_title(self) -> None:
        if self._window is not None:
            self._window.setTitle(self._localized("app.title"))

    @Slot()
    def applyWindowSize(self) -> None:
        if self._window is None:
            return
        self._window.resize(self._appearance["displayWidth"], self._appearance["displayHeight"])

    @Slot()
    def minimizeWindow(self) -> None:
        if self._window is not None:
            self._window.showMinimized()

    @Slot()
    def toggleFullscreen(self) -> None:
        if self._window is None:
            return
        if bool(self._window.windowStates() & Qt.WindowState.WindowFullScreen):
            self._window.showNormal()
        else:
            self._window.showFullScreen()

    @Slot()
    def hideToTray(self) -> None:
        if self._tray_available and self._tray is not None:
            if self._window is not None:
                self._window.hide()
        else:
            self.quitApp()

    @Slot()
    def showWindow(self) -> None:
        if self._window is None:
            return
        self._window.showNormal()
        self._window.raise_()
        self._window.requestActivate()

    @Slot()
    def quitApp(self) -> None:
        self._quitting = True
        self.quittingChanged.emit()
        if self._tray is not None:
            self._tray.hide()
        app = QCoreApplication.instance()
        if app is not None:
            app.quit()

    def shutdown(self) -> None:
        self._worker.stop()
        if not self._worker.wait(2000):
            # A PolicyKit prompt can keep the D-Bus call alive longer than the
            # process should wait. Terminating at shutdown is safer than letting
            # Qt destroy a running QThread and abort the process.
            self._worker.terminate()
            self._worker.wait(1000)
        if self._tray is not None:
            self._tray.hide()
        self._tray = None
