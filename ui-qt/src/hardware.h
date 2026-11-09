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
std::optional<int> cpuMaxMhz();
std::optional<int> cpuFreqMhz();
std::optional<int> parsePercent(const QString &value);
std::optional<int> gpuPercent();
std::optional<int> gpuFreqMhz();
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
