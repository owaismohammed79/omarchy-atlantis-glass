# Atlantis Glass for Omarchy

A liquid-glass desktop look for **Omarchy 4**: curved glass pills in the top bar, a glass command menu and apps grid, a floating macOS-style dock, and optional glass rims for built-in popup panels.

![Atlantis Glass with split island pills](docs/preview.png)

## What you get

- **Top bar (three glass islands)** — three separate fully rounded glass capsules on the top edge, with live screen refraction and a theme-coloured rim light along each bottom edge. The left capsule holds the menu button and workspaces. The middle capsule holds indicators, the clock, the date, weather and updates. The right capsule holds the tray and system icons (network, audio, battery, power, and so on). The gap strip behind them is a blurred, theme-darkened band, and the island tint is very low, so the wallpaper shows softly through the glass. Colours come from the active theme (`Commons.Color`) and update live when the theme changes. The island stays on screen in its place and reserves a 34 px strip at the top, so windows start below it and the island never covers an app. Tray and indicator extra icons open on hover with a short slide animation, and close shortly after the pointer leaves.
- **Command menu and apps grid** — rounded glass cards with a soft top sheen and a pointer-following prismatic rim, matching the dock.
- **Liquid glass dock** — floating capsule with a live screen background, cosine spring magnification, app names on hover, running and pinned apps, a launcher button, a 6 px bottom reveal strip, and auto-hide after 3 seconds. It stays visible on an empty workspace. Its colours come from the active theme (`Commons.Color`), so it follows light and dark themes.
- **Automatic theme refresh** — a theme-set hook waits for the theme intro to finish and pauses 5 seconds, then reloads Hyprland and restarts the shell. The bar and dock follow the new theme with no manual command.
- **Popup glass (optional)** — the shared Omarchy popup card gets the same rounded corners, top sheen, and prismatic rim. This styles the calendar, weather, Wi-Fi, Bluetooth, display, battery, and other bar popups.

## Install

Requirements: Omarchy 4 with the Quickshell-based `omarchy-shell`, plus `bash` and `jq`. Tested on Omarchy 4.6.3-1 (Hyprland 0.57.2, Quickshell 0.3.2, Qt 6.12.1).

```bash
git clone https://github.com/owaismohammed79/omarchy-atlantis-glass.git ~/Code/Others/omarchy-atlantis-glass
cd ~/Code/Others/omarchy-atlantis-glass/designs/split-island-pills
./install.sh
```

Then add the popup glass (optional, asks for your `sudo` password):

```bash
./install.sh --popup-glass
```

The installer:

1. Checks `shell.json` first. If it is malformed, nothing changes. It keeps the three-part bar layout (left, center, right) and the menu widget.
2. Backs up `shell.json`, any copies of our four plugins, and (with `--popup-glass`) the popup files to `~/.config/omarchy/backups/atlantis-glass-<timestamp>/`, with a `manifest.json` that holds their sha256 checksums.
3. Copies the four plugins into `~/.config/omarchy/plugins/` with an atomic swap:
   - `mohammedowais.bar` — top bar with glass pills
   - `mohammedowais.menu` — command menu and menu bar button
   - `mohammedowais.dock` — apps grid cards
   - `mohammedowais.liquid-dock` — floating liquid glass dock
4. Updates `~/.config/omarchy/shell.json`: selects the new bar and menu widget, enables the two dock plugins, disables the built-in menu and dock, and sets dock visibility to `off`. Your other plugins, pinned apps, and bar layout stay.
5. Installs `config/shell.toml` only if you do not have one. It sets the font size (`[font] base-size = 12`) and frosted glass alphas for popups, menus, notifications and tooltips. Colours are never overridden, so the shell follows the active theme. If you already have `~/.config/omarchy/shell.toml`, it is left as it is.

   To add the frosted alphas to an existing `~/.config/omarchy/shell.toml`, append this and run `omarchy restart shell`:

   ```toml
   [popups]
   background-alpha = 0.46

   [menu]
   background-alpha = 0.46

   [notifications]
   background-alpha = 0.50

   [tooltip]
   background-alpha = 0.62
   ```
6. Installs the theme-set hook `~/.config/omarchy/hooks/theme-set.d/10-atlantis-refresh`. After a theme change it waits for the theme intro to finish and pauses 5 seconds, then reloads Hyprland and restarts the shell, so the bar and dock use the new theme without a manual command.
7. Restarts the shell. If `sudo` is refused, it stops before changing anything.

### Popup glass files

With `--popup-glass`, the installer copies `PopupCard.qml`, `KeyboardPanel.qml`, `ChromeEdge.qml`, `chromeedge.frag.qsb`, and `qmldir` from `system/Ui/` into `/usr/share/omarchy/shell/Ui/`.

Omarchy updates may overwrite these files. If the popup rim disappears after an update, run `./install.sh --popup-glass` again.

## Restore

`./install.sh --restore` goes back to the newest backup. To pick a backup, pass its timestamp: `./install.sh --restore 20261227-203000`.

Restore checks every checksum in the backup before it changes anything, puts the files back, checks them again, and restarts the shell. For popup files it uses the backup copy, or the original file from the `omarchy` package checked against pacman's checksum. It removes the four plugin folders if the backup did not have them, and removes the theme-set hook if the backup did not have it.

### Switch to the top-attached pills

The other design is in `designs/top-attached-pills/`. It uses three 30 px curved top-attached pills and has the same dock, frosted popups, theme glass and automatic theme refresh. To switch:

```bash
cd ../top-attached-pills
./install.sh
```

(`install.sh` backs up the current state again first, so you can return with `./install.sh --restore` in this folder.) The git tag `backup/pre-island-20261231` stays at the source before the island change.

Tuning the island: the bar height `barSize` (34 px), and the pill size and margin in `plugins/mohammedowais.bar/Bar.qml` (`height: Math.min(26, ...)` and `y: 4` on the `CurvedPill` items). The glass tint is `pillColor` (raise 0.06 toward 0.10 if text is hard to read on a bright wallpaper), the gap strip is `stripColor` (0.30 dark, 0.20 light), and the bottom rim uses `Commons.Color.accent`. Blur comes from Hyprland's existing `hl.layer_rule({ match = { namespace = "^omarchy-.*" }, blur = true, ignore_alpha = 0.1 })` in `~/.config/hypr/looknfeel.lua`.

## How it fits together

These are normal Omarchy shell plugins cloned from first-party plugins, so they follow Omarchy's theme and layout system:

| Folder | Kind | Role |
| --- | --- | --- |
| `plugins/mohammedowais.bar` | `bar` | Replaces the built-in bar. Adds curved `CurvedPill` shapes and live `ScreencopyView` refraction. The stock widgets remain; the tray (`widgets/Tray.qml`, `widgets/TrayModel.js`) and indicators (`widgets/Indicators.qml`, `indicators/*.qml`) are its own copies. |
| `plugins/mohammedowais.menu` | `menu`, `bar-widget` | Replaces the command menu and its bar button. Uses the shared `ChromeEdge` rim and sheen. |
| `plugins/mohammedowais.dock` | `service` | Cloned app dock cut down to the apps grid. Its shelf is never built. |
| `plugins/mohammedowais.liquid-dock` | `panel` | Floating dock with magnification, live glass refraction, and app launching. |
| `system/Ui/` | optional | Patched copies of Omarchy's shared popup card files for glass popups. |

The bar captures a 54-row band at the top of the screen and the dock captures a band at the bottom. Capture runs live only while the focused workspace has a window or a special workspace is shown; otherwise it takes one frame per compositor event. So a moving wallpaper on an empty workspace appears as a still in the glass. Idle, lock screen, app launching, notifications, and window rules are unchanged.

## Notes

- Tested on a single display at 1280×720 logical (1920×1080 at scale 1.5). The bar and dock use the primary screen.
- The other top-bar design is in `../top-attached-pills/`. Plugin ids never change between designs, so each installer replaces the previous one cleanly. Each install saves a backup first, and `./install.sh --restore` puts the newest backup back. The older looks stay at tags `v1.0.0-legacy` and `v2.0.0-minimal`.
- The bar, menu, and dock are clones of Omarchy 4.6.3 first-party plugins. A future Omarchy update can change the upstream plugins; re-clone or merge if the shell's internal API changes.
- No Python is needed. No network requests, telemetry, or downloaded code.

## Credits and license

MIT licensed — see [LICENSE](LICENSE).

- Built on [Omarchy](https://omarchy.org) and its Quickshell shell (MIT).
- Liquid glass dock derived from [Glass Dock](https://github.com/JeoCrypto/omarchy-glass-dock) by José Gonçalves (MIT); see [LICENSE.glass-dock](LICENSE.glass-dock).
- Prismatic rim lighting and refraction are inspired by `sudarshanmg/liquid-glass`.
- Atlantis Glass packaging and customization by Mohammed Owais.
