import QtQuick
import Quickshell
import qs.Commons

// The apps grid and the library of installed apps it shows. Cloned from
// Omarchy's dock without its shelf: the shelf's window is never shown here, so
// none of it is built.
Item {
  id: root

  property var shell: null
  property var manifest: null

  AppLibrary {
    id: localAppLibrary
    omarchyPath: Quickshell.env("OMARCHY_PATH")
  }

  function openApps() {
    if (root.shell) root.shell.hide("omarchy.menu")
    appGrid.open()
  }

  function closeApps() {
    if (appGrid.opened) appGrid.close()
  }

  // Kept from the dock: omarchy-dock sync-glass adds or removes the dock-glassy
  // toggle as shell.json's dock settings say. Its layer rule is for the shelf's
  // namespace alone, but the toggle also sets the blur the Glassy bar and
  // windows share, so a stale toggle is not only the shelf's.
  Component.onCompleted: Util.execDetached("omarchy-dock sync-glass")

  ShellIpc {
    target: "omarchy.dock"

    // The layout commands call this after changing a workspace's mode. Only
    // the shelf read the layout, so there is nothing to refresh; the target
    // stays so their call keeps being answered.
    function refresh(): void {}
    function apps(): void { appGrid.opened ? appGrid.close() : root.openApps() }
  }

  AppGrid {
    id: appGrid
    appLibrary: localAppLibrary
  }
}
