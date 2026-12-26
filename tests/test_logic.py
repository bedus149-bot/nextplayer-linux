import json
import os
import sys
import tempfile
import unittest

os.environ["XDG_CONFIG_HOME"] = tempfile.mkdtemp()
os.environ["XDG_CACHE_HOME"] = tempfile.mkdtemp()
sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))

from nextplayer import library, store  # noqa: E402


class LibraryTests(unittest.TestCase):
    def test_numbers_sort_naturally(self):
        items = [{"name": n} for n in ("Episode 10", "episode 2", "Episode 1")]
        got = [i["name"] for i in library.sort_items(items, "TITLE", "ASCENDING")]
        self.assertEqual(got, ["Episode 1", "episode 2", "Episode 10"])

    def test_local_m3u(self):
        items, titles = library.parse_m3u("#EXTM3U\n#EXTINF:5,One\na.mp4\nedl://x\n", "/v/l.m3u")
        self.assertEqual(items, ["/v/a.mp4"])
        self.assertEqual(titles, {"/v/a.mp4": "One"})

    def test_remote_m3u_cannot_reach_local_files(self):
        text = "file:///etc/passwd\n/etc/shadow\nb.mp4\n"
        items, _ = library.parse_m3u(text, "https://example.com/p/l.m3u")
        self.assertEqual(items, ["https://example.com/etc/shadow", "https://example.com/p/b.mp4"])


class StoreTests(unittest.TestCase):
    def test_bad_preference_values_are_ignored(self):
        s = store.Store()
        s.set_pref("seekIncrement", "fast")
        s.set_pref("nonsense", True)
        self.assertEqual(s.prefs["seekIncrement"], 10)
        self.assertNotIn("nonsense", s.prefs)

    def test_playlists_and_renames_persist(self):
        s = store.Store()
        pid = s.create_playlist("Mine", ["/a.mp4"])
        s.update_media("/a.mp4", position=4.0)
        s.move_media("/a.mp4", "/b.mp4")
        again = store.Store()
        self.assertEqual(again.playlist(pid)["items"], ["/b.mp4"])
        self.assertEqual(again.media("/b.mp4")["position"], 4.0)


class ThemeTests(unittest.TestCase):
    def test_every_theme_is_complete(self):
        path = os.path.join(os.path.dirname(__file__), "..", "nextplayer/qml/theme/Palettes.js")
        with open(path) as f:
            themes = json.loads(f.read().split("var themes = ", 1)[1])
        self.assertEqual(themes[0]["key"], store.DEFAULTS["colorTheme"])
        self.assertEqual(len({t["key"] for t in themes}), len(themes))
        for theme in themes:
            self.assertEqual(set(theme["light"]), set(themes[0]["light"]), theme["key"])
            self.assertEqual(set(theme["dark"]), set(themes[0]["light"]), theme["key"])


if __name__ == "__main__":
    unittest.main()
