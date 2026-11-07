#!/usr/bin/env python3
"""PySide6 + QML control center for the local org.clevo.CC daemon.

Pages: overview, fans (mode + draggable curve), RGB, power/battery, settings,
plus tray, autostart and a native window frame.

The UI never touches the EC directly. Reads and writes go through the daemon,
so PolicyKit and persistence still apply.
"""

from __future__ import annotations

import json
import os
import sys
from pathlib import Path

from PySide6.QtCore import QCoreApplication, QTimer, QUrl
from PySide6.QtNetwork import QLocalServer, QLocalSocket
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuickControls2 import QQuickStyle
from PySide6.QtWidgets import QApplication

from backend import Backend

BASE_DIR = Path(__file__).resolve().parent
SERVER_NAME = "clevo-cc-ui-qt"


def smoke_test() -> int:
    app = QCoreApplication(sys.argv)
    backend = Backend(start_hidden=True)
    result = {"code": 1}

    def finish() -> None:
        data = backend.data
        summary = {
            key: value
            for key, value in data.items()
            if key not in ("curve", "factoryCurve", "keyboard", "power", "usage", "capabilities", "cpuHistory", "gpuHistory")
        }
        keyboard = data.get("keyboard") or {}
        power = data.get("power") or {}
        summary["keyboardAvailable"] = keyboard.get("available")
        summary["keyboardBackend"] = keyboard.get("backend")
        summary["batteryCount"] = len(power.get("batteries") or [])
        summary["curvePoints"] = len((data.get("curve") or {}).get("cpu") or [])
        summary["usage"] = data.get("usage")
        print(json.dumps(summary, indent=2, ensure_ascii=False))
        print("language:", backend.language)
        print("strings:", len(backend.strings), "keys")
        print("error:", backend.error)
        result["code"] = 0 if data.get("daemonOk") else 1
        backend.shutdown()
        app.quit()

    QTimer.singleShot(2200, finish)
    app.exec()
    return int(result["code"])


def smoke_i18n(backend: Backend, engine: QQmlApplicationEngine) -> int:
    root = engine.rootObjects()[0]
    original = backend.language
    # Read the catalogue directly so the test does not depend on start language.
    from backend import STRINGS

    expected = {"zh": STRINGS["zh"]["app.title"], "en": STRINGS["en"]["app.title"]}
    failures = []
    for language, title in expected.items():
        backend.language = language
        QCoreApplication.processEvents()
        if root.property("title") != title:
            failures.append(f"{language}: title={root.property('title')!r}, expected {title!r}")
    backend.language = original
    for failure in failures:
        print(failure, file=sys.stderr)
    print(f"i18n: {'ok' if not failures else 'FAILED'} (current={original})")
    return 1 if failures else 0


def raise_existing_instance(show: bool = True) -> bool:
    socket = QLocalSocket()
    socket.connectToServer(SERVER_NAME)
    if not socket.waitForConnected(300):
        return False
    if show:
        socket.write(b"show")
        socket.waitForBytesWritten(150)
    socket.disconnectFromServer()
    return True


def create_single_instance_server(backend: Backend) -> QLocalServer:
    server = QLocalServer()
    QLocalServer.removeServer(SERVER_NAME)
    if not server.listen(SERVER_NAME):
        print(f"warning: could not listen on {SERVER_NAME}: {server.errorString()}", file=sys.stderr)
        return server

    def on_new_connection() -> None:
        socket = server.nextPendingConnection()
        if socket is not None:
            if socket.waitForReadyRead(100):
                request = bytes(socket.readAll())
            else:
                request = b""
            if b"show" in request:
                backend.showWindow()
            socket.disconnectFromServer()

    server.newConnection.connect(on_new_connection)
    return server


def main() -> int:
    if "--smoke-test" in sys.argv:
        return smoke_test()

    # Fusion follows the system palette, so the app keeps the desktop look
    # instead of shipping its own theme.
    QQuickStyle.setStyle("Fusion")

    app = QApplication(sys.argv)
    app.setApplicationName("Clevo Control Center (Qt)")
    app.setOrganizationName("clevo-cc")
    app.setDesktopFileName("org.clevo.cc.ui.qt")
    app.setQuitOnLastWindowClosed(False)

    if "--smoke-ui" not in sys.argv and "--screenshot" not in sys.argv and "--smoke-i18n" not in sys.argv:
        if raise_existing_instance(show="--tray" not in sys.argv):
            return 0

    backend = Backend(start_hidden="--tray" in sys.argv)
    engine = QQmlApplicationEngine()
    engine.warnings.connect(lambda warnings: [print("QML:", warning.toString(), file=sys.stderr) for warning in warnings])
    engine.objectCreationFailed.connect(lambda: print("QML: object creation failed", file=sys.stderr))
    engine.rootContext().setContextProperty("backend", backend)
    engine.load(QUrl.fromLocalFile(os.fspath(BASE_DIR / "Main.qml")))
    if not engine.rootObjects():
        print("QML failed to load", file=sys.stderr)
        backend.shutdown()
        return 1

    root = engine.rootObjects()[0]
    backend.attachWindow(root)
    if not backend.startHidden:
        root.requestActivate()

    if "--page" in sys.argv:
        index = sys.argv.index("--page")
        if index + 1 < len(sys.argv):
            page_name = sys.argv[index + 1]
            if page_name in ("overview", "fans", "rgb", "power"):
                root.setProperty("currentPage", page_name)

    if "--smoke-i18n" in sys.argv:
        code = smoke_i18n(backend, engine)
        backend.shutdown()
        return code

    backend.enableTray()
    if "--tray" in sys.argv:
        if backend.trayAvailable:
            backend.hideToTray()
        else:
            backend.showWindow()

    # The server object must stay referenced for the lifetime of the event loop.
    single_instance = None
    if "--smoke-ui" not in sys.argv and "--screenshot" not in sys.argv:
        single_instance = create_single_instance_server(backend)

    app.aboutToQuit.connect(backend.shutdown)

    screenshot_path = None
    if "--screenshot" in sys.argv:
        index = sys.argv.index("--screenshot")
        if index + 1 < len(sys.argv):
            screenshot_path = sys.argv[index + 1]

    if screenshot_path:
        def capture() -> None:
            roots = engine.rootObjects()
            if roots:
                image = roots[0].grabWindow()
                if image.isNull() or not image.save(screenshot_path):
                    print(f"could not save screenshot to {screenshot_path}", file=sys.stderr)
            QTimer.singleShot(800, app.quit)

        QTimer.singleShot(2500, capture)
    elif "--smoke-ui" in sys.argv:
        QTimer.singleShot(1800, app.quit)

    return app.exec()


if __name__ == "__main__":
    raise SystemExit(main())
