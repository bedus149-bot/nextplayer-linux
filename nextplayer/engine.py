"""mpv playback, drawn into the Qt Quick scene through mpv's render API."""
import locale
import os
import random

import mpv
from PySide6.QtCore import Property, QObject, Signal, Slot
from PySide6.QtGui import QOpenGLContext
from PySide6.QtQml import QQmlPropertyMap
from PySide6.QtQuick import QQuickFramebufferObject

from .awake import KeepAwake

MPRIS_SCRIPTS = ("/usr/lib/mpv-mpris/mpris.so", "/etc/mpv/scripts/mpris.so")
URL_PREFIXES = ("http://", "https://", "rtsp://", "rtmp://")


def title_of(item):
    return item.rstrip("/").rsplit("/", 1)[-1] or item


class Player(QObject):
    _event = Signal(str, object)
    frameReady = Signal()
    closed = Signal()
    message = Signal(str)

    OBSERVED = {
        "time-pos": "time", "duration": "duration", "pause": "paused", "track-list": "tracks",
        "chapter-list": "chapters", "chapter": "chapter", "speed": "speed", "volume": "volume",
        "mute": "muted", "sub-delay": "subDelay", "audio-delay": "audioDelay",
        "video-params": "videoParams", "paused-for-cache": "buffering",
        "eof-reached": "eof",
    }

    def __init__(self, store, parent=None):
        super().__init__(parent)
        self.store = store
        self.queue, self.index, self.titles = [], -1, {}
        self.render_ready, self._pending = False, None
        self._loaded = False
        self._resume_at = 0.0
        self._video_track = "auto"
        self._order = []
        self._awake = KeepAwake()
        self._video_enabled = True
        locale.setlocale(locale.LC_NUMERIC, "C")
        self.mpv = mpv.MPV(vo="libmpv", config=False, osc=False, input_default_bindings=False,
                           input_vo_keyboard=False, keep_open="yes", idle="yes",
                           audio_client_name="Next Player", sub_auto="fuzzy", ytdl=False,
                           load_scripts=False, volume_max=200)
        for script in MPRIS_SCRIPTS:  # media keys and desktop media widgets
            if os.path.exists(script):
                self.mpv.command("load-script", script)
                break

        self._state = QQmlPropertyMap(self)
        for key, value in {"time": 0.0, "duration": 0.0, "paused": True, "tracks": [],
                           "chapters": [], "chapter": -1, "speed": 1.0, "volume": 100.0,
                           "muted": False, "subDelay": 0.0, "audioDelay": 0.0,
                           "videoParams": {}, "buffering": False, "eof": False,
                           "title": "", "path": "", "queue": [], "index": -1,
                           "active": False, "error": "", "brightness": 0.0}.items():
            self._state.insert(key, value)

        self._event.connect(self._apply)
        for prop, key in self.OBSERVED.items():
            self.mpv.observe_property(prop, lambda _n, v, k=key: self._event.emit(k, v))

        @self.mpv.event_callback("file-loaded")
        def _loaded(_event):
            self._event.emit("_loaded", None)

        @self.mpv.event_callback("end-file")
        def _ended(event):
            data = event.data
            if data is not None and data.reason == mpv.MpvEventEndFile.ERROR:
                self._event.emit("_failed", None)

    @Slot()
    def rendererReady(self):
        self.renderer_created()

    @Property(QObject, constant=True)
    def state(self):
        return self._state

    def _set(self, key, value):
        self._state.insert(key, value)

    def _apply(self, key, value):
        if key == "_loaded":
            self._on_loaded()
        elif key == "_failed":
            self._set("error", "Error: Can't play video")
        else:
            if value is None:
                value = [] if key in ("tracks", "chapters") else {} if key == "videoParams" else \
                    False if key in ("paused", "muted", "buffering", "eof") else \
                    -1 if key == "chapter" else 0.0
            self._set(key, value)
            if key == "eof" and value and self._loaded:
                self._on_end()
        self._update_awake()

    def _update_awake(self):
        v = self._state.value
        self._awake.set(bool(v("active") and self._video_enabled and not v("paused")
                             and not v("eof") and not v("error")))

    # ---- queue ----
    @Slot("QVariantList", int)
    @Slot("QVariantList", int, "QVariantMap")
    def open(self, items, index, titles=None):
        items = [str(i) for i in items]
        if not items:
            return
        self.save()
        self.queue, self.titles = items, dict(titles or {})
        self.index = max(0, min(index, len(items) - 1))
        self._reshuffle()
        self._set("active", True)
        self._load()

    def _reshuffle(self):
        rest = [i for i in range(len(self.queue)) if i != self.index]
        random.shuffle(rest)
        self._order = [self.index] + rest

    def _publish_queue(self):
        self._set("queue", [{"path": p, "title": self.titles.get(p) or title_of(p)}
                            for p in self.queue])
        self._set("index", self.index)

    def _load(self):
        self._publish_queue()
        path = self.queue[self.index]
        self._set("path", path)
        self._set("title", self.titles.get(path) or title_of(path))
        self._set("error", "")
        if not self.render_ready:
            self._pending = path
            return
        self._start(path)

    def renderer_created(self):
        self.render_ready = True
        if self._pending:
            path, self._pending = self._pending, None
            self._start(path)

    def _start(self, path):
        prefs = self.store.prefs
        saved = self.store.media(path)
        self._loaded = False
        self._set("time", 0.0)
        self._set("eof", False)
        self._resume_at = saved.get("position", 0.0) if prefs["resume"] else 0.0
        self.apply_prefs()
        for option in ("aid", "sid", "vid"):
            self.mpv[option] = "auto"
        self.mpv["sub-delay"] = saved.get("subDelay", 0.0) if prefs["rememberSelections"] else 0.0
        self.mpv["audio-delay"] = 0.0
        self.mpv["video-rotate"] = 0
        self.mpv["video-zoom"] = 0.0
        self.mpv["video-pan-x"] = 0.0
        self.mpv["video-pan-y"] = 0.0
        self.mpv["speed"] = (saved.get("speed") if prefs["rememberSelections"] else None) \
            or prefs["defaultPlaybackSpeed"]
        self.mpv["pause"] = False
        if not path.startswith(URL_PREFIXES):
            path = os.path.abspath(path)  # never let a file name be read as a protocol
        self.mpv.command("loadfile", path, "replace")

    def _on_loaded(self):
        self._loaded = True
        saved = self.store.media(self._state.value("path"))
        duration = self.mpv.duration or 0
        if self._resume_at > 1 and (not duration or self._resume_at < duration - 3):
            self.mpv.command("seek", self._resume_at, "absolute", "exact")
        if self.store.prefs["rememberSelections"]:
            for option in ("aid", "sid"):
                if option in saved:
                    self.mpv[option] = saved[option]
            for sub in saved.get("externalSubs", []):
                if os.path.exists(sub):
                    self.mpv.command("sub-add", sub, "auto")

    def apply_prefs(self):
        p = self.store.prefs
        m = self.mpv
        m["hwdec"] = "no" if p["decoder"] == "SW" else "auto-copy-safe"
        m["volume-max"] = 200 if p["enableVolumeBoost"] else 100
        m["volume"] = min(p["volume"], 200 if p["enableVolumeBoost"] else 100)
        m["alang"] = p["preferredAudioLanguage"]
        m["slang"] = p["preferredSubtitleLanguage"]
        m["sub-codepage"] = p["subtitleTextEncoding"] or "auto"
        m["sub-font-size"] = p["subtitleTextSize"] * 2.2
        m["sub-bold"] = p["subtitleTextBold"]
        m["sub-font"] = {"SERIF": "serif", "MONOSPACE": "monospace"}.get(p["subtitleFont"], "sans-serif")
        try:  # option added in mpv 0.38
            m["sub-border-style"] = "opaque-box" if p["subtitleBackground"] else "outline-and-shadow"
        except (AttributeError, TypeError):
            m["sub-back-color"] = "#C0000000" if p["subtitleBackground"] else "#00000000"
        m["sub-ass-override"] = "scale" if p["applyEmbeddedStyles"] else "force"
        m["sub-pos"] = max(0, min(100, round(100 - p["subtitleOffsetY"] * 100)))
        self.set_zoom_mode(p["videoZoomMode"])

    def set_zoom_mode(self, mode):
        self.mpv["keepaspect"] = mode != "STRETCH"
        self.mpv["panscan"] = 1.0 if mode == "CROP" else 0.0
        self.mpv["video-unscaled"] = "yes" if mode == "HUNDRED_PERCENT" else "no"

    @Slot()
    def save(self):
        """Remembers where the current video was left."""
        path = self._state.value("path")
        if not path or not self._loaded or self.store.prefs["isHistoryPaused"]:
            return
        position = self.mpv.time_pos or 0.0
        duration = self.mpv.duration or 0.0
        if duration and position >= duration - 3:
            position = 0.0
        values = {"position": position, "duration": duration}
        if self.store.prefs["rememberSelections"]:
            values.update(speed=self.mpv.speed, subDelay=self.mpv.sub_delay or 0.0)
        self.store.update_media(path, **values)
        if not self.store.media(path).get("playedAt"):
            self.mark_played()

    def mark_played(self):
        import time
        path = self._state.value("path")
        if path and not self.store.prefs["isHistoryPaused"]:
            self.store.update_media(path, playedAt=time.time())

    @Slot()
    def stop(self):
        self.mark_played()
        self.save()
        self._loaded, self._pending = False, None
        self.mpv.command("stop")
        self._set("active", False)
        self._set("path", "")
        self._update_awake()
        self.closed.emit()

    def _next_index(self, step, wrap):
        if not self.queue:
            return None
        if self.store.prefs["shuffle"]:
            order = self._order
            at = order.index(self.index) + step
            if wrap or 0 <= at < len(order):
                return order[at % len(order)]
            return None
        at = self.index + step
        if wrap or 0 <= at < len(self.queue):
            return at % len(self.queue)
        return None

    @Slot(int)
    def step(self, direction):
        index = self._next_index(direction, self.store.prefs["loopMode"] == "ALL")
        if index is not None:
            self.jump(index)

    @Slot(int)
    def jump(self, index):
        if 0 <= index < len(self.queue):
            self.mark_played()
            self.save()
            self.index = index
            self._load()

    def _on_end(self):
        loop = self.store.prefs["loopMode"]
        if loop == "ONE":
            self.mpv.command("seek", 0, "absolute")
            self.mpv["pause"] = False
        elif self.store.prefs["autoplay"] and \
                (index := self._next_index(1, loop == "ALL")) is not None:
            self.jump(index)

    @Slot(int, int)
    def move(self, source, target):
        if 0 <= source < len(self.queue) and 0 <= target < len(self.queue):
            current = self.queue[self.index]
            self.queue.insert(target, self.queue.pop(source))
            self.index = self.queue.index(current)
            self._reshuffle()
            self._publish_queue()

    # ---- controls ----
    @Slot()
    def togglePause(self):
        if self._state.value("eof"):
            self.mpv.command("seek", 0, "absolute")
            self.mpv["pause"] = False
        else:
            self.mpv["pause"] = not self.mpv.pause

    @Slot(bool)
    def setPaused(self, paused):
        self.mpv["pause"] = paused

    @Slot(float)
    def seekTo(self, seconds):
        if self._loaded:
            self.mpv.command("seek", max(0.0, seconds), "absolute", "exact")

    @Slot(float)
    def seekBy(self, seconds):
        if self._loaded:
            self.mpv.command("seek", seconds, "relative", "exact")

    @Slot(float)
    def setVolume(self, volume):
        limit = 200 if self.store.prefs["enableVolumeBoost"] else 100
        volume = max(0.0, min(float(limit), volume))
        self.mpv["volume"] = volume
        self.mpv["mute"] = False
        self.store.set_pref("volume", round(volume))

    @Slot()
    def toggleMute(self):
        self.mpv["mute"] = not self.mpv.mute

    @Slot(float)
    def setBrightness(self, value):
        value = max(-100.0, min(100.0, value))
        self.mpv["brightness"] = round(value)
        self._set("brightness", value)

    @Slot(float)
    def setSpeed(self, speed):
        self.mpv["speed"] = max(0.2, min(4.0, round(speed, 2)))

    @Slot(float)
    def setSubDelay(self, seconds):
        self.mpv["sub-delay"] = round(seconds, 2)

    @Slot(float)
    def setAudioDelay(self, seconds):
        self.mpv["audio-delay"] = round(seconds, 2)

    @Slot(str, int)
    def selectTrack(self, kind, track):
        option = {"audio": "aid", "sub": "sid"}[kind]
        value = track if track >= 0 else "no"
        self.mpv[option] = value
        if self.store.prefs["rememberSelections"] and self._state.value("path"):
            self.store.update_media(self._state.value("path"), **{option: value})

    @Slot(str, str)
    def addTrack(self, kind, file):
        try:
            self.mpv.command("sub-add" if kind == "sub" else "audio-add", file, "select")
        except SystemError:
            self.message.emit("Could not open that file")
            return
        path = self._state.value("path")
        if kind == "sub" and path and self.store.prefs["rememberSelections"]:
            subs = self.store.media(path).get("externalSubs", [])
            self.store.update_media(path, externalSubs=sorted({*subs, file}))

    @Slot(int)
    def setChapter(self, chapter):
        self.mpv["chapter"] = chapter

    @Slot(float, float, float)
    def setZoom(self, zoom, pan_x, pan_y):
        import math
        self.mpv["video-zoom"] = math.log2(max(0.25, min(4.0, zoom)))
        self.mpv["video-pan-x"] = pan_x
        self.mpv["video-pan-y"] = pan_y

    @Slot()
    def rotate(self):
        self.mpv["video-rotate"] = (int(self.mpv.video_rotate or 0) + 90) % 360

    @Slot(float)
    def liftSubtitles(self, fraction):
        """Moves subtitles up by a fraction of the height while controls cover them."""
        base = 100 - self.store.prefs["subtitleOffsetY"] * 100
        self.mpv["sub-pos"] = max(0, min(100, round(min(base, 100 - fraction * 100))))

    @Slot()
    def refresh(self):
        self.set_zoom_mode(self.store.prefs["videoZoomMode"])

    @Slot()
    def setDecoder(self):
        self.mpv["hwdec"] = "no" if self.store.prefs["decoder"] == "SW" else "auto-copy-safe"

    @Slot(bool)
    def setVideoEnabled(self, enabled):
        """Video decoding is switched off while playing in the background."""
        self._video_enabled = enabled
        self._update_awake()
        if not enabled:
            self._video_track = self.mpv.vid or "auto"
            self.mpv["vid"] = "no"
        else:
            self.mpv["vid"] = self._video_track

    @Slot(result="QVariantList")
    def stats(self):
        m = self.mpv
        rows = [("File", self._state.value("path")), ("Format", m.file_format),
                ("Video codec", m.video_codec), ("Audio codec", m.audio_codec_name),
                ("Hardware decoder", m.hwdec_current or "none")]
        params = m.video_params or {}
        if params:
            rows += [("Resolution", f"{params.get('w')} × {params.get('h')}"),
                     ("Frame rate", f"{m.container_fps or 0:.2f} fps")]
        rows += [("Dropped frames", m.frame_drop_count or 0),
                 ("Buffered ahead", f"{m.demuxer_cache_duration or 0:.1f} s")]
        return [{"label": k, "value": str(v or "—")} for k, v in rows]


class MpvVideo(QQuickFramebufferObject):
    player = None  # set by app.main before QML loads

    def __init__(self, parent=None):
        super().__init__(parent)
        self.setMirrorVertically(False)
        self.player.frameReady.connect(self.update)

    def createRenderer(self):
        return _Renderer(self.player)


class _Renderer(QQuickFramebufferObject.Renderer):
    context = None

    def __init__(self, player):
        super().__init__()
        self.player = player

    def createFramebufferObject(self, size):
        if _Renderer.context is None:
            def get_proc_address(_ctx, name):
                address = QOpenGLContext.currentContext().getProcAddress(name)
                return int(address) if address else 0

            self._proc = mpv.MpvGlGetProcAddressFn(get_proc_address)
            _Renderer.proc = self._proc
            _Renderer.context = mpv.MpvRenderContext(
                self.player.mpv, "opengl",
                opengl_init_params={"get_proc_address": self._proc})
            _Renderer.context.update_cb = self.player.frameReady.emit
            # mpv's float render targets come out black on software OpenGL.
            gl = str(QOpenGLContext.currentContext().functions().glGetString(0x1F01))
            if os.environ.get("NEXTPLAYER_SAFE_VIDEO") or "llvmpipe" in gl or "softpipe" in gl:
                self.player.mpv["gpu-dumb-mode"] = "yes"
            from PySide6.QtCore import QMetaObject, Qt
            QMetaObject.invokeMethod(self.player, "rendererReady", Qt.QueuedConnection)
        return super().createFramebufferObject(size)

    def render(self):
        if _Renderer.context:
            fbo = self.framebufferObject()
            _Renderer.context.render(flip_y=False, opengl_fbo={
                "fbo": fbo.handle(), "w": fbo.width(), "h": fbo.height()})
