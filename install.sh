#!/usr/bin/env bash
# Install the Atlantis Glass plugin collection for Omarchy 4's shell.
set -euo pipefail

REPO_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
WITH_POPUP_GLASS=0
for arg in "$@"; do
  case "$arg" in
    --popup-glass) WITH_POPUP_GLASS=1 ;;
    -h|--help)
      cat <<'USAGE'
Usage: ./install.sh [--popup-glass]

Installs the Atlantis Glass bar, menu, app grid and liquid dock into
~/.config/omarchy/plugins and updates ~/.config/omarchy/shell.json.

  --popup-glass   Also install the optional glass rim/sheen for built-in
                  popup panels. This edits /usr/share/omarchy/shell/Ui and
                  asks for sudo. Omarchy updates may overwrite it.
USAGE
      exit 0
      ;;
    *) echo "install.sh: unknown option: $arg" >&2; exit 2 ;;
  esac
done

OMARCHY_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/omarchy"
PLUGIN_DIR="$OMARCHY_DIR/plugins"
SYS_UI_DIR="/usr/share/omarchy/shell/Ui"
PLUGINS=(mohammedowais.bar mohammedowais.menu mohammedowais.dock mohammedowais.liquid-dock)

if [[ ! -d /usr/share/omarchy/shell || ! -d "$OMARCHY_DIR" ]]; then
  echo "install.sh: Omarchy 4 was not found (~/.config/omarchy and /usr/share/omarchy/shell are required)." >&2
  exit 1
fi

STAMP="$(date +%Y%m%d-%H%M%S)"
BACKUP="$OMARCHY_DIR/backups/atlantis-glass-$STAMP"
mkdir -p "$BACKUP/plugins" "$PLUGIN_DIR"

if [[ -f "$OMARCHY_DIR/shell.json" ]]; then
  cp -a "$OMARCHY_DIR/shell.json" "$BACKUP/shell.json"
fi
if [[ -f "$OMARCHY_DIR/shell.toml" ]]; then
  cp -a "$OMARCHY_DIR/shell.toml" "$BACKUP/shell.toml"
fi
for id in "${PLUGINS[@]}" local.liquid-dock; do
  if [[ -d "$PLUGIN_DIR/$id" ]]; then
    cp -a "$PLUGIN_DIR/$id" "$BACKUP/plugins/$id"
  fi
done

for id in "${PLUGINS[@]}"; do
  src="$REPO_DIR/plugins/$id"
  dst="$PLUGIN_DIR/$id"
  rm -rf "$dst"
  cp -a "$src" "$dst"
done

python3 "$REPO_DIR/scripts/configure_shell.py" \
  "$OMARCHY_DIR/shell.json" \
  /usr/share/omarchy/config/omarchy/shell.json

if [[ ! -f "$OMARCHY_DIR/shell.toml" ]]; then
  cp "$REPO_DIR/config/shell.toml" "$OMARCHY_DIR/shell.toml"
  echo "Installed the recommended glass surface settings in ~/.config/omarchy/shell.toml."
else
  echo "Kept your existing ~/.config/omarchy/shell.toml. Compare it with config/shell.toml if popups look opaque."
fi

if (( WITH_POPUP_GLASS )); then
  if [[ ! -d "$SYS_UI_DIR" ]]; then
    echo "install.sh: $SYS_UI_DIR not found; skipping popup glass." >&2
  else
    mkdir -p "$BACKUP/system/Ui"
    for f in PopupCard.qml KeyboardPanel.qml qmldir ChromeEdge.qml chromeedge.frag.qsb; do
      [[ -f "$SYS_UI_DIR/$f" ]] && cp -a "$SYS_UI_DIR/$f" "$BACKUP/system/Ui/$f"
    done
    echo "Installing popup glass files into $SYS_UI_DIR (sudo may ask for your password)…"
    sudo cp "$REPO_DIR/system/Ui/"{PopupCard.qml,KeyboardPanel.qml,ChromeEdge.qml,chromeedge.frag.qsb,qmldir} "$SYS_UI_DIR/"
  fi
else
  echo
  echo "Optional: add the same glass rim and sheen to top-bar popups with:"
  echo "  $REPO_DIR/install.sh --popup-glass"
  echo "or run the sudo copy from the README. Popup glass edits /usr/share/omarchy/shell/Ui."
fi

if command -v omarchy >/dev/null 2>&1; then
  omarchy restart shell >/dev/null 2>&1 || true
fi

echo
echo "Atlantis Glass installed."
echo "Backup of the previous config and plugins: $BACKUP"
