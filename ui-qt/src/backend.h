#pragma once

#include <QObject>
#include <QIcon>
#include <QPair>
#include <QSettings>
#include <QString>
#include <QVariantList>
#include <QVariantMap>

class DaemonWorker;
class QMenu;
class QQuickWindow;
class QSystemTrayIcon;

class Backend final : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QVariantMap data READ data NOTIFY dataChanged)
    Q_PROPERTY(QString language READ language WRITE setLanguage NOTIFY languageChanged)
    Q_PROPERTY(QVariantMap strings READ strings NOTIFY languageChanged)
    Q_PROPERTY(QString error READ error NOTIFY errorChanged)
    Q_PROPERTY(bool busy READ busy NOTIFY busyChanged)
    Q_PROPERTY(bool startHidden READ startHidden CONSTANT)
    Q_PROPERTY(bool quitting READ quitting NOTIFY quittingChanged)
    Q_PROPERTY(bool trayAvailable READ trayAvailable NOTIFY trayAvailableChanged)
    Q_PROPERTY(bool autostart READ autostart NOTIFY autostartChanged)
    Q_PROPERTY(bool autostartKnown READ autostartKnown NOTIFY autostartChanged)

public:
    explicit Backend(bool startHidden = false, QObject *parent = nullptr);
    ~Backend() override;

    QVariantMap data() const { return m_data; }
    QString language() const { return m_language; }
    void setLanguage(const QString &language);
    QVariantMap strings() const;
    QString error() const;
    bool busy() const { return m_busy; }
    bool startHidden() const { return m_start_hidden; }
    bool quitting() const { return m_quitting; }
    bool trayAvailable() const { return m_tray_available; }
    bool autostart() const { return m_autostart; }
    bool autostartKnown() const { return m_autostart_known; }

    void attachWindow(QQuickWindow *window);
    void enableTray();
    void shutdown();

public slots:
    void refresh();
    void clearError();
    void setFanMode(const QString &mode);
    void setPerfMode(const QString &mode);
    void setFanCurve(const QVariantList &cpu, const QVariantList &gpu1);
    void setKeyboardMode(const QString &mode);
    void setKeyboardBrightness(int level);
    void setKeyboardZone(const QString &zone, const QVariantList &color);
    void setScreenBrightness(int percent);
    void setOutputVolume(int percent);
    void setChargeThresholds(const QString &battery, int start, int end, int enabled);
    void notImplemented(const QString &feature);
    void refreshAutostart();
    void setAutostart(bool enabled);
    void setActivePage(const QString &page);
    void hideToTray();
    void showWindow();
    void quitApp();

signals:
    void dataChanged();
    void languageChanged();
    void errorChanged();
    void busyChanged();
    void autostartChanged();
    void trayAvailableChanged();
    void quittingChanged();
    void notified(const QString &message);
    void operationFinished(const QString &action, bool ok, const QString &detail);

private:
    QVariantMap initialData() const;
    QString initialLanguage() const;
    QString localized(const QString &key) const;
    void notify(const QString &message);

    void setErrorKey(const QString &key, const QString &detail = QString(), bool sticky = false);
    void clearErrorState();
    void setBusy(bool value);
    void enqueue(const QString &action, const QString &method, const QVariantList &args = {});

    void onSnapshot(const QVariantMap &snapshot);
    void onWriteFinished(const QString &action, bool ok, const QString &key,
                         const QString &detail);

    void refreshAutostartState();
    QString autostartPath() const;
    QString autostartCommand() const;

    void updateTrayMenu(bool force = false);
    void onTrayActivated(int reason);
    void updateWindowTitle();
    void updateTelemetryState();
    QIcon appIcon() const;
    void refreshAppIcon();

    QSettings m_settings;
    QString m_language;
    bool m_start_hidden = false;
    bool m_quitting = false;
    bool m_busy = false;
    QString m_error_key;
    QString m_error_detail;
    bool m_error_sticky = false;
    QVariantMap m_data;
    DaemonWorker *m_worker = nullptr;

    QQuickWindow *m_window = nullptr;
    QString m_active_page = QStringLiteral("overview");
    bool m_window_visible = true;
    QSystemTrayIcon *m_tray = nullptr;
    QMenu *m_tray_menu = nullptr;
    bool m_tray_available = false;
    QPair<int, QString> m_tray_signature{-1, QString()};

    bool m_autostart = false;
    bool m_autostart_known = false;
    bool m_shutdown = false;
};
