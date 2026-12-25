#!/bin/sh
# Adds PixNote to the current user's app menu, with its icon. The app itself
# stays in this folder: run this again after moving it.
# `./install.sh --uninstall` takes the menu entry and the icons away again.
set -eu

id=net.lemontea.pixnote
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
share=${XDG_DATA_HOME:-$HOME/.local/share}
entry=$share/applications/$id.desktop
theme=$share/icons/hicolor

refresh() {
  # Only caches that already exist can be out of date.
  if [ -f "$theme/icon-theme.cache" ]; then
    gtk-update-icon-cache -q -t -f "$theme" 2>/dev/null || true
  fi
  update-desktop-database -q "$share/applications" 2>/dev/null || true
}

case "${1:-}" in
  --uninstall)
    rm -f "$entry" "$theme"/*/apps/"$id.png"
    refresh
    echo "Removed PixNote from the app menu."
    exit 0
    ;;
  '') ;;
  *)
    echo "Usage: $0 [--uninstall]" >&2
    exit 2
    ;;
esac

# These characters have a special meaning in a desktop entry's Exec line.
case "$here" in
  *[\"\`\$\\%\|\&]*)
    echo "Move PixNote to a folder without \" \` \$ \\ % | & in its path first." >&2
    exit 1
    ;;
esac

mkdir -p "$share/applications"
for dir in "$here"/data/icons/hicolor/*/apps; do
  size=$(basename "$(dirname "$dir")")
  mkdir -p "$theme/$size/apps"
  cp "$dir/$id.png" "$theme/$size/apps/$id.png"
done
sed "s|@EXEC@|$here/pixnote|" "$here/data/$id.desktop" > "$entry"
refresh
echo "Added PixNote to the app menu."
