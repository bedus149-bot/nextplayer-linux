# Next Player for Linux

> **Unofficial.** Not made or endorsed by the Next Player developers. It is based on
> [anilbeesetti/nextplayer](https://github.com/anilbeesetti/nextplayer) (GPL-3.0), whose
> design, colors, icons and wording it adapts. Rewritten for Linux in December 2026,
> with AI assistance (Claude).

A Linux desktop video player modelled on
[Next Player](https://github.com/anilbeesetti/nextplayer) for Android. It is a new
program written in Python, Qt Quick and mpv; it reuses the original's colors, icons,
wording and screen layout, not its Kotlin code.

## Install on CachyOS / Arch

    sudo pacman -S --needed base-devel
    cd nextplayer-linux
    makepkg -si

Then start **Next Player** from the app menu, or run `nextplayer [file or URL]`.
Remove it with `sudo pacman -R nextplayer-linux`.

To try it without installing (after installing the dependencies listed in `PKGBUILD`):

    python -m nextplayer

Optional: `sudo pacman -S mpv-mpris` for media keys.

## Features

- Library: folders, tree and all-videos views; list or grid; sorting; thumbnails;
  search; history; resume; rename, move to trash, properties
- Playlists: local and M3U (file or URL), reorder, refresh
- Player: audio and subtitle tracks, external files, delays, 0.2x–4x speed, chapters,
  zoom modes, loop, shuffle, control lock, rotate, picture in picture, background
  play, mouse and touch gestures, keyboard shortcuts, network streams
- Settings: light, dark or pure black, with 11 colour themes (Material 3 Expressive), library, player, gestures, audio, subtitles,
  import and export

## Not included

Network storage (SMB, FTP, SFTP, WebDAV), the private vault, the in-app recycle bin
(files go to your desktop's trash), HDR options, Android TV remote support and
translations (English only).

## Differences on a desktop

- The brightness gesture changes the video's brightness, not the screen's.
- Wayland does not let apps position themselves or stay on top. In picture in picture,
  use your desktop's window menu ("Keep above others" on KDE; Alt+F3 opens it).
- Media-key "next" and "previous" do not move through the app's playlist.

## If something is wrong

- Black picture with sound: `NEXTPLAYER_SAFE_VIDEO=1 nextplayer`
- Stuttering or odd colors: switch the decoder from HW to SW in the player.
- Settings and history live in `~/.config/nextplayer`, thumbnails in `~/.cache/nextplayer`.

## Development

    python -m unittest discover -s tests
    xvfb-run python tests/drive.py SHOTDIR   # with SCRIPT=file of "delay_ms command" lines

GPL-3.0-or-later, like the original. Material Symbols icons are Apache-2.0.
