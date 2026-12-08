import argparse
import os
import signal
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent


def main():
    parser = argparse.ArgumentParser(prog="nextplayer", description="Next Player for Linux")
    parser.add_argument("files", nargs="*", help="video files or URLs to play")
    args = parser.parse_args()

    os.environ.setdefault("QT_QUICK_CONTROLS_STYLE", "Basic")
    # The video renderer is Python code; Qt's threaded render loop can deadlock on the GIL.
    os.environ["QSG_RENDER_LOOP"] = "basic"

    from PySide6.QtCore import QTimer, QUrl, Qt
    from PySide6.QtGui import QFontDatabase, QIcon
    from PySide6.QtQml import QQmlApplicationEngine, qmlRegisterType
    from PySide6.QtQuick import QQuickWindow, QSGRendererInterface
    from PySide6.QtWidgets import QApplication, QMenu, QSystemTrayIcon

    from .backend import Backend
    from .engine import URL_PREFIXES, MpvVideo, Player
    from .store import Store

    QQuickWindow.setGraphicsApi(QSGRendererInterface.OpenGL)
    app = QApplication(sys.argv[:1])
    app.setApplicationName("Next Player")
    app.setDesktopFileName("nextplayer")
    app.setQuitOnLastWindowClosed(False)
    icon = QIcon(str(HERE / "assets" / "nextplayer.png"))
    app.setWindowIcon(icon)

    store = Store()
    player = Player(store)
    backend = Backend(store)
    MpvVideo.player = player
    qmlRegisterType(MpvVideo, "NextPlayer", 1, 0, "MpvVideo")

    engine = QQmlApplicationEngine()
    context = engine.rootContext()
    context.setContextProperty("backend", backend)
    context.setContextProperty("player", player)
    context.setContextProperty("assets", QUrl.fromLocalFile(str(HERE / "assets")).toString())
    context.setContextProperty("hasTray", QSystemTrayIcon.isSystemTrayAvailable())
    context.setContextProperty("systemDark",
                               app.styleHints().colorScheme() == Qt.ColorScheme.Dark)
    app.styleHints().colorSchemeChanged.connect(
        lambda s: context.setContextProperty("systemDark", s == Qt.ColorScheme.Dark))
    engine.load(QUrl.fromLocalFile(str(HERE / "qml" / "Main.qml")))
    if not engine.rootObjects():
        sys.exit(1)
    window = engine.rootObjects()[0]

    # Tray icon, shown while playing in the background.
    tray = QSystemTrayIcon(icon)
    menu = QMenu()
    menu.addAction("Show Next Player", lambda: window.restore())
    menu.addAction("Play/Pause", player.togglePause)
    menu.addAction("Quit", window.quitApp)
    tray.setContextMenu(menu)
    tray.activated.connect(
        lambda reason: window.restore() if reason == QSystemTrayIcon.Trigger else None)
    window.inBackgroundChanged.connect(
        lambda: tray.setVisible(bool(window.property("inBackground"))))

    def shutdown():
        player.save()
        sys.stdout.flush()
        # libmpv's GL context dies with Qt's; skipping teardown avoids exit crashes.
        os._exit(0)

    app.aboutToQuit.connect(shutdown)
    signal.signal(signal.SIGINT, lambda *_: app.quit())
    signal.signal(signal.SIGTERM, lambda *_: app.quit())
    ticker = QTimer(interval=5000)
    ticker.timeout.connect(player.save)
    ticker.start()

    backend.rescan()
    if args.files:
        items = [f if f.startswith(URL_PREFIXES) else os.path.abspath(
            QUrl(f).toLocalFile() if f.startswith("file:") else f) for f in args.files]
        QTimer.singleShot(0, lambda: player.open(items, 0))
    app.exec()
