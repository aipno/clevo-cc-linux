#pragma once

#include <QMutex>
#include <QThread>
#include <QVariantList>
#include <QVariantMap>
#include <QWaitCondition>

#include <optional>
#include <stdexcept>
#include <utility>

class QDBusInterface;

class WorkerError final : public std::runtime_error
{
public:
    explicit WorkerError(const QString &key, const QString &detail = QString());

    QString key() const { return m_key; }
    QString detail() const { return m_detail; }

private:
    QString m_key;
    QString m_detail;
};

class DaemonWorker final : public QThread
{
    Q_OBJECT

public:
    explicit DaemonWorker(QObject *parent = nullptr);

    void enqueue(const QString &action, const QString &method, const QVariantList &args = {});
    void stop();

signals:
    void snapshotReady(const QVariantMap &data);
    void writeFinished(const QString &action, bool ok, const QString &key,
                       const QString &detail);

protected:
    void run() override;

private:
    struct Command
    {
        QString action;
        QString method;
        QVariantList args;
    };

    bool connectDaemon();
    QVariantList call(const QString &method, const QVariantList &args);
    QVariant property(const QString &name, const QVariant &fallback = QVariant());
    QVariant jsonValue(const QString &method);
    QVariantMap baseSnapshot() const;
    void perform(const Command &command);
    void safePublish();
    void publish();

    mutable QMutex m_mutex;
    QWaitCondition m_wait;
    QList<Command> m_commands;
    bool m_stopping = false;

    QDBusInterface *m_iface = nullptr;
    std::optional<std::pair<qint64, qint64>> m_previousCpu;
    int m_cycle = 0;
    bool m_forcedCurve = true;
    QVariantMap m_lastPower;
    QVariantMap m_lastCapabilities;
    std::optional<QVariantMap> m_lastCurve;
    std::optional<QVariantMap> m_lastFactory;
    QVariantMap m_lastKeyboard;
    QList<int> m_cpuHistory;
    QList<int> m_gpuHistory;
};
