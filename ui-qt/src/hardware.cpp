#include "hardware.h"

#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusVariant>
#include <QDir>
#include <QElapsedTimer>
#include <QFile>
#include <QFileInfo>
#include <QHash>
#include <QProcess>
#include <QRegularExpression>
#include <QSet>
#include <QStandardPaths>
#include <QStorageInfo>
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
    static const QRegularExpression whitespace(QStringLiteral("\\s+"));
    for (const QString &line : text->split(QLatin1Char('\n'))) {
        const QStringList parts = line.split(whitespace, Qt::SkipEmptyParts);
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

struct MemoryStats
{
    int percent = 0;
    int totalMb = 0;
    int swapPercent = 0;
};

MemoryStats memoryStats()
{
    const QHash<QString, qint64> info = meminfo();
    const qint64 total = info.value(QStringLiteral("MemTotal"));
    const qint64 available = info.value(QStringLiteral("MemAvailable"));
    const qint64 swapTotal = info.value(QStringLiteral("SwapTotal"));
    const qint64 swapFree = info.value(QStringLiteral("SwapFree"));
    MemoryStats stats;
    stats.percent =
        total <= 0 ? 0 : static_cast<int>(qMin<qint64>(100, (total - available) * 100 / total));
    stats.totalMb = static_cast<int>(total / 1024);
    stats.swapPercent = swapTotal <= 0
                            ? 0
                            : static_cast<int>(
                                  qMin<qint64>(100, (swapTotal - swapFree) * 100 / swapTotal));
    return stats;
}

struct DrmCard
{
    QString path;   // /sys/class/drm/cardN
    QString slot;   // 00:02.0, spelled like lspci spells it
    QString vendor; // 0x8086, 0x1002, 0x10de
};

QString pciSlotName(const QString &address)
{
    // /sys/bus/pci/devices names carry the domain ("0000:00:02.0"), lspci
    // leaves out a zero domain ("00:02.0").
    const QString base = address.section(QLatin1Char('/'), -1);
    const QStringList parts = base.split(QLatin1Char(':'));
    if (parts.size() < 2)
        return base;
    return parts.mid(parts.size() - 2).join(QLatin1Char(':'));
}

QList<DrmCard> drmCards()
{
    QList<DrmCard> cards;
    const QDir drm(QStringLiteral("/sys/class/drm"));
    for (const QFileInfo &entry :
         drm.entryInfoList(QDir::AllEntries | QDir::NoDotAndDotDot, QDir::Name)) {
        // Connectors sit next to the cards as symlinks: card0-eDP-1, card0-DP-2.
        if (entry.fileName().contains(QLatin1Char('-')))
            continue;
        const QString device = entry.absoluteFilePath() + QStringLiteral("/device");
        const QFileInfo link(device);
        if (!link.exists())
            continue;
        DrmCard card;
        card.path = entry.absoluteFilePath();
        card.slot = pciSlotName(link.canonicalFilePath());
        card.vendor =
            readText(device + QStringLiteral("/vendor")).value_or(QString()).trimmed().toLower();
        cards.append(card);
    }
    return cards;
}

struct PciGpu
{
    QString slot;
    QString name;
};

const QList<PciGpu> &pciGpus()
{
    static bool loaded = false;
    static QList<PciGpu> cached;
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
        const QString name = hardware::cleanPciName(line);
        if (name.isEmpty())
            continue;
        cached.append(PciGpu{line.section(QLatin1Char(' '), 0, 0), name});
    }
    return cached;
}

QString pciGpuName(const QString &slot)
{
    for (const PciGpu &gpu : pciGpus()) {
        if (gpu.slot.compare(slot, Qt::CaseInsensitive) == 0)
            return gpu.name;
    }
    return QString();
}

std::optional<int> amdSclk(const QString &path)
{
    const std::optional<QString> text = readText(path + QStringLiteral("/device/pp_dpm_sclk"));
    if (!text)
        return std::nullopt;
    for (const QString &line : text->split(QLatin1Char('\n'))) {
        if (!line.contains(QLatin1Char('*')))
            continue;
        const QStringList parts =
            line.split(QRegularExpression(QStringLiteral("\\s+")), Qt::SkipEmptyParts);
        for (const QString &part : parts) {
            if (!part.endsWith(QStringLiteral("mhz"), Qt::CaseInsensitive))
                continue;
            bool ok = false;
            const int value = part.left(part.size() - 3).toInt(&ok);
            if (ok)
                return value;
        }
    }
    return std::nullopt;
}

std::optional<int> cardBusyPercent(const QString &path)
{
    // amdgpu publishes a ready-made percentage; i915 publishes nothing.
    for (const QString &name : {QStringLiteral("gpu_busy_percent"),
                                QStringLiteral("busy_percent"),
                                QStringLiteral("gt_busy_percent")}) {
        const std::optional<QString> text = readText(path + QStringLiteral("/device/") + name);
        if (!text)
            continue;
        if (const std::optional<int> percent = hardware::parsePercent(*text))
            return percent;
    }
    return std::nullopt;
}

qint64 monotonicMs()
{
    static QElapsedTimer timer;
    if (!timer.isValid())
        timer.start();
    return timer.elapsed();
}

std::optional<hardware::Rc6Sample> readRc6Residency(const QString &path)
{
    // The counter moved between kernel versions: per-GT sysfs since 5.16, the
    // card directory itself before that.
    for (const QString &relative : {QStringLiteral("gt/gt0/rc6_residency_ms"),
                                    QStringLiteral("gt/rc6_residency_ms"),
                                    QStringLiteral("device/rc6_residency_ms"),
                                    QStringLiteral("rc6_residency_ms")}) {
        const std::optional<QString> text = readText(path + QLatin1Char('/') + relative);
        if (!text)
            continue;
        bool ok = false;
        const qint64 residency = text->trimmed().toLongLong(&ok);
        if (!ok)
            continue;
        return hardware::Rc6Sample{residency, monotonicMs()};
    }
    return std::nullopt;
}

std::optional<int> cardUtilization(const QString &path)
{
    if (const std::optional<int> percent = cardBusyPercent(path))
        return percent;

    // Intel: RC6 residency is the only unprivileged signal, and it only yields
    // a percentage once there is a previous poll to subtract.
    static QHash<QString, hardware::Rc6Sample> previous;
    const std::optional<hardware::Rc6Sample> sample = readRc6Residency(path);
    if (!sample)
        return std::nullopt;
    std::optional<hardware::Rc6Sample> before;
    if (previous.contains(path))
        before = previous.value(path);
    previous.insert(path, *sample);
    return hardware::rc6BusyPercent(before, *sample);
}

std::optional<int> cardClock(const QString &path, bool maximum)
{
    const QStringList names =
        maximum ? QStringList{QStringLiteral("gt/gt0/rps_max_freq_mhz"),
                              QStringLiteral("device/gt_max_freq_mhz"),
                              QStringLiteral("gt_max_freq_mhz")}
                : QStringList{QStringLiteral("gt/gt0/rps_act_freq_mhz"),
                              QStringLiteral("device/gt_cur_freq_mhz"),
                              QStringLiteral("gt_cur_freq_mhz"),
                              QStringLiteral("device/gpu_cur_freq")};
    for (const QString &name : names) {
        const std::optional<int> value = hardware::readMhz(path + QLatin1Char('/') + name);
        if (value && *value > 0)
            return value;
    }
    return std::nullopt;
}

std::optional<hardware::IntegratedGpu> integratedGpuTelemetry(const QList<DrmCard> &cards)
{
    for (const DrmCard &card : cards) {
        // NVIDIA cards are reported through nvidia-smi; this row belongs to the
        // GPU the laptop panel is wired to.
        if (card.vendor == QLatin1String("0x10de"))
            continue;
        hardware::IntegratedGpu gpu;
        gpu.name = pciGpuName(card.slot);
        if (gpu.name.isEmpty()) {
            if (card.vendor == QLatin1String("0x8086"))
                gpu.name = QStringLiteral("Intel");
            else if (card.vendor == QLatin1String("0x1002"))
                gpu.name = QStringLiteral("AMD");
        }
        gpu.utilization = cardUtilization(card.path);
        gpu.clockMhz = cardClock(card.path, false);
        if (!gpu.clockMhz)
            gpu.clockMhz = amdSclk(card.path);
        gpu.maxClockMhz = cardClock(card.path, true);
        if (!gpu.utilization && !gpu.clockMhz)
            continue;
        return gpu;
    }
    return std::nullopt;
}

std::optional<int> gpuPercentFromSysfs(const QList<DrmCard> &cards)
{
    for (const DrmCard &card : cards) {
        if (const std::optional<int> percent = cardBusyPercent(card.path))
            return percent;
    }
    return std::nullopt;
}

QStringList splitCsvLine(const QString &line)
{
    QStringList fields;
    QString field;
    bool quoted = false;
    for (const QChar character : line) {
        if (character == QLatin1Char('"')) {
            quoted = !quoted;
            continue;
        }
        if (character == QLatin1Char(',') && !quoted) {
            fields.append(field.trimmed());
            field.clear();
            continue;
        }
        field.append(character);
    }
    fields.append(field.trimmed());
    return fields;
}

bool isMissingField(const QString &text)
{
    const QString value = text.trimmed();
    return value.isEmpty() || value.compare(QLatin1String("N/A"), Qt::CaseInsensitive) == 0
           || value.startsWith(QLatin1Char('['));
}

std::optional<int> parseOptionalInt(const QString &text)
{
    if (isMissingField(text))
        return std::nullopt;
    bool ok = false;
    const int value = text.trimmed().toInt(&ok);
    if (ok)
        return value;
    const double numeric = text.trimmed().toDouble(&ok);
    return ok ? std::optional<int>(qRound(numeric)) : std::nullopt;
}

std::optional<double> parseOptionalDouble(const QString &text)
{
    if (isMissingField(text))
        return std::nullopt;
    bool ok = false;
    const double value = text.trimmed().toDouble(&ok);
    return ok ? std::optional<double>(value) : std::nullopt;
}

std::optional<int> gpuFreqFromSysfs(const QList<DrmCard> &cards)
{
    // Prefer a discrete AMD GPU's active DPM level. On hybrid Intel laptops
    // `gt_cur_freq_mhz` below belongs to the iGPU, so it must not win first.
    for (const DrmCard &card : cards) {
        if (const std::optional<int> value = amdSclk(card.path))
            return value;
    }
    for (const DrmCard &card : cards) {
        if (const std::optional<int> value = cardClock(card.path, false))
            return value;
    }
    return std::nullopt;
}

struct GpuReport
{
    hardware::GpuTelemetry primary;
    std::optional<hardware::IntegratedGpu> integrated;
};

GpuReport readGpuReport(const QList<DrmCard> &cards)
{
    GpuReport report;
    hardware::GpuTelemetry &telemetry = report.primary;
    bool fromNvidiaSmi = false;

    // One nvidia-smi call covers every metric. This also keeps the Intel iGPU
    // out of the discrete-GPU card on hybrid laptops.
    const ProcessResult result = runProcess(
        {QStringLiteral("nvidia-smi"),
         QStringLiteral("--query-gpu=name,driver_version,utilization.gpu,memory.used,"
                        "memory.total,clocks.current.graphics,clocks.current.memory,"
                        "clocks.max.graphics,temperature.gpu,power.draw,power.limit,pstate"),
         QStringLiteral("--format=csv,noheader,nounits")});
    if (result.started && result.exitCode == 0) {
        if (const std::optional<hardware::GpuTelemetry> parsed =
                hardware::parseNvidiaSmi(result.output)) {
            telemetry = *parsed;
            fromNvidiaSmi = true;
        }
    }

    if (!telemetry.utilization)
        telemetry.utilization = gpuPercentFromSysfs(cards);
    if (!telemetry.clockMhz)
        telemetry.clockMhz = gpuFreqFromSysfs(cards);
    if (telemetry.name.isEmpty()) {
        const QStringList names = hardware::gpuNames();
        if (!names.isEmpty())
            telemetry.name = names.last();
    }

    // A second row only makes sense next to a discrete card: without nvidia-smi
    // the sysfs fallback above already speaks for whatever DRM cards expose.
    if (fromNvidiaSmi)
        report.integrated = integratedGpuTelemetry(cards);

    telemetry.available = telemetry.available || telemetry.utilization.has_value()
                          || telemetry.clockMhz.has_value() || !telemetry.name.isEmpty();
    return report;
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
    QStringList names;
    for (const PciGpu &gpu : pciGpus()) {
        if (!names.contains(gpu.name))
            names.append(gpu.name);
    }
    return names;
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

std::optional<GpuTelemetry> parseNvidiaSmi(const QString &output)
{
    // Field order for --query-gpu=name,driver_version,utilization.gpu,
    // memory.used,memory.total,clocks.current.graphics,clocks.current.memory,
    // clocks.max.graphics,temperature.gpu,power.draw,power.limit,pstate
    for (const QString &line : output.split(QRegularExpression(QStringLiteral("[\\r\\n]+")),
                                            Qt::SkipEmptyParts)) {
        const QStringList fields = splitCsvLine(line);
        if (fields.size() < 12)
            continue;

        GpuTelemetry gpu;
        gpu.name = isMissingField(fields.at(0)) ? QString() : fields.at(0);
        gpu.driver = isMissingField(fields.at(1)) ? QString() : fields.at(1);
        gpu.utilization = parseOptionalInt(fields.at(2));
        gpu.memoryUsedMb = parseOptionalInt(fields.at(3));
        gpu.memoryTotalMb = parseOptionalInt(fields.at(4));
        gpu.clockMhz = parseOptionalInt(fields.at(5));
        gpu.memoryClockMhz = parseOptionalInt(fields.at(6));
        gpu.maxClockMhz = parseOptionalInt(fields.at(7));
        gpu.tempC = parseOptionalInt(fields.at(8));
        gpu.powerW = parseOptionalDouble(fields.at(9));
        gpu.powerLimitW = parseOptionalDouble(fields.at(10));
        gpu.pstate = isMissingField(fields.at(11)) ? QString() : fields.at(11);
        gpu.available = !gpu.name.isEmpty() || gpu.utilization.has_value()
                        || gpu.memoryUsedMb.has_value() || gpu.clockMhz.has_value()
                        || gpu.tempC.has_value();
        return gpu;
    }
    return std::nullopt;
}

std::optional<int> rc6BusyPercent(const std::optional<Rc6Sample> &previous,
                                  const Rc6Sample &current)
{
    if (!previous)
        return std::nullopt;
    const qint64 elapsed = current.elapsedMs - previous->elapsedMs;
    const qint64 idle = current.residencyMs - previous->residencyMs;
    // A counter that went backwards means the driver reset it; there is no
    // usable interval, so stay silent instead of inventing a spike.
    if (elapsed <= 0 || idle < 0)
        return std::nullopt;
    const qint64 busy = 100 - idle * 100 / elapsed;
    return static_cast<int>(std::clamp(busy, qint64(0), qint64(100)));
}

int memoryPercent()
{
    return memoryStats().percent;
}

int memoryTotalMb()
{
    return memoryStats().totalMb;
}

int swapPercent()
{
    return memoryStats().swapPercent;
}

QVariantList diskUsage()
{
    QVariantList disks;
    QSet<QString> seen;
    for (const QStorageInfo &volume : QStorageInfo::mountedVolumes()) {
        if (!volume.isValid() || !volume.isReady()
            || !volume.device().startsWith(QLatin1String("/dev/"))) {
            continue;
        }
        const QString mount = volume.rootPath();
        if (mount.isEmpty() || mount == QLatin1String("/efi")
            || mount.startsWith(QLatin1String("/efi/")) || seen.contains(mount)) {
            continue;
        }
        seen.insert(mount);

        const qint64 size = volume.bytesTotal();
        const qint64 available = qMax<qint64>(0, volume.bytesAvailable());
        const qint64 free = qMax<qint64>(0, volume.bytesFree());
        const qint64 used = qMax<qint64>(0, size - free);
        if (size <= 0)
            continue;
        const qint64 denominator = used + available;
        const int percent = denominator <= 0
                                ? 0
                                : qBound(0, static_cast<int>(used * 100 / denominator), 100);
        const double sizeGb = qRound(size / 1024.0 / 1024.0 / 1024.0 * 10.0) / 10.0;
        const double usedGb = qRound(used / 1024.0 / 1024.0 / 1024.0 * 10.0) / 10.0;

        QVariantMap disk;
        disk.insert(QStringLiteral("mount_point"), mount);
        disk.insert(QStringLiteral("percent"), percent);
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

// KDE's own brightness control (PowerDevil, backed by KWin). This is the value
// the Plasma applet, the brightness keys and the "dim screen when idle" feature
// work with. Writing the backlight around KDE (brightnessctl or sysfs) leaves
// KDE with an older value, which it re-applies on the next resume, undim or
// profile switch - the user's choice then silently flips back after a
// suspend/resume cycle. Prefer this path whenever KDE is running.
struct KdeBrightness
{
    QString path;
    bool legacy = false; // global BrightnessControl interface instead of org.kde.ScreenBrightness
    QString label;
    int current = 0;
    int maximum = 0;
};

constexpr int kDbusTimeoutMs = 300;

std::optional<QDBusMessage> dbusCall(const QDBusMessage &message)
{
    const QDBusConnection bus = QDBusConnection::sessionBus();
    if (!bus.isConnected())
        return std::nullopt;
    const QDBusMessage reply = bus.call(message, QDBus::Block, kDbusTimeoutMs);
    if (reply.type() != QDBusMessage::ReplyMessage)
        return std::nullopt;
    return reply;
}

std::optional<QVariant> dbusProperty(const QString &path, const QString &interface,
                                     const QString &name)
{
    QDBusMessage message = QDBusMessage::createMethodCall(
        QStringLiteral("org.kde.Solid.PowerManagement"), path,
        QStringLiteral("org.freedesktop.DBus.Properties"), QStringLiteral("Get"));
    message << interface << name;
    const std::optional<QDBusMessage> reply = dbusCall(message);
    if (!reply || reply->arguments().isEmpty())
        return std::nullopt;
    const QVariant value = reply->arguments().constFirst();
    if (value.userType() == qMetaTypeId<QDBusVariant>())
        return value.value<QDBusVariant>().variant();
    return value;
}

std::optional<int> dbusIntMethod(const QString &path, const QString &interface,
                                 const QString &method)
{
    const std::optional<QDBusMessage> reply = dbusCall(QDBusMessage::createMethodCall(
        QStringLiteral("org.kde.Solid.PowerManagement"), path, interface, method));
    if (!reply || reply->arguments().isEmpty())
        return std::nullopt;
    bool ok = false;
    const int value = reply->arguments().constFirst().toInt(&ok);
    if (!ok)
        return std::nullopt;
    return value;
}

std::optional<KdeBrightness> kdeScreenBrightness()
{
    static const QString displayInterface = QStringLiteral("org.kde.ScreenBrightness.Display");
    const QString rootPath = QStringLiteral("/org/kde/ScreenBrightness");
    const std::optional<QVariant> names = dbusProperty(
        rootPath, QStringLiteral("org.kde.ScreenBrightness"), QStringLiteral("DisplaysDBusNames"));
    std::optional<KdeBrightness> fallback;
    if (names) {
        for (const QString &name : names->toStringList()) {
            const QString path = rootPath + QLatin1Char('/') + name;
            const std::optional<QVariant> maximum =
                dbusProperty(path, displayInterface, QStringLiteral("MaxBrightness"));
            const std::optional<QVariant> current =
                dbusProperty(path, displayInterface, QStringLiteral("Brightness"));
            if (!maximum || !current || maximum->toInt() <= 0)
                continue;
            const std::optional<QVariant> label =
                dbusProperty(path, displayInterface, QStringLiteral("Label"));
            const std::optional<QVariant> internal =
                dbusProperty(path, displayInterface, QStringLiteral("IsInternal"));
            KdeBrightness candidate;
            candidate.path = path;
            candidate.label = label ? label->toString() : name;
            candidate.current = current->toInt();
            candidate.maximum = maximum->toInt();
            if (internal && internal->toBool())
                return candidate;
            if (!fallback)
                fallback = std::move(candidate);
        }
        if (fallback)
            return fallback;
    }

    // Plasma releases before the per-display API expose a single global interface.
    const QString legacyPath =
        QStringLiteral("/org/kde/Solid/PowerManagement/Actions/BrightnessControl");
    static const QString legacyInterface =
        QStringLiteral("org.kde.Solid.PowerManagement.Actions.BrightnessControl");
    const std::optional<int> legacyMaximum =
        dbusIntMethod(legacyPath, legacyInterface, QStringLiteral("brightnessMax"));
    const std::optional<int> legacyCurrent =
        dbusIntMethod(legacyPath, legacyInterface, QStringLiteral("brightness"));
    if (!legacyMaximum || !legacyCurrent || *legacyMaximum <= 0)
        return std::nullopt;
    KdeBrightness legacy;
    legacy.path = legacyPath;
    legacy.legacy = true;
    legacy.label = QStringLiteral("PowerDevil");
    legacy.current = *legacyCurrent;
    legacy.maximum = *legacyMaximum;
    return legacy;
}

QVariantMap backlightState()
{
    QVariantMap unavailable;
    unavailable.insert(QStringLiteral("percent"), 0);
    unavailable.insert(QStringLiteral("available"), false);
    unavailable.insert(QStringLiteral("writable"), false);
    unavailable.insert(QStringLiteral("device"), QString());
    unavailable.insert(QStringLiteral("tool"), QString());

    if (const std::optional<KdeBrightness> kde = kdeScreenBrightness()) {
        QVariantMap state;
        state.insert(QStringLiteral("percent"),
                     qBound(0, qRound(kde->current * 100.0 / kde->maximum), 100));
        state.insert(QStringLiteral("available"), true);
        state.insert(QStringLiteral("writable"), true);
        state.insert(QStringLiteral("device"), kde->label.isEmpty() ? kde->path : kde->label);
        state.insert(QStringLiteral("tool"), QStringLiteral("kde"));
        return state;
    }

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
    if (const std::optional<KdeBrightness> kde = kdeScreenBrightness()) {
        QDBusMessage message = QDBusMessage::createMethodCall(
            QStringLiteral("org.kde.Solid.PowerManagement"), kde->path,
            kde->legacy ? QStringLiteral("org.kde.Solid.PowerManagement.Actions.BrightnessControl")
                        : QStringLiteral("org.kde.ScreenBrightness.Display"),
            kde->legacy ? QStringLiteral("setBrightnessSilent") : QStringLiteral("SetBrightness"));
        const int raw = qRound(percent * kde->maximum / 100.0);
        if (kde->legacy)
            message << raw;
        else
            message << raw << static_cast<uint>(1); // 1 = SuppressIndicator, the panel shows the value
        if (dbusCall(message))
            return true;
    }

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
    const QList<DrmCard> cards = drmCards();
    const GpuReport report = readGpuReport(cards);
    const GpuTelemetry &telemetry = report.primary;
    const MemoryStats memory = memoryStats();
    const std::optional<int> shownGpuTemp = gpuTemp ? gpuTemp : telemetry.tempC;
    const std::optional<int> cpuFrequency = cpuFreqMhz();
    const std::optional<int> cpuMaximum = cpuMaxMhz();

    QVariantMap usage;
    usage.insert(QStringLiteral("cpu_percent"), percent);
    usage.insert(QStringLiteral("cpu_temp_c"), cpuTemp ? QVariant(*cpuTemp) : QVariant());
    usage.insert(QStringLiteral("cpu_freq_mhz"),
                 cpuFrequency ? QVariant(*cpuFrequency) : QVariant());
    usage.insert(QStringLiteral("cpu_max_mhz"), cpuMaximum ? QVariant(*cpuMaximum) : QVariant());
    usage.insert(QStringLiteral("cpu_model"), cpuModel());

    const bool gpuPresent = telemetry.available || shownGpuTemp.has_value();
    QVariantMap gpuInfo;
    gpuInfo.insert(QStringLiteral("available"), gpuPresent);
    gpuInfo.insert(QStringLiteral("name"), telemetry.name);
    gpuInfo.insert(QStringLiteral("driver"), telemetry.driver);
    gpuInfo.insert(QStringLiteral("pstate"), telemetry.pstate);
    gpuInfo.insert(QStringLiteral("percent"),
                   telemetry.utilization ? QVariant(*telemetry.utilization) : QVariant());
    gpuInfo.insert(QStringLiteral("memory_used_mb"),
                   telemetry.memoryUsedMb ? QVariant(*telemetry.memoryUsedMb) : QVariant());
    gpuInfo.insert(QStringLiteral("memory_total_mb"),
                   telemetry.memoryTotalMb ? QVariant(*telemetry.memoryTotalMb) : QVariant());
    if (telemetry.memoryUsedMb && telemetry.memoryTotalMb && *telemetry.memoryTotalMb > 0) {
        gpuInfo.insert(QStringLiteral("memory_percent"),
                       qBound(0,
                              qRound(*telemetry.memoryUsedMb * 100.0 / *telemetry.memoryTotalMb),
                              100));
    } else {
        gpuInfo.insert(QStringLiteral("memory_percent"), QVariant());
    }
    gpuInfo.insert(QStringLiteral("clock_mhz"),
                   telemetry.clockMhz ? QVariant(*telemetry.clockMhz) : QVariant());
    gpuInfo.insert(QStringLiteral("memory_clock_mhz"),
                   telemetry.memoryClockMhz ? QVariant(*telemetry.memoryClockMhz) : QVariant());
    gpuInfo.insert(QStringLiteral("max_clock_mhz"),
                   telemetry.maxClockMhz ? QVariant(*telemetry.maxClockMhz) : QVariant());
    gpuInfo.insert(QStringLiteral("temp_c"),
                   shownGpuTemp ? QVariant(*shownGpuTemp) : QVariant());
    gpuInfo.insert(QStringLiteral("power_w"),
                   telemetry.powerW ? QVariant(*telemetry.powerW) : QVariant());
    gpuInfo.insert(QStringLiteral("power_limit_w"),
                   telemetry.powerLimitW ? QVariant(*telemetry.powerLimitW) : QVariant());
    usage.insert(QStringLiteral("gpu"), gpuInfo);

    QVariantMap integratedInfo;
    integratedInfo.insert(QStringLiteral("available"), report.integrated.has_value());
    integratedInfo.insert(QStringLiteral("name"),
                          report.integrated ? report.integrated->name : QString());
    integratedInfo.insert(QStringLiteral("percent"),
                          report.integrated && report.integrated->utilization
                              ? QVariant(*report.integrated->utilization)
                              : QVariant());
    integratedInfo.insert(QStringLiteral("clock_mhz"),
                          report.integrated && report.integrated->clockMhz
                              ? QVariant(*report.integrated->clockMhz)
                              : QVariant());
    integratedInfo.insert(QStringLiteral("max_clock_mhz"),
                          report.integrated && report.integrated->maxClockMhz
                              ? QVariant(*report.integrated->maxClockMhz)
                              : QVariant());
    usage.insert(QStringLiteral("integrated_gpu"), integratedInfo);

    usage.insert(QStringLiteral("gpu_percent"), gpuInfo.value(QStringLiteral("percent")));
    usage.insert(QStringLiteral("gpu_temp_c"), gpuInfo.value(QStringLiteral("temp_c")));
    usage.insert(QStringLiteral("gpu_freq_mhz"), gpuInfo.value(QStringLiteral("clock_mhz")));
    QVariantList gpuNameList;
    for (const QString &name : gpuNames())
        gpuNameList.append(name);
    usage.insert(QStringLiteral("gpu_names"), gpuNameList);
    usage.insert(QStringLiteral("gpu_available"), gpuPresent || gpuAvailable);
    usage.insert(QStringLiteral("memory_percent"), memory.percent);
    usage.insert(QStringLiteral("memory_total_mb"), memory.totalMb);
    usage.insert(QStringLiteral("swap_percent"), memory.swapPercent);
    usage.insert(QStringLiteral("disks"), diskUsage());
    usage.insert(QStringLiteral("locks"), lockStates());
    usage.insert(QStringLiteral("backlight"), backlightState());
    usage.insert(QStringLiteral("volume"), volumeState());
    return {usage, previous};
}

} // namespace hardware
