#include "hardware.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QHash>
#include <QProcess>
#include <QRegularExpression>
#include <QSet>
#include <QStandardPaths>
#include <QtMath>

#include <algorithm>

namespace {

struct ProcessResult
{
    bool started = false;
    int exitCode = -1;
    QString output;
    QString error;
};

ProcessResult runProcess(const QStringList &command, int timeoutMs = 2000)
{
    ProcessResult result;
    if (command.isEmpty())
        return result;

    QProcess process;
    process.start(command.first(), command.mid(1));
    if (!process.waitForStarted(200))
        return result;
    result.started = true;
    if (!process.waitForFinished(timeoutMs)) {
        process.kill();
        process.waitForFinished(200);
        result.error = QStringLiteral("timeout");
        return result;
    }
    result.exitCode = process.exitStatus() == QProcess::NormalExit ? process.exitCode() : -1;
    result.output = QString::fromUtf8(process.readAllStandardOutput());
    result.error = QString::fromUtf8(process.readAllStandardError());
    return result;
}

std::optional<QString> readText(const QString &path)
{
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly | QIODevice::Text))
        return std::nullopt;
    return QString::fromUtf8(file.readAll());
}

QHash<QString, qint64> meminfo()
{
    QHash<QString, qint64> result;
    const std::optional<QString> text = readText(QStringLiteral("/proc/meminfo"));
    if (!text)
        return result;
    for (const QString &line : text->split(QLatin1Char('\n'))) {
        const QStringList parts = line.split(QRegularExpression(QStringLiteral("\\s+")), Qt::SkipEmptyParts);
        if (parts.size() < 2)
            continue;
        bool ok = false;
        const qint64 value = parts.at(1).toLongLong(&ok);
        if (!ok)
            continue;
        QString key = parts.at(0);
        if (key.endsWith(QLatin1Char(':')))
            key.chop(1);
        result.insert(key, value);
    }
    return result;
}

std::optional<int> gpuPercentFromSysfs()
{
    const QDir drm(QStringLiteral("/sys/class/drm"));
    const QFileInfoList entries = drm.entryInfoList(QDir::AllEntries | QDir::NoDotAndDotDot);
    const QStringList names{QStringLiteral("gpu_busy_percent"),
                            QStringLiteral("gt_busy_percent"),
                            QStringLiteral("busy_percent")};
    for (const QFileInfo &entry : entries) {
        for (const QString &name : names) {
            const std::optional<QString> text =
                readText(entry.absoluteFilePath() + QStringLiteral("/device/") + name);
            if (!text)
                continue;
            const std::optional<int> result = hardware::parsePercent(*text);
            if (result)
                return result;
        }
    }
    return std::nullopt;
}

std::optional<int> gpuPercentFromNvidiaSmi()
{
    const ProcessResult result = runProcess({QStringLiteral("nvidia-smi"),
                                              QStringLiteral("--query-gpu=utilization.gpu"),
                                              QStringLiteral("--format=csv,noheader,nounits")});
    if (!result.started || result.exitCode != 0)
        return std::nullopt;
    const QString normalised = result.output;
    for (const QString &line : normalised.split(QRegularExpression(QStringLiteral("[\\r\\n]+")),
                                                Qt::SkipEmptyParts)) {
        const std::optional<int> percent = hardware::parsePercent(line);
        if (percent)
            return percent;
    }
    return std::nullopt;
}

std::optional<int> gpuFreqFromSysfs()
{
    const QDir drm(QStringLiteral("/sys/class/drm"));
    const QFileInfoList entries = drm.entryInfoList(QDir::AllEntries | QDir::NoDotAndDotDot);
    const QStringList names{QStringLiteral("gt_cur_freq_mhz"), QStringLiteral("gpu_cur_freq")};
    for (const QFileInfo &entry : entries) {
        const QString device = entry.absoluteFilePath() + QStringLiteral("/device/");
        for (const QString &name : names) {
            const std::optional<int> value = hardware::readMhz(device + name);
            if (value)
                return value;
        }
        const std::optional<QString> text = readText(device + QStringLiteral("pp_dpm_sclk"));
        if (!text)
            continue;
        for (const QString &line : text->split(QLatin1Char('\n'))) {
            if (!line.contains(QLatin1Char('*')))
                continue;
            const QStringList parts = line.split(QRegularExpression(QStringLiteral("\\s+")),
                                                 Qt::SkipEmptyParts);
            for (const QString &part : parts) {
                if (!part.endsWith(QStringLiteral("mhz"), Qt::CaseInsensitive))
                    continue;
                bool ok = false;
                const int value = part.left(part.size() - 3).toInt(&ok);
                if (ok)
                    return value;
            }
        }
    }
    return std::nullopt;
}

std::optional<int> gpuFreqFromNvidiaSmi()
{
    const ProcessResult result = runProcess({QStringLiteral("nvidia-smi"),
                                              QStringLiteral("--query-gpu=clocks.current.graphics"),
                                              QStringLiteral("--format=csv,noheader,nounits")});
    if (!result.started || result.exitCode != 0)
        return std::nullopt;
    for (const QString &line : result.output.split(QRegularExpression(QStringLiteral("[\\r\\n]+")),
                                                   Qt::SkipEmptyParts)) {
        bool ok = false;
        const int value = line.trimmed().toInt(&ok);
        if (ok)
            return value;
    }
    return std::nullopt;
}

int diskRank(const QVariantMap &disk)
{
    const QString mount = disk.value(QStringLiteral("mount_point")).toString();
    if (mount == QLatin1String("/"))
        return 0;
    if (mount == QLatin1String("/home"))
        return 1;
    return 2;
}

} // namespace

namespace hardware {

std::optional<CpuSample> readCpuSample()
{
    const std::optional<QString> text = readText(QStringLiteral("/proc/stat"));
    if (!text)
        return std::nullopt;

    QString line;
    for (const QString &candidate : text->split(QLatin1Char('\n'))) {
        if (candidate.startsWith(QLatin1String("cpu "))) {
            line = candidate;
            break;
        }
    }
    if (line.isEmpty())
        return std::nullopt;

    const QStringList parts = line.simplified().split(QLatin1Char(' '), Qt::SkipEmptyParts);
    if (parts.size() < 5)
        return std::nullopt;

    QList<qint64> values;
    for (int i = 1; i < parts.size(); ++i) {
        bool ok = false;
        const qint64 value = parts.at(i).toLongLong(&ok);
        if (!ok)
            return std::nullopt;
        values.append(value);
    }
    if (values.size() < 4)
        return std::nullopt;

    const qint64 idle = values.at(3) + (values.size() > 4 ? values.at(4) : 0);
    qint64 total = 0;
    for (qint64 value : values)
        total += value;
    return CpuSample{idle, total};
}

std::tuple<int, std::optional<CpuSample>> cpuPercent(const std::optional<CpuSample> &previous,
                                                     const std::optional<CpuSample> &current)
{
    if (!current)
        return {0, previous};
    if (!previous)
        return {0, current};

    const qint64 totalDelta = current->second - previous->second;
    const qint64 idleDelta = current->first - previous->first;
    if (totalDelta <= 0)
        return {0, current};
    const qint64 busy = qMax<qint64>(0, totalDelta - idleDelta);
    return {static_cast<int>(qMin<qint64>(100, busy * 100 / totalDelta)), current};
}

std::optional<int> readMhz(const QString &path)
{
    const std::optional<QString> text = readText(path);
    if (!text)
        return std::nullopt;
    bool ok = false;
    const int value = text->trimmed().toInt(&ok);
    if (!ok)
        return std::nullopt;
    return value > 10000 ? value / 1000 : value;
}

QString cpuModel()
{
    static bool loaded = false;
    static QString cached;
    if (loaded)
        return cached;
    loaded = true;

    const std::optional<QString> text = readText(QStringLiteral("/proc/cpuinfo"));
    if (!text)
        return cached;
    for (const QString &line : text->split(QLatin1Char('\n'))) {
        if (line.toLower().startsWith(QLatin1String("model name"))) {
            const int colon = line.indexOf(QLatin1Char(':'));
            if (colon >= 0)
                cached = line.mid(colon + 1).trimmed();
            break;
        }
    }
    return cached;
}

QString cleanPciName(const QString &line)
{
    const int colon = line.indexOf(QLatin1String(": "));
    if (colon < 0)
        return QString();
    QString name = line.mid(colon + 2).trimmed();
    static const QRegularExpression revision(QStringLiteral("\\s*\\(rev [0-9a-fA-F]+\\)$"));
    name.remove(revision);
    static const QStringList prefixes{
        QStringLiteral("NVIDIA Corporation "),
        QStringLiteral("Advanced Micro Devices, Inc. [AMD/ATI] "),
        QStringLiteral("Intel Corporation "),
    };
    for (const QString &prefix : prefixes) {
        if (name.startsWith(prefix)) {
            name.remove(0, prefix.size());
            break;
        }
    }
    return name;
}

QStringList gpuNames()
{
    static bool loaded = false;
    static QStringList cached;
    if (loaded)
        return cached;
    loaded = true;

    const ProcessResult result = runProcess({QStringLiteral("lspci")});
    if (!result.started || result.exitCode != 0)
        return cached;

    for (const QString &line : result.output.split(QLatin1Char('\n'))) {
        const QString lower = line.toLower();
        if (!lower.contains(QLatin1String("vga compatible controller"))
            && !lower.contains(QLatin1String("3d controller"))
            && !lower.contains(QLatin1String("display controller"))) {
            continue;
        }
        const QString name = cleanPciName(line);
        if (!name.isEmpty() && !cached.contains(name))
            cached.append(name);
    }
    return cached;
}

std::optional<int> cpuMaxMhz()
{
    static bool loaded = false;
    static std::optional<int> cached;
    if (loaded)
        return cached;
    loaded = true;

    for (const QString &path : {QStringLiteral("/sys/devices/system/cpu/cpufreq/policy0/cpuinfo_max_freq"),
                                QStringLiteral("/sys/devices/system/cpu/cpu0/cpufreq/cpuinfo_max_freq")}) {
        const std::optional<int> value = readMhz(path);
        if (value) {
            cached = value;
            break;
        }
    }
    return cached;
}

std::optional<int> cpuFreqMhz()
{
    for (const QString &path : {QStringLiteral("/sys/devices/system/cpu/cpufreq/policy0/scaling_cur_freq"),
                                QStringLiteral("/sys/devices/system/cpu/cpu0/cpufreq/scaling_cur_freq"),
                                QStringLiteral("/sys/devices/system/cpu/cpufreq/policy0/cpuinfo_cur_freq")}) {
        const std::optional<int> value = readMhz(path);
        if (value)
            return value;
    }
    return std::nullopt;
}

std::optional<int> parsePercent(const QString &value)
{
    QString text = value.trimmed();
    if (text.endsWith(QLatin1Char('%')))
        text.chop(1);
    bool ok = false;
    const int percent = text.trimmed().toInt(&ok);
    if (!ok)
        return std::nullopt;
    return qBound(0, percent, 100);
}

std::optional<int> gpuPercent()
{
    const std::optional<int> value = gpuPercentFromSysfs();
    return value ? value : gpuPercentFromNvidiaSmi();
}

std::optional<int> gpuFreqMhz()
{
    const std::optional<int> value = gpuFreqFromSysfs();
    return value ? value : gpuFreqFromNvidiaSmi();
}

int memoryPercent()
{
    const QHash<QString, qint64> info = meminfo();
    const qint64 total = info.value(QStringLiteral("MemTotal"));
    const qint64 available = info.value(QStringLiteral("MemAvailable"));
    return total <= 0 ? 0 : static_cast<int>(qMin<qint64>(100, (total - available) * 100 / total));
}

int memoryTotalMb()
{
    return static_cast<int>(meminfo().value(QStringLiteral("MemTotal")) / 1024);
}

int swapPercent()
{
    const QHash<QString, qint64> info = meminfo();
    const qint64 total = info.value(QStringLiteral("SwapTotal"));
    const qint64 free = info.value(QStringLiteral("SwapFree"));
    return total <= 0 ? 0 : static_cast<int>(qMin<qint64>(100, (total - free) * 100 / total));
}

QVariantList diskUsage()
{
    QVariantList disks;
    const ProcessResult result = runProcess({QStringLiteral("df"), QStringLiteral("-P"), QStringLiteral("-l")});
    if (!result.started || result.exitCode != 0)
        return disks;

    const QStringList lines = result.output.split(QLatin1Char('\n'));
    QSet<QString> seen;
    for (int lineIndex = 1; lineIndex < lines.size(); ++lineIndex) {
        const QStringList fields = lines.at(lineIndex).split(
            QRegularExpression(QStringLiteral("\\s+")), Qt::SkipEmptyParts);
        if (fields.size() < 6 || !fields.at(0).startsWith(QLatin1String("/dev/")))
            continue;
        const std::optional<int> percent = parsePercent(fields.at(4));
        if (!percent)
            continue;
        const QString mount = fields.mid(5).join(QLatin1Char(' '));
        if (mount.isEmpty() || mount == QLatin1String("/efi")
            || mount.startsWith(QLatin1String("/efi/")) || seen.contains(mount)) {
            continue;
        }
        seen.insert(mount);

        bool sizeOk = false;
        bool usedOk = false;
        const double size = fields.at(1).toDouble(&sizeOk);
        const double used = fields.at(2).toDouble(&usedOk);
        const double sizeGb = sizeOk ? qRound(size / 1024.0 / 1024.0 * 10.0) / 10.0 : 0.0;
        const double usedGb = usedOk ? qRound(used / 1024.0 / 1024.0 * 10.0) / 10.0 : 0.0;

        QVariantMap disk;
        disk.insert(QStringLiteral("mount_point"), mount);
        disk.insert(QStringLiteral("percent"), *percent);
        disk.insert(QStringLiteral("size_gb"), sizeGb);
        disk.insert(QStringLiteral("used_gb"), usedGb);
        disks.append(disk);
    }

    std::sort(disks.begin(), disks.end(), [](const QVariant &left, const QVariant &right) {
        const QVariantMap a = left.toMap();
        const QVariantMap b = right.toMap();
        const int rankA = diskRank(a);
        const int rankB = diskRank(b);
        if (rankA != rankB)
            return rankA < rankB;
        return a.value(QStringLiteral("mount_point")).toString()
            < b.value(QStringLiteral("mount_point")).toString();
    });
    return disks;
}

QVariantMap lockStates()
{
    QVariantMap states;
    states.insert(QStringLiteral("caps"), QVariant());
    states.insert(QStringLiteral("num"), QVariant());
    states.insert(QStringLiteral("scroll"), QVariant());

    const QDir leds(QStringLiteral("/sys/class/leds"));
    const QFileInfoList entries = leds.entryInfoList(QDir::AllEntries | QDir::NoDotAndDotDot);
    for (const QFileInfo &entry : entries) {
        const QString name = entry.fileName().toLower();
        QString key;
        if (name.endsWith(QLatin1String("::capslock")))
            key = QStringLiteral("caps");
        else if (name.endsWith(QLatin1String("::numlock")))
            key = QStringLiteral("num");
        else if (name.endsWith(QLatin1String("::scrolllock")))
            key = QStringLiteral("scroll");
        else
            continue;

        const std::optional<QString> text = readText(entry.absoluteFilePath() + QStringLiteral("/brightness"));
        if (!text)
            continue;
        const bool on = text->trimmed() != QLatin1String("0");
        if (!states.value(key).isValid())
            states.insert(key, on);
        else
            states.insert(key, states.value(key).toBool() || on);
    }
    return states;
}

QVariantMap backlightState()
{
    QVariantMap unavailable;
    unavailable.insert(QStringLiteral("percent"), 0);
    unavailable.insert(QStringLiteral("available"), false);
    unavailable.insert(QStringLiteral("writable"), false);
    unavailable.insert(QStringLiteral("device"), QString());
    unavailable.insert(QStringLiteral("tool"), QString());

    const QString tool = QStandardPaths::findExecutable(QStringLiteral("brightnessctl"));
    const QDir backlight(QStringLiteral("/sys/class/backlight"));
    const QFileInfoList entries = backlight.entryInfoList(QDir::AllEntries | QDir::NoDotAndDotDot,
                                                          QDir::Name);
    for (const QFileInfo &entry : entries) {
        const std::optional<QString> currentText =
            readText(entry.absoluteFilePath() + QStringLiteral("/brightness"));
        const std::optional<QString> maximumText =
            readText(entry.absoluteFilePath() + QStringLiteral("/max_brightness"));
        if (!currentText || !maximumText)
            continue;
        bool currentOk = false;
        bool maximumOk = false;
        const int current = currentText->trimmed().toInt(&currentOk);
        const int maximum = maximumText->trimmed().toInt(&maximumOk);
        if (!currentOk || !maximumOk || maximum <= 0)
            continue;

        QVariantMap state;
        state.insert(QStringLiteral("percent"), qBound(0, qRound(current * 100.0 / maximum), 100));
        state.insert(QStringLiteral("available"), true);
        state.insert(QStringLiteral("writable"),
                     !tool.isEmpty()
                         || QFileInfo(entry.absoluteFilePath() + QStringLiteral("/brightness")).isWritable());
        state.insert(QStringLiteral("device"), entry.fileName());
        state.insert(QStringLiteral("tool"), tool.isEmpty() ? QStringLiteral("sysfs")
                                                            : QStringLiteral("brightnessctl"));
        return state;
    }
    return unavailable;
}

bool setBacklight(int percent)
{
    percent = qBound(0, percent, 100);
    const QString tool = QStandardPaths::findExecutable(QStringLiteral("brightnessctl"));
    if (!tool.isEmpty()) {
        const ProcessResult result = runProcess({tool, QStringLiteral("set"),
                                                 QString::number(percent) + QLatin1Char('%')});
        if (result.started && result.exitCode == 0)
            return true;
    }

    const QDir backlight(QStringLiteral("/sys/class/backlight"));
    const QFileInfoList entries = backlight.entryInfoList(QDir::AllEntries | QDir::NoDotAndDotDot);
    for (const QFileInfo &entry : entries) {
        const QString path = entry.absoluteFilePath() + QStringLiteral("/brightness");
        const std::optional<QString> maximumText =
            readText(entry.absoluteFilePath() + QStringLiteral("/max_brightness"));
        if (!maximumText)
            continue;
        bool maximumOk = false;
        const int maximum = maximumText->trimmed().toInt(&maximumOk);
        if (!maximumOk || maximum <= 0 || !QFileInfo(path).isWritable())
            continue;
        QFile file(path);
        if (!file.open(QIODevice::WriteOnly | QIODevice::Truncate))
            continue;
        if (file.write(QByteArray::number(qRound(percent * maximum / 100.0))) >= 0)
            return true;
    }
    return false;
}

std::optional<int> parsePactlVolume(const QString &text)
{
    static const QRegularExpression pattern(QStringLiteral("/\\s*(\\d+)%"));
    const QRegularExpressionMatch match = pattern.match(text);
    if (!match.hasMatch())
        return std::nullopt;
    return match.captured(1).toInt();
}

std::optional<int> parseWpctlVolume(const QString &text)
{
    static const QRegularExpression pattern(QStringLiteral("Volume:\\s*([0-9.]+)"));
    const QRegularExpressionMatch match = pattern.match(text);
    if (!match.hasMatch())
        return std::nullopt;
    bool ok = false;
    const double fraction = match.captured(1).toDouble(&ok);
    if (!ok)
        return std::nullopt;
    return qBound(0, qRound(fraction * 100), 100);
}

QVariantMap volumeState()
{
    QVariantMap unavailable;
    unavailable.insert(QStringLiteral("percent"), 0);
    unavailable.insert(QStringLiteral("muted"), false);
    unavailable.insert(QStringLiteral("available"), false);
    unavailable.insert(QStringLiteral("writable"), false);
    unavailable.insert(QStringLiteral("tool"), QString());

    const QString wpctl = QStandardPaths::findExecutable(QStringLiteral("wpctl"));
    if (!wpctl.isEmpty()) {
        const ProcessResult result =
            runProcess({wpctl, QStringLiteral("get-volume"), QStringLiteral("@DEFAULT_AUDIO_SINK@")});
        if (result.started && result.exitCode == 0) {
            const std::optional<int> percent = parseWpctlVolume(result.output);
            if (percent) {
                QVariantMap state;
                state.insert(QStringLiteral("percent"), *percent);
                state.insert(QStringLiteral("muted"), result.output.contains(QLatin1String("[MUTED]")));
                state.insert(QStringLiteral("available"), true);
                state.insert(QStringLiteral("writable"), true);
                state.insert(QStringLiteral("tool"), QStringLiteral("wpctl"));
                return state;
            }
        }
    }

    const QString pactl = QStandardPaths::findExecutable(QStringLiteral("pactl"));
    if (!pactl.isEmpty()) {
        const ProcessResult result =
            runProcess({pactl, QStringLiteral("get-sink-volume"), QStringLiteral("@DEFAULT_SINK@")});
        if (result.started && result.exitCode == 0) {
            const std::optional<int> percent = parsePactlVolume(result.output);
            if (percent) {
                const ProcessResult mute =
                    runProcess({pactl, QStringLiteral("get-sink-mute"), QStringLiteral("@DEFAULT_SINK@")});
                QVariantMap state;
                state.insert(QStringLiteral("percent"), *percent);
                state.insert(QStringLiteral("muted"),
                             mute.started && mute.exitCode == 0
                                 && mute.output.toLower().contains(QLatin1String("yes")));
                state.insert(QStringLiteral("available"), true);
                state.insert(QStringLiteral("writable"), true);
                state.insert(QStringLiteral("tool"), QStringLiteral("pactl"));
                return state;
            }
        }
    }
    return unavailable;
}

bool setVolume(int percent)
{
    percent = qBound(0, percent, 100);
    const QString wpctl = QStandardPaths::findExecutable(QStringLiteral("wpctl"));
    if (!wpctl.isEmpty()) {
        const ProcessResult result =
            runProcess({wpctl, QStringLiteral("set-volume"), QStringLiteral("@DEFAULT_AUDIO_SINK@"),
                        QString::number(percent / 100.0, 'f', 2)});
        if (result.started && result.exitCode == 0) {
            runProcess({wpctl, QStringLiteral("set-mute"), QStringLiteral("@DEFAULT_AUDIO_SINK@"),
                        QStringLiteral("0")});
            return true;
        }
    }

    const QString pactl = QStandardPaths::findExecutable(QStringLiteral("pactl"));
    if (!pactl.isEmpty()) {
        const ProcessResult result =
            runProcess({pactl, QStringLiteral("set-sink-volume"), QStringLiteral("@DEFAULT_SINK@"),
                        QString::number(percent) + QLatin1Char('%')});
        if (result.started && result.exitCode == 0) {
            runProcess({pactl, QStringLiteral("set-sink-mute"), QStringLiteral("@DEFAULT_SINK@"),
                        QStringLiteral("0")});
            return true;
        }
    }
    return false;
}

std::tuple<QVariantMap, std::optional<CpuSample>> readUsage(
    const std::optional<CpuSample> &previousCpu,
    const std::optional<int> &cpuTemp,
    const std::optional<int> &gpuTemp,
    bool gpuAvailable)
{
    const std::optional<CpuSample> current = readCpuSample();
    const auto [percent, previous] = cpuPercent(previousCpu, current);
    const std::optional<int> gpu = gpuPercent();
    const std::optional<int> cpuFrequency = cpuFreqMhz();
    const std::optional<int> cpuMaximum = cpuMaxMhz();
    const std::optional<int> gpuFrequency = gpuFreqMhz();

    QVariantMap usage;
    usage.insert(QStringLiteral("cpu_percent"), percent);
    usage.insert(QStringLiteral("cpu_temp_c"), cpuTemp ? QVariant(*cpuTemp) : QVariant());
    usage.insert(QStringLiteral("cpu_freq_mhz"),
                 cpuFrequency ? QVariant(*cpuFrequency) : QVariant());
    usage.insert(QStringLiteral("cpu_max_mhz"), cpuMaximum ? QVariant(*cpuMaximum) : QVariant());
    usage.insert(QStringLiteral("cpu_model"), cpuModel());
    usage.insert(QStringLiteral("gpu_percent"), gpu ? QVariant(*gpu) : QVariant());
    usage.insert(QStringLiteral("gpu_temp_c"), gpuTemp ? QVariant(*gpuTemp) : QVariant());
    usage.insert(QStringLiteral("gpu_freq_mhz"),
                 gpuFrequency ? QVariant(*gpuFrequency) : QVariant());
    QVariantList gpuNameList;
    for (const QString &name : gpuNames())
        gpuNameList.append(name);
    usage.insert(QStringLiteral("gpu_names"), gpuNameList);
    usage.insert(QStringLiteral("gpu_available"), gpuAvailable || gpu.has_value());
    usage.insert(QStringLiteral("memory_percent"), memoryPercent());
    usage.insert(QStringLiteral("memory_total_mb"), memoryTotalMb());
    usage.insert(QStringLiteral("swap_percent"), swapPercent());
    usage.insert(QStringLiteral("disks"), diskUsage());
    usage.insert(QStringLiteral("locks"), lockStates());
    usage.insert(QStringLiteral("backlight"), backlightState());
    usage.insert(QStringLiteral("volume"), volumeState());
    return {usage, previous};
}

} // namespace hardware
