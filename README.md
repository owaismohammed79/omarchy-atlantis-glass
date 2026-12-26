# Atlantis Glass for Omarchy

A liquid-glass desktop look for **Omarchy 4**: curved glass pills in the top bar, a glass command menu and apps grid, a floating macOS-style dock, and optional glass rims for built-in popup panels.

![Atlantis Glass on an empty workspace](docs/preview.png)

## What you get

- **Top bar (three pills)** — top-attached curved glass shapes with live screen refraction, no top border line, and a 30 px height. Pills auto-hide after 3 seconds when the pointer leaves them, stay up when the pointer is anywhere inside their width and height (including the gaps between pills), stay up while a popup from the bar is open, and stay up on an empty workspace. Hover-open tray and indicator menus are delayed (650 ms / 600 ms) and ease in smoothly.
- **Command menu and apps grid** — rounded glass cards with a soft top sheen and a pointer-following prismatic rim, matching the dock.
- **Liquid glass dock** — floating capsule with a live screen background, cosine spring magnification, app names on hover, running and pinned apps, launcher button, 6 px bottom reveal strip, auto-hide after 3 seconds, and a mask that follows the slide animation so clicks and hover keep working after hide/reveal. The dock stays visible on an empty workspace.
- **Popup glass (optional)** — the shared Omarchy popup card (`PopupCard.qml`, `KeyboardPanel.qml`) gets the same rounded corners, top sheen, and prismatic rim as the menu. This is what styles the calendar, weather, Wi-Fi, Bluetooth, display, battery, and other bar popups.

## Install

Requirements: Omarchy 4 with the Quickshell-based `omarchy-shell`. Developed and tested on Omarchy 4.6.3-1 (Hyprland 0.57.2, Quickshell 0.3.2, Qt 6.12.1).

```bash
git clone https://github.com/owaismohammed79/omarchy-atlantis-glass.git ~/Code/Others/omarchy-atlantis-glass
cd ~/Code/Others/omarchy-atlantis-glass
./install.sh
```

Then add the popup glass (optional, asks for your `sudo` password):

```bash
./install.sh --popup-glass
```

The installer:

1. Backs up your `shell.json`, `shell.toml`, and any existing Atlantis plugins to `~/.config/omarchy/backups/atlantis-glass-<timestamp>/`.
2. Copies the four plugins into `~/.config/omarchy/plugins/`:
   - `mohammedowais.bar` — top bar with glass pills
   - `mohammedowais.menu` — command menu and menu bar button
   - `mohammedowais.dock` — app grid cards (its shelf stays off)
   - `mohammedowais.liquid-dock` — floating liquid glass dock
3. Updates `~/.config/omarchy/shell.json` to select the new bar, menu widget, dock plugins, and disables the built-in menu/dock. Your other plugins, pinned apps, and bar layout are kept.
4. Installs `config/shell.toml` if you do not have one yet. It contains the translucent slate glass colors used by this look. If you already have `~/.config/omarchy/shell.toml`, it is left untouched; compare the two if popups look opaque.
5. Restarts the shell.

### Popup glass files

Without `--popup-glass`, the plugin works fully; only built-in popup panels keep their default card border. With `--popup-glass`, the installer copies these files from the repo into `/usr/share/omarchy/shell/Ui/`:

- `PopupCard.qml` and `KeyboardPanel.qml` — rounded corners, sheen, and rim added
- `ChromeEdge.qml` and `chromeedge.frag.qsb` — the rim component and its shader
- `qmldir` — registers `ChromeEdge` for Quickshell

You can run the same copy yourself later:

```bash
sudo cp ~/Code/Others/omarchy-atlantis-glass/system/Ui/{PopupCard.qml,KeyboardPanel.qml,ChromeEdge.qml,chromeedge.frag.qsb,qmldir} /usr/share/omarchy/shell/Ui/ && omarchy restart shell
```

Omarchy package updates may overwrite files in `/usr/share/omarchy/`; re-run the copy after an update if the popup rim disappears.

## Restore

The installer prints its backup path. To go back to the previous setup, use the latest backup:

```bash
b=$(ls -dt ~/.config/omarchy/backups/atlantis-glass-* | head -1)
cp -a "$b/shell.json" ~/.config/omarchy/shell.json
[ -f "$b/shell.toml" ] && cp -a "$b/shell.toml" ~/.config/omarchy/shell.toml
rm -rf ~/.config/omarchy/plugins/{mohammedowais.bar,mohammedowais.menu,mohammedowais.dock,mohammedowais.liquid-dock}
cp -a "$b/plugins/." ~/.config/omarchy/plugins/ 2>/dev/null || true
omarchy restart shell
```

If you installed popup glass, the originals are in `$b/system/Ui/` (if present) or `/usr/share` package files can be restored from your package manager. Remove the added files with:

```bash
sudo rm -f /usr/share/omarchy/shell/Ui/{ChromeEdge.qml,chromeedge.frag.qsb}
```

## How it fits together

These are normal Omarchy shell plugins cloned from first-party plugins, so they follow Omarchy's theme and layout system:

| Folder | Kind | Role |
| --- | --- | --- |
| `plugins/mohammedowais.bar` | `bar` | Replaces the built-in bar. Adds curved `CurvedPill` shapes, live `ScreencopyView` refraction, and pill auto-hide/pinning behavior. |
| `plugins/mohammedowais.menu` | `menu`, `bar-widget` | Replaces the command menu and its bar button. Uses the shared `ChromeEdge` rim and sheen. |
| `plugins/mohammedowais.dock` | `service` | Cloned app dock used for the apps grid. Its shelf is forced off because `mohammedowais.liquid-dock` draws the visible dock. |
| `plugins/mohammedowais.liquid-dock` | `panel` | Floating dock with magnification, live glass refraction, and app launching. |
| `system/Ui/` | optional | Patched copies of Omarchy's shared popup card files for glass popups. |

The dock and top bar only capture the screen while they are visible. The dock falls back to the wallpaper while hidden. Idle, lock screen, app launching, notifications, and window rules are unchanged.

## Notes

- Tested on a single external/internal display at 1280×720 logical (1920×1080 at scale 1.5). The bar and dock use the primary screen.
- The installer edits `~/.config/omarchy/shell.json`; review `scripts/configure_shell.py` to see exactly what changes.
- `mohammedowais.bar`, `mohammedowais.menu`, and `mohammedowais.dock` are clones of Omarchy first-party plugins. A future Omarchy update can change the upstream plugins; re-clone or merge if the shell's internal API changes.
- No network requests, telemetry, or downloaded code.

## Credits and license

MIT licensed — see [LICENSE](LICENSE).

- Built on [Omarchy](https://omarchy.org) and its Quickshell shell (MIT).
- Liquid glass dock derived from [Glass Dock](https://github.com/JeoCrypto/omarchy-glass-dock) by José Gonçalves (MIT); see [LICENSE.glass-dock](LICENSE.glass-dock).
- Prismatic rim lighting and refraction are inspired by `sudarshanmg/liquid-glass`.
- Atlantis Glass packaging and customization by Mohammed Owais.
