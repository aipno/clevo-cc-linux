#include "backend.h"

#include "daemonworker.h"
#include "hardware.h"
#include "i18n.h"
#include "parsing.h"

#include <QAction>
#include <QApplication>
#include <QCoreApplication>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QIcon>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLocale>
#include <QMenu>
#include <QQuickWindow>
#include <QSaveFile>
#include <QStandardPaths>
#include <QStyle>
#include <QSystemTrayIcon>
#include <QWindow>
#include <QtMath>

#include <optional>

namespace {

struct TrayMode
{
    const char *label;
    const char *mode;
    int value;
};

const TrayMode kTrayModes[] = {
    {"tray.quiet", "quiet", 0},
    {"tray.pwrsaving", "pwrsaving", 1},
    {"tray.performance", "performance", 2},
    {"tray.entertainment", "entertainment", 3},
};

QVariantMap cpuMap(int rpm, const std::optional<int> &temperature, bool available)
{
    QVariantMap map;
    map.insert(QStringLiteral("rpm"), rpm);
    map.insert(QStringLiteral("tempC"), temperature ? QVariant(*temperature) : QVariant());
    map.insert(QStringLiteral("available"), available);
    return map;
}

QString desktopExecArg(const QString &value)
{
    QString quoted = QStringLiteral("\"");
    for (const QChar character : value) {
        if (character == QLatin1Char('"') || character == QLatin1Char('$')
            || character == QLatin1Char('`')) {
            quoted += QLatin1Char('\\');
        }
        if (character == QLatin1Char('\\'))
            quoted += QStringLiteral("\\\\");
        else if (character == QLatin1Char('%'))
            quoted += QStringLiteral("%%");
        else
            quoted += character;
    }
    return quoted + QLatin1Char('"');
}

QVariantList normalizedPoints(const QVariantList &points)
{
    QVariantList result;
    for (const QVariant &pointValue : points) {
        const QVariantList point = pointValue.toList();
        if (point.size() < 2)
            continue;
        bool xOk = false;
        bool yOk = false;
        const int x = point.at(0).toInt(&xOk);
        const int y = point.at(1).toInt(&yOk);
        if (xOk && yOk)
            result.append(QVariant(QVariantList{x, y}));
    }
    return result;
}

std::optional<QList<int>> rgbFrom(const QVariantList &color)
{
    if (color.size() < 3)
        return std::nullopt;
    QList<int> rgb;
    for (int index = 0; index < 3; ++index) {
        bool ok = false;
        const double value = color.at(index).toDouble(&ok);
        if (!ok)
            return std::nullopt;
        rgb.append(qBound(0, qRound(value), 255));
    }
    return rgb;
}

} // namespace

Backend::Backend(bool startHidden, QObject *parent)
    : QObject(parent)
    , m_settings(QStringLiteral("clevo-cc"), QStringLiteral("ui"))
    , m_language(initialLanguage())
    , m_start_hidden(startHidden)
{
    refreshAutostartState();
    m_data = initialData();

    m_worker = new DaemonWorker();
    connect(m_worker, &DaemonWorker::snapshotReady, this, &Backend::onSnapshot);
    connect(m_worker, &DaemonWorker::writeFinished, this, &Backend::onWriteFinished);
    m_window_visible = !m_start_hidden;
    m_worker->setUiState(m_window_visible, true);
    m_worker->start();
}

Backend::~Backend()
{
    shutdown();
}

QVariantMap Backend::initialData() const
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
    data.insert(QStringLiteral("curve"), QVariant());
    data.insert(QStringLiteral("factoryCurve"), QVariant());
    data.insert(QStringLiteral("keyboard"), parsing::parseKeyboard(QJsonValue()));
    data.insert(QStringLiteral("power"), parsing::parsePower(QJsonValue()));
    data.insert(QStringLiteral("capabilities"), QVariantMap{});
    data.insert(QStringLiteral("usage"), parsing::emptyUsage());
    data.insert(QStringLiteral("cpuHistory"), QVariantList{});
    data.insert(QStringLiteral("gpuHistory"), QVariantList{});
    data.insert(QStringLiteral("lastUpdate"), QStringLiteral("--"));
    return data;
}

QString Backend::initialLanguage() const
{
    const QString saved = m_settings.value(QStringLiteral("language")).toString();
    if (i18n::catalogs().contains(saved))
        return saved;
    return QLocale::system().name().toLower().startsWith(QLatin1String("zh"))
        ? QStringLiteral("zh")
        : QStringLiteral("en");
}

void Backend::setLanguage(const QString &language)
{
    if (!i18n::catalogs().contains(language) || language == m_language)
        return;
    m_language = language;
    m_settings.setValue(QStringLiteral("language"), language);
    emit languageChanged();
    if (!m_error_key.isEmpty())
        emit errorChanged();
    updateTrayMenu();
    updateWindowTitle();
}

QVariantMap Backend::strings() const
{
    return i18n::catalogs().value(m_language);
}

QString Backend::error() const
{
    if (m_error_key.isEmpty())
        return QString();
    const QString message = i18n::text(m_language, m_error_key);
    return m_error_detail.isEmpty() ? message : message + QStringLiteral(": ") + m_error_detail;
}

QString Backend::localized(const QString &key) const
{
    return i18n::text(m_language, key);
}

void Backend::notify(const QString &message)
{
    emit notified(message);
}

void Backend::setErrorKey(const QString &key, const QString &detail, bool sticky)
{
    m_error_key = key;
    m_error_detail = detail.trimmed();
    m_error_sticky = sticky;
    emit errorChanged();
}

void Backend::clearErrorState()
{
    if (m_error_key.isEmpty())
        return;
    m_error_key.clear();
    m_error_detail.clear();
    m_error_sticky = false;
    emit errorChanged();
}

void Backend::setBusy(bool value)
{
    if (m_busy == value)
        return;
    m_busy = value;
    emit busyChanged();
}

void Backend::enqueue(const QString &action, const QString &method, const QVariantList &args)
{
    if (m_busy)
        return;
    setBusy(true);
    clearErrorState();
    m_worker->enqueue(action, method, args);
}

void Backend::onSnapshot(const QVariantMap &snapshot)
{
    QVariantMap data = snapshot;
    const QString errorKey = data.take(QStringLiteral("errorKey")).toString();
    const QString errorDetail = data.value(QStringLiteral("errorDetail")).toString();
    m_data = data;
    emit dataChanged();

    if (!errorKey.isEmpty())
        setErrorKey(errorKey, errorDetail);
    else if (data.value(QStringLiteral("daemonOk")).toBool() && !m_error_sticky)
        clearErrorState();
    updateTrayMenu();
}

void Backend::onWriteFinished(const QString &action, bool ok, const QString &key,
                              const QString &detail)
{
    if (action == QLatin1String("screenBrightness") || action == QLatin1String("outputVolume")) {
        // Host-session actions are not daemon writes; they do not participate
        // in the daemon's busy state and their failure is not sticky, matching
        // the previous in-process behaviour.
        if (!ok)
            setErrorKey(key.isEmpty() ? QStringLiteral("error.call") : key, detail);
        else if (!m_error_sticky)
            clearErrorState();
        emit operationFinished(action, ok, detail);
        return;
    }

    setBusy(false);
    if (action == QLatin1String("poll") || action == QLatin1String("refresh")) {
        if (!ok)
            setErrorKey(key.isEmpty() ? QStringLiteral("error.call") : key, detail);
        return;
    }
    if (ok)
        clearErrorState();
    else
        setErrorKey(key.isEmpty() ? QStringLiteral("error.call") : key, detail, true);
    emit operationFinished(action, ok, detail);
    updateTrayMenu();
}

void Backend::refresh()
{
    m_worker->enqueue(QStringLiteral("poll"), QStringLiteral("Poll"));
}

void Backend::clearError()
{
    clearErrorState();
}

void Backend::setFanMode(const QString &mode)
{
    enqueue(QStringLiteral("fanMode"), QStringLiteral("SetFanMode"), {mode});
}

void Backend::setPerfMode(const QString &mode)
{
    enqueue(QStringLiteral("perfMode"), QStringLiteral("SetPerfMode"), {mode});
}

void Backend::setFanCurve(const QVariantList &cpu, const QVariantList &gpu1)
{
    const QVariantMap base = m_data.value(QStringLiteral("curve")).toMap();
    QJsonObject payload;
    payload.insert(QStringLiteral("cpu"), QJsonArray::fromVariantList(normalizedPoints(cpu)));
    payload.insert(QStringLiteral("gpu1"), QJsonArray::fromVariantList(normalizedPoints(gpu1)));
    payload.insert(QStringLiteral("gpu2"),
                   QJsonArray::fromVariantList(
                       normalizedPoints(base.value(QStringLiteral("gpu2")).toList())));
    const QString json =
        QString::fromUtf8(QJsonDocument(payload).toJson(QJsonDocument::Compact));
    enqueue(QStringLiteral("curve"), QStringLiteral("SetCurve"), {json});
}

void Backend::setKeyboardMode(const QString &mode)
{
    enqueue(QStringLiteral("keyboard"), QStringLiteral("SetKeyboardMode"), {mode});
}

void Backend::setKeyboardBrightness(int level)
{
    enqueue(QStringLiteral("keyboard"), QStringLiteral("SetKeyboardBrightness"),
            {qBound(0, level, 100)});
}

void Backend::setKeyboardZone(const QString &zone, const QVariantList &color)
{
    const std::optional<QList<int>> rgb = rgbFrom(color);
    if (!rgb)
        return;
    enqueue(QStringLiteral("keyboard"), QStringLiteral("SetKeyboardZone"),
            {zone, rgb->at(0), rgb->at(1), rgb->at(2)});
}

void Backend::setScreenBrightness(int percent)
{
    if (m_worker != nullptr)
        m_worker->enqueue(QStringLiteral("screenBrightness"), QString(),
                          {qBound(0, percent, 100)});
}

void Backend::setOutputVolume(int percent)
{
    if (m_worker != nullptr)
        m_worker->enqueue(QStringLiteral("outputVolume"), QString(), {qBound(0, percent, 100)});
}

void Backend::setChargeThresholds(const QString &battery, int start, int end, int enabled)
{
    const int startValue = start < 0 ? 255 : qBound(0, start, 100);
    const int endValue = qBound(1, end, 100);
    if (enabled >= 0) {
        enqueue(QStringLiteral("thresholds"), QStringLiteral("SetChargeWindow"),
                {battery, startValue, endValue, enabled > 0});
    } else {
        enqueue(QStringLiteral("thresholds"), QStringLiteral("SetChargeThresholds"),
                {battery, startValue, endValue});
    }
}

void Backend::notImplemented(const QString &feature)
{
    notify(localized(QStringLiteral("toast.notImplemented"))
               .replace(QStringLiteral("{feature}"), feature));
}

QString Backend::autostartPath() const
{
    QString base = QStandardPaths::writableLocation(QStandardPaths::ConfigLocation);
    if (base.isEmpty())
        base = QDir::homePath() + QStringLiteral("/.config");
    return base + QStringLiteral("/autostart/org.clevo.cc.ui.qt.desktop");
}

QString Backend::autostartCommand() const
{
    return desktopExecArg(QCoreApplication::applicationFilePath()) + QStringLiteral(" --tray");
}

void Backend::refreshAutostartState()
{
    bool enabled = false;
    bool known = true;
    QString execValue;

    const QString path = autostartPath();
    const QFileInfo info(path);
    if (info.exists()) {
        QFile file(path);
        if (!file.open(QIODevice::ReadOnly | QIODevice::Text)) {
            enabled = false;
            known = false;
            setErrorKey(QStringLiteral("error.autostart"), file.errorString(), true);
        } else {
            bool inEntry = false;
            bool hasExec = false;
            bool hidden = false;
            const QStringList lines = QString::fromUtf8(file.readAll()).split(QLatin1Char('\n'));
            for (const QString &raw : lines) {
                const QString line = raw.trimmed();
                if (line.startsWith(QLatin1Char('['))) {
                    inEntry = line == QLatin1String("[Desktop Entry]");
                } else if (inEntry && line.contains(QLatin1Char('='))) {
                    const int equals = line.indexOf(QLatin1Char('='));
                    const QString key = line.left(equals);
                    const QString value = line.mid(equals + 1);
                    if (key == QLatin1String("Hidden")) {
                        hidden = value.trimmed() == QLatin1String("true");
                    } else if (key == QLatin1String("Exec")) {
                        execValue = value.trimmed();
                        hasExec = !execValue.isEmpty();
                    }
                }
            }
            enabled = hasExec && !hidden;
        }
    }

    // Keep login autostart pointing at the current binary after the UI moved
    // from ui-pyside/main.py or the checkout was relocated.
    if (enabled && execValue != autostartCommand()) {
        setAutostart(true);
        return;
    }

    const bool changed = enabled != m_autostart || known != m_autostart_known;
    m_autostart = enabled;
    m_autostart_known = known;
    if (known && m_error_key == QLatin1String("error.autostart"))
        clearErrorState();
    if (changed)
        emit autostartChanged();
}

void Backend::refreshAutostart()
{
    refreshAutostartState();
}

void Backend::setAutostart(bool enabled)
{
    const QString path = autostartPath();
    const QString directory = QFileInfo(path).absolutePath();
    if (!QDir().mkpath(directory)) {
        setErrorKey(QStringLiteral("error.autostart"), directory, true);
        emit autostartChanged();
        return;
    }

    QByteArray text;
    if (enabled) {
        text = (QStringLiteral("[Desktop Entry]\n"
                              "Type=Application\n"
                              "Name=Clevo Control Center (Qt)\n"
                              "Exec=")
                + autostartCommand()
                + QStringLiteral("\n"
                                 "Terminal=false\n"
                                 "StartupNotify=false\n"
                                 "Hidden=false\n"))
                   .toUtf8();
    } else {
        text = QByteArrayLiteral("[Desktop Entry]\n"
                                 "Type=Application\n"
                                 "Name=Clevo Control Center (Qt)\n"
                                 "Hidden=true\n");
    }

    QSaveFile file(path);
    bool ok = file.open(QIODevice::WriteOnly | QIODevice::Text);
    if (ok)
        ok = file.write(text) == text.size();
    if (ok)
        ok = file.commit();
    if (!ok) {
        setErrorKey(QStringLiteral("error.autostart"), file.errorString(), true);
        emit autostartChanged();
        return;
    }

    refreshAutostartState();
    notify(localized(QStringLiteral("notice.saved")));
}

void Backend::attachWindow(QQuickWindow *window)
{
    m_window = window;
    m_window_visible = window->isVisible();
    connect(window, &QWindow::visibleChanged, this, [this, window]() {
        m_window_visible = window->isVisible();
        updateTelemetryState();
    });
    updateWindowTitle();
    updateTelemetryState();
}

void Backend::setActivePage(const QString &page)
{
    m_active_page = page;
    updateTelemetryState();
}

void Backend::updateTelemetryState()
{
    if (m_worker == nullptr)
        return;
    m_worker->setUiState(m_window_visible,
                         m_active_page == QLatin1String("overview"));
}

void Backend::updateWindowTitle()
{
    if (m_window)
        m_window->setTitle(localized(QStringLiteral("app.title")));
}

void Backend::showWindow()
{
    if (m_window == nullptr)
        return;
    m_window->showNormal();
    m_window->raise();
    m_window->requestActivate();
}

void Backend::hideToTray()
{
    if (m_tray_available && m_tray != nullptr) {
        if (m_window)
            m_window->hide();
    } else {
        quitApp();
    }
}

void Backend::quitApp()
{
    m_quitting = true;
    emit quittingChanged();
    if (m_tray)
        m_tray->hide();
    if (QCoreApplication *app = QCoreApplication::instance())
        app->quit();
}

QIcon Backend::appIcon() const
{
    if (auto *app = qobject_cast<QApplication *>(QCoreApplication::instance())) {
        if (QStyle *style = app->style())
            return style->standardIcon(QStyle::SP_ComputerIcon);
    }
    return QIcon();
}

void Backend::refreshAppIcon()
{
    const QIcon icon = appIcon();
    if (auto *app = qobject_cast<QApplication *>(QCoreApplication::instance()))
        app->setWindowIcon(icon);
    if (m_tray)
        m_tray->setIcon(icon);
}

void Backend::enableTray()
{
    if (m_tray != nullptr)
        return;
    const QIcon icon = appIcon();
    refreshAppIcon();
    m_tray_available = QSystemTrayIcon::isSystemTrayAvailable();
    emit trayAvailableChanged();
    if (!m_tray_available)
        return;

    m_tray = new QSystemTrayIcon(icon, this);
    m_tray->setToolTip(QStringLiteral("Clevo Control Center"));
    m_tray_menu = new QMenu();
    m_tray->setContextMenu(m_tray_menu);
    connect(m_tray, &QSystemTrayIcon::activated, this,
            [this](QSystemTrayIcon::ActivationReason reason) {
                onTrayActivated(static_cast<int>(reason));
            });
    updateTrayMenu(true);
    m_tray->show();
}

void Backend::onTrayActivated(int reason)
{
    if (reason == static_cast<int>(QSystemTrayIcon::Trigger)
        || reason == static_cast<int>(QSystemTrayIcon::DoubleClick)) {
        showWindow();
    }
}

void Backend::updateTrayMenu(bool force)
{
    if (m_tray_menu == nullptr)
        return;
    const int current = m_data.value(QStringLiteral("perfMode"), 255).toInt();
    const QPair<int, QString> signature(current, m_language);
    if (!force && signature == m_tray_signature)
        return;
    m_tray_signature = signature;

    m_tray_menu->clear();
    QMenu *perfMenu = m_tray_menu->addMenu(localized(QStringLiteral("tray.perfMode")));
    for (const TrayMode &mode : kTrayModes) {
        const QString mark = mode.value == current ? QStringLiteral("▶ ") : QStringLiteral("・ ");
        QAction *action =
            perfMenu->addAction(mark + localized(QString::fromLatin1(mode.label)));
        const QString modeName = QString::fromLatin1(mode.mode);
        connect(action, &QAction::triggered, this, [this, modeName]() { setPerfMode(modeName); });
    }

    m_tray_menu->addSeparator();
    QAction *show = m_tray_menu->addAction(localized(QStringLiteral("tray.open")));
    connect(show, &QAction::triggered, this, [this]() { showWindow(); });
    QAction *quit = m_tray_menu->addAction(localized(QStringLiteral("tray.quit")));
    connect(quit, &QAction::triggered, this, [this]() { quitApp(); });
}

void Backend::shutdown()
{
    if (m_shutdown)
        return;
    m_shutdown = true;

    if (m_worker != nullptr) {
        m_worker->stop();
        if (!m_worker->wait(2000)) {
            // A PolicyKit prompt can keep the D-Bus call alive longer than the
            // process should wait. Terminating at shutdown is safer than letting
            // Qt destroy a running QThread and abort the process.
            m_worker->terminate();
            m_worker->wait(1000);
        }
        delete m_worker;
        m_worker = nullptr;
    }

    if (m_tray != nullptr) {
        m_tray->hide();
        delete m_tray;
        m_tray = nullptr;
    }
    delete m_tray_menu;
    m_tray_menu = nullptr;
}
