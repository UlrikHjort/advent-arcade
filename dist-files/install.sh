#!/bin/sh
# Installs Save Christmas! for the current user with an applications-menu
# entry:   ./install.sh        or   ./install.sh --uninstall
set -e
HERE="$(dirname "$(readlink -f "$0")")"
DEST="$HOME/.local/share/xmas-arcade"
APPS="$HOME/.local/share/applications"
ICONS="$HOME/.local/share/icons/hicolor/256x256/apps"
BIN="$HOME/.local/bin"

if [ "$1" = "--uninstall" ]; then
    rm -rf "$DEST"
    rm -f "$APPS/xmas-arcade.desktop" "$ICONS/xmas-arcade.png" "$BIN/xmas-arcade"
    echo "Save Christmas! removed. (Your progress in ~/.xmas_arcade_* is kept.)"
    exit 0
fi

mkdir -p "$DEST" "$APPS" "$ICONS" "$BIN"
cp -r "$HERE/xmas-arcade" "$HERE/xmas_arcade.bin" "$HERE/lib" "$DEST/"
cp "$HERE/xmas-arcade.png" "$ICONS/xmas-arcade.png"
ln -sf "$DEST/xmas-arcade" "$BIN/xmas-arcade"
cat > "$APPS/xmas-arcade.desktop" <<DESKTOP
[Desktop Entry]
Type=Application
Name=Save Christmas!
GenericName=Arcade Advent Calendar
Comment=24 festive arcade games, one behind every door of the advent calendar
Exec=$DEST/xmas-arcade
Icon=xmas-arcade
Terminal=false
Categories=Game;ArcadeGame;
Keywords=christmas;advent;arcade;
DESKTOP
update-desktop-database "$APPS" 2>/dev/null || true
gtk-update-icon-cache -f -t "$HOME/.local/share/icons/hicolor" 2>/dev/null || true
echo "Installed. Look for 'Save Christmas!' in your applications menu,"
echo "or run: xmas-arcade"
