#pragma once

#include <QVariantList>
#include <QVariantMap>
#include <QStringList>

#include <optional>
#include <tuple>
#include <utility>

namespace hardware {

using CpuSample = std::pair<qint64, qint64>;

std::optional<CpuSample> readCpuSample();
std::tuple<int, std::optional<CpuSample>> cpuPercent(const std::optional<CpuSample> &previous,
                                                     const std::optional<CpuSample> &current);
std::optional<int> readMhz(const QString &path);
QString cpuModel();
QString cleanPciName(const QString &line);
QStringList gpuNames();

/// One NVIDIA GPU as reported by `nvidia-smi --query-gpu`. Fields the driver
/// does not support are empty instead of zero.
struct GpuTelemetry
{
    bool available = false;
    QString name;
    QString driver;
    QString pstate;
    std::optional<int> utilization;
    std::optional<int> memoryUsedMb;
    std::optional<int> memoryTotalMb;
    std::optional<int> clockMhz;
    std::optional<int> memoryClockMhz;
    std::optional<int> maxClockMhz;
    std::optional<int> tempC;
    std::optional<double> powerW;
    std::optional<double> powerLimitW;
};

/// Parse one `nvidia-smi --format=csv,noheader,nounits` row. Pure so the CSV
/// and `[N/A]` handling can be tested without a GPU.
std::optional<GpuTelemetry> parseNvidiaSmi(const QString &output);

/// The GPU the laptop panel is usually wired to: an Intel iGPU or an AMD APU.
/// Discrete NVIDIA cards are covered by `nvidia-smi` and never reported here.
struct IntegratedGpu
{
    QString name;
    std::optional<int> utilization;
    std::optional<int> clockMhz;
    std::optional<int> maxClockMhz;
};

/// Intel publishes no unprivileged busy counter, so `rc6_residency_ms` stands
/// in: the render engine is power gated exactly while it has no work.
struct Rc6Sample
{
    qint64 residencyMs = 0;
    qint64 elapsedMs = 0;
};

/// Share of the interval the render engine was awake. Empty until two samples
/// are available, because the residency counter is monotonic since boot.
std::optional<int> rc6BusyPercent(const std::optional<Rc6Sample> &previous,
                                  const Rc6Sample &current);

std::optional<int> cpuMaxMhz();
std::optional<int> cpuFreqMhz();
std::optional<int> parsePercent(const QString &value);
int memoryPercent();
int memoryTotalMb();
int swapPercent();
QVariantList diskUsage();
QVariantMap lockStates();
QVariantMap backlightState();
bool setBacklight(int percent);
std::optional<int> parsePactlVolume(const QString &text);
std::optional<int> parseWpctlVolume(const QString &text);
QVariantMap volumeState();
bool setVolume(int percent);
std::tuple<QVariantMap, std::optional<CpuSample>> readUsage(
    const std::optional<CpuSample> &previousCpu,
    const std::optional<int> &cpuTemp,
    const std::optional<int> &gpuTemp,
    bool gpuAvailable);

} // namespace hardware
