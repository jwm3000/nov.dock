# nov.dock: a macOS-style Floating Dock for Omarchy

**nov.dock** turns Omarchy's floating workspaces into a desktop that feels at home for anyone coming from macOS. It is a dock with a minimize animation, a Downloads stack, edge snapping that respects the dock, and a handful of fixes for things that get in the way on floating workspaces.

<p align="center"><img src="preview.png" alt="nov.dock on a floating workspace: dock, minimized window and the Downloads stack" width="900"></p>

It replaces Omarchy's built-in dock (it is a clone of `omarchy.dock`) and comes with a small native Hyprland plugin for the parts the shell cannot do on its own.

## Features

### The dock

Pinned and running apps sit side by side, with a dot for every open window. The app grid button opens all apps, and the Downloads stack sits at the end.

<p align="center"><img src="docs/images/dock.png" alt="The dock: apps, a minimized window and the Downloads stack" width="700"></p>

- **Pin apps** by dragging them from the app grid onto the dock, or with a right-click → *Keep in Dock*. Pins are kept in `~/.config/omarchy/shell.json` and survive restarts.
- **Reorder** by dragging icons along the dock.
- **Sharp icons:** for apps that ship only PNG icons (Steam, for example), the dock and the app grid use the largest one rather than whichever size is found first; scalable SVGs are preferred.
- **Web apps without a launcher**, such as ChatGPT from Super + Shift + A, get a slot of their own while they are open, with the site's icon where the icon set has one.
- **Super + click** on an app icon opens a new window of that app, as Cmd + N does on macOS.
- **Right-click on an app** lists its windows (minimized ones marked ↗), and offers a new window, *Minimize to dock*, *Keep in Dock* and *Quit*.
- **Right-click on the apps button** sets the dock's position, the workspace layout, when the dock shows (always, until the first app, or only at the screen edge) and its background (glassy, clear, or auto), as Omarchy's own dock does. The dock can also be dragged by its apps button to another screen edge.
- **Out of the way of tiled windows:** the dock shows on floating workspaces and on an empty tiled one, where it is the way to start something. The first window on a tiled workspace sends it away, and it comes back once the workspace is empty again. It also steps aside while a special workspace such as the scratchpad (Super + S) is open over its screen.
- **Super + Alt + D** turns the dock off, and back on as it was before.
- The dock slides down past the screen edge as it goes, and back up as it comes; a switch of workspace shows or hides it at once.

<p align="center"><img src="docs/images/app-grid.png" alt="The app grid, searchable, with drag to the dock" width="420"> &nbsp; <img src="docs/images/super-click.png" alt="Super + click on an app icon opens a new window" width="420"></p>

### Minimize into the dock (genie effect)

Minimizing a window pours it into the dock in a funnel, like macOS's genie effect: the window bends into a smooth funnel and slides down it into its slot, drawn on the GPU as one continuously curved surface. The window waits there as a snapshot with its app's icon, between the apps and the Downloads stack. A click brings it back out the same way, to exactly where it was.

This works for every way of minimizing: the titlebar button, Super + M and the dock menu.

<p align="center"><img src="docs/images/genie-minimize.gif" alt="A window pouring into the dock (slow motion)" width="420"> &nbsp; <img src="docs/images/genie-restore.gif" alt="A window coming back out of the dock (slow motion)" width="420"><br><sub>Minimize and restore, shown in slow motion</sub></p>

### Downloads stack

Click the Downloads folder and your latest downloads fan out above it, the newest right above the stack, just like on macOS.

- **Icons in your theme's colors:** the Downloads folder in the dock and every file in the stack (text, code, data, documents, spreadsheets, presentations, PDFs, images, audio, video, archives, packages and disk images, fonts, scripts) are drawn like Omarchy's own app icons, in the style of the icon set you use (Papercraft or Arcade) and in the current theme's colors, and they are redrawn with every theme switch. With the Original set, the icon theme's icons are used.
- Images show a thumbnail. The stack keeps its list current in the background, so it opens at once, even the first time.
- A click opens a file straight in its default app, as a double-click in the file browser does. Text files open in your default editor (nvim on a stock Omarchy).
- **Drag a file out** of the stack and drop it into any app that takes files, such as a chat (WhatsApp, Signal), a mail or the file browser, just as from the file browser. The file is copied, never moved, and the stack closes once you drop it.
- The top step opens the Downloads folder, and so does a right-click on the stack.

<p align="center"><img src="docs/images/downloads-fan.png" alt="The Downloads stack fanned out" width="480"></p>

### Snapping that keeps the dock visible

- Drag a window to the **left or right edge** and it fills that half of the screen, stopping just above the dock.
- Drag it **up to the bar** (its lower edge is enough) and it is maximized (not fullscreen): the bar stays, and the dock steps aside until you need it.

The same works from the keyboard, but only while a window on a floating workspace has focus, so apps elsewhere keep these keys:

| Keys | Action |
|---|---|
| Alt + ← / → | Snap to the left / right half |
| Alt + ↑ | Maximize |
| Alt + ↓ | Restore the previous position and size |

<p align="center"><img src="docs/images/snap-halves.png" alt="Two windows snapped to the halves, ending above the dock" width="440"> &nbsp; <img src="docs/images/maximize.png" alt="A maximized window: the bar stays visible" width="440"></p>

### Maximized windows stay maximized

On a floating workspace, a window opening over a maximized one opens at its own size, in front and focused. The maximized window stays maximized behind it, rather than handing its maximized state to the new window or being un-maximized.

### No double titlebars

Apps that draw their own titlebar (Chromium and Google Chrome with their tab strip, PhotoCraft with its header bar) get no second titlebar from hyprbars on floating workspaces.

### Scroll the window under the pointer

As on macOS, you can scroll any window just by pointing at it. Keyboard focus stays where it was, so typing still goes to the focused window, and a click moves focus as usual. This applies to floating workspaces only; tiled workspaces keep their own focus setting.

<p align="center"><img src="docs/images/scroll-under-pointer.png" alt="Keyboard focus on one window while the window under the pointer scrolls" width="700"></p>

### Exposé

Swipe up with three fingers and every window of the workspace flies into a grid, side by side, as in macOS's Exposé. The overview follows your fingers like the workspace swipe: hold it halfway, push it back or carry it on. When you lift them, how far you got decides: from a third of the way on it completes, short of that it goes back to the desktop (and the same, downwards, for leaving). The windows seem to turn into the overview themselves: each preview starts exactly over its window, titlebar included in your theme's colors, while the desktop behind them clears to the wallpaper and dims. The bar stays exactly as it is; the dock stays in place and dims with the rest. The grid keeps each window's proportions and roughly where it was, with a live preview and the app and title below each window.

- **Click a window** to bring it to the front with keyboard focus, maximized windows included.
- **The X on a window's top right corner** closes that window: it pops, bursts into particles, and the others slide up to fill the gap.
- **To leave**, swipe down with three fingers (again following your fingers), press Esc, or click the empty space. Switching workspaces closes it too.
- **From the keyboard**, the arrow keys or Tab pick a window, Enter opens it, and Delete closes it.

It works on every workspace layout: floating, tiling and scrolling. On tiled workspaces the windows have no titlebar, so their previews have none either. The horizontal three-finger swipe stays Omarchy's workspace switch. Exposé is on by default and can be switched off at the top of the bar menu.

<p align="center"><img src="docs/images/expose.png" alt="Exposé: the windows side by side, and a window bursting into particles after its X was pressed" width="760"></p>

### See where Alt + Tab went

On floating workspaces, the window Alt + Tab (or Alt + Shift + Tab) lands on glows briefly: a soft frame in your theme's accent color settles onto its edge, titlebar included, and fades away. Among overlapping windows you can see at a glance where focus went. Omarchy's own window switching is left as it is; the glow is added next to it. It is on by default and can be switched off in the bar menu (*Focus glow*).

### Window borders, on or off, for all windows

A small window icon in the bar opens a switch that turns window borders on or off for every window on floating workspaces, including windows you open later. A new window has no border from its very first frame.

<p align="center"><img src="docs/images/bar-menu.png" alt="The bar menu with the window borders switch" width="420"> &nbsp; <img src="docs/images/borders.png" alt="A window corner with and without the border" width="420"></p>

## Fixes

nov.dock also works around a few problems you run into on floating workspaces:

- **Maximized windows stay behind after Alt + Tab.** Normally, a window focused over a maximized one keeps being drawn on top of it. With nov.dock, when Alt + Tab (or a click) brings a maximized window back, it is in front again.

  <p align="center"><img src="docs/images/alt-tab.png" alt="Before: another window on top. After Alt+Tab: the maximized window is in front" width="700"></p>

- **Screensaver with two monitors.** Hyprland can fade the bar back in on the second monitor, over the fullscreen screensaver. nov.dock keeps the bar and the dock hidden under it on every monitor.

  <p align="center"><img src="docs/images/screensaver.png" alt="The screensaver covering both monitors completely" width="700"></p>

- **Pins that disappeared.** A user plugin cannot read the shell's own config, so a naive dock sees no pins and overwrites them when you pin the next app. nov.dock reads and follows `shell.json` itself.
- **Focus-on-click after switching monitors.** Omarchy's floating mode can be left with the tiled focus setting after focus moves between monitors. nov.dock decides the focus mode from the workspace's saved layout instead.

## Install

Requirements:

- Omarchy 4.6 or newer with Hyprland 0.57 (v1.8.5 is the last release for Omarchy 4.5 with Hyprland 0.56)
- The tools to build the native plugin: `base-devel`, `pkgconf` and the Hyprland headers, which ship with the `hyprland` package
- `python3` with PyGObject (`python-gobject`), `jq` and `gio`, all present on a stock Omarchy

```bash
omarchy plugin add https://github.com/jwm3000/nov.dock --yes
~/.config/omarchy/plugins/nov.dock/install.sh
```

`install.sh` does the following:

1. Builds the native snap plugin for your Hyprland version.
2. Links `hypr/nov-floating-dock.lua` to `~/.config/hypr/nov-floating-dock.lua`.
3. Asks before adding one line, `require("hypr.nov-floating-dock")`, to your `~/.config/hypr/hyprland.lua`. It keeps a backup next to the file. Pass `--yes` to skip the question.
4. Enables the plugin (which replaces the built-in dock) and restarts the shell.

## Update

```bash
omarchy plugin update nov.dock
~/.config/omarchy/plugins/nov.dock/install.sh
```

Run `install.sh` again after every Hyprland update too: the native plugin only loads into the Hyprland version it was built for.

## Remove

```bash
~/.config/omarchy/plugins/nov.dock/uninstall.sh
omarchy plugin remove nov.dock
```

`uninstall.sh` does the following:

- Unloads the native plugin.
- Removes the hook link.
- Asks before removing the `require` line from `hyprland.lua`, keeping a backup.

The built-in Omarchy dock comes back once nov.dock is removed. The only state nov.dock keeps is `~/.local/state/nov-dock/` (the borderless, focus glow and Exposé switches), which you can delete.

## How it is built

| Path | What |
|---|---|
| `manifest.json`, `*.qml`, `DockModel.js`, `i18n/` | The shell plugin (dock, app grid, Downloads stack, bar widget, `GenieOverlay.qml` for the minimize animation, `FocusGlow.qml` for the Alt + Tab glow, `ExposeOverlay.qml` for Exposé) |
| `icons/` | Templates for the Downloads folder and file icons, one folder per Omarchy icon set; `icons/build.py` draws the file kinds (the folder and PDF are drawn by hand). `install.sh` links them into `~/.config/omarchy/icons/<set>/`, and Omarchy draws them in the theme's colors |
| `shaders/` | The genie effect's vertex and fragment shaders, with the compiled `.qsb` files the dock loads. `build.sh` recompiles them with Qt's `qsb`; only needed after editing them |
| `desktop.py` | Helper for window state, borders, downloads and new windows |
| `native/` | The Hyprland plugin (C++): edge snapping, Super + click on the dock, the Alt + Tab and screensaver fixes. Build with `make`, test with `make test` |
| `hypr/nov-floating-dock.lua` | Loads the native plugin, sets up Alt + arrow keys, the Exposé swipes, the Alt + Tab glow, the border rule and scrolling under the pointer |
| `tests/` | `python3 -m unittest tests/test_desktop.py`, plus live smoke and visual tests |

German and English translations are included.

## License

MIT, see [LICENSE](LICENSE). The native snap plugin builds on [omarchy-windows-snap](native/LICENSE.snap) by rawritude (MIT).
