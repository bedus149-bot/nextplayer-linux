"""Finds videos on disk, reads their metadata and makes thumbnails."""
import hashlib
import json
import os
import re
import subprocess
import threading
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from urllib.parse import urljoin, urlparse

from .store import CACHE

VIDEO_EXTENSIONS = {
    ".mkv", ".mp4", ".webm", ".avi", ".mov", ".m4v", ".flv", ".wmv", ".ts", ".m2ts", ".mts",
    ".mpg", ".mpeg", ".3gp", ".ogv", ".vob",
}


def default_folders():
    folders = []
    for name in ("VIDEOS", "DOWNLOAD"):
        try:
            found = subprocess.run(["xdg-user-dir", name], capture_output=True, text=True,
                                   timeout=5).stdout.strip()
        except (OSError, subprocess.TimeoutExpired):
            found = ""
        if not found or Path(found) == Path.home():
            found = str(Path.home() / ("Videos" if name == "VIDEOS" else "Downloads"))
        folders.append(found)
    return folders


def natural_key(text):
    # Mirrors the chunked numeric ordering in Sort.kt.
    return [(0, int(c), "") if c.isdigit() else (1, 0, c)
            for c in re.findall(r"\d+|\D+", text.lower())]


def sort_items(items, by, order):
    key = {
        "TITLE": lambda i: natural_key(i["name"]),
        "LENGTH": lambda i: (i["duration"], natural_key(i["name"])),
        "PATH": lambda i: natural_key(i["path"]),
        "SIZE": lambda i: (i["size"], natural_key(i["name"])),
        "DATE": lambda i: (i["modified"], natural_key(i["name"])),
    }.get(by, lambda i: natural_key(i["name"]))
    return sorted(items, key=key, reverse=order == "DESCENDING")


def probe(path):
    try:
        out = subprocess.run(
            ["ffprobe", "-v", "error", "-select_streams", "v:0", "-show_entries",
             "stream=width,height:format=duration", "-of", "json", "file:" + path],
            capture_output=True, timeout=30).stdout
        data = json.loads(out)
        stream = (data.get("streams") or [{}])[0]
        return {"duration": float(data.get("format", {}).get("duration") or 0),
                "width": stream.get("width") or 0, "height": stream.get("height") or 0}
    except (OSError, ValueError, subprocess.TimeoutExpired):
        return {"duration": 0.0, "width": 0, "height": 0}


class Library:
    def __init__(self, on_changed, on_thumb):
        self.on_changed = on_changed
        self.on_thumb = on_thumb
        self.videos = {}
        self.scanning = False
        self._generation = 0
        self._lock = threading.Lock()
        self._pending = set()
        self._thumbs = ThreadPoolExecutor(max_workers=2)
        try:
            self._meta = json.loads((CACHE / "meta.json").read_text())
        except (OSError, ValueError):
            self._meta = {}

    def scan(self, folders, excluded):
        with self._lock:
            self._generation += 1
            generation = self._generation
        self.scanning = True
        threading.Thread(target=self._scan, args=(generation, list(folders), list(excluded)),
                         daemon=True).start()

    def _scan(self, generation, folders, excluded):
        found = {}
        for root in folders:
            for current, dirs, files in os.walk(root):
                dirs[:] = [d for d in dirs if not d.startswith(".")
                           and os.path.join(current, d) not in excluded]
                if current in excluded:
                    continue
                for name in files:
                    if name.startswith(".") or os.path.splitext(name)[1].lower() not in VIDEO_EXTENSIONS:
                        continue
                    path = os.path.join(current, name)
                    try:
                        stat = os.stat(path)
                    except OSError:
                        continue
                    found[path] = {"path": path, "file": name, "name": os.path.splitext(name)[0],
                                   "folder": current, "size": stat.st_size,
                                   "modified": stat.st_mtime, "duration": 0.0,
                                   "width": 0, "height": 0}
        missing = []
        for path, video in found.items():
            cached = self._meta.get(path)
            if cached and cached.get("stamp") == [video["size"], video["modified"]]:
                video.update({k: cached[k] for k in ("duration", "width", "height")})
            else:
                missing.append(video)
        if generation != self._generation:
            return
        self.videos = found
        self.on_changed()
        with ThreadPoolExecutor(max_workers=4) as pool:
            for video, info in zip(missing, pool.map(lambda v: probe(v["path"]), missing)):
                video.update(info)
                self._meta[video["path"]] = {**info, "stamp": [video["size"], video["modified"]]}
        if generation != self._generation:
            return
        if missing:
            CACHE.mkdir(parents=True, exist_ok=True)
            (CACHE / "meta.json").write_text(json.dumps(self._meta))
        self.scanning = False
        self.on_changed()

    def thumbnail(self, path, position):
        """Returns the cached thumbnail file, or queues it and returns ''."""
        try:
            stat = os.stat(path)
        except OSError:
            return ""
        key = f"{path}|{stat.st_mtime}|{stat.st_size}|{position:.2f}"
        target = CACHE / "thumbs" / (hashlib.sha1(key.encode()).hexdigest() + ".jpg")
        if target.exists():
            return str(target)
        if target not in self._pending:
            self._pending.add(target)
            self._thumbs.submit(self._make_thumb, path, target, position)
        return ""

    def _make_thumb(self, path, target, position):
        target.parent.mkdir(parents=True, exist_ok=True)
        duration = (self.videos.get(path) or probe(path))["duration"]
        partial = target.with_suffix(".part.jpg")
        try:
            subprocess.run(["ffmpeg", "-v", "error", "-y", "-ss", str(duration * position), "-i",
                            "file:" + path, "-frames:v", "1", "-vf", "scale=384:-2", str(partial)],
                           capture_output=True, timeout=60)
            if partial.exists():
                os.replace(partial, target)
                self.on_thumb(path, str(target))
        except (OSError, subprocess.TimeoutExpired):
            pass

    def clear_thumbnails(self):
        for file in (CACHE / "thumbs").glob("*.jpg"):
            file.unlink(missing_ok=True)
        self._pending.clear()


def parse_m3u(text, base):
    """Returns (items, titles). Remote lists may not point at local files."""
    remote = urlparse(base).scheme in ("http", "https")
    items, titles, title = [], {}, ""
    for line in text.splitlines():
        line = line.strip().lstrip("﻿")
        if line.startswith("#EXTINF:"):
            title = line.rsplit(",", 1)[-1].strip()
            continue
        if not line or line.startswith("#"):
            continue
        scheme = urlparse(line).scheme
        if scheme in ("http", "https", "rtsp", "rtmp"):
            item = line
        elif remote:
            item = urljoin(base, line) if not scheme else ""
        elif not scheme:
            item = os.path.normpath(os.path.join(os.path.dirname(base), line))
        elif scheme == "file":
            item = urlparse(line).path
        else:
            item = ""
        if item:
            items.append(item)
            if title:
                titles[item] = title
        title = ""
    return items, titles
