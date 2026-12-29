#!/usr/bin/env bash
# Construit TLD Vibe-Loader Manager pour Linux et l'empaquette en AppImage.
#
# Sortie : dist/TLD-Vibe-Loader-Manager-<version>-x86_64.AppImage (+ .sha256)
# Prérequis : cargo, rsvg-convert (librsvg), curl, fuse (ou APPIMAGE_EXTRACT_AND_RUN=1).
# Variables : OUT_DIR, TOOLS_DIR, LINUXDEPLOY, APPIMAGETOOL.
#
# Etapes : cargo build --release, AppDir (binaire, .desktop, icônes hicolor),
#          linuxdeploy (bibliothèques partagées + AppRun), appimagetool.

set -euo pipefail

HERE="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
REPO_ROOT="$(cd -- "$HERE/.." && pwd -P)"
VERSION="$(sed -n 's/^version = "\([^"]*\)".*/\1/p' "$HERE/Cargo.toml" | head -1)"
ARCH="x86_64"
OUT_DIR="${OUT_DIR:-$REPO_ROOT/dist}"
TOOLS_DIR="${TOOLS_DIR:-$HERE/target/appimage-tools}"
WORK_DIR="$HERE/target/appimage"
APPDIR="$WORK_DIR/AppDir"
APP_ID="tld-vibe-loader-manager"
OUT="$OUT_DIR/TLD-Vibe-Loader-Manager-${VERSION}-${ARCH}.AppImage"

LINUXDEPLOY_URL="https://github.com/linuxdeploy/linuxdeploy/releases/download/continuous/linuxdeploy-x86_64.AppImage"
APPIMAGETOOL_URL="https://github.com/AppImage/appimagetool/releases/download/continuous/appimagetool-x86_64.AppImage"

die() {
    echo "[ERREUR] $*" >&2
    exit 1
}

need_cmd() {
    command -v "$1" >/dev/null 2>&1 || die "commande introuvable : $1"
}

if [[ -z "$VERSION" ]]; then
    die "version introuvable dans $HERE/Cargo.toml"
fi

need_cmd cargo
need_cmd rsvg-convert
need_cmd curl

fetch_tool() { # $1 nom, $2 url, $3 chemin force optionnel -> imprime le chemin
    local name="$1" url="$2" forced="${3:-}"
    local dest="$TOOLS_DIR/$name"
    if [[ -n "$forced" ]]; then
        [[ -x "$forced" ]] || die "outil non exécutable : $forced"
        printf '%s' "$forced"
        return 0
    fi
    if [[ ! -x "$dest" ]]; then
        mkdir -p "$TOOLS_DIR"
        echo "[i] Téléchargement de $name ..." >&2
        curl -fsSL -o "$dest.tmp" "$url" || die "téléchargement impossible : $url"
        chmod +x "$dest.tmp"
        mv -f "$dest.tmp" "$dest"
    fi
    printf '%s' "$dest"
}

LINUXDEPLOY_BIN="$(fetch_tool linuxdeploy-x86_64.AppImage "$LINUXDEPLOY_URL" "${LINUXDEPLOY:-}")"
APPIMAGETOOL_BIN="$(fetch_tool appimagetool-x86_64.AppImage "$APPIMAGETOOL_URL" "${APPIMAGETOOL:-}")"

echo "[i] Compilation release du gestionnaire (v$VERSION)..."
(cd "$HERE" && cargo build --release --locked)

BIN="$HERE/target/release/tld-vibe-loader-manager"
[[ -x "$BIN" ]] || die "binaire introuvable : $BIN"

echo "[i] Préparation de l'AppDir..."
rm -rf "$APPDIR"
mkdir -p "$APPDIR/usr/bin" "$APPDIR/usr/share/applications"
install -m 0755 "$BIN" "$APPDIR/usr/bin/$APP_ID"
install -m 0644 "$HERE/$APP_ID.desktop" "$APPDIR/usr/share/applications/$APP_ID.desktop"
install -m 0644 "$HERE/$APP_ID.desktop" "$APPDIR/$APP_ID.desktop"

for size in 32 48 64 128 256 512; do
    dir="$APPDIR/usr/share/icons/hicolor/${size}x${size}/apps"
    mkdir -p "$dir"
    rsvg-convert -w "$size" -h "$size" "$HERE/assets/$APP_ID.svg" -o "$dir/$APP_ID.png"
done
install -m 0644 "$APPDIR/usr/share/icons/hicolor/256x256/apps/$APP_ID.png" "$APPDIR/$APP_ID.png"
install -m 0644 "$APPDIR/usr/share/icons/hicolor/256x256/apps/$APP_ID.png" "$APPDIR/.DirIcon"

echo "[i] Collecte des bibliothèques et de l'AppRun (linuxdeploy)..."
ARCH="$ARCH" APPIMAGE_EXTRACT_AND_RUN=1 "$LINUXDEPLOY_BIN" \
    --appdir "$APPDIR" \
    --executable "$APPDIR/usr/bin/$APP_ID" \
    --desktop-file "$APPDIR/usr/share/applications/$APP_ID.desktop" \
    --icon-file "$APPDIR/usr/share/icons/hicolor/256x256/apps/$APP_ID.png"

if [[ ! -e "$APPDIR/AppRun" ]]; then
    die "AppRun absent de l'AppDir après linuxdeploy"
fi

# Certaines versions de linuxdeploy n'écrivent pas .DirIcon : on s'assure qu'il existe.
[[ -e "$APPDIR/.DirIcon" ]] || install -m 0644 "$APPDIR/usr/share/icons/hicolor/256x256/apps/$APP_ID.png" "$APPDIR/.DirIcon"

echo "[i] Création de l'AppImage..."
mkdir -p "$OUT_DIR"
rm -f "$OUT"
ARCH="$ARCH" APPIMAGE_EXTRACT_AND_RUN=1 "$APPIMAGETOOL_BIN" --no-appstream "$APPDIR" "$OUT"

(cd "$OUT_DIR" && sha256sum "$(basename "$OUT")" > "$(basename "$OUT").sha256")

echo "[OK] $OUT ($(stat -c '%s' "$OUT") octets)"
cat "$OUT.sha256"
