# Atlantis Glass for Omarchy

A liquid-glass desktop look for **Omarchy 4**: glass pills in the top bar, a glass command menu and apps grid, a floating macOS-style dock, frosted popup blur, and optional glass rims for built-in popup panels.

The repo holds two top-bar designs in separate folders. Both share the same menu, apps grid, liquid dock, frosted popup alphas, and automatic theme refresh after a theme change.

| Design | Folder | Top bar |
| --- | --- | --- |
| Split island pills | `designs/split-island-pills/` | Three separate rounded glass capsules floating on a 34 px strip. The left capsule holds the menu and workspaces, the middle holds indicators, clock, date, weather and updates, and the right holds the tray and system icons. |
| Top-attached pills | `designs/top-attached-pills/` | Three 30 px tall curved pills attached to the top edge. |

## Top attached pills design

![Atlantis Glass with top attached pills](designs/top-attached-pills/docs/preview.png)

## Demo (with split island pills)

https://github.com/user-attachments/assets/d38dee14-3551-49c5-90f0-b84d9ab62013



## Install

Requirements: Omarchy 4 with the Quickshell-based `omarchy-shell`, plus `bash` and `jq`. Tested on Omarchy 4.6.3-1 (Hyprland 0.57.2, Quickshell 0.3.2, Qt 6.12.1).

Clone the repo, then enter the folder of the design you want and run its installer:

```bash
git clone https://github.com/owaismohammed79/omarchy-atlantis-glass.git
cd /omarchy-atlantis-glass/designs/split-island-pills   # or designs/top-attached-pills
./install.sh
```

Then add the popup glass (optional, asks for your `sudo` password):

```bash
./install.sh --popup-glass
```

Each design folder is self-contained: it has its own `install.sh`, `check.sh`, plugins, `config/shell.toml`, theme-set hook, and README with the full installer steps, restore steps, and tuning notes.

- [Split island pills README](designs/split-island-pills/README.md)
- [Top-attached pills README](designs/top-attached-pills/README.md)

To switch designs, run the other folder's `install.sh`. It backs up the current state first. To go back to the newest backup, run `./install.sh --restore` in either folder.

## Repo layout

| Path | Role |
| --- | --- |
| `designs/split-island-pills/` | Split island pill design, with its own installer, plugins, config, hook and README. |
| `designs/top-attached-pills/` | Top-attached pill design, with its own installer, plugins, config, hook and README. |
| `LICENSE`, `LICENSE.glass-dock` | MIT license files. |

## Notes

- Tested on a single display at 1280×720 logical (1920×1080 at scale 1.5). The bar and dock use the primary screen.
- The installer edits `~/.config/omarchy/shell.json`, backs up before any change, and restarts the shell.
- `mohammedowais.bar`, `mohammedowais.menu`, and `mohammedowais.dock` are clones of Omarchy first-party plugins. A future Omarchy update can change the upstream plugins; re-clone or merge if the shell's internal API changes.
- No network requests, telemetry, or downloaded code.

## Credits and license

MIT licensed — see [LICENSE](LICENSE).

- Built on [Omarchy](https://omarchy.org) and its Quickshell shell (MIT).
- Liquid glass dock derived from [Glass Dock](https://github.com/JeoCrypto/omarchy-glass-dock) by José Gonçalves (MIT); see [LICENSE.glass-dock](LICENSE.glass-dock).
- Prismatic rim lighting and refraction are inspired by `sudarshanmg/liquid-glass`.
- Atlantis Glass packaging and customization by Mohammed Owais.
