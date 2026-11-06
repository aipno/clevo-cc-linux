"""Host readings and desktop controls for the Qt dashboard.

The daemon remains the only source of fan temperatures and EC writes; this
module enriches the snapshot with CPU/GPU, memory, disk, lock-LED, backlight and
output-volume data read directly from the host. Backlight/volume setters are
best-effort: unsupported or non-writable interfaces report read-only instead of
pretending to work.
"""

from __future__ import annotations

import os
import re
import shutil
import subprocess
from pathlib import Path

CpuSample = tuple[int, int]

_MODEL_CACHE: dict[str, object] = {}


def _run(command: list[str]) -> subprocess.CompletedProcess[str] | None:
    try:
        return subprocess.run(command, capture_output=True, text=True, timeout=2, check=False)
    except (OSError, subprocess.SubprocessError):
        return None


def read_cpu_sample() -> CpuSample | None:
    try:
        text = Path("/proc/stat").read_text(encoding="utf-8")
    except OSError:
        return None
    line = next((line for line in text.splitlines() if line.startswith("cpu ")), None)
    if line is None:
        return None
    try:
        values = [int(value) for value in line.split()[1:]]
    except ValueError:
        return None
    if len(values) < 4:
        return None
    idle = values[3] + (values[4] if len(values) > 4 else 0)
    return idle, sum(values)


def cpu_percent(previous: CpuSample | None, current: CpuSample | None) -> tuple[int, CpuSample | None]:
    if current is None:
        return 0, previous
    if previous is None:
        return 0, current
    total_delta = current[1] - previous[1]
    idle_delta = current[0] - previous[0]
    if total_delta <= 0:
        return 0, current
    busy = max(0, total_delta - idle_delta)
    return min(100, busy * 100 // total_delta), current


def read_mhz(path: Path) -> int | None:
    try:
        value = int(path.read_text(encoding="utf-8").strip())
    except (OSError, ValueError):
        return None
    # cpufreq reports kHz while most GPU sysfs nodes report MHz.
    return value // 1000 if value > 10_000 else value


def cpu_model() -> str:
    cached = _MODEL_CACHE.get("cpu_model")
    if cached is not None:
        return str(cached)
    name = ""
    try:
        for line in Path("/proc/cpuinfo").read_text(encoding="utf-8").splitlines():
            if line.lower().startswith("model name"):
                name = line.split(":", 1)[1].strip()
                break
    except OSError:
        pass
    _MODEL_CACHE["cpu_model"] = name
    return name


def _clean_pci_name(line: str) -> str:
    if ": " not in line:
        return ""
    name = line.split(": ", 1)[1].strip()
    name = re.sub(r"\s*\(rev [0-9a-fA-F]+\)$", "", name)
    for prefix in (
        "NVIDIA Corporation ",
        "Advanced Micro Devices, Inc. [AMD/ATI] ",
        "Intel Corporation ",
    ):
        if name.startswith(prefix):
            name = name[len(prefix):]
    return name


def gpu_names() -> list[str]:
    cached = _MODEL_CACHE.get("gpu_names")
    if cached is not None:
        return list(cached)  # type: ignore[arg-type]
    output = _run(["lspci"])
    names: list[str] = []
    if output is not None and output.returncode == 0:
        for line in output.stdout.splitlines():
            lower = line.lower()
            if not any(
                kind in lower
                for kind in ("vga compatible controller", "3d controller", "display controller")
            ):
                continue
            name = _clean_pci_name(line)
            if name and name not in names:
                names.append(name)
    _MODEL_CACHE["gpu_names"] = names
    return names


def cpu_max_mhz() -> int | None:
    cached = _MODEL_CACHE.get("cpu_max_mhz")
    if cached is not None:
        return int(cached)  # type: ignore[arg-type]
    value = None
    for path in (
        Path("/sys/devices/system/cpu/cpufreq/policy0/cpuinfo_max_freq"),
        Path("/sys/devices/system/cpu/cpu0/cpufreq/cpuinfo_max_freq"),
    ):
        value = read_mhz(path)
        if value is not None:
            break
    _MODEL_CACHE["cpu_max_mhz"] = value
    return value


def cpu_freq_mhz() -> int | None:
    for path in (
        Path("/sys/devices/system/cpu/cpufreq/policy0/scaling_cur_freq"),
        Path("/sys/devices/system/cpu/cpu0/cpufreq/scaling_cur_freq"),
        Path("/sys/devices/system/cpu/cpufreq/policy0/cpuinfo_cur_freq"),
    ):
        value = read_mhz(path)
        if value is not None:
            return value
    return None


def parse_percent(value: str) -> int | None:
    try:
        return max(0, min(100, int(value.strip().rstrip("%").strip())))
    except ValueError:
        return None


def gpu_percent_from_sysfs() -> int | None:
    try:
        entries = list(Path("/sys/class/drm").iterdir())
    except OSError:
        return None
    for entry in entries:
        device = entry / "device"
        for name in ("gpu_busy_percent", "gt_busy_percent", "busy_percent"):
            try:
                value = (device / name).read_text(encoding="utf-8")
            except OSError:
                continue
            result = parse_percent(value)
            if result is not None:
                return result
    return None


def gpu_percent_from_nvidia_smi() -> int | None:
    try:
        output = subprocess.run(
            ["nvidia-smi", "--query-gpu=utilization.gpu", "--format=csv,noheader,nounits"],
            capture_output=True,
            text=True,
            timeout=2,
            check=False,
        )
    except (OSError, subprocess.SubprocessError):
        return None
    if output.returncode != 0:
        return None
    for line in output.stdout.replace("\r", "\n").splitlines():
        result = parse_percent(line)
        if result is not None:
            return result
    return None


def gpu_percent() -> int | None:
    value = gpu_percent_from_sysfs()
    return value if value is not None else gpu_percent_from_nvidia_smi()


def gpu_freq_from_sysfs() -> int | None:
    try:
        entries = list(Path("/sys/class/drm").iterdir())
    except OSError:
        return None
    for entry in entries:
        device = entry / "device"
        for name in ("gt_cur_freq_mhz", "gpu_cur_freq"):
            value = read_mhz(device / name)
            if value is not None:
                return value
        try:
            text = (device / "pp_dpm_sclk").read_text(encoding="utf-8")
        except OSError:
            continue
        for line in text.splitlines():
            if "*" in line:
                for part in line.split():
                    if part.lower().endswith("mhz"):
                        try:
                            return int(part[:-3])
                        except ValueError:
                            pass
    return None


def gpu_freq_from_nvidia_smi() -> int | None:
    try:
        output = subprocess.run(
            ["nvidia-smi", "--query-gpu=clocks.current.graphics", "--format=csv,noheader,nounits"],
            capture_output=True,
            text=True,
            timeout=2,
            check=False,
        )
    except (OSError, subprocess.SubprocessError):
        return None
    if output.returncode != 0:
        return None
    for line in output.stdout.replace("\r", "\n").splitlines():
        try:
            return int(line.strip())
        except ValueError:
            pass
    return None


def gpu_freq_mhz() -> int | None:
    value = gpu_freq_from_sysfs()
    return value if value is not None else gpu_freq_from_nvidia_smi()


def _meminfo() -> dict[str, int]:
    result: dict[str, int] = {}
    try:
        text = Path("/proc/meminfo").read_text(encoding="utf-8")
    except OSError:
        return result
    for line in text.splitlines():
        parts = line.split()
        if len(parts) >= 2:
            try:
                result[parts[0].rstrip(":")] = int(parts[1])
            except ValueError:
                pass
    return result


def memory_percent() -> int:
    info = _meminfo()
    total = info.get("MemTotal", 0)
    available = info.get("MemAvailable", 0)
    return 0 if total <= 0 else min(100, (total - available) * 100 // total)


def memory_total_mb() -> int:
    return _meminfo().get("MemTotal", 0) // 1024


def swap_percent() -> int:
    info = _meminfo()
    total = info.get("SwapTotal", 0)
    free = info.get("SwapFree", 0)
    return 0 if total <= 0 else min(100, (total - free) * 100 // total)


def disk_usage() -> list[dict[str, object]]:
    try:
        output = subprocess.run(
            ["df", "-P", "-l"], capture_output=True, text=True, timeout=2, check=False
        )
    except (OSError, subprocess.SubprocessError):
        return []
    if output.returncode != 0:
        return []
    disks: list[dict[str, object]] = []
    seen: set[str] = set()
    for line in output.stdout.splitlines()[1:]:
        fields = line.split()
        if len(fields) < 6 or not fields[0].startswith("/dev/"):
            continue
        percent = parse_percent(fields[4])
        if percent is None:
            continue
        mount = " ".join(fields[5:])
        if not mount or mount == "/efi" or mount.startswith("/efi/") or mount in seen:
            continue
        seen.add(mount)
        try:
            size_gb = round(int(fields[1]) / 1024 / 1024, 1)
            used_gb = round(int(fields[2]) / 1024 / 1024, 1)
        except (ValueError, IndexError):
            size_gb = 0.0
            used_gb = 0.0
        disks.append(
            {
                "mount_point": mount,
                "percent": percent,
                "size_gb": size_gb,
                "used_gb": used_gb,
            }
        )
    disks.sort(key=lambda disk: (
        0 if disk["mount_point"] == "/" else 1 if disk["mount_point"] == "/home" else 2,
        str(disk["mount_point"]),
    ))
    return disks


def lock_states() -> dict[str, bool | None]:
    """Read Caps/Num/Scroll lock LEDs exposed by the kernel."""
    states: dict[str, bool | None] = {"caps": None, "num": None, "scroll": None}
    try:
        entries = list(Path("/sys/class/leds").iterdir())
    except OSError:
        return states
    for entry in entries:
        name = entry.name.lower()
        if name.endswith("::capslock"):
            key = "caps"
        elif name.endswith("::numlock"):
            key = "num"
        elif name.endswith("::scrolllock"):
            key = "scroll"
        else:
            continue
        try:
            on = (entry / "brightness").read_text(encoding="utf-8").strip() != "0"
        except OSError:
            continue
        states[key] = on if states[key] is None else bool(states[key] or on)
    return states


def backlight_state() -> dict[str, object]:
    """Return screen backlight percent and whether this user can change it."""
    tool = shutil.which("brightnessctl")
    try:
        entries = sorted(Path("/sys/class/backlight").iterdir())
    except OSError:
        entries = []
    for entry in entries:
        try:
            current = int((entry / "brightness").read_text(encoding="utf-8").strip())
            maximum = int((entry / "max_brightness").read_text(encoding="utf-8").strip())
        except (OSError, ValueError):
            continue
        if maximum <= 0:
            continue
        return {
            "percent": max(0, min(100, round(current * 100 / maximum))),
            "available": True,
            "writable": tool is not None or os.access(entry / "brightness", os.W_OK),
            "device": entry.name,
            "tool": "brightnessctl" if tool is not None else "sysfs",
        }
    return {"percent": 0, "available": False, "writable": False, "device": "", "tool": ""}


def set_backlight(percent: int) -> bool:
    percent = max(0, min(100, int(percent)))
    tool = shutil.which("brightnessctl")
    if tool is not None:
        output = _run([tool, "set", f"{percent}%"])
        if output is not None and output.returncode == 0:
            return True
    try:
        entries = list(Path("/sys/class/backlight").iterdir())
    except OSError:
        return False
    for entry in entries:
        try:
            maximum = int((entry / "max_brightness").read_text(encoding="utf-8").strip())
            path = entry / "brightness"
            if maximum <= 0 or not os.access(path, os.W_OK):
                continue
            path.write_text(str(round(percent * maximum / 100)), encoding="utf-8")
            return True
        except (OSError, ValueError):
            continue
    return False


def _parse_pactl_volume(text: str) -> int | None:
    match = re.search(r"/\s*(\d+)%", text)
    return int(match.group(1)) if match else None


def _parse_wpctl_volume(text: str) -> int | None:
    match = re.search(r"Volume:\s*([0-9.]+)", text)
    if not match:
        return None
    try:
        return max(0, min(100, round(float(match.group(1)) * 100)))
    except ValueError:
        return None


def volume_state() -> dict[str, object]:
    """Read the default output volume through PipeWire or PulseAudio."""
    wpctl = shutil.which("wpctl")
    if wpctl is not None:
        output = _run([wpctl, "get-volume", "@DEFAULT_AUDIO_SINK@"])
        if output is not None and output.returncode == 0:
            percent = _parse_wpctl_volume(output.stdout)
            if percent is not None:
                return {
                    "percent": percent,
                    "muted": "[MUTED]" in output.stdout,
                    "available": True,
                    "writable": True,
                    "tool": "wpctl",
                }
    pactl = shutil.which("pactl")
    if pactl is not None:
        output = _run([pactl, "get-sink-volume", "@DEFAULT_SINK@"])
        if output is not None and output.returncode == 0:
            percent = _parse_pactl_volume(output.stdout)
            if percent is not None:
                mute = _run([pactl, "get-sink-mute", "@DEFAULT_SINK@"])
                return {
                    "percent": percent,
                    "muted": mute is not None and "yes" in mute.stdout.lower(),
                    "available": True,
                    "writable": True,
                    "tool": "pactl",
                }
    return {"percent": 0, "muted": False, "available": False, "writable": False, "tool": ""}


def set_volume(percent: int) -> bool:
    percent = max(0, min(100, int(percent)))
    wpctl = shutil.which("wpctl")
    if wpctl is not None:
        output = _run([wpctl, "set-volume", "@DEFAULT_AUDIO_SINK@", f"{percent / 100:.2f}"])
        if output is not None and output.returncode == 0:
            _run([wpctl, "set-mute", "@DEFAULT_AUDIO_SINK@", "0"])
            return True
    pactl = shutil.which("pactl")
    if pactl is not None:
        output = _run([pactl, "set-sink-volume", "@DEFAULT_SINK@", f"{percent}%"])
        if output is not None and output.returncode == 0:
            _run([pactl, "set-sink-mute", "@DEFAULT_SINK@", "0"])
            return True
    return False


def read_usage(
    previous_cpu: CpuSample | None,
    cpu_temp: int | None,
    gpu_temp: int | None,
    gpu_available: bool,
) -> tuple[dict[str, object], CpuSample | None]:
    current = read_cpu_sample()
    percent, previous = cpu_percent(previous_cpu, current)
    gpu = gpu_percent()
    usage = {
        "cpu_percent": percent,
        "cpu_temp_c": cpu_temp,
        "cpu_freq_mhz": cpu_freq_mhz(),
        "cpu_max_mhz": cpu_max_mhz(),
        "cpu_model": cpu_model(),
        "gpu_percent": gpu,
        "gpu_temp_c": gpu_temp,
        "gpu_freq_mhz": gpu_freq_mhz(),
        "gpu_names": gpu_names(),
        "gpu_available": gpu_available or gpu is not None,
        "memory_percent": memory_percent(),
        "memory_total_mb": memory_total_mb(),
        "swap_percent": swap_percent(),
        "disks": disk_usage(),
        "locks": lock_states(),
        "backlight": backlight_state(),
        "volume": volume_state(),
    }
    return usage, previous
