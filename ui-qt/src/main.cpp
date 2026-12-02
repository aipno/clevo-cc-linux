#include "backend.h"
#include "i18n.h"

#include <QApplication>
#include <QCoreApplication>
#include <QImage>
#include <QJsonDocument>
#include <QLocalServer>
#include <QLocalSocket>
#include <QMap>
#include <QQuickStyle>
#include <QQuickWindow>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQmlEngine>
#include <QTextStream>
#include <QTimer>
#include <QUrl>

namespace {

const QString kServerName = QStringLiteral("clevo-cc-ui-qt");

struct Options
{
    bool smokeTest = false;
    bool smokeUi = false;
    bool smokeI18n = false;
    bool tray = false;
    QString screenshot;
    QString page;
};

Options parseOptions(int argc, char *argv[])
{
    Options options;
    for (int index = 1; index < argc; ++index) {
        const QString argument = QString::fromLocal8Bit(argv[index]);
        if (argument == QLatin1String("--smoke-test"))
            options.smokeTest = true;
        else if (argument == QLatin1String("--smoke-ui"))
            options.smokeUi = true;
        else if (argument == QLatin1String("--smoke-i18n"))
            options.smokeI18n = true;
        else if (argument == QLatin1String("--tray"))
            options.tray = true;
        else if (argument == QLatin1String("--screenshot") && index + 1 < argc)
            options.screenshot = QString::fromLocal8Bit(argv[++index]);
        else if (argument == QLatin1String("--page") && index + 1 < argc)
            options.page = QString::fromLocal8Bit(argv[++index]);
    }
    return options;
}

int runSmokeTest(int argc, char *argv[])
{
    QCoreApplication app(argc, argv);
    // The smoke test has no window; treat it as visible so the overview
    // telemetry (CPU/GPU/memory) is exercised rather than cached as empty.
    Backend backend(false);
    int result = 1;

    QTimer::singleShot(2200, &app, [&app, &backend, &result]() {
        const QVariantMap data = backend.data();
        QVariantMap summary;
        const QStringList excluded{
            QStringLiteral("curve"),     QStringLiteral("factoryCurve"),
            QStringLiteral("keyboard"),  QStringLiteral("power"),
            QStringLiteral("usage"),     QStringLiteral("capabilities"),
            QStringLiteral("cpuHistory"), QStringLiteral("gpuHistory"),
        };
        for (auto it = data.constBegin(); it != data.constEnd(); ++it) {
            if (!excluded.contains(it.key()))
                summary.insert(it.key(), it.value());
        }
        const QVariantMap keyboard = data.value(QStringLiteral("keyboard")).toMap();
        summary.insert(QStringLiteral("keyboardAvailable"),
                       keyboard.value(QStringLiteral("available")));
        summary.insert(QStringLiteral("keyboardBackend"),
                       keyboard.value(QStringLiteral("backend")));
        summary.insert(QStringLiteral("batteryCount"),
                       data.value(QStringLiteral("power")).toMap()
                           .value(QStringLiteral("batteries")).toList().size());
        summary.insert(QStringLiteral("curvePoints"),
                       data.value(QStringLiteral("curve")).toMap()
                           .value(QStringLiteral("cpu")).toList().size());
        summary.insert(QStringLiteral("usage"), data.value(QStringLiteral("usage")));

        QTextStream out(stdout);
        out << QJsonDocument::fromVariant(summary).toJson(QJsonDocument::Indented);
        out << "language: " << backend.language() << '\n';
        out << "strings: " << backend.strings().size() << " keys\n";
        out << "error: " << backend.error() << '\n';

        result = data.value(QStringLiteral("daemonOk")).toBool() ? 0 : 1;
        backend.shutdown();
        app.quit();
    });

    app.exec();
    return result;
}

int runSmokeI18n(Backend &backend, QQmlApplicationEngine &engine)
{
    if (engine.rootObjects().isEmpty())
        return 1;
    QObject *root = engine.rootObjects().first();
    const QString original = backend.language();

    const QMap<QString, QString> expected{
        {QStringLiteral("en"), i18n::text(QStringLiteral("en"), QStringLiteral("app.title"))},
        {QStringLiteral("zh"), i18n::text(QStringLiteral("zh"), QStringLiteral("app.title"))},
    };
    QStringList failures;
    for (auto it = expected.constBegin(); it != expected.constEnd(); ++it) {
        backend.setLanguage(it.key());
        QCoreApplication::processEvents();
        if (root->property("title").toString() != it.value()) {
            failures.append(QStringLiteral("%1: title=%2, expected %3")
                                .arg(it.key(), root->property("title").toString(), it.value()));
        }
    }
    backend.setLanguage(original);
    QCoreApplication::processEvents();

    QTextStream errorStream(stderr);
    for (const QString &failure : failures)
        errorStream << failure << '\n';
    QTextStream out(stdout);
    out << "i18n: " << (failures.isEmpty() ? "ok" : "FAILED") << " (current=" << original
        << ")\n";
    return failures.isEmpty() ? 0 : 1;
}

bool raiseExistingInstance(bool show)
{
    QLocalSocket socket;
    socket.connectToServer(kServerName);
    if (!socket.waitForConnected(300))
        return false;
    if (show) {
        socket.write("show");
        socket.waitForBytesWritten(150);
    }
    socket.disconnectFromServer();
    return true;
}

QLocalServer *createSingleInstanceServer(Backend *backend)
{
    auto *server = new QLocalServer();
    QLocalServer::removeServer(kServerName);
    if (!server->listen(kServerName)) {
        QTextStream(stderr) << "warning: could not listen on " << kServerName << ": "
                            << server->errorString() << '\n';
        return server;
    }

    QObject::connect(server, &QLocalServer::newConnection, server, [server, backend]() {
        while (QLocalSocket *socket = server->nextPendingConnection()) {
            QByteArray request;
            if (socket->waitForReadyRead(100))
                request = socket->readAll();
            if (request.contains("show"))
                backend->showWindow();
            socket->disconnectFromServer();
            socket->deleteLater();
        }
    });
    return server;
}

} // namespace

int main(int argc, char *argv[])
{
    const Options options = parseOptions(argc, argv);
    if (options.smokeTest)
        return runSmokeTest(argc, argv);

    // Fusion follows the system palette, so the app keeps the desktop look
    // instead of shipping its own theme.
    QQuickStyle::setStyle(QStringLiteral("Fusion"));

    QApplication app(argc, argv);
    app.setApplicationName(QStringLiteral("Clevo Control Center (Qt)"));
    app.setOrganizationName(QStringLiteral("clevo-cc"));
    app.setDesktopFileName(QStringLiteral("org.clevo.cc.ui.qt"));
    app.setQuitOnLastWindowClosed(false);

    if (!options.smokeUi && options.screenshot.isEmpty() && !options.smokeI18n) {
        if (raiseExistingInstance(!options.tray))
            return 0;
    }

    Backend backend(options.tray);
    QQmlApplicationEngine engine;
    QObject::connect(&engine, &QQmlEngine::warnings, [](const QList<QQmlError> &warnings) {
        QTextStream errorStream(stderr);
        for (const QQmlError &warning : warnings)
            errorStream << "QML: " << warning.toString() << '\n';
    });
    engine.rootContext()->setContextProperty(QStringLiteral("backend"), &backend);
    engine.load(QUrl(QStringLiteral("qrc:/Main.qml")));
    if (engine.rootObjects().isEmpty()) {
        QTextStream(stderr) << "QML failed to load\n";
        backend.shutdown();
        return 1;
    }

    auto *root = qobject_cast<QQuickWindow *>(engine.rootObjects().first());
    if (root == nullptr) {
        QTextStream(stderr) << "QML root object is not a window\n";
        backend.shutdown();
        return 1;
    }
    backend.attachWindow(root);
    if (!backend.startHidden())
        root->requestActivate();

    const QStringList pages{QStringLiteral("overview"), QStringLiteral("fans"),
                            QStringLiteral("rgb"), QStringLiteral("power")};
    if (pages.contains(options.page))
        root->setProperty("currentPage", options.page);

    if (options.smokeI18n) {
        const int code = runSmokeI18n(backend, engine);
        backend.shutdown();
        return code;
    }

    backend.enableTray();
    if (options.tray) {
        if (backend.trayAvailable())
            backend.hideToTray();
        else
            backend.showWindow();
    }

    QLocalServer *singleInstance = nullptr;
    if (!options.smokeUi && options.screenshot.isEmpty())
        singleInstance = createSingleInstanceServer(&backend);

    QObject::connect(&app, &QCoreApplication::aboutToQuit, &backend, &Backend::shutdown);

    if (!options.screenshot.isEmpty()) {
        QTimer::singleShot(2500, &app, [root, path = options.screenshot, &app]() {
            const QImage image = root->grabWindow();
            if (image.isNull() || !image.save(path)) {
                QTextStream(stderr) << "could not save screenshot to " << path << '\n';
            }
            QTimer::singleShot(800, &app, [&app]() { app.quit(); });
        });
    } else if (options.smokeUi) {
        QTimer::singleShot(1800, &app, [&app]() { app.quit(); });
    }

    const int code = app.exec();
    delete singleInstance;
    return code;
}
