#include "daemonworker.h"

#include "hardware.h"
#include "parsing.h"

#include <QDBusConnection>
#include <QDBusInterface>
#include <QDBusMessage>
#include <QHash>
#include <QJsonDocument>
#include <QJsonParseError>
#include <QJsonValue>
#include <QMap>
#include <QMetaType>
#include <QStringList>
#include <QTime>

#include <exception>

namespace {

const QMap<QString, QString> &byteMethods()
{
    static const QMap<QString, QString> methods{
        {QStringLiteral("SetKeyboardBrightness"), QStringLiteral("y")},
        {QStringLiteral("SetKeyboardZone"), QStringLiteral("syyy")},
        {QStringLiteral("SetKeyboardKey"), QStringLiteral("yyyyy")},
        {QStringLiteral("SetChargeThresholds"), QStringLiteral("syy")},
        {QStringLiteral("SetChargeWindow"), QStringLiteral("syyb")},
    };
    return methods;
}

int variantInt(const QVariant &value, int fallback)
{
    bool ok = false;
    const int number = value.toInt(&ok);
    return ok ? number : fallback;
}

QVariant optionalInt(const std::optional<int> &value)
{
    return value ? QVariant(*value) : QVariant();
}

QVariant optionalMap(const std::optional<QVariantMap> &value)
{
    return value ? QVariant(*value) : QVariant();
}

QVariantMap cpuMap(int rpm, const std::optional<int> &temperature, bool available)
{
    QVariantMap map;
    map.insert(QStringLiteral("rpm"), rpm);
    map.insert(QStringLiteral("tempC"), optionalInt(temperature));
    map.insert(QStringLiteral("available"), available);
    return map;
}

QString fanModeName(int mode)
{
    static const QHash<int, QString> names{
        {0, QStringLiteral("auto")},
        {1, QStringLiteral("max")},
        {5, QStringLiteral("maxq")},
        {6, QStringLiteral("custom")},
        {8, QStringLiteral("quiet")},
    };
    return names.value(mode, QStringLiteral("unknown"));
}

QString perfModeName(int mode)
{
    static const QHash<int, QString> names{
        {0, QStringLiteral("quiet")},
        {1, QStringLiteral("pwrsaving")},
        {2, QStringLiteral("performance")},
        {3, QStringLiteral("entertainment")},
    };
    return names.value(mode, QStringLiteral("unknown"));
}

} // namespace

WorkerError::WorkerError(const QString &key, const QString &detail)
    : std::runtime_error((detail.isEmpty() ? key : detail).toStdString())
    , m_key(key)
    , m_detail(detail)
{
}

DaemonWorker::DaemonWorker(QObject *parent)
    : QThread(parent)
    , m_lastPower(parsing::parsePower(QJsonValue()))
    , m_lastKeyboard(parsing::parseKeyboard(QJsonValue()))
    , m_lastUsage(parsing::emptyUsage())
{
}

void DaemonWorker::setUiState(bool windowVisible, bool overviewVisible)
{
    QMutexLocker locker(&m_mutex);
    const bool telemetry = windowVisible && overviewVisible;
    if (telemetry && !m_telemetryEnabled)
        m_forceUsage = true;
    m_foreground = windowVisible;
    m_telemetryEnabled = telemetry;
    m_wait.wakeAll();
}

void DaemonWorker::enqueue(const QString &action, const QString &method, const QVariantList &args)
{
    QMutexLocker locker(&m_mutex);
    if (m_stopping)
        return;
    m_commands.append(Command{action, method, args});
    m_wait.wakeAll();
}

void DaemonWorker::stop()
{
    QMutexLocker locker(&m_mutex);
    m_stopping = true;
    m_wait.wakeAll();
}

void DaemonWorker::run()
{
    safePublish();
    for (;;) {
        QList<Command> commands;
        {
            QMutexLocker locker(&m_mutex);
            if (m_commands.isEmpty() && !m_stopping) {
                // A background (tray) window does not need 2 s updates. The
                // daemon keeps polling hardware; the UI catches up when shown.
                const unsigned long interval = m_foreground ? 2000UL : 10000UL;
                m_wait.wait(&m_mutex, interval);
            }
            commands.swap(m_commands);
            if (m_stopping && commands.isEmpty())
                break;
        }

        for (const Command &command : commands)
            perform(command);
        safePublish();
        if (m_stopping)
            break;
    }
    delete m_iface;
    m_iface = nullptr;
}

bool DaemonWorker::connectDaemon()
{
    if (m_iface == nullptr) {
        m_iface = new QDBusInterface(QStringLiteral("org.clevo.CC"),
                                     QStringLiteral("/org/clevo/CC"),
                                     QStringLiteral("org.clevo.CC"),
                                     QDBusConnection::systemBus());
        m_iface->setTimeout(30000);
    }
    return m_iface->isValid();
}

QVariantList DaemonWorker::call(const QString &method, const QVariantList &args)
{
    if (m_iface == nullptr)
        throw WorkerError(QStringLiteral("error.daemon"));

    QVariantList wireArgs = args;
    const auto signatureIt = byteMethods().constFind(method);
    if (signatureIt != byteMethods().constEnd()) {
        const QString signature = *signatureIt;
        wireArgs.clear();
        const int count = qMin(signature.size(), args.size());
        for (int index = 0; index < count; ++index) {
            const QChar kind = signature.at(index);
            if (kind == QLatin1Char('s'))
                wireArgs.append(args.at(index).toString());
            else if (kind == QLatin1Char('b'))
                wireArgs.append(args.at(index).toBool());
            else
                wireArgs.append(QVariant::fromValue(static_cast<uchar>(args.at(index).toInt())));
        }
    }

    const QDBusMessage reply = m_iface->callWithArgumentList(QDBus::Block, method, wireArgs);
    if (reply.type() == QDBusMessage::ErrorMessage)
        throw WorkerError(QStringLiteral("error.call"), reply.errorMessage());
    return reply.arguments();
}

QVariant DaemonWorker::property(const QString &name, const QVariant &fallback)
{
    if (m_iface == nullptr)
        return fallback;
    const QVariant value = m_iface->property(name.toUtf8().constData());
    return value.isValid() ? value : fallback;
}

QVariant DaemonWorker::jsonValue(const QString &method)
{
    const QVariantList args = call(method, {});
    if (args.isEmpty() || args.first().typeId() != QMetaType::QString)
        return QVariant();
    const QString text = args.first().toString();
    if (text.isEmpty())
        return QVariant();

    QJsonParseError error{};
    const QJsonDocument document = QJsonDocument::fromJson(text.toUtf8(), &error);
    if (error.error != QJsonParseError::NoError)
        throw WorkerError(QStringLiteral("error.call"), error.errorString());
    return document.toVariant();
}

QVariantMap DaemonWorker::baseSnapshot() const
{
    QVariantMap data;
    data.insert(QStringLiteral("daemonOk"), false);
    data.insert(QStringLiteral("freshness"), QStringLiteral("unknown"));
    data.insert(QStringLiteral("writable"), false);
    data.insert(QStringLiteral("curveWritable"), false);
    data.insert(QStringLiteral("fanCount"), 0);
    data.insert(QStringLiteral("fanMode"), 255);
    data.insert(QStringLiteral("fanModeName"), QStringLiteral("unknown"));
    data.insert(QStringLiteral("perfMode"), 255);
    data.insert(QStringLiteral("perfModeName"), QStringLiteral("unknown"));
    data.insert(QStringLiteral("cpuRpm"), 0);
    data.insert(QStringLiteral("gpuRpm"), 0);
    data.insert(QStringLiteral("cpuTemp"), QVariant());
    data.insert(QStringLiteral("gpuTemp"), QVariant());
    data.insert(QStringLiteral("cpu"), cpuMap(0, std::nullopt, true));
    data.insert(QStringLiteral("gpu1"), cpuMap(0, std::nullopt, true));
    data.insert(QStringLiteral("gpu2"), cpuMap(0, std::nullopt, false));
    data.insert(QStringLiteral("curve"), optionalMap(m_lastCurve));
    data.insert(QStringLiteral("factoryCurve"), optionalMap(m_lastFactory));
    data.insert(QStringLiteral("keyboard"), m_lastKeyboard);
    data.insert(QStringLiteral("power"), m_lastPower);
    data.insert(QStringLiteral("capabilities"), m_lastCapabilities);
    data.insert(QStringLiteral("usage"), m_lastUsage);
    QVariantList cpuHistory;
    for (int value : m_cpuHistory)
        cpuHistory.append(value);
    QVariantList gpuHistory;
    for (int value : m_gpuHistory)
        gpuHistory.append(value);
    data.insert(QStringLiteral("cpuHistory"), cpuHistory);
    data.insert(QStringLiteral("gpuHistory"), gpuHistory);
    data.insert(QStringLiteral("lastUpdate"),
                QTime::currentTime().toString(QStringLiteral("HH:mm:ss")));
    return data;
}

void DaemonWorker::perform(const Command &command)
{
    // Brightness and volume are host-session operations, not daemon calls. Run
    // them on this worker thread too: the KDE D-Bus fallback and the external
    // brightness/audio tools can each take up to their timeout, and doing that
    // on the GUI thread would freeze the slider release.
    if (command.action == QLatin1String("screenBrightness")
        || command.action == QLatin1String("outputVolume")) {
        const int value = command.args.value(0).toInt();
        const bool ok = command.action == QLatin1String("screenBrightness")
                            ? hardware::setBacklight(value)
                            : hardware::setVolume(value);
        const QString key = command.action == QLatin1String("screenBrightness")
                                ? QStringLiteral("error.backlight")
                                : QStringLiteral("error.volume");
        emit writeFinished(command.action, ok, ok ? QString() : key, QString());
        return;
    }

    try {
        if (!connectDaemon()) {
            emit writeFinished(command.action, false, QStringLiteral("error.daemon"), QString());
            return;
        }
        call(command.method, command.args);
    } catch (const WorkerError &error) {
        emit writeFinished(command.action, false, error.key(), error.detail());
        return;
    } catch (const std::exception &error) {
        emit writeFinished(command.action, false, QStringLiteral("error.call"),
                           QString::fromUtf8(error.what()));
        return;
    }

    if (command.action == QLatin1String("curve") || command.action == QLatin1String("fanMode")
        || command.action == QLatin1String("poll") || command.action == QLatin1String("refresh")) {
        m_forcedCurve = true;
    }
    if (command.action != QLatin1String("poll") && command.action != QLatin1String("refresh"))
        emit writeFinished(command.action, true, QString(), QString());
}

void DaemonWorker::safePublish()
{
    try {
        publish();
    } catch (const std::exception &error) {
        QVariantMap data = baseSnapshot();
        data.insert(QStringLiteral("errorKey"), QStringLiteral("error.call"));
        data.insert(QStringLiteral("errorDetail"), QString::fromUtf8(error.what()));
        emit snapshotReady(data);
    } catch (...) {
        QVariantMap data = baseSnapshot();
        data.insert(QStringLiteral("errorKey"), QStringLiteral("error.call"));
        data.insert(QStringLiteral("errorDetail"), QStringLiteral("unknown error"));
        emit snapshotReady(data);
    }
}

QVariantMap DaemonWorker::snapshotFromProperties()
{
    // Compatibility path for a daemon from before GetSnapshot existed.
    QVariantMap snapshot;
    snapshot.insert(QStringLiteral("fanMode"), property(QStringLiteral("FanMode"), 255));
    snapshot.insert(QStringLiteral("perfMode"), property(QStringLiteral("PerfMode"), 255));
    snapshot.insert(QStringLiteral("writable"), property(QStringLiteral("Writable"), false));
    snapshot.insert(QStringLiteral("curveWritable"),
                    property(QStringLiteral("CurveWritable"), false));
    snapshot.insert(QStringLiteral("fanFreshness"),
                    property(QStringLiteral("FanFreshness"), QStringLiteral("unknown")));
    snapshot.insert(QStringLiteral("cpuRpm"), property(QStringLiteral("CpuRpm"), 0));
    snapshot.insert(QStringLiteral("gpuRpm"), property(QStringLiteral("GpuRpm"), 0));
    snapshot.insert(QStringLiteral("cpuTempC"), property(QStringLiteral("CpuTempC")));
    snapshot.insert(QStringLiteral("gpuTempC"), property(QStringLiteral("GpuTempC")));
    snapshot.insert(QStringLiteral("fanCount"), property(QStringLiteral("FanCount"), 0));
    snapshot.insert(QStringLiteral("curve"), property(QStringLiteral("FanCurve"), QString()));
    snapshot.insert(QStringLiteral("factoryCurve"),
                    property(QStringLiteral("FactoryCurve"), QString()));
    snapshot.insert(QStringLiteral("keyboard"),
                    property(QStringLiteral("KeyboardState"), QString()));
    snapshot.insert(QStringLiteral("power"), jsonValue(QStringLiteral("GetPower")));
    return snapshot;
}

void DaemonWorker::publish()
{
    QVariantMap data = baseSnapshot();
    if (!connectDaemon()) {
        data.insert(QStringLiteral("errorKey"), QStringLiteral("error.daemon"));
        emit snapshotReady(data);
        return;
    }
    ++m_cycle;

    QStringList errors;
    QVariantMap snapshot;
    try {
        snapshot = jsonValue(QStringLiteral("GetSnapshot")).toMap();
        if (snapshot.isEmpty())
            throw WorkerError(QStringLiteral("error.call"), QStringLiteral("empty snapshot"));
    } catch (const WorkerError &error) {
        try {
            snapshot = snapshotFromProperties();
        } catch (const WorkerError &fallbackError) {
            data.insert(QStringLiteral("errorKey"), fallbackError.key());
            data.insert(QStringLiteral("errorDetail"), fallbackError.detail());
            emit snapshotReady(data);
            return;
        }
        Q_UNUSED(error);
    }

    m_lastPower = parsing::parsePower(QJsonValue::fromVariant(snapshot.value(QStringLiteral("power"))));

    if (m_cycle == 1 || m_cycle % 15 == 0 || m_lastCapabilities.isEmpty()) {
        try {
            m_lastCapabilities = jsonValue(QStringLiteral("GetCapabilities")).toMap();
        } catch (const WorkerError &error) {
            errors.append(error.detail().isEmpty() ? error.key() : error.detail());
        }
    }

    std::optional<QVariantMap> curve = parsing::parseCurve(
        QJsonValue::fromVariant(snapshot.value(QStringLiteral("curve"))));
    if (!curve || m_forcedCurve) {
        try {
            curve =
                parsing::parseCurve(QJsonValue::fromVariant(jsonValue(QStringLiteral("GetCurve"))));
        } catch (const WorkerError &error) {
            errors.append(error.detail().isEmpty() ? error.key() : error.detail());
        }
        m_forcedCurve = false;
    }
    if (curve)
        m_lastCurve = curve;

    const std::optional<QVariantMap> factory = parsing::parseCurve(
        QJsonValue::fromVariant(snapshot.value(QStringLiteral("factoryCurve"))));
    if (factory)
        m_lastFactory = factory;

    const QVariant keyboardValue = snapshot.value(QStringLiteral("keyboard"));
    QVariantMap keyboard = parsing::parseKeyboard(QJsonValue::fromVariant(keyboardValue));
    // GetSnapshot already embeds the keyboard state (including "unavailable"),
    // so only the legacy property fallback needs the extra method call.
    if (keyboardValue.typeId() != QMetaType::QVariantMap
        && !keyboard.value(QStringLiteral("available")).toBool()
        && keyboard.value(QStringLiteral("keys")).toList().isEmpty()) {
        try {
            keyboard = parsing::parseKeyboard(
                QJsonValue::fromVariant(jsonValue(QStringLiteral("GetKeyboard"))));
        } catch (const WorkerError &error) {
            errors.append(error.detail().isEmpty() ? error.key() : error.detail());
        }
    }
    m_lastKeyboard = keyboard;

    const int fanMode = variantInt(snapshot.value(QStringLiteral("fanMode")), 255);
    const int perfMode = variantInt(snapshot.value(QStringLiteral("perfMode")), 255);
    const int cpuRpm = variantInt(snapshot.value(QStringLiteral("cpuRpm")), 0);
    const int gpuRpm = variantInt(snapshot.value(QStringLiteral("gpuRpm")), 0);
    const int cpuTempRaw = variantInt(snapshot.value(QStringLiteral("cpuTempC")), 0);
    const int gpuTempRaw = variantInt(snapshot.value(QStringLiteral("gpuTempC")), 0);
    const std::optional<int> cpuTemp = cpuTempRaw > 0 ? std::optional<int>(cpuTempRaw) : std::nullopt;
    const std::optional<int> gpuTemp = gpuTempRaw > 0 ? std::optional<int>(gpuTempRaw) : std::nullopt;
    const int fanCount = variantInt(snapshot.value(QStringLiteral("fanCount")), 0);

    bool telemetry = false;
    bool forceUsage = false;
    {
        QMutexLocker locker(&m_mutex);
        telemetry = m_telemetryEnabled;
        forceUsage = m_forceUsage;
        m_forceUsage = false;
    }
    if (telemetry) {
        if (forceUsage)
            m_previousCpu.reset();
        auto [usage, previous] =
            hardware::readUsage(m_previousCpu, cpuTemp, gpuTemp, fanCount >= 2);
        m_previousCpu = previous;
        m_lastUsage = usage;
    }

    m_cpuHistory.append(cpuRpm);
    while (m_cpuHistory.size() > 60)
        m_cpuHistory.removeFirst();
    m_gpuHistory.append(gpuRpm);
    while (m_gpuHistory.size() > 60)
        m_gpuHistory.removeFirst();

    QVariantList cpuHistory;
    for (int value : m_cpuHistory)
        cpuHistory.append(value);
    QVariantList gpuHistory;
    for (int value : m_gpuHistory)
        gpuHistory.append(value);

    const QString freshness =
        snapshot.value(QStringLiteral("fanFreshness"), QStringLiteral("unknown")).toString();
    data.insert(QStringLiteral("daemonOk"), true);
    data.insert(QStringLiteral("freshness"), freshness);
    data.insert(QStringLiteral("writable"), snapshot.value(QStringLiteral("writable"), false).toBool());
    data.insert(QStringLiteral("curveWritable"),
                snapshot.value(QStringLiteral("curveWritable"), false).toBool());
    data.insert(QStringLiteral("fanCount"), fanCount);
    data.insert(QStringLiteral("fanMode"), fanMode);
    data.insert(QStringLiteral("fanModeName"), fanModeName(fanMode));
    data.insert(QStringLiteral("perfMode"), perfMode);
    data.insert(QStringLiteral("perfModeName"), perfModeName(perfMode));
    data.insert(QStringLiteral("cpuRpm"), cpuRpm);
    data.insert(QStringLiteral("gpuRpm"), gpuRpm);
    data.insert(QStringLiteral("cpuTemp"), optionalInt(cpuTemp));
    data.insert(QStringLiteral("gpuTemp"), optionalInt(gpuTemp));
    data.insert(QStringLiteral("cpu"), cpuMap(cpuRpm, cpuTemp, true));
    data.insert(QStringLiteral("gpu1"), cpuMap(gpuRpm, gpuTemp, true));
    data.insert(QStringLiteral("curve"), optionalMap(m_lastCurve));
    data.insert(QStringLiteral("factoryCurve"), optionalMap(m_lastFactory));
    data.insert(QStringLiteral("keyboard"), m_lastKeyboard);
    data.insert(QStringLiteral("power"), m_lastPower);
    data.insert(QStringLiteral("capabilities"), m_lastCapabilities);
    data.insert(QStringLiteral("usage"), m_lastUsage);
    data.insert(QStringLiteral("cpuHistory"), cpuHistory);
    data.insert(QStringLiteral("gpuHistory"), gpuHistory);
    if (!errors.isEmpty()) {
        const QStringList firstErrors = errors.mid(0, 3);
        data.insert(QStringLiteral("warning"), firstErrors.join(QStringLiteral("; ")));
    }
    emit snapshotReady(data);
}
