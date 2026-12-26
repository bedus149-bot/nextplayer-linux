"""Stops the desktop from dimming or locking while a video is playing."""
import shutil
import subprocess


class KeepAwake:
    # cat exits when the pipe closes, so the lock is released even if the app dies.
    COMMAND = ["systemd-inhibit", "--what=idle", "--who=Next Player",
               "--why=Playing video", "cat"]

    def __init__(self):
        self._process = None

    def set(self, awake):
        if awake and self._process is None:
            if shutil.which(self.COMMAND[0]):
                self._process = subprocess.Popen(
                    self.COMMAND, stdin=subprocess.PIPE, stdout=subprocess.DEVNULL)
        elif not awake and self._process is not None:
            self._process.stdin.close()
            self._process.wait()
            self._process = None
