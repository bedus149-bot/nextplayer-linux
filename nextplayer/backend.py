"""Everything the QML interface calls that is not playback."""
import json
import os
import subprocess
import threading
import time
import urllib.request
from pathlib import Path

from PySide6.QtCore import Property, QFile, QObject, QUrl, Signal, Slot
from PySide6.QtGui import QDesktopServices, QGuiApplication

from . import library, store as storage
from .engine import URL_PREFIXES, title_of

MAX_M3U_BYTES = 8 * 1024 * 1024


def _path(value):
    url = QUrl(str(value))
    return url.toLocalFile() if url.isLocalFile() else str(value)


class Backend(QObject):
    prefsChanged = Signal()
    libraryChanged = Signal()
    playlistsChanged = Signal()
    thumbReady = Signal(str, str)
    message = Signal(str)
    _m3uLoaded = Signal(str, str, str, str)

    def __init__(self, store, parent=None):
        super().__init__(parent)
        self.store = store
        self.library = library.Library(self.libraryChanged.emit, self._thumb_done)
        self._m3uLoaded.connect(self._apply_m3u)

    def _thumb_done(self, path, file):
        self.thumbReady.emit(path, QUrl.fromLocalFile(file).toString())

    @Property("QVariantMap", notify=prefsChanged)
    def prefs(self):
        return dict(self.store.prefs)

    @Slot(str, "QVariant")
    def setPref(self, key, value):
        if hasattr(value, "toVariant"):
            value = value.toVariant()
        default = storage.DEFAULTS.get(key)
        if isinstance(default, int) and not isinstance(default, bool) and isinstance(value, float):
            value = round(value)
        self.store.set_pref(key, value)
        self.prefsChanged.emit()
        if key in ("libraryFolders", "excludeFolders"):
            self.rescan()

    @Slot()
    def resetPrefs(self):
        self.store.reset_prefs()
        self.prefsChanged.emit()
        self.rescan()

    @Slot()
    def rescan(self):
        self.library.scan(self.folders(), self.store.prefs["excludeFolders"])

    @Slot(result="QVariantList")
    def folders(self):
        return self.store.prefs["libraryFolders"] or library.default_folders()

    @Slot(str)
    def addLibraryFolder(self, url):
        folder = os.path.normpath(_path(url))
        if folder not in self.folders():
            self.setPref("libraryFolders", self.folders() + [folder])

    @Slot(str)
    def removeLibraryFolder(self, folder):
        self.setPref("libraryFolders", [f for f in self.folders() if f != folder])

    @Slot(str)
    def excludeFolder(self, url):
        folder = os.path.normpath(_path(url))
        if folder not in self.store.prefs["excludeFolders"]:
            self.setPref("excludeFolders", self.store.prefs["excludeFolders"] + [folder])

    @Slot(str)
    def includeFolder(self, folder):
        self.setPref("excludeFolders",
                     [f for f in self.store.prefs["excludeFolders"] if f != folder])

    @Property(bool, notify=libraryChanged)
    def scanning(self):
        return self.library.scanning

    # ---- browsing ----
    def _video_item(self, video):
        state = self.store.media(video["path"])
        duration = video["duration"] or state.get("duration", 0)
        age = time.time() - video["modified"]
        return {**video, "kind": "video", "duration": duration,
                "progress": state.get("position", 0) / duration if duration else 0,
                "isNew": not state.get("playedAt")
                and age < self.store.prefs["newVideoThresholdDays"] * 86400,
                "isLast": video["path"] == self.store.last_played()}

    def _folder_item(self, path, videos):
        return {"kind": "folder", "path": path, "name": os.path.basename(path) or path,
                "count": len(videos), "duration": sum(v["duration"] for v in videos),
                "size": sum(v["size"] for v in videos),
                "modified": max((v["modified"] for v in videos), default=0),
                "isLast": any(v["path"] == self.store.last_played() for v in videos)}

    def _sorted(self, items):
        return library.sort_items(items, self.store.prefs["sortBy"], self.store.prefs["sortOrder"])

    @Slot(str, result="QVariantList")
    def browse(self, folder):
        videos = list(self.library.videos.values())
        mode = self.store.prefs["mediaViewMode"]
        if folder:
            inside = [v for v in videos if v["folder"] == folder]
        elif mode == "VIDEOS":
            inside = videos
        else:
            inside = []
        folders = []
        if mode == "TREE":
            roots = [os.path.normpath(r) for r in self.folders()]
            if not folder:
                children = [r for r in roots
                            if any(v["path"].startswith(os.path.join(r, "")) for v in videos)]
            else:
                prefix = os.path.join(folder, "")
                children = {os.path.join(folder, v["folder"][len(prefix):].split(os.sep)[0])
                            for v in videos if v["folder"].startswith(prefix)}
            for child in children:
                prefix = os.path.join(child, "")
                folders.append(self._folder_item(
                    child, [v for v in videos
                            if v["folder"] == child or v["folder"].startswith(prefix)]))
        elif mode == "FOLDERS" and not folder:
            groups = {}
            for video in videos:
                groups.setdefault(video["folder"], []).append(video)
            folders = [self._folder_item(path, group) for path, group in groups.items()]
        return self._sorted(folders) + self._sorted([self._video_item(v) for v in inside])

    @Slot(str, result="QVariantList")
    def search(self, query):
        words = query.lower().split()
        if not words:
            return []
        videos = list(self.library.videos.values())
        groups = {}
        for video in videos:
            groups.setdefault(video["folder"], []).append(video)
        folders = [self._folder_item(p, g) for p, g in groups.items()
                   if all(w in os.path.basename(p).lower() for w in words)]
        found = [self._video_item(v) for v in videos
                 if all(w in v["file"].lower() for w in words)]
        return self._sorted(folders) + self._sorted(found)

    @Slot(result="QVariantList")
    def history(self):
        played = sorted(((s["playedAt"], p) for p, s in self.store.state.items()
                         if s.get("playedAt")), reverse=True)[:100]
        return [self._item_for(path) for _t, path in played
                if path.startswith(URL_PREFIXES) or os.path.exists(path)]

    @Slot()
    def clearHistory(self):
        self.store.clear_history()
        self.libraryChanged.emit()

    def _item_for(self, path, title=""):
        video = self.library.videos.get(path)
        if not video:
            exists = os.path.isfile(path)
            stat = os.stat(path) if exists else None
            video = {"path": path, "file": title_of(path),
                     "name": os.path.splitext(title_of(path))[0],
                     "folder": os.path.dirname(path), "size": stat.st_size if stat else 0,
                     "modified": stat.st_mtime if stat else 0, "duration": 0,
                     "width": 0, "height": 0}
        item = self._video_item(video)
        item["isNew"] = False
        if title:
            item["name"] = item["file"] = title
        return item

    @Slot(str, result="QVariantList")
    def videosUnder(self, folder):
        prefix = os.path.join(folder, "")
        videos = [self._video_item(v) for v in self.library.videos.values()
                  if v["folder"] == folder or v["path"].startswith(prefix)]
        return [v["path"] for v in self._sorted(videos)]

    @Slot(result=str)
    def lastPlayed(self):
        path = self.store.last_played()
        return path if path.startswith(URL_PREFIXES) or os.path.exists(path) else ""

    @Slot(str, result=str)
    def thumbnail(self, path):
        if path.startswith(URL_PREFIXES):
            return ""
        file = self.library.thumbnail(path, self.store.prefs["thumbnailFramePosition"])
        return QUrl.fromLocalFile(file).toString() if file else ""

    @Slot()
    def clearThumbnails(self):
        self.library.clear_thumbnails()
        self.libraryChanged.emit()

    @Slot(str)
    def addSearch(self, query):
        self.store.add_search(query)

    @Slot(str)
    def removeSearch(self, query):
        self.store.remove_search(query)

    @Slot(result="QVariantList")
    def searches(self):
        return self.store.searches

    # ---- file actions ----
    @Slot("QVariantList")
    def trash(self, paths):
        # Qt cannot create the home trash if the data directory itself is missing.
        Path(os.environ.get("XDG_DATA_HOME") or Path.home() / ".local" / "share").mkdir(
            parents=True, exist_ok=True)
        failed = 0
        for path in paths:
            ok = QFile.moveToTrash(path)
            ok = ok[0] if isinstance(ok, tuple) else ok
            failed += not ok
        if failed:
            self.message.emit(f"Could not move {failed} item(s) to trash")
        self.rescan()

    @Slot(str, str, result=str)
    def rename(self, path, name):
        """Renames the file, keeping its extension. Returns the new path or ''."""
        name = name.strip()
        if not name or "/" in name or name.startswith("."):
            self.message.emit("Could not rename this video")
            return ""
        target = os.path.join(os.path.dirname(path), name + os.path.splitext(path)[1])
        try:
            if os.path.exists(target):
                raise OSError("exists")
            os.rename(path, target)
        except OSError:
            self.message.emit("Could not rename this video")
            return ""
        self.store.move_media(path, target)
        self.playlistsChanged.emit()
        self.rescan()
        return target

    @Slot(str)
    def reveal(self, path):
        folder = path if os.path.isdir(path) else os.path.dirname(path)
        QDesktopServices.openUrl(QUrl.fromLocalFile(folder))

    @Slot(str)
    def copy(self, text):
        QGuiApplication.clipboard().setText(text)

    @Slot(str, result=str)
    def localPath(self, url):
        return _path(url)

    # ---- playlists ----
    @Slot(result="QVariantList")
    def playlists(self):
        return [{"id": p["id"], "name": p["name"], "count": len(p["items"]),
                 "source": p.get("source", "")} for p in self.store.playlists]

    @Slot(str, result="QVariantList")
    def playlistItems(self, pid):
        playlist = self.store.playlist(pid)
        if not playlist:
            return []
        return [self._item_for(i, playlist.get("titles", {}).get(i, ""))
                for i in playlist["items"]]

    @Slot(str, "QVariantList", result=str)
    def createPlaylist(self, name, items):
        if not name.strip():
            self.message.emit("Enter a playlist name.")
            return ""
        pid = self.store.create_playlist(name.strip(), items)
        self.playlistsChanged.emit()
        return pid

    @Slot(str, "QVariantList")
    def addToPlaylist(self, pid, items):
        playlist = self.store.playlist(pid)
        if not playlist:
            return
        new = [i for i in items if i not in playlist["items"]]
        if not new:
            self.message.emit("The selected videos are already in this playlist.")
            return
        playlist["items"] += new
        self.store.save_playlists()
        self.playlistsChanged.emit()
        self.message.emit(f"Added to {playlist['name']}")

    @Slot(str, str)
    def renamePlaylist(self, pid, name):
        playlist = self.store.playlist(pid)
        if playlist and name.strip():
            playlist["name"] = name.strip()
            self.store.save_playlists()
            self.playlistsChanged.emit()

    @Slot(str)
    def deletePlaylist(self, pid):
        self.store.playlists = [p for p in self.store.playlists if p["id"] != pid]
        self.store.save_playlists()
        self.playlistsChanged.emit()

    @Slot(str, int)
    def removeFromPlaylist(self, pid, index):
        playlist = self.store.playlist(pid)
        if playlist and 0 <= index < len(playlist["items"]):
            del playlist["items"][index]
            self.store.save_playlists()
            self.playlistsChanged.emit()

    @Slot(str, int, int)
    def movePlaylistItem(self, pid, source, target):
        playlist = self.store.playlist(pid)
        if playlist and 0 <= source < len(playlist["items"]) and 0 <= target < len(playlist["items"]):
            playlist["items"].insert(target, playlist["items"].pop(source))
            self.store.save_playlists()
            self.playlistsChanged.emit()

    @Slot(str, str)
    def importM3u(self, source, pid=""):
        source = source.strip()
        if not source.startswith(("http://", "https://")):
            source = _path(source)
            if not os.path.isfile(source):
                self.message.emit("Enter a valid HTTP or HTTPS URL.")
                return
        threading.Thread(target=self._fetch_m3u, args=(source, pid), daemon=True).start()

    def _fetch_m3u(self, source, pid):
        try:
            if source.startswith(("http://", "https://")):
                with urllib.request.urlopen(source, timeout=20) as response:
                    data, base = response.read(MAX_M3U_BYTES + 1), response.geturl()
            else:
                with open(source, "rb") as file:
                    data, base = file.read(MAX_M3U_BYTES + 1), source
            if len(data) > MAX_M3U_BYTES:
                raise ValueError("too large")
            self._m3uLoaded.emit(source, data.decode("utf-8", "replace"), base, pid)
        except (OSError, ValueError):
            self._m3uLoaded.emit(source, "", "", pid)

    def _apply_m3u(self, source, text, base, pid):
        items, titles = library.parse_m3u(text, base) if text else ([], {})
        if not items:
            self.message.emit("Couldn't load that playlist.")
            return
        playlist = self.store.playlist(pid)
        if playlist:
            playlist.update(items=items, titles=titles)
            self.store.save_playlists()
            self.message.emit("Playlist refreshed.")
        else:
            name = os.path.splitext(title_of(source.split("?")[0]))[0] or "M3U playlist"
            self.store.create_playlist(name, items, source, titles)
        self.playlistsChanged.emit()

    @Slot(str, result="QVariantMap")
    def playlistTitles(self, pid):
        return (self.store.playlist(pid) or {}).get("titles", {})

    # ---- backup ----
    @Slot(str)
    def exportSettings(self, url):
        try:
            Path(_path(url)).write_text(json.dumps(self.store.prefs, indent=2))
            self.message.emit("Settings exported")
        except OSError:
            self.message.emit("Could not export settings")

    @Slot(str)
    def importSettings(self, url):
        try:
            data = json.loads(Path(_path(url)).read_text())
            valid = {k: v for k, v in data.items() if storage.valid_pref(k, v)}
            if not valid:
                raise ValueError
        except (OSError, ValueError, AttributeError):
            self.message.emit("Could not read this file, or it contains no supported JSON settings")
            return
        for key, value in valid.items():
            self.store.set_pref(key, value)
        self.prefsChanged.emit()
        self.rescan()
        self.message.emit("Settings imported")

    @Slot(result=str)
    def version(self):
        from . import __version__
        mpv = subprocess.run(["mpv", "--version"], capture_output=True, text=True).stdout \
            if any(os.access(os.path.join(d, "mpv"), os.X_OK)
                   for d in os.environ.get("PATH", "").split(os.pathsep)) else ""
        return f"{__version__}" + (f"  ·  {mpv.split()[1]}" if mpv else "")
