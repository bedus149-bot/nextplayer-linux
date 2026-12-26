"""Settings, per-video state, playlists and search history, kept as JSON."""
import json
import os
import time
import uuid
from pathlib import Path

CONFIG = Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config") / "nextplayer"
CACHE = Path(os.environ.get("XDG_CACHE_HOME") or Path.home() / ".cache") / "nextplayer"

# Names and defaults follow ApplicationPreferences.kt and PlayerPreferences.kt.
DEFAULTS = {
    "sortBy": "TITLE", "sortOrder": "ASCENDING", "themeConfig": "SYSTEM",
    "colorTheme": "CLASSIC",
    "useHighContrastDarkTheme": False, "markLastPlayedMedia": True, "isHistoryPaused": False,
    "libraryFolders": [], "excludeFolders": [], "mediaViewMode": "FOLDERS", "mediaLayoutMode": "LIST",
    "showDurationField": True, "showFolderDurationField": True, "showExtensionField": False,
    "showPathField": True, "showResolutionField": False, "showSizeField": False,
    "showThumbnailField": True, "showPlayedProgress": True, "newVideoThresholdDays": 7,
    "thumbnailFramePosition": 0.33,
    "resume": True, "rememberSelections": True, "videoZoomMode": "BEST_FIT",
    "defaultPlaybackSpeed": 1.0, "autoplay": True, "autoBackgroundPlay": False, "loopMode": "OFF",
    "shuffle": False, "decoder": "HW", "volume": 100,
    "enableVolumeSwipeGesture": True, "enableBrightnessSwipeGesture": True, "useSeekControls": True,
    "useZoomControls": True, "enablePanGesture": False, "doubleTapGesture": "BOTH",
    "useLongPressControls": False, "longPressControlsSpeed": 2.0, "seekIncrement": 10,
    "controllerAutoHideTimeout": 4, "controlButtonsPosition": "LEFT",
    "hidePlayerButtonsBackground": False, "showRemainingTime": False,
    "preferredAudioLanguage": "", "enableVolumeBoost": False, "preferredSubtitleLanguage": "",
    "subtitleTextEncoding": "", "subtitleTextSize": 20, "subtitleBackground": False,
    "subtitleFont": "DEFAULT", "subtitleTextBold": True, "applyEmbeddedStyles": True,
    "subtitleOffsetY": 0.0,
}


def _load(path, fallback):
    try:
        data = json.loads(path.read_text("utf-8"))
    except FileNotFoundError:
        return fallback
    except (OSError, ValueError):
        # Keep a damaged file for the user instead of silently overwriting it.
        try:
            path.replace(path.with_suffix(".broken"))
        except OSError:
            pass
        return fallback
    return data if isinstance(data, type(fallback)) else fallback


def _save(path, data):
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_suffix(".tmp")
    tmp.write_text(json.dumps(data, indent=1), "utf-8")
    os.replace(tmp, path)


def valid_pref(key, value):
    default = DEFAULTS.get(key)
    if default is None:
        return False
    if isinstance(default, bool):
        return isinstance(value, bool)
    if isinstance(default, (int, float)):
        return isinstance(value, (int, float)) and not isinstance(value, bool)
    return isinstance(value, type(default))


class Store:
    def __init__(self):
        saved = _load(CONFIG / "settings.json", {})
        self.prefs = {**DEFAULTS, **{k: v for k, v in saved.items() if valid_pref(k, v)}}
        self.state = _load(CONFIG / "state.json", {})
        self.playlists = _load(CONFIG / "playlists.json", [])
        self.searches = _load(CONFIG / "searches.json", [])

    def set_pref(self, key, value):
        if valid_pref(key, value):
            self.prefs[key] = value
            _save(CONFIG / "settings.json", self.prefs)

    def reset_prefs(self):
        self.prefs = dict(DEFAULTS)
        _save(CONFIG / "settings.json", self.prefs)

    # Per-video state: position, duration, played time and remembered tracks.
    def media(self, path):
        return self.state.get(path, {})

    def update_media(self, path, **values):
        self.state.setdefault(path, {}).update(values)
        _save(CONFIG / "state.json", self.state)

    def move_media(self, old, new):
        if old in self.state:
            self.state[new] = self.state.pop(old)
            _save(CONFIG / "state.json", self.state)
        for playlist in self.playlists:
            playlist["items"] = [new if i == old else i for i in playlist["items"]]
        self.save_playlists()

    def clear_history(self):
        for entry in self.state.values():
            entry.pop("playedAt", None)
            entry.pop("position", None)
        _save(CONFIG / "state.json", self.state)

    def last_played(self):
        played = [(v["playedAt"], k) for k, v in self.state.items() if v.get("playedAt")]
        return max(played)[1] if played else ""

    def save_playlists(self):
        _save(CONFIG / "playlists.json", self.playlists)

    def playlist(self, pid):
        return next((p for p in self.playlists if p["id"] == pid), None)

    def create_playlist(self, name, items=(), source="", titles=None):
        playlist = {"id": uuid.uuid4().hex, "name": name, "items": list(items),
                    "source": source, "titles": titles or {}, "created": time.time()}
        self.playlists.append(playlist)
        self.save_playlists()
        return playlist["id"]

    def add_search(self, query):
        query = query.strip()
        if query:
            self.searches = [query] + [q for q in self.searches if q != query][:9]
            _save(CONFIG / "searches.json", self.searches)

    def remove_search(self, query):
        self.searches = [q for q in self.searches if q != query]
        _save(CONFIG / "searches.json", self.searches)
