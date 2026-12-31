#!/usr/bin/env bash
# Check the plugin collection: manifests, JSON, symlinks, and a compile of every plugin
# .qml file under the session's Wayland platform. Never touches ~/.config, /usr/share or
# the running shell.
set -euo pipefail

REPO_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
OMARCHY_PATH="${OMARCHY_PATH:-/usr/share/omarchy}"

die() { echo "check.sh: $*" >&2; exit 1; }

for dir in "$REPO_DIR"/plugins/*/; do
  omarchy plugin validate "$dir" || die "$dir: omarchy plugin validate failed"
done

while IFS= read -r -d '' file; do
  jq -e . "$file" >/dev/null 2>&1 || die "$file is not valid JSON"
done < <(find "$REPO_DIR/plugins" -name '*.json' -print0)

links=$(find "$REPO_DIR/plugins" "$REPO_DIR/system" -type l)
if [[ -n $links ]]; then
  echo "check.sh: symlinks are not allowed:" "$links" >&2
  exit 1
fi

[[ -d $OMARCHY_PATH/shell ]] || die "$OMARCHY_PATH/shell not found (set OMARCHY_PATH)"

# The session environment, derived as omarchy-restart-shell does when variables are
# missing: quickshell loads a windowing backend only under the session's own Wayland display.
if [[ -z ${XDG_RUNTIME_DIR:-} ]]; then
  XDG_RUNTIME_DIR=$(systemctl --user show-environment 2>/dev/null | sed -n 's/^XDG_RUNTIME_DIR=//p' | tail -n 1 || true)
  XDG_RUNTIME_DIR=${XDG_RUNTIME_DIR:-/run/user/$UID}
fi
export XDG_RUNTIME_DIR
[[ -d $XDG_RUNTIME_DIR ]] || die "cannot reach the session: XDG_RUNTIME_DIR=$XDG_RUNTIME_DIR is not a directory"
if [[ -z ${HYPRLAND_INSTANCE_SIGNATURE:-} ]]; then
  hypr_dir=$(find "$XDG_RUNTIME_DIR/hypr" -mindepth 1 -maxdepth 1 -type d -printf '%T@ %p\n' 2>/dev/null \
    | sort -n | tail -n 1 | cut -d' ' -f2- || true)
  [[ -n $hypr_dir ]] && export HYPRLAND_INSTANCE_SIGNATURE=${hypr_dir##*/}
fi
display_socket=${WAYLAND_DISPLAY:-}
[[ $display_socket == /* ]] || display_socket=$XDG_RUNTIME_DIR/$display_socket
if [[ ! -S $display_socket ]]; then
  unset WAYLAND_DISPLAY
  display=$(hyprctl instances -j 2>/dev/null \
    | jq -r --arg instance "${HYPRLAND_INSTANCE_SIGNATURE:-}" '.[] | select(.instance == $instance) | .wl_socket // empty' \
    || true)
  [[ -n $display && -S $XDG_RUNTIME_DIR/$display ]] \
    || die "cannot reach the session: no Wayland display for Hyprland instance '${HYPRLAND_INSTANCE_SIGNATURE:-}' in $XDG_RUNTIME_DIR"
  export WAYLAND_DISPLAY=$display
fi

work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT

# The shell's own files next to a generated shell.qml, as omarchy-agent-look-plugin does it.
mkdir -p "$work/config"
for item in "$OMARCHY_PATH"/shell/*; do
  [[ ${item##*/} == shell.qml ]] || ln -s "$item" "$work/config/${item##*/}"
done

# One check(<file url>, <relative path>) call per plugin .qml file.
calls=()
while IFS= read -r -d '' file; do
  call=$(jq -rn --arg path "$file" --arg rel "${file#"$REPO_DIR"/}" \
    '("file://" + ($path | split("/") | map(@uri) | join("/"))) as $url | "    check(\($url | @json), \($rel | @json))"')
  calls+=("$call")
done < <(find "$REPO_DIR/plugins" -name '*.qml' -print0 | sort -z)
((${#calls[@]})) || die "no .qml files under plugins/"

{
  sed "s/__N__/${#calls[@]}/g" <<'QML'
import QtQuick
import Quickshell

ShellRoot {
  id: root
  // Plugin files are only compiled, never created: no window, IPC or process is started.
  property int pending: __N__
  property int errors: 0

  // component.errors is not exposed to QML; errorString() holds one
  // "<file url>:<line>:<column>: <description>" line per error, and a line without
  // that location continues the error before it.
  function finish(rel, component) {
    if (component.status !== Component.Ready) {
      var found = []
      var lines = component.errorString().split("\n")
      for (var i = 0; i < lines.length; i++) {
        var m = /^(.+?):(\d+)(?::(\d+))?: (.*)$/.exec(lines[i])
        if (m) {
          found.push({ desc: m[4], at: " (" + m[2] + ", " + (m[3] ? m[3] : 0) + ")" })
        } else if (found.length > 0 && lines[i] !== "") {
          found[found.length - 1].desc += " " + lines[i]
        }
      }
      if (found.length === 0) {
        found.push({ desc: component.errorString() || "could not be compiled", at: " (0, 0)" })
      }
      for (var j = 0; j < found.length; j++) {
        console.log("CHECK-ERROR " + rel + ": " + found[j].desc + found[j].at)
      }
      root.errors += found.length
    }
    if (--root.pending === 0) {
      console.log("CHECK-DONE __N__ files " + root.errors + " errors")
      Qt.quit()
    }
  }

  function check(url, rel) {
    var component = Qt.createComponent(url, Component.Asynchronous, root)
    if (component.status === Component.Loading) {
      component.statusChanged.connect(function() {
        if (component.status !== Component.Loading) {
          finish(rel, component)
        }
      })
    } else {
      finish(rel, component)
    }
  }

  Component.onCompleted: {
QML
  printf '%s\n' "${calls[@]}"
  echo '  }'
  echo '}'
} >"$work/config/shell.qml"

status=0
QT_QPA_PLATFORM=wayland QT_QPA_PLATFORMTHEME= QT_STYLE_OVERRIDE= \
  timeout 60 quickshell -p "$work/config" --no-color >"$work/log" 2>&1 </dev/null || status=$?
report=$(grep -oE 'CHECK-(ERROR|DONE) .*' "$work/log" || true)
[[ -z $report ]] || printf '%s\n' "$report"

if ((status)); then
  tail -n 20 "$work/log" >&2
  die "quickshell exited with status $status"
fi
if ! grep -q '^CHECK-DONE ' <<<"$report"; then
  tail -n 20 "$work/log" >&2
  die "the compile did not finish"
fi
if grep -q '^CHECK-ERROR ' <<<"$report"; then
  exit 1
fi
