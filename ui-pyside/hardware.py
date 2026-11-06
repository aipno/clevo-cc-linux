"""Host CPU/GPU, memory and disk readings for the Qt dashboard.

The daemon remains the only source of fan temperatures; this module only
enriches the snapshot with host data that the UI can read directly.
"""

from __future__ import annotations

import subprocess
from pathlib import Path

CpuSample = tuple[int, int]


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
        disks.append({"mount_point": mount, "percent": percent})
    disks.sort(key=lambda disk: (
        0 if disk["mount_point"] == "/" else 1 if disk["mount_point"] == "/home" else 2,
        str(disk["mount_point"]),
    ))
    return disks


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
        "gpu_percent": gpu,
        "gpu_temp_c": gpu_temp,
        "gpu_freq_mhz": gpu_freq_mhz(),
        "gpu_available": gpu_available or gpu is not None,
        "memory_percent": memory_percent(),
        "swap_percent": swap_percent(),
        "disks": disk_usage(),
    }
    return usage, previous
