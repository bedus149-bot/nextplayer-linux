# Build and install from this folder with:  makepkg -si
pkgname=nextplayer-linux
pkgver=0.1.0
pkgrel=1
pkgdesc="Linux desktop video player modelled on Next Player"
arch=('any')
url="https://github.com/anilbeesetti/nextplayer"
license=('GPL-3.0-or-later' 'Apache-2.0')
depends=('python' 'pyside6' 'qt6-declarative' 'qt6-svg' 'qt6-wayland' 'python-mpv' 'mpv' 'ffmpeg' 'xdg-user-dirs')
optdepends=('mpv-mpris: media keys and desktop media widgets'
            'intel-media-driver: hardware decoding on Intel')
source=()

package() {
    local site="$pkgdir/usr/lib/nextplayer"
    install -d "$site"
    cp -r "$startdir/nextplayer" "$site/"
    find "$site" -name '__pycache__' -type d -exec rm -rf {} +
    install -Dm755 "$startdir/packaging/nextplayer.sh" "$pkgdir/usr/bin/nextplayer"
    install -Dm644 "$startdir/packaging/nextplayer.desktop" "$pkgdir/usr/share/applications/nextplayer.desktop"
    install -Dm644 "$startdir/nextplayer/assets/nextplayer.png" "$pkgdir/usr/share/icons/hicolor/192x192/apps/nextplayer.png"
    install -Dm644 "$startdir/LICENSE" "$pkgdir/usr/share/licenses/$pkgname/LICENSE"
    install -Dm644 "$startdir/packaging/material-symbols-LICENSE" "$pkgdir/usr/share/licenses/$pkgname/material-symbols-LICENSE"
}
