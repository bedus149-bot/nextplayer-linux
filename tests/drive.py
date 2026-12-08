"""Runs the real app on a (virtual) display and drives it. Usage: drive.py SHOTDIR"""
import os, subprocess, sys, traceback
sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))
from PySide6.QtCore import QTimer, qInstallMessageHandler
from PySide6.QtWidgets import QApplication

import faulthandler; faulthandler.dump_traceback_later(150, exit=True)
shots = sys.argv[1]; sys.argv = sys.argv[:1]
qInstallMessageHandler(lambda t, c, m: print("QT:", m, flush=True))
real_exec = QApplication.exec
import mpv
_MPV = mpv.MPV
class _Quiet(_MPV):  # no sound card here; show mpv warnings
    def __init__(self, **kw): super().__init__(ao="null", log_handler=lambda *a: print("MPV", *a, end=""), loglevel=os.environ.get("MPVLOG","warn"), **kw)
mpv.MPV = _Quiet
steps = []

def run(app):
    win = [w for w in app.topLevelWindows() if w.objectName() == "" and w.title().endswith("Next Player")][0]
    from PySide6.QtQml import QQmlExpression, qmlContext
    def js(code):
        e = QQmlExpression(qmlContext(win), win, code); r = e.evaluate()
        if e.hasError(): print("JSERR", code, e.error().toString())
        return r[0] if isinstance(r, tuple) else r
    def shot(name): win.grabWindow().save(f"{shots}/{name}.png"); print("shot", name, flush=True)
    script = iter(open(os.environ["SCRIPT"]).read().strip().split("\n"))
    def step():
        line = next(script, None)
        if line is None: app.quit(); return
        wait, _, code = line.partition(" ")
        try:
            if code.startswith("shot "): shot(code[5:])
            elif code.startswith("x "): subprocess.run(["xdotool"] + code[2:].split(), check=True)
            elif code.startswith("? "): print(code[2:], "=>", js(code[2:]), flush=True)
            else: js(code)
        except Exception: traceback.print_exc()
        QTimer.singleShot(int(wait), step)
    QTimer.singleShot(2500, step)

def fake_exec(*_):
    run(QApplication.instance()); return real_exec()
QApplication.exec = fake_exec
from nextplayer.app import main
main()
