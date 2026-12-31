#!/usr/bin/env bash
# Install the Atlantis Glass plugin collection for Omarchy 4's shell, or restore a backup of it.
set -euo pipefail

REPO_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
OMARCHY_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/omarchy"
PLUGIN_DIR="$OMARCHY_DIR/plugins"
SYS_UI_DIR=/usr/share/omarchy/shell/Ui
PLUGINS=(mohammedowais.bar mohammedowais.menu mohammedowais.dock mohammedowais.liquid-dock)
SYS_FILES=(PopupCard.qml KeyboardPanel.qml ChromeEdge.qml chromeedge.frag.qsb qmldir)

die() { echo "install.sh: $*" >&2; exit 1; }
usage() { cat <<'USAGE'
Usage: ./install.sh [--popup-glass]
       ./install.sh --restore [STAMP]
       ./install.sh -h | --help

Install the Atlantis Glass bar, menu, app grid and liquid dock into
~/.config/omarchy/plugins and update ~/.config/omarchy/shell.json. The previous
shell.json, plugins and popup files are backed up to
~/.config/omarchy/backups/atlantis-glass-<timestamp>/ before anything changes.

  --popup-glass     Also install the optional glass rim/sheen for the built-in
                    popup panels. This edits /usr/share/omarchy/shell/Ui and
                    asks for sudo. Omarchy updates may overwrite it.
  --restore [STAMP] Restore the newest backup, or the backup named STAMP.
  -h, --help        Show this help.
USAGE
}
usage_error() { usage >&2; exit 2; }
sha_of() { sha256sum -- "$1" | cut -d ' ' -f1; }

# What shell.json must look like before it is edited: a message naming the first
# key that breaks a rule, or nothing.
SHAPE_CHECK='
  if type != "object" then "the top level is not an object"
  elif has("bar") and (.bar | type) != "object" then "bar is not an object"
  elif has("dock") and (.dock | type) != "object" then "dock is not an object"
  elif (.bar | type) == "object" and (.bar | has("layout")) and (.bar.layout | type) != "object"
    then "bar.layout is not an object"
  elif has("plugins") and (.plugins | type) != "array" then "plugins is not an array"
  elif has("disabledPlugins") and (.disabledPlugins | type) != "array" then "disabledPlugins is not an array"
  elif (.bar | type) == "object" and (.bar | has("layout")) and (.bar.layout | has("left"))
       and (.bar.layout.left | type) != "array"
       and (any(.bar.layout[]; type == "array"
                and any(.[]; type == "object" and (.id == "omarchy.menu" or .id == "mohammedowais.menu"))) | not)
    then "bar.layout.left is not an array"
  else empty end'

# Point shell.json at the Atlantis Glass plugins, keeping everything else.
# drop() removes one occurrence, as the Python's list.remove() did.
EDIT='
  def obsolete: type == "object" and (.id | type) == "string"
    and (.id | IN("local.liquid-dock", "local.liquid-glass", "mohammedowais.dock", "mohammedowais.liquid-dock"));
  def add($id): if index($id) == null then . + [$id] else . end;
  def drop($id): if index($id) == null then . else del(.[index($id)]) end;
  if has("version") then . else .version = 1 end
  | .bar = ((.bar // {})
      | .id = "mohammedowais.bar" | .background = "glassy"
      | .layout = ((.layout // {})
          | with_entries(.value |= if type == "array"
              then map(if type == "object" and .id == "omarchy.menu" then .id = "mohammedowais.menu" else . end)
              else . end)
          | (any(.[]; type == "array" and any(.[]; type == "object" and .id == "mohammedowais.menu"))) as $menu
          | .left = (if has("left") then .left else [] end)
          | .left = (if $menu then .left else [{"id": "mohammedowais.menu"}] + .left end)))
  | .plugins = ((if has("plugins") then .plugins else [] end)
      | map(select(obsolete | not)) + [{"id": "mohammedowais.liquid-dock"}, {"id": "mohammedowais.dock"}])
  | .disabledPlugins = (if has("disabledPlugins") then .disabledPlugins else [] end
      | add("omarchy.menu") | add("omarchy.dock") | add("local.liquid-dock") | add("local.liquid-glass")
      | drop("mohammedowais.bar") | drop("mohammedowais.menu") | drop("mohammedowais.dock") | drop("mohammedowais.liquid-dock"))
  | .dock = ((.dock // {}) | .visibility = "off")'

# Print the JSON for the new shell.json, or exit 1 naming what is wrong with the current one.
new_shell_json() {
  local src raw bad
  if [[ -f $OMARCHY_DIR/shell.json ]]; then src=$OMARCHY_DIR/shell.json
  elif [[ -f /usr/share/omarchy/config/omarchy/shell.json ]]; then src=/usr/share/omarchy/config/omarchy/shell.json
  else src=""; fi
  if [[ -n $src ]]; then raw=$(<"$src") || die "cannot read $src"
  else raw='{}'; fi
  bad=$(jq -r "$SHAPE_CHECK" <<<"$raw" 2>&1) || die "${src:-shell.json} is not valid JSON: $bad"
  [[ -z $bad ]] || die "$src: $bad"
  jq -a "$EDIT" <<<"$raw"   # -a: non-ASCII escaped, as json.dumps wrote it
}

# sha256 of every regular file under $1, by path relative to it, as a JSON array.
tree_files() {
  (cd -- "$1" && find . -type f -print0 | sort -z | xargs -0 -r sha256sum --) \
    | jq -Rn '[inputs | capture("^(?<sha256>[0-9a-f]{64})  (?<rel>.*)$") | {rel: (.rel | ltrimstr("./")), sha256}]'
}

# Replace $1 with stdin atomically: a temp file in the same directory, then mv -f.
write_atomic() {
  local tmp="$1.atlantis-tmp.$$"
  cat > "$tmp"
  mv -f -- "$tmp" "$1"
}

restart_shell() {
  if command -v omarchy >/dev/null 2>&1; then
    omarchy restart shell || die "shell restart failed"
  fi
}

newest_backup() {
  local d newest=""
  for d in "$OMARCHY_DIR"/backups/atlantis-glass-*; do
    [[ -d $d && $d > $newest ]] && newest=$d
  done
  [[ -n $newest ]] || die "no backup found in $OMARCHY_DIR/backups"
  echo "$newest"
}

# Record $1 in the manifest: copied to $2 inside the backup if it is a file.
add_entry() {
  local entry
  if [[ -f $1 ]]; then
    cp -a -- "$1" "$stage/$2"
    entry=$(jq -n --arg path "$1" --arg copy "$2" --arg sha "$(sha_of "$1")" \
      '{path: $path, existed: true, backup: $copy, sha256: $sha}')
  else
    entry=$(jq -n --arg path "$1" '{path: $path, existed: false, backup: null, sha256: null}')
  fi
  entries+=("$entry")
}

do_restore() {
  local stamp=$1 manifest path hash existed copy kind q ver pkg mtree rel digest n=0
  local -a missing=() pkg_paths=()
  local -A pkg_file=() pkg_sha=()

  if [[ -n $stamp ]]; then
    backup="$OMARCHY_DIR/backups/atlantis-glass-$stamp"
    [[ -d $backup ]] || die "no backup found at $backup"
  else
    backup=$(newest_backup)
  fi
  manifest=$backup/manifest.json
  jq -e 'type == "object" and .version == 1 and (.entries | type) == "array"' "$manifest" >/dev/null 2>&1 \
    || die "$manifest is not a version 1 backup manifest"

  # Verify every backup copy before anything is touched.
  while IFS=$'\x1f' read -r hash path; do
    [[ $(sha_of "$path") == "$hash" ]] || die "the backup is damaged: $path does not match its sha256 in $manifest"
  done < <(jq -r --arg base "$backup" '.entries[] | select(.backup != null)
      | if (.files | type) == "array" then .backup as $copy | .files[] | [.sha256, "\($base)/\($copy)/\(.rel)"]
        else [.sha256, "\($base)/\(.backup)"] end | join("\u001f")' "$manifest")

  if jq -e --arg prefix "$SYS_UI_DIR/" 'any(.entries[]; (.path | startswith($prefix)))' "$manifest" >/dev/null; then
    sudo -v || die "sudo is required to restore the popup glass files in $SYS_UI_DIR."
  fi

  # Popup files recorded as existing but not copied need their pristine bytes from the package.
  mapfile -t missing < <(jq -r --arg prefix "$SYS_UI_DIR/" '.entries[]
      | select(.existed == true and .backup == null and (.files | type) != "array" and ((.path | startswith($prefix)) | not))
      | .path' "$manifest")
  ((${#missing[@]} == 0)) || die "cannot restore ${missing[0]}: the backup has no copy of it"
  mapfile -t pkg_paths < <(jq -r --arg prefix "$SYS_UI_DIR/" '.entries[]
      | select(.existed == true and .backup == null and (.files | type) != "array" and (.path | startswith($prefix)))
      | .path' "$manifest")
  if ((${#pkg_paths[@]})); then
    q=$(pacman -Q omarchy 2>/dev/null) || die "cannot restore ${pkg_paths[0]}: pacman -Q omarchy failed"
    ver=${q#omarchy }
    pkg="/var/cache/pacman/pkg/omarchy-$ver-$(uname -m).pkg.tar.zst"
    mtree="/var/lib/pacman/local/omarchy-$ver/mtree"
    [[ $ver != "$q" && -f $pkg && -f $mtree ]] || die "cannot restore ${pkg_paths[0]}: $pkg or $mtree is missing"
    work=$(mktemp -d)
    trap 'rm -rf -- "$work"' EXIT
    for path in "${pkg_paths[@]}"; do
      rel=${path#/}
      digest=$(gzip -dc -- "$mtree" \
        | awk -v f="./$rel" '$1 == f { for (i = 2; i <= NF; i++) if ($i ~ /^sha256digest=/) { sub(/^sha256digest=/, "", $i); print $i } }') \
        || die "cannot read $mtree"
      [[ -n $digest ]] || die "cannot restore $path: no sha256digest for it in $mtree"
      tar --zstd -xOf "$pkg" "$rel" > "$work/$n" || die "cannot restore $path: $rel not found in $pkg"
      [[ $(sha_of "$work/$n") == "$digest" ]] \
        || die "cannot restore $path: $rel in $pkg does not match the sha256digest in $mtree"
      pkg_file[$path]=$work/$n
      pkg_sha[$path]=$digest
      n=$((n + 1))
    done
  fi

  while IFS=$'\x1f' read -r path existed copy kind; do
    case $kind in
      tree)
        rm -rf -- "$path"
        [[ $existed == false ]] || cp -a -- "$backup/$copy" "$path" ;;
      system)
        if [[ $existed == false ]]; then
          sudo rm -f -- "$path" || die "could not remove $path"
        elif [[ -n $copy ]]; then
          sudo install -D -m 0644 -- "$backup/$copy" "$path" || die "could not restore $path"
        else
          sudo install -D -m 0644 -- "${pkg_file[$path]}" "$path" || die "could not restore $path"
        fi ;;
      file)
        if [[ $existed == true ]]; then cp -a -- "$backup/$copy" "$path"; else rm -f -- "$path"; fi ;;
    esac
  done < <(jq -r --arg prefix "$SYS_UI_DIR/" '.entries[]
      | [.path, (.existed | tostring), (.backup // ""), (if (.files | type) == "array" then "tree"
          elif (.path | startswith($prefix)) then "system" else "file" end)] | join("\u001f")' "$manifest")

  # A plugin dir of ours that the manifest does not mention did not exist before the install.
  for id in "${PLUGINS[@]}" local.liquid-dock; do
    jq -e --arg path "$PLUGIN_DIR/$id" 'any(.entries[]; .path == $path)' "$manifest" >/dev/null \
      || rm -rf -- "$PLUGIN_DIR/$id"
  done

  while IFS=$'\x1f' read -r hash path; do
    [[ $(sha_of "$path") == "${hash:-${pkg_sha[$path]:-}}" ]] || die "restored $path does not match its recorded sha256"
  done < <(jq -r --arg prefix "$SYS_UI_DIR/" '.entries[] | select(.existed == true)
      | if (.files | type) == "array" then .path as $dir | .files[] | [.sha256, "\($dir)/\(.rel)"]
        elif .backup != null then [.sha256, .path]
        elif (.path | startswith($prefix)) then ["", .path]
        else empty end | join("\u001f")' "$manifest")

  restart_shell
  echo "Restored from $backup"
}

mode=install popup=0 stamp=""
if (($#)); then
  case $1 in
    -h|--help) [[ $# -eq 1 ]] || usage_error; usage; exit 0 ;;
    --popup-glass) [[ $# -eq 1 ]] || usage_error; popup=1 ;;
    --restore) [[ $# -le 2 && ($# -eq 1 || $2 != -*) ]] || usage_error; mode=restore; stamp="${2:-}" ;;
    *) usage_error ;;
  esac
fi

command -v jq >/dev/null 2>&1 || die "jq is required but was not found on PATH."
if [[ $mode == restore ]]; then
  do_restore "$stamp"
  exit
fi
[[ -d /usr/share/omarchy/shell && -d $OMARCHY_DIR ]] \
  || die "Omarchy 4 was not found (~/.config/omarchy and /usr/share/omarchy/shell are required)."

# Nothing below may fail on a precondition that could have been checked here.
if ((popup)); then
  [[ -d $SYS_UI_DIR ]] || die "$SYS_UI_DIR not found; cannot install the popup glass files."
  sudo -v || die "sudo is required to install the popup glass files."
fi
for id in "${PLUGINS[@]}"; do
  [[ ! -e $PLUGIN_DIR/$id || -d $PLUGIN_DIR/$id ]] || die "$PLUGIN_DIR/$id exists but is not a directory"
done
new_json=$(new_shell_json)

# Backup. It is built under a hidden name and renamed once complete, so an
# interrupted run never leaves a half backup for --restore to pick.
stamp=$(date +%Y%m%d-%H%M%S)
backup="$OMARCHY_DIR/backups/atlantis-glass-$stamp"
[[ ! -e $backup ]] || die "backup $backup already exists"
mkdir -p -- "$OMARCHY_DIR/backups"
stage="$OMARCHY_DIR/backups/.atlantis-glass-$stamp.$$"
mkdir -- "$stage" "$stage/plugins"
entries=()
add_entry "$OMARCHY_DIR/shell.json" shell.json
[[ -f $OMARCHY_DIR/shell.toml ]] || add_entry "$OMARCHY_DIR/shell.toml" shell.toml
add_entry "$OMARCHY_DIR/hooks/theme-set.d/10-atlantis-refresh" hooks-10-atlantis-refresh
for id in "${PLUGINS[@]}" local.liquid-dock; do
  [[ -d $PLUGIN_DIR/$id ]] || continue
  cp -a -- "$PLUGIN_DIR/$id" "$stage/plugins/$id"
  files=$(tree_files "$stage/plugins/$id") || die "cannot read $PLUGIN_DIR/$id"
  entry=$(jq -n --arg path "$PLUGIN_DIR/$id" --arg copy "plugins/$id" --argjson files "$files" \
    '{path: $path, existed: true, backup: $copy, sha256: null, files: $files}')
  entries+=("$entry")
done
if ((popup)); then
  mkdir -- "$stage/system" "$stage/system/Ui"
  for f in "${SYS_FILES[@]}"; do add_entry "$SYS_UI_DIR/$f" "system/Ui/$f"; done
fi
pacman_q=$(pacman -Q omarchy 2>/dev/null || true)
jq -n --arg stamp "$stamp" --arg pkg "$pacman_q" --args \
  '{version: 1, stamp: $stamp, omarchyVersion: (if $pkg == "" then null else $pkg end), entries: [$ARGS.positional[] | fromjson]}' \
  "${entries[@]}" > "$stage/manifest.json"
mv -T -- "$stage" "$backup"

# 1. Plugins, atomically: hidden names are ignored by the shell's plugin watcher,
#    and the two renames fall inside its 150 ms debounce.
mkdir -p -- "$PLUGIN_DIR"
for id in "${PLUGINS[@]}"; do
  incoming="$PLUGIN_DIR/.atlantis-stage.$id.$$"
  cp -a -- "$REPO_DIR/plugins/$id" "$incoming"
  if [[ -e $PLUGIN_DIR/$id || -L $PLUGIN_DIR/$id ]]; then
    mv -T -- "$PLUGIN_DIR/$id" "$PLUGIN_DIR/.atlantis-old.$id.$$"
    mv -T -- "$incoming" "$PLUGIN_DIR/$id"
    rm -rf -- "$PLUGIN_DIR/.atlantis-old.$id.$$"
  else
    mv -T -- "$incoming" "$PLUGIN_DIR/$id"
  fi
done

# 2. shell.json.
printf '%s\n' "$new_json" | write_atomic "$OMARCHY_DIR/shell.json"

# 3. shell.toml, only when there is none.
[[ -f $OMARCHY_DIR/shell.toml ]] || cp -- "$REPO_DIR/config/shell.toml" "$OMARCHY_DIR/shell.toml"

# 4. Theme-set hook: reload Hyprland and restart the shell after a theme change.
mkdir -p -- "$OMARCHY_DIR/hooks/theme-set.d"
incoming_hook="$OMARCHY_DIR/hooks/theme-set.d/.atlantis-refresh.$$"
cp -- "$REPO_DIR/hooks/theme-set.d/10-atlantis-refresh" "$incoming_hook"
chmod 0755 "$incoming_hook"
mv -f -- "$incoming_hook" "$OMARCHY_DIR/hooks/theme-set.d/10-atlantis-refresh"

# 5. Popup glass.
if ((popup)); then
  for f in "${SYS_FILES[@]}"; do
    sudo install -D -m 0644 -- "$REPO_DIR/system/Ui/$f" "$SYS_UI_DIR/$f" || die "could not install $SYS_UI_DIR/$f"
  done
fi

# 6. Restart.
restart_shell
echo "Atlantis Glass installed."
echo "Backup of the previous config and plugins: $backup"
((popup)) || echo "Optional: add the same glass rim and sheen to top-bar popups with: $REPO_DIR/install.sh --popup-glass (edits /usr/share/omarchy/shell/Ui, asks for sudo)."
