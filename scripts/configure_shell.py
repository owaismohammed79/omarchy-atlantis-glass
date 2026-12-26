#!/usr/bin/env python3
"""Point Omarchy's shell.json at the Atlantis Glass plugins.

Keeps the user's existing bar layout, pinned apps and other plugins. Only the
bar host id, the menu widget id, the active plugin list, the disabled built-in
menu/dock and the built-in dock shelf visibility are changed.
"""
import json
import sys
from pathlib import Path

BAR_ID = "mohammedowais.bar"
MENU_ID = "mohammedowais.menu"
DOCK_SERVICE_ID = "mohammedowais.dock"
LIQUID_DOCK_ID = "mohammedowais.liquid-dock"
OLD_IDS = {"local.liquid-dock", "local.liquid-glass"}

def main():
    if len(sys.argv) < 2:
        raise SystemExit("usage: configure_shell.py <shell.json> [default-shell.json]")
    target = Path(sys.argv[1])
    fallback = Path(sys.argv[2]) if len(sys.argv) > 2 else None
    if target.is_file():
        data = json.loads(target.read_text())
    elif fallback and fallback.is_file():
        data = json.loads(fallback.read_text())
    else:
        data = {"version": 1}

    data.setdefault("version", 1)

    bar = data.setdefault("bar", {})
    bar["id"] = BAR_ID
    bar["background"] = "glassy"
    layout = bar.setdefault("layout", {})
    menu_seen = False
    for section, items in list(layout.items()):
        if not isinstance(items, list):
            continue
        for item in items:
            if isinstance(item, dict) and item.get("id") == "omarchy.menu":
                item["id"] = MENU_ID
        for item in items:
            if isinstance(item, dict) and item.get("id") == MENU_ID:
                menu_seen = True
    left = layout.setdefault("left", [])
    if not menu_seen:
        left.insert(0, {"id": MENU_ID})

    plugins = data.get("plugins")
    if not isinstance(plugins, list):
        plugins = []
    filtered = []
    have = set()
    for entry in plugins:
        pid = entry.get("id") if isinstance(entry, dict) else None
        if pid in OLD_IDS or pid in (DOCK_SERVICE_ID, LIQUID_DOCK_ID):
            continue
        filtered.append(entry)
    filtered.append({"id": LIQUID_DOCK_ID})
    filtered.append({"id": DOCK_SERVICE_ID})
    data["plugins"] = filtered

    disabled = data.get("disabledPlugins")
    if not isinstance(disabled, list):
        disabled = []
    for pid in ("omarchy.menu", "omarchy.dock", "local.liquid-dock", "local.liquid-glass"):
        if pid not in disabled:
            disabled.append(pid)
    for pid in (BAR_ID, MENU_ID, DOCK_SERVICE_ID, LIQUID_DOCK_ID):
        if pid in disabled:
            disabled.remove(pid)
    data["disabledPlugins"] = disabled

    dock = data.setdefault("dock", {})
    dock["visibility"] = "off"

    target.parent.mkdir(parents=True, exist_ok=True)
    tmp = target.with_suffix(".json.tmp")
    tmp.write_text(json.dumps(data, indent=2) + "\n")
    tmp.replace(target)

if __name__ == "__main__":
    main()
