import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "DockModel.js" as DockModel

// One screen's dock. Mapped only while this screen is on a workspace that has
// one, so a session with the tiled dock turned off holds no live layer surface
// and dmabuf swapchain on its tiled workspaces. Under a fullscreen window it
// stays mapped and as it was, since the compositor keeps it out of sight:
// mapping it again would bring the dock in several frames late on the way
// back to a workspace that shows it.
PanelWindow {
  id: window
  visible: window.present
  // Right-to-left languages read this window mirrored.
  Binding { target: window.contentItem; property: "LayoutMirroring.enabled"; value: Commons.I18n.rightToLeft }
  Binding { target: window.contentItem; property: "LayoutMirroring.childrenInherit"; value: true }


  property var dock: null
  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }
  property bool downloadsOpen: false

  readonly property string position: dock ? dock.position : "bottom"
  readonly property bool vertical: dock ? dock.vertical : false
  readonly property var monitor: Hyprland.monitorFor(screen)
  readonly property var workspace: monitor ? monitor.activeWorkspace : null
  readonly property int workspaceId: workspace ? workspace.id : -1
  // The most fullscreen window on the workspace, as Hyprland counts it: 1 is
  // maximized, and 2 or 3 fullscreen.
  readonly property int fullscreenMode: currentFullscreenMode()

  function currentFullscreenMode() {
    var mode = 0
    var toplevels = Hyprland.toplevels.values
    for (var i = 0; i < toplevels.length; i++) {
      var toplevel = toplevels[i]
      if (!toplevel.workspace || toplevel.workspace.id !== workspaceId) continue
      var ipc = toplevel.lastIpcObject
      mode = Math.max(mode, ipc && ipc.fullscreen ? ipc.fullscreen : 0)
    }
    return mode
  }

  // Whether a fullscreen window is over the dock, worked out afresh: asked in
  // the middle of a switch of workspace, the properties above may not have
  // caught up with it yet.
  function covered() {
    return currentFullscreenMode() >= 2
  }
  readonly property bool floating: !!dock && dock.isFloating(workspaceId)
  // Whether the workspace has a window on it. One minimized to the dock waits
  // on a workspace of its own, so it does not count.
  readonly property bool occupied: {
    var toplevels = Hyprland.toplevels.values
    for (var i = 0; i < toplevels.length; i++) {
      if (toplevels[i].workspace && toplevels[i].workspace.id === workspaceId) return true
    }
    return false
  }
  // An auto dock is glassy once its workspace has a window, and clear on
  // the wallpaper of an empty one.
  readonly property bool glassy: !!dock && (dock.background === "glassy" || (dock.background === "auto" && occupied))
  // On floating workspaces, and on an empty tiled one, where it is the way to
  // start something; the first window on a tiled workspace sends it away.
  // Super+S's scratchpad (any special workspace) over this screen hides it.
  readonly property bool specialShown: !!dock && !!monitor && dock.specialShownOn(monitor.name)
  readonly property bool switchedOn: !!dock && dock.visibility !== "off"
  readonly property bool wanted: switchedOn && !specialShown && (floating || (workspaceId >= 1 && !occupied))
  readonly property bool present: !!dock && (wanted || stowing)
  readonly property bool shown: present && fullscreenMode < 2

  // Turned off (Super+Alt+D), or sent away by a tiled workspace's first
  // window, the dock slides down past its edge, fading a little as it goes,
  // and is only unmapped once it is out of sight; it comes back up the same
  // way. A switch of workspace or the scratchpad shows or hides it at once:
  // it slides only for a change on the workspace it is already on.
  property bool stowing: false
  readonly property real stowDistance: slotSize + gap * 2 + Style.space(16)
  property real stow: 0
  property int stowWorkspace: -1
  property bool stowSpecial: false

  onWantedChanged: {
    stowMotion.stop()
    var animate = stowWorkspace === workspaceId && stowSpecial === specialShown && !covered()
    stowWorkspace = workspaceId
    stowSpecial = specialShown
    if (!wanted) {
      if (!animate || stow >= stowDistance) { stowing = false; stow = stowDistance; return }
      window.closeMenu()
      stowing = true
      stowMotion.to = stowDistance
      stowMotion.duration = Style.duration(260)
      stowMotion.easing.type = Easing.InCubic
      stowMotion.start()
    } else {
      stowing = false
      if (!animate) { stow = 0; return }
      stowMotion.to = 0
      stowMotion.duration = Style.duration(340)
      stowMotion.easing.type = Easing.OutCubic
      stowMotion.start()
    }
  }
  // A switch that leaves the dock as it was still moves it to the new
  // workspace, once the switch has settled.
  onSpecialShownChanged: Qt.callLater(function() { window.stowSpecial = window.specialShown })

  NumberAnimation {
    id: stowMotion
    target: window
    property: "stow"
    onFinished: if (!window.wanted) window.stowing = false
  }
  // A hidden dock waits off screen until the pointer reaches its edge, and
  // stays while the pointer, a menu, or a drag still needs it. As it comes, the
  // dock stays out on an empty workspace, where it is the way to start
  // something, and hides once the workspace has a window. It can also be set to
  // stay out always or to hide always. A maximized window hides it either way,
  // so it can still be called up.
  readonly property bool autohide: !!dock && (dock.visibility === "hidden" || fullscreenMode === 1 || (dock.visibility === "first-app" && occupied))
  property bool revealed: false
  readonly property bool menuOpen: menuItem !== null || settingsMenu || downloadsOpen
  readonly property bool tucked: autohide && !(revealed || menuOpen || dragging || movingDock || holdOpen || insertIndex >= 0)
  readonly property bool contentShown: shown && !tucked

  readonly property int gap: Style.spacing.xs
  readonly property int iconSize: Math.round(36 * Style.fontScale)
  // Each slot includes the gap at the screen edge. These offsets keep the
  // icons and shelf inset when the extra space comes before them.
  readonly property int iconInset: Style.spacing.md
  readonly property int slotSize: iconSize + iconInset * 2
  readonly property int leftInset: position === "left" ? gap : 0
  readonly property int topInset: position === "top" ? gap : 0
  // An app that is starting pulses down to this.
  readonly property real pulseOpacity: 0.7
  // Room inward of the dock for its menus: the tallest, the apps button's,
  // has five rows.
  // Room above the dock for the Downloads stack, or a menu if that is taller.
  readonly property int popupRoom: Math.max(Style.space(500), menu.height + gap * 2)
  // A submenu opens beside the menu, which a vertical dock needs the width for.
  // It is as wide as the widest choice any of the submenus holds, so none is
  // clipped by the window, and the window does not resize as one opens.
  readonly property int submenuRoom: Math.max(Style.space(140), Math.ceil(submenu.widestOf(false))) + Style.spacing.sm * 2 + Style.normalBorderWidth * 2 + gap
  // Icons pop away from the screen edge.
  readonly property int popOrigin: position === "top" ? Item.Top
    : position === "left" ? Item.Left
    : position === "right" ? Item.Right
    : Item.Bottom

  // The app being dragged along the dock, how far the pointer has taken it,
  // and the slot it would land in.
  property int dragIndex: -1
  property int dropIndex: -1
  property real dragOffset: 0
  readonly property bool dragging: dragIndex >= 0
  // Off while a drop resets the slots: they snap to where the reorder puts
  // them rather than sliding back from where they stepped aside. Set before
  // the drag state changes, so the slots never see the reset animated.
  property bool animateShifts: true
  // After a drop the slots have moved under a pointer that has not, so what
  // they think is hovered is stale until it moves again.
  property bool hoverStale: false
  property point dropPoint
  // Where an app dragged in from the app grid would land, or -1.
  property int insertIndex: -1
  // The apps button dragged toward another screen edge moves the dock there,
  // to any edge but the bar's.
  property bool movingDock: false
  // A dock that has just moved stays out a moment, auto-hide or not, so it is
  // seen to have arrived rather than vanishing as it lands.
  property bool holdOpen: false

  function holdOpenBriefly() {
    window.holdOpen = true
    holdTimer.restart()
  }

  // A move asked for here: by the drag or the Position menu. The saved
  // position lands a moment later, so the dock is held open from the request
  // and again from its arrival. A position that arrives unasked, as the saved
  // one does at startup, holds nothing open.
  property bool moveRequested: false

  function moveTo(edge) {
    window.moveRequested = true
    window.holdOpenBriefly()
    Util.execDetached("omarchy-dock position " + edge)
  }

  onPositionChanged: {
    if (!window.moveRequested) return
    window.moveRequested = false
    window.holdOpenBriefly()
  }

  Timer {
    id: holdTimer
    interval: 1000
    onTriggered: {
      window.holdOpen = false
      if (window.autohide) hideTimer.restart()
    }
  }

  // The edge the pointer is nearest while the dock is dragged, shown by the
  // outline that previews the move.
  function trackMove(point) {
    if (!window.dock) return
    window.dock.moveScreen = window.screen
    window.dock.moveLength = window.vertical ? body.height : body.width
    window.dock.moveThickness = window.slotSize
    window.dock.moveEdge = DockModel.nearestEdge(point.x, point.y, window.screen.width, window.screen.height, window.barEdge)
  }

  function endMove() {
    window.movingDock = false
    if (!window.dock) return
    window.dock.moveEdge = ""
    window.dock.moveScreen = null
  }
  // The bar's edge, which the dock keeps off. A hidden bar holds none.
  readonly property string barEdge: dock && dock.shell && dock.shell.bar && !dock.shell.bar.barHidden ? String(dock.shell.bar.position || "top") : ""

  // Where this window sits on its screen, which a point from the app grid's
  // fullscreen surface is given in: against its edge, clear of the space
  // other surfaces such as the bar reserve. Hyprland lists that space as
  // left, top, right, bottom.
  function origin() {
    var reserved = monitor && monitor.lastIpcObject && monitor.lastIpcObject.reserved ? monitor.lastIpcObject.reserved : [0, 0, 0, 0]
    var left = reserved[0] || 0, top = reserved[1] || 0, right = reserved[2] || 0, bottom = reserved[3] || 0
    var x = window.position === "right" ? screen.width - right - window.width : left
    var y = window.position === "bottom" ? screen.height - bottom - window.height : top
    return Qt.point(x, y)
  }

  // An app from the app grid lands where the pointer is, once it is over the
  // dock or close to it on the inward side.
  function moveExternalDrag(screenX, screenY) {
    var at = window.origin()
    var point = Qt.point(screenX - at.x - body.x, screenY - at.y - body.y)
    var reach = window.slotSize
    var along = window.vertical ? point.y : point.x
    var across = window.vertical ? point.x : point.y
    var length = window.vertical ? body.height : body.width
    var depth = window.vertical ? body.width : body.height
    var near = along >= -window.slotSize && along <= length + window.slotSize && across >= -reach && across <= depth + reach
    if (window.shown && window.autohide && near) window.revealed = true
    window.insertIndex = window.shown && near ? window.slotIndexAt(point) : -1
  }

  function dropExternalDrag(screenX, screenY, key) {
    window.moveExternalDrag(screenX, screenY)
    window.settleShifts()
    if (window.insertIndex >= 0 && key && window.dock) window.dock.pinAt(key, window.insertIndex)
    window.endExternalDrag()
  }

  function endExternalDrag() {
    window.insertIndex = -1
    if (window.autohide) hideTimer.restart()
  }

  // A Super+click on the dock, in screen coordinates: opens a new window of
  // the app under the pointer. The apps and downloads buttons act as clicked.
  function superClick(screenX, screenY) {
    if (!window.contentShown || !window.dock) return
    var at = window.origin()
    var point = Qt.point(screenX - at.x - body.x, screenY - at.y - body.y)
    var along = window.vertical ? point.y : point.x
    var across = window.vertical ? point.x : point.y
    var depth = window.vertical ? body.width : body.height
    if (across < 0 || across > depth) return
    var slot = Math.floor(along / window.slotSize)
    var count = window.dock.itemModel.count
    var minimized = minimizedRepeater.count
    if (slot !== count + minimized + 1) window.closeMenu()
    if (slot === 0) window.dock.openApps()
    else if (slot >= 1 && slot <= count) window.dock.newWindow(window.dock.itemFor(window.dock.itemModel.get(slot - 1).key))
    else if (slot > count && slot <= count + minimized) minimizedRepeater.itemAt(slot - count - 1).restore()
    else if (slot === count + minimized + 1) window.toggleDownloads()
  }

  // The slot a point along the dock falls before, counting from the first app,
  // which comes after the apps button.
  function slotIndexAt(point) {
    var along = window.vertical ? point.y : point.x
    var first = window.slotSize
    var count = window.dock ? window.dock.itemModel.count : 0
    return Math.max(0, Math.min(count, Math.round((along - first) / window.slotSize)))
  }
  property var menuItem: null
  property Item menuSlot: null
  // The apps button's menu: where the dock sits, the layout, and when the dock
  // is out. Each opens its choices in a submenu beside it, on hover as a menu
  // bar's do, or on a click.
  property bool settingsMenu: false
  property string openSubmenu: ""
  // Whether the submenu opens on the near side of the menu, for the rows'
  // marks to point that way.
  readonly property bool submenuBefore: submenu.x < menu.x

  onWorkspaceIdChanged: {
    if (dock) dock.readMode(workspaceId)
    Qt.callLater(function() { window.stowWorkspace = window.workspaceId })
  }
  onShownChanged: {
    if (shown) return
    closeMenu()
    endMove()
    window.revealed = false
  }
  Component.onCompleted: {
    if (dock) dock.readMode(workspaceId)
    stowWorkspace = workspaceId
    stowSpecial = specialShown
    stow = wanted ? 0 : stowDistance
  }

  function openMenu(item, slot) {
    window.downloadsOpen = false
    window.settingsMenu = false
    window.menuItem = item
    window.menuSlot = slot
  }

  // A window title short enough for the app menu.
  function shortTitle(title) {
    return title.length > 48 ? title.slice(0, 47) + "…" : title
  }

  function openSettingsMenu(slot) {
    window.downloadsOpen = false
    window.menuItem = null
    window.openSubmenu = ""
    window.settingsMenu = true
    window.menuSlot = slot
  }

  // The layout picked here goes to the workspace the dock is on and becomes
  // the default every workspace uses, as under Appearance > Workspace Layout.
  // Other workspaces with windows on them keep the layout they have. The
  // layout commands act on the focused workspace, so a choice on another
  // screen's dock focuses that screen first. The default is saved only when
  // it changes, as saving it reloads Hyprland, and not at all for a workspace
  // that cannot take a layout, such as a named one.
  function setLayout(mode) {
    var command = "omarchy-hyprland-workspace-layout-toggle " + mode
      + " && if [[ $(omarchy-hyprland-workspace-layout-default) != \"" + mode + "\" ]]; then omarchy-hyprland-workspace-layout-default " + mode + "; fi"
    if (window.monitor && !window.monitor.focused)
      command = "hyprctl dispatch " + Util.shellQuote("hl.dsp.focus({ monitor = \"" + window.monitor.name + "\" })") + " >/dev/null && { " + command + "; }"
    Util.execDetached(command)
  }

  function settleShifts() {
    window.animateShifts = false
    Qt.callLater(function() { window.animateShifts = true })
  }

  function endDrag() {
    window.settleShifts()
    window.hoverStale = true
    window.dragIndex = -1
    window.dropIndex = -1
    window.dragOffset = 0
  }

  function closeMenu() {
    window.downloadsOpen = false
    window.menuItem = null
    window.settingsMenu = false
    window.openSubmenu = ""
    window.menuSlot = null
    if (window.autohide) hideTimer.restart()
  }

  function toggleDownloads() {
    var wasOpen = window.downloadsOpen
    window.closeMenu()
    window.downloadsOpen = !wasOpen
    if (window.downloadsOpen) {
      window.revealed = true
      window.dock.refreshDownloads()
    }
  }

  // Places the menu inward of the dock, centered on a slot.
  function popupX(slot, popup) {
    if (!slot) return 0
    var center = slot.mapToItem(window.contentItem, slot.width / 2, 0).x
    if (window.position === "left") return body.x + body.width + window.gap
    if (window.position === "right") return body.x - window.gap - popup.width
    return Math.max(window.gap, Math.min(window.width - popup.width - window.gap, center - popup.width / 2))
  }

  // A submenu sits beside the menu, away from the dock, with its first row
  // level with the row that opened it, as far as the room inward of the dock
  // allows. It overlaps the menu by a border, as macOS's do, so the two share
  // one edge rather than standing a sliver apart.
  function submenuX(popup) {
    var after = menu.x + menu.width - Style.normalBorderWidth
    var before = menu.x - popup.width + Style.normalBorderWidth
    if (window.position === "left") return after
    if (window.position === "right") return before
    if (Commons.I18n.rightToLeft) return before >= window.gap ? before : after
    return after + popup.width <= window.width - window.gap ? after : before
  }

  function submenuY(row, popup) {
    if (!row) return 0
    var top = menu.y + menuColumn.y + row.y - popup.contentTopInset
    var low = window.position === "top" ? body.y + body.height + window.gap : window.gap
    var high = window.position === "bottom" ? body.y - window.gap - popup.height : window.height - popup.height - window.gap
    return Math.max(low, Math.min(high, top))
  }

  function popupY(slot, popup) {
    if (!slot) return 0
    var center = slot.mapToItem(window.contentItem, 0, slot.height / 2).y
    if (window.position === "top") return body.y + body.height + window.gap
    if (window.position === "bottom") return body.y - window.gap - popup.height
    return Math.max(window.gap, Math.min(window.height - popup.height - window.gap, center - popup.height / 2))
  }

  color: "transparent"
  WlrLayershell.namespace: "omarchy-dock"
  WlrLayershell.layer: WlrLayer.Top
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
  // Kept clear of the bar's reserved edge, without reserving one of its own:
  // floating windows go where they are put.
  exclusionMode: ExclusionMode.Normal
  exclusiveZone: 0

  anchors {
    top: window.position !== "bottom"
    bottom: window.position !== "top"
    left: window.position !== "right"
    right: window.position !== "left"
  }

  implicitWidth: window.vertical ? window.gap + window.slotSize + window.popupRoom + window.submenuRoom : 0
  implicitHeight: window.vertical ? 0 : window.gap + window.slotSize + window.popupRoom

  mask: Region {
    item: window.contentShown ? body : null

    Region { item: window.shown && window.autohide ? edgeTrigger : null }
    Region { item: menu.visible ? menu : null }
    Region { item: downloadsFan.visible ? downloadsFan : null }
    Region { item: submenu.visible ? submenu : null }
  }

  onAutohideChanged: window.revealed = false

  Timer {
    id: hideTimer
    // Long enough to cross a gap between the edge and the icons, no longer.
    interval: 150
    onTriggered: {
      if (!bodyHover.hovered && !edgeHover.hovered && !window.menuOpen && !window.dragging && !window.movingDock && !window.holdOpen) window.revealed = false
    }
  }

  // The zone that brings an auto-hidden dock back and keeps it out. Tucked, it
  // is a strip along the screen edge, running past both ends of the dock so a
  // pointer aimed at the last icon still lands in it. Out, it reaches around
  // the dock by half its depth, so a pointer straying just off the icons does
  // not send the dock away.
  Item {
    id: edgeTrigger

    readonly property int margin: Math.round((window.slotSize + window.gap) / 2)
    readonly property int depth: window.tucked ? (window.gap + Style.spacing.xxs) * 2 : window.gap + window.slotSize + margin
    readonly property int length: (window.vertical ? body.height : body.width) + margin * 2

    x: window.position === "left" ? 0 : window.position === "right" ? window.width - depth : body.x - margin
    y: window.position === "top" ? 0 : window.position === "bottom" ? window.height - depth : body.y - margin
    width: window.vertical ? depth : length
    height: window.vertical ? length : depth

    HoverHandler {
      id: edgeHover
      onHoveredChanged: {
        if (hovered) window.revealed = true
        else hideTimer.restart()
      }
    }
  }

  HyprlandFocusGrab {
    active: window.menuOpen
    windows: [window]
    onCleared: window.closeMenu()
  }

  // A glassy dock stands its icons on a see-through shelf of the theme's
  // background, which Hyprland blurs behind (the dock-glassy toggle, as for a
  // glassy bar); a clear one leaves them bare on whatever is under them. An
  // auto dock goes by its workspace having a window and not by what the
  // dock is over: any choice made by that was wrong on some window.
  //
  // The shelf belongs to the dock, and slides and dims with it. It wraps the
  // icons and not the slots the icons sit in, so it is slim and stands clear
  // of the screen edge, with more room past the ends than across: equal
  // room looks tighter at the ends, where the icons' own shapes fall away.
  // Along a side it is as wide as the slots: icons are as wide as they get
  // more often than as tall, and a slim shelf pinches them.
  Rectangle {
    readonly property int inset: window.iconInset - Style.spacing.sm
    readonly property int past: Style.spacing.xxs

    id: shelf

    // The window that makes an auto dock glassy can also send the dock
    // off, and the shelf would flash onto it as it left. A dock on its way out
    // stays as it was, and has the shelf the next time it comes. Asked once
    // everything the window changes has settled, in whichever order the
    // bindings update.
    property bool on: false
    readonly property bool leaving: window.tucked && body.tuck < body.tuckTarget

    function place() {
      if (!(window.glassy && leaving)) on = window.glassy
    }

    onLeavingChanged: place()
    Component.onCompleted: place()

    Connections {
      target: window
      function onGlassyChanged() { Qt.callLater(shelf.place) }
    }

    visible: on && window.present && body.tuck < window.slotSize + window.gap
    opacity: body.opacity
    color: Util.alpha(Commons.Color.background, 0.35)
    radius: Math.round(window.slotSize * 0.2)
    x: window.vertical ? body.x + window.leftInset : body.x - past
    y: window.vertical ? body.y - past : body.y + window.topInset + inset
    width: window.vertical ? window.slotSize : body.width + past * 2
    height: window.vertical ? body.height + past * 2 : window.slotSize - inset * 2
  }

  Item {
    id: body

    // Dimmed while the dock is being dragged to another edge, and fading a
    // little as it slides off when turned off.
    opacity: (window.movingDock ? 0.45 : 1) * (1 - 0.6 * Math.min(1, window.stow / window.stowDistance))
    Behavior on opacity { enabled: !stowMotion.running; NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }

    // The strip keeps its order in every language, like the bar: drags and
    // drops reckon slots along x from the first app. Only the menu mirrors.
    LayoutMirroring.enabled: false
    LayoutMirroring.childrenInherit: true

    width: slots.implicitWidth
    height: slots.implicitHeight
    // How far the dock is tucked past its edge. Auto-hide slides it, but only
    // on the workspace it was already out on: a dock that was not shown, or
    // one arriving with a switch of workspace, is where it belongs at once.
    // Switching happens all day, and a dock sliding off as the windows come
    // in says nothing about where either went.
    readonly property real tuckTarget: window.tucked ? window.slotSize + window.gap : 0
    property real tuck: 0
    // The workspace the dock has been placed on. It follows a switch only
    // once everything the switch changes has settled, so whatever comes of
    // the switch finds the two apart, in whichever order the bindings update.
    property int tuckWorkspace: -1

    // Under a fullscreen window the dock is out of sight and stays where it
    // was on the workspace before. The compositor brings a layer it hid back
    // as last drawn, some frames before the shell can draw it again, and the
    // workspace gone back to is most often the one just left: tucked here, the
    // wallpaper would stand without its dock for those frames.
    function placeTuck() {
      if (window.covered()) return
      tuckMotion.stop()
      if (window.present && tuckWorkspace === window.workspaceId) {
        tuckMotion.to = tuckTarget
        tuckMotion.start()
      } else {
        tuck = tuckTarget
      }
    }

    function catchUpTuck() {
      if (window.covered()) return
      tuckMotion.stop()
      tuck = tuckTarget
    }

    function settleWorkspace() {
      tuckWorkspace = window.workspaceId
    }

    onTuckTargetChanged: placeTuck()
    Component.onCompleted: {
      settleWorkspace()
      tuck = tuckTarget
    }

    Connections {
      target: window
      function onWorkspaceIdChanged() { Qt.callLater(body.settleWorkspace) }
      function onShownChanged() { body.catchUpTuck() }
    }

    // Tucking away is quicker than coming back, though not so quick that the
    // dock seems to vanish rather than slide off. A gentler curve than
    // Style.easeOut, which crosses the short slide in a frame or two.
    NumberAnimation {
      id: tuckMotion
      target: body
      property: "tuck"
      duration: Style.duration(tuckMotion.to > 0 ? 156 : 180)
      easing.type: Easing.OutCubic
    }

    readonly property real slide: tuck + window.stow
    x: window.position === "left" ? -slide
      : window.position === "right" ? window.width - width + slide
      : Math.round((window.width - width) / 2)
    y: window.position === "top" ? -slide
      : window.position === "bottom" ? window.height - height + slide
      : Math.round((window.height - height) / 2)

    HoverHandler {
      id: bodyHover
      onHoveredChanged: if (!hovered && window.autohide) hideTimer.restart()
      // Only a real move clears it: the release itself reports the pointer too.
      onPointChanged: {
        if (!window.hoverStale || window.dragging) return
        var at = point.position
        if (Math.hypot(at.x - window.dropPoint.x, at.y - window.dropPoint.y) > Style.space(4)) window.hoverStale = false
      }
    }

    Grid {
      id: slots
      anchors.centerIn: parent
      columns: window.vertical ? 1 : appRepeater.count + minimizedRepeater.count + 2

      AppsSlot {}

      Repeater {
        id: appRepeater
        model: window.dock ? window.dock.itemModel : null

        delegate: AppSlot {}
      }

      // Minimized windows, oldest first, between the apps and Downloads.
      Repeater {
        id: minimizedRepeater
        model: window.dock ? window.dock.minimizedModel : null
        delegate: MinimizedSlot {}
      }

      Slot {
        id: downloadsSlot
        mouse.onClicked: function(event) {
          if (event.button === Qt.RightButton && window.dock.downloadsUri) {
            Quickshell.execDetached(["gio", "open", window.dock.downloadsUri])
            window.closeMenu()
            return
          }
          window.toggleDownloads()
        }
        DockSeparator { visible: minimizedRepeater.count === 0 }
        Image {
          id: downloadsIcon
          x: window.leftInset + window.iconInset
          y: window.topInset + window.iconInset
          width: window.iconSize; height: window.iconSize
          sourceSize: Qt.size(width * 2, height * 2)
          // The icon set's Downloads folder, drawn in the theme's colors, or
          // the icon theme's where the set has none (the Original set).
          source: window.dock && window.dock.appLibrary ? window.dock.appLibrary.iconSource(["nov-dock-downloads", "folder-download"])
            : Quickshell.iconPath("folder-download", true)
          fillMode: Image.PreserveAspectFit
          scale: downloadsSlot.hovered || window.downloadsOpen ? 1.15 : 1
          Behavior on scale { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }
        }
        Text {
          x: window.leftInset + window.iconInset + (window.iconSize - width) / 2
          y: window.topInset + window.iconInset + (window.iconSize - height) / 2
          textFormat: Text.PlainText
          text: "↓"
          font.pixelSize: window.iconSize * 0.55
          color: Commons.Color.bar.text
          visible: String(downloadsIcon.source) === ""
        }
      }
    }
  }

  // The line between the apps and what follows them: minimized windows and
  // Downloads. It sits on the leading edge of the first of those slots.
  component DockSeparator: Rectangle {
    x: window.vertical ? window.leftInset + window.iconInset : 0
    y: window.vertical ? 0 : window.topInset + window.iconInset
    width: window.vertical ? window.iconSize : 1
    height: window.vertical ? 1 : window.iconSize
    color: Commons.Color.bar.text
    opacity: 0.25
  }

  // A minimized window: a snapshot of it, with its app's icon on the corner.
  // A click brings it back out, through the genie.
  component MinimizedSlot: Slot {
    id: minSlot
    required property int index
    required property string address
    readonly property var modelData: window.dock ? window.dock.minimizedFor(address) : null
    readonly property bool pouring: window.genieAddress === address

    DockSeparator { visible: minSlot.index === 0 }

    function restore() {
      if (!minSlot.modelData) return
      window.closeMenu()
      window.dock.bringForward({ address: "0x" + minSlot.address, minimized: true, toplevel: minSlot.modelData.toplevel })
    }

    mouse.onClicked: function(event) {
      if (!minSlot.modelData) return
      if (event.button === Qt.RightButton) {
        var app = window.dock.itemFor(minSlot.modelData.key)
        if (app) window.openMenu(app, minSlot)
        return
      }
      minSlot.restore()
    }

    Item {
      id: thumbBox
      x: window.leftInset + window.iconInset
      y: window.topInset + window.iconInset
      width: window.iconSize
      height: window.iconSize
      scale: minSlot.hovered ? 1.15 : 1
      transformOrigin: window.popOrigin
      opacity: minSlot.pouring ? 0 : 1
      Behavior on scale { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }
      Behavior on opacity { NumberAnimation { duration: Style.duration(140) } }

      ScreencopyView {
        id: thumb
        readonly property real aspect: sourceSize.height > 0 ? sourceSize.width / sourceSize.height : 1.6
        anchors.centerIn: parent
        width: aspect >= 1 ? parent.width : parent.height * aspect
        height: aspect >= 1 ? parent.width / aspect : parent.height
        captureSource: minSlot.modelData ? minSlot.modelData.toplevel : null
        live: false
      }
      Rectangle {
        anchors.fill: thumb
        color: "transparent"
        border.width: 1
        border.color: Qt.rgba(Commons.Color.bar.text.r, Commons.Color.bar.text.g, Commons.Color.bar.text.b, 0.25)
        radius: 2
      }
      Image {
        width: Math.round(window.iconSize * 0.45); height: width
        anchors.right: parent.right; anchors.bottom: parent.bottom
        anchors.rightMargin: -Math.round(width * 0.2); anchors.bottomMargin: -Math.round(width * 0.2)
        sourceSize: Qt.size(width * 2, height * 2)
        source: window.dock && minSlot.modelData ? window.dock.iconFor({ key: minSlot.modelData.key }) : ""
        fillMode: Image.PreserveAspectFit
        smooth: true
        mipmap: true
      }
    }
  }

  // Exposé, on this screen.
  ExposeOverlay {
    id: exposeOverlay
    screen: window.screen
    wallpaperPath: window.dock ? window.dock.wallpaperPath : ""
    // A theme change brings a new wallpaper: look again after each Exposé.
    onFinished: if (window.dock) window.dock.refreshWallpaper()
    // The picked window is raised while Exposé still hides the windows, so
    // they are stacked as shown once it is gone.
    onChose: function(address) {
      if (address && window.dock) window.dock.exposeChoose(address, exposeOverlay.windows)
    }
    onCloseWindow: function(address) {
      var target = String(address || "")
      if (target.indexOf("0x") !== 0) target = "0x" + target
      if (/^0x[0-9a-fA-F]+$/.test(target))
        Quickshell.execDetached(["hyprctl", "dispatch", "hl.dsp.window.close({ window = \"address:" + target + "\" })"])
    }
  }
  function exposeGestureBegin() { exposeOverlay.gestureBegin() }
  function exposeGestureMove(travel) { exposeOverlay.gestureMove(travel) }
  function exposeGestureEnd(cancelled) { exposeOverlay.gestureEnd(cancelled) }
  function prepareExpose(list, titlebar, reserved) { exposeOverlay.prepare(list, titlebar, window.exposeHoles(reserved)) }
  function showPreparedExpose() { window.closeMenu(); exposeOverlay.show(null, null, null, true) }
  function discardExpose() { exposeOverlay.discard() }
  function openExpose(list, titlebar, interactive, reserved) {
    window.closeMenu()
    exposeOverlay.show(list, titlebar, window.exposeHoles(reserved), interactive === true)
  }
  // The bar's reserved strip and the dock stay visible through Exposé.
  function exposeHoles(fresh) {
    var holes = []
    var reserved = fresh && fresh.length === 4 ? fresh
      : (monitor && monitor.lastIpcObject && monitor.lastIpcObject.reserved ? monitor.lastIpcObject.reserved : [0, 0, 0, 0])
    exposeOverlay.reserved = reserved
    var w = window.screen.width, h = window.screen.height
    if (reserved[1] > 0) holes.push(Qt.rect(0, 0, w, reserved[1]))
    if (reserved[3] > 0) holes.push(Qt.rect(0, h - reserved[3], w, reserved[3]))
    if (reserved[0] > 0) holes.push(Qt.rect(0, 0, reserved[0], h))
    if (reserved[2] > 0) holes.push(Qt.rect(w - reserved[2], 0, reserved[2], h))
    if (window.contentShown) {
      var at = window.origin()
      holes.push(Qt.rect(at.x + body.x - 6, at.y + body.y - 6, body.width + 12, body.height + 12))
    }
    return holes.slice(0, 3)
  }
  function closeExpose() { exposeOverlay.leave("") }
  function exposeOpen() { return exposeOverlay.open }

  // The glow around the window Alt+Tab focused, on this screen.
  FocusGlow {
    id: focusGlowOverlay
    screen: window.screen
  }
  function focusGlow(globalRect, radius) {
    focusGlowOverlay.play(window.toScreen(globalRect), radius)
  }

  // The genie into and out of the dock, on this screen.
  property string genieAddress: ""
  GenieOverlay {
    id: genie
    screen: window.screen
    edge: window.position
  }

  // A slot's rectangle in screen coordinates, as the genie needs it.
  function slotScreenRect(slot) {
    if (!slot) return null
    var at = window.origin()
    return Qt.rect(at.x + body.x + slots.x + slot.x + window.leftInset + window.iconInset, at.y + body.y + slots.y + slot.y + window.topInset + window.iconInset,
                   window.iconSize, window.iconSize)
  }
  function minimizedSlotRect(address) {
    for (var i = 0; i < minimizedRepeater.count; i++) {
      var slot = minimizedRepeater.itemAt(i)
      if (slot && slot.address === address) return window.slotScreenRect(slot)
    }
    return window.slotScreenRect(downloadsSlot)
  }
  function toScreen(globalRect) {
    return Qt.rect(globalRect.x - window.screen.x, globalRect.y - window.screen.y, globalRect.width, globalRect.height)
  }

  // titlebar: hyprbars' titlebar to draw over the window's copy, or null.
  function genieMinimize(toplevel, address, globalRect, titlebar) {
    if (!window.shown) return
    window.revealed = true
    window.genieAddress = address
    genie.play(toplevel, window.toScreen(globalRect), function() { return window.minimizedSlotRect(address) }, false, titlebar, function() {
      window.genieAddress = ""
      if (window.autohide) hideTimer.restart()
    })
  }

  function genieRestore(toplevel, address, globalRect, done, titlebar) {
    if (!window.shown) { done(); return }
    window.genieAddress = address
    var slotRect = window.minimizedSlotRect(address)
    genie.play(toplevel, window.toScreen(globalRect), function() { return slotRect }, true, titlebar, function() {
      window.genieAddress = ""
      done()
    })
  }

  component Slot: Item {
    id: slot

    // Only the dragged icon is lifted while a drag is on; none of the others
    // pop as it passes over them.
    property bool hovered: mouse.containsMouse && !window.hoverStale && !window.dragging
    property bool pressed: mouse.pressed
    property alias mouse: mouse

    width: window.slotSize + (window.vertical ? window.gap : 0)
    height: window.slotSize + (window.vertical ? 0 : window.gap)

    MouseArea {
      id: mouse
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
    }
  }

  component AppsSlot: Slot {
    id: appsSlot

    property real displayedShift: window.insertIndex >= 0 ? -window.slotSize / 2 : 0
    property point pressPoint
    property bool dragged: false

    mouse.cursorShape: window.movingDock ? Qt.ClosedHandCursor : Qt.PointingHandCursor

    // Where the pointer is on the screen, which the dock's edge is chosen by.
    function screenPoint(event) {
      var at = window.origin()
      var point = appsSlot.mapToItem(window.contentItem, event.x, event.y)
      return Qt.point(at.x + point.x, at.y + point.y)
    }

    // Only the left button drags; another pressed meanwhile is no part of it.
    // A drag dropped away from the button is followed by no click to clear
    // its mark, so any press outside a drag starts clean.
    mouse.onPressed: function(event) {
      if (!window.movingDock) appsSlot.dragged = false
      if (event.button === Qt.LeftButton) appsSlot.pressPoint = Qt.point(event.x, event.y)
    }

    // Past a short way from where it was pressed, the press is a move of the
    // whole dock rather than a click. From then on the dock dims and an
    // outline shows the edge it would land on.
    mouse.onPositionChanged: function(event) {
      if (!(appsSlot.mouse.pressedButtons & Qt.LeftButton)) return
      if (!window.movingDock) {
        if (Math.hypot(event.x - appsSlot.pressPoint.x, event.y - appsSlot.pressPoint.y) < Style.space(6)) return
        window.closeMenu()
        appsSlot.dragged = true
        window.movingDock = true
      }
      window.trackMove(appsSlot.screenPoint(event))
    }

    mouse.onReleased: function(event) {
      if (!window.movingDock || event.button !== Qt.LeftButton) return
      window.trackMove(appsSlot.screenPoint(event))
      var edge = window.dock ? window.dock.moveEdge : ""
      window.endMove()
      if (edge && edge !== window.position) window.moveTo(edge)
      else if (window.autohide) hideTimer.restart()
    }

    mouse.onCanceled: {
      window.endMove()
      if (window.autohide) hideTimer.restart()
    }

    Behavior on displayedShift {
      enabled: window.animateShifts
      NumberAnimation { duration: Style.duration(150); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut }
    }

    transform: Translate {
      x: window.vertical ? 0 : appsSlot.displayedShift
      y: window.vertical ? appsSlot.displayedShift : 0
    }

    mouse.onClicked: function(event) {
      // A drag ends in a release over the button, which is not a click on it.
      if (appsSlot.dragged) {
        appsSlot.dragged = false
        return
      }
      if (event.button === Qt.RightButton) {
        window.openSettingsMenu(appsSlot)
        return
      }
      window.closeMenu()
      if (window.dock) window.dock.openApps()
    }

    // A grid of app squares reads as "all apps" in any icon theme. Drawn
    // rather than taken from a font, so its edges stay crisp on the
    // transparent dock and it fills its slot like the app icons beside it.
    Item {
      x: window.leftInset + window.iconInset
      y: window.topInset + window.iconInset
      width: window.iconSize
      height: window.iconSize
      scale: appsSlot.hovered ? 1.15 : 1
      transformOrigin: window.popOrigin

      Behavior on scale { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }

      Grid {
        // Snapped to device pixels, so a scaled display can use its half steps.
        readonly property real square: Math.round(window.iconSize * 0.185 * Screen.devicePixelRatio) / Screen.devicePixelRatio
        // A theme change fades it with the bar's palette.
        property color tint: Commons.Color.bar.text

        Behavior on tint { ColorAnimation { duration: Style.duration(250); easing.type: Easing.OutCubic } }

        anchors.centerIn: parent
        columns: 3
        spacing: Math.round(window.iconSize * 0.09)

        Repeater {
          model: 9

          delegate: Rectangle {
            width: parent.square
            height: parent.square
            radius: Math.max(1, Math.round(parent.square * 0.2))
            color: parent.tint
          }
        }
      }
    }
  }

  component AppSlot: Slot {
    id: appSlot

    required property int index
    required property string key
    readonly property var modelData: window.dock ? window.dock.itemFor(key) : null
    readonly property bool launching: !!window.dock && window.dock.isLaunching(key)
    readonly property int windowCount: modelData ? modelData.windows.length : 0
    readonly property bool lifted: window.dragIndex === index
    property point pressPoint
    property bool dragged: false
    property real pulse: 1

    // Slots between where the dragged app was and where it would land step
    // aside to make room; the dragged one follows the pointer.
    readonly property real shift: window.insertIndex >= 0 ? (index >= window.insertIndex ? 1 : -1) * window.slotSize / 2
      : !window.dragging ? 0
      : lifted ? window.dragOffset
      : (window.dragIndex < index && index <= window.dropIndex) ? -window.slotSize
      : (window.dropIndex <= index && index < window.dragIndex) ? window.slotSize
      : 0
    property real displayedShift: shift

    // Only while dragging: once the drop reorders the slots, they are already
    // where they were shown.
    Behavior on displayedShift {
      enabled: window.animateShifts && ((window.dragging && !appSlot.lifted) || window.insertIndex >= 0)
      NumberAnimation { duration: Style.duration(150); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut }
    }

    z: lifted ? 1 : 0

    // The slot, and the pointer handling in it, stays where it is; only the
    // icon moves. Reading the pointer through a slot that moves with it would
    // feed each move back into the next.
    function bodyPoint(event) {
      return appSlot.mapToItem(body, event.x, event.y)
    }

    mouse.onPressed: function(event) {
      appSlot.dragged = false
      if (event.button === Qt.LeftButton) appSlot.pressPoint = appSlot.bodyPoint(event)
    }

    mouse.onPositionChanged: function(event) {
      if (!(appSlot.mouse.pressedButtons & Qt.LeftButton)) return
      var point = appSlot.bodyPoint(event)
      var delta = window.vertical ? point.y - appSlot.pressPoint.y : point.x - appSlot.pressPoint.x
      // A press that wanders is a drag in the making, not a click.
      if (Math.hypot(point.x - appSlot.pressPoint.x, point.y - appSlot.pressPoint.y) > Style.space(4)) appSlot.dragged = true
      if (!window.dragging) {
        if (Math.abs(delta) < Style.space(6)) return
        window.closeMenu()
        // The landing slot first: with the dragged slot set and no landing
        // slot yet, every slot before it would count as in between and step
        // aside for a moment.
        window.dropIndex = appSlot.index
        window.dragIndex = appSlot.index
      }
      if (!appSlot.lifted) return
      window.dragOffset = delta
      window.dropIndex = DockModel.dropIndex(appSlot.index, delta, window.slotSize, appRepeater.count)
    }

    mouse.onReleased: function(event) {
      if (!appSlot.lifted) return
      window.dropPoint = appSlot.mapToItem(body, event.x, event.y)
      var from = window.dragIndex
      var to = window.dropIndex
      appSlot.dragged = true
      window.endDrag()
      window.dock.moveItem(from, to)
    }

    mouse.onCanceled: if (appSlot.lifted) window.endDrag()

    mouse.onClicked: function(event) {
      // A drag ends in a release over the app, which is not a click on it.
      if (appSlot.dragged) {
        appSlot.dragged = false
        return
      }
      if (event.button === Qt.RightButton) {
        window.openMenu(appSlot.modelData, appSlot)
        return
      }
      window.closeMenu()
      if (event.button === Qt.MiddleButton || (event.button === Qt.LeftButton && (event.modifiers & Qt.MetaModifier))) window.dock.newWindow(appSlot.modelData)
      else window.dock.activate(appSlot.modelData)
    }

    // Apps are drawn in full, running or not, and one that is starting pulses.
    AppIcon {
      id: slotIcon
      x: window.leftInset + window.iconInset
      y: window.topInset + window.iconInset
      width: window.iconSize
      height: window.iconSize
      source: window.dock && appSlot.modelData ? window.dock.iconFor(appSlot.modelData) : ""
      opacity: appSlot.launching ? appSlot.pulse : 1
      transform: Translate {
        x: window.vertical ? 0 : appSlot.displayedShift
        y: window.vertical ? appSlot.displayedShift : 0
      }
      scale: appSlot.lifted || appSlot.hovered ? 1.15 : 1
      transformOrigin: window.popOrigin

      Behavior on scale { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }
    }

    Rectangle {
      visible: slotIcon.status === Image.Error || slotIcon.status === Image.Null
      x: window.leftInset + window.iconInset + (window.vertical ? 0 : appSlot.displayedShift)
      y: window.topInset + window.iconInset + (window.vertical ? appSlot.displayedShift : 0)
      width: window.iconSize; height: window.iconSize
      radius: Style.cornerRadius
      color: Commons.Color.popups.background
      border.width: Style.normalBorderWidth
      border.color: Commons.Color.bar.text
      Text {
        anchors.centerIn: parent
        textFormat: Text.PlainText
        text: appSlot.modelData ? String(appSlot.modelData.key).slice(0, 1).toUpperCase() : "□"
        color: Commons.Color.bar.text
        font.pixelSize: window.iconSize * 0.55
      }
    }

    // With animations off it holds still rather than spinning through
    // zero-length steps.
    SequentialAnimation {
      running: appSlot.launching && !Style.reduceMotion
      loops: Animation.Infinite
      onRunningChanged: if (!running) appSlot.pulse = 1

      NumberAnimation { target: appSlot; property: "pulse"; from: 1; to: window.pulseOpacity; duration: Style.duration(500); easing.type: Easing.InOutSine }
      NumberAnimation { target: appSlot; property: "pulse"; to: 1; duration: Style.duration(500); easing.type: Easing.InOutSine }
    }

    // One dot per open window under the icon.
    Row {
      x: window.leftInset + window.iconInset + (window.iconSize - width) / 2
      y: window.topInset + window.iconInset + window.iconSize + Style.space(3)
      spacing: Style.space(3)
      transform: Translate {
        x: window.vertical ? 0 : appSlot.displayedShift
        y: window.vertical ? appSlot.displayedShift : 0
      }
      Repeater {
        model: Math.min(appSlot.windowCount, 7)
        Rectangle { width: Style.space(4); height: width; radius: width / 2; color: Commons.Color.bar.text }
      }
      Text {
        visible: appSlot.windowCount > 7
        textFormat: Text.PlainText
        text: "+" + Commons.I18n.formatNumber(appSlot.windowCount - 7)
        font.pixelSize: Style.space(9)
        color: Commons.Color.bar.text
      }
    }
  }

  DownloadsFan {
    id: downloadsFan
    visible: window.contentShown && window.downloadsOpen
    dock: window.dock
    title: strings.t("downloads")
    openFolderText: strings.t("openFolder")
    emptyText: window.dock && window.dock.downloadsLoading ? strings.t("loading")
      : window.dock && window.dock.downloadsFailed ? strings.t("downloadError") : strings.t("empty")
    // The stack icon's center, from bindable positions so the fan follows the
    // icon whenever the dock grows, shrinks or slides (mapToItem would not).
    readonly property real slotCenterX: body.x + slots.x + downloadsSlot.x + downloadsSlot.width / 2
    // Wide enough for the labels to one side and the arc to the other.
    width: Math.min(Style.space(460), window.width - window.gap * 2)
    // Centered on the icon; only pushed aside where the screen edge forces it,
    // and the fan's own column still lines up with the icon then.
    x: window.vertical ? window.popupX(downloadsSlot, downloadsFan)
      : Math.round(Math.max(window.gap, Math.min(window.width - width - window.gap, slotCenterX - width / 2)))
    y: window.popupY(downloadsSlot, downloadsFan)
    fromTop: window.position === "top"
    pixelRatio: window.screen ? window.screen.devicePixelRatio : 1
    stackX: window.vertical ? width / 2 : slotCenterX - x
    onDismissed: window.closeMenu()
  }

  // A theme switch redraws Omarchy's app icons. The icon on screen stays until
  // its successor has loaded, rather than blanking while it loads, and the new
  // one fades in over it like the bar's palette.
  component AppIcon: Item {
    id: appIcon

    property url source
    readonly property int status: current.status

    function reveal() {
      if (current.status !== Image.Loading && previous.source.toString() !== "") fadeIn.restart()
    }

    onSourceChanged: {
      fadeIn.stop()
      // Set while the current image still holds it, so it comes from the
      // cache. One still loading leaves the icon on screen where it is.
      if (current.status === Image.Ready) previous.source = current.source
      current.opacity = previous.source.toString() !== "" ? 0 : 1
      current.source = appIcon.source
      appIcon.reveal()
    }
    Component.onCompleted: current.source = appIcon.source

    Image {
      id: previous
      anchors.fill: parent
      sourceSize: current.sourceSize
      fillMode: Image.PreserveAspectFit
      asynchronous: true
      smooth: true
      mipmap: true
    }

    Image {
      id: current
      anchors.fill: parent
      sourceSize: Qt.size(window.iconSize * 2, window.iconSize * 2)
      fillMode: Image.PreserveAspectFit
      asynchronous: true
      smooth: true
      mipmap: true
      onStatusChanged: appIcon.reveal()
    }

    NumberAnimation {
      id: fadeIn
      target: current
      property: "opacity"
      to: 1
      duration: Style.duration(250)
      easing.type: Easing.OutCubic
      onFinished: previous.source = ""
    }
  }

  BorderSurface {
    id: menu

    readonly property var item: window.menuItem
    readonly property bool hasEntry: !!item && !!window.dock && !!window.dock.entryFor(item)
    readonly property bool running: !!item && item.windows.length > 0

    // As wide as its longest row: window titles make the app menu wider.
    function widestRow() {
      var width = 0
      for (var i = 0; i < menuColumn.children.length; i++) {
        var row = menuColumn.children[i]
        if (row.visible && row.contentWidth > width) width = row.contentWidth
      }
      return width
    }

    visible: window.contentShown && (!!item || window.settingsMenu)
    width: Math.max(Style.space(140), Math.ceil(widestRow())) + padding * 2
    height: menuColumn.implicitHeight + padding * 2
    x: window.popupX(window.menuSlot, menu)
    y: window.popupY(window.menuSlot, menu)
    radius: Style.cornerRadius
    color: Commons.Color.popups.background
    borderSpec: Border.surfaceSpec("popups", "border", Commons.Color.popups.border, Style.normalBorderWidth)
    padding: Style.spacing.sm

    Column {
      id: menuColumn
      x: menu.contentLeftInset
      y: menu.contentTopInset
      width: menu.width - menu.contentLeftInset - menu.contentRightInset

      PopupMenuRow {
        id: positionRow
        visible: window.settingsMenu
        text: Commons.I18n.t("dock.position")
        submenu: true
        submenuBefore: window.submenuBefore
        highlighted: window.openSubmenu === "position"
        onHoveredChanged: if (hovered) window.openSubmenu = "position"
        onTriggered: window.openSubmenu = "position"
      }

      PopupMenuRow {
        id: layoutRow
        visible: window.settingsMenu
        text: Commons.I18n.t("dock.layout")
        submenu: true
        submenuBefore: window.submenuBefore
        highlighted: window.openSubmenu === "layout"
        onHoveredChanged: if (hovered) window.openSubmenu = "layout"
        onTriggered: window.openSubmenu = "layout"
      }

      PopupMenuRow {
        id: visibilityRow
        visible: window.settingsMenu
        text: Commons.I18n.t("dock.visibility")
        submenu: true
        submenuBefore: window.submenuBefore
        highlighted: window.openSubmenu === "visibility"
        onHoveredChanged: if (hovered) window.openSubmenu = "visibility"
        onTriggered: window.openSubmenu = "visibility"
      }

      PopupMenuRow {
        id: backgroundRow
        visible: window.settingsMenu
        text: Commons.I18n.t("dock.background")
        submenu: true
        submenuBefore: window.submenuBefore
        highlighted: window.openSubmenu === "background"
        onHoveredChanged: if (hovered) window.openSubmenu = "background"
        onTriggered: window.openSubmenu = "background"
      }

      PopupMenuRow {
        visible: menu.hasEntry && menu.running
        text: Commons.I18n.t("dock.newWindow")
        onTriggered: {
          window.dock.newWindow(menu.item)
          window.closeMenu()
        }
      }

      // The app's windows, minimized ones marked: picking one brings it forward.
      Repeater {
        model: menu.item ? menu.item.windows : []
        delegate: PopupMenuRow {
          required property var modelData
          text: (modelData.minimized ? "↗ " : "• ") + window.shortTitle(String(modelData.toplevel.title || menu.item.key))
          onTriggered: {
            window.dock.bringForward(modelData)
            window.closeMenu()
          }
        }
      }

      PopupMenuRow {
        visible: menu.running && menu.item.windows.some(function(w) { return !w.minimized && w.workspaceId === window.workspaceId })
        text: strings.t("minimize")
        onTriggered: {
          var candidates = menu.item.windows.filter(function(w) { return !w.minimized && w.workspaceId === window.workspaceId })
          var chosen = candidates.find(function(w) { return w.toplevel.activated }) || candidates[0]
          if (chosen) window.dock.minimize(chosen)
          window.closeMenu()
        }
      }

      PopupMenuRow {
        visible: menu.hasEntry
        text: menu.item && menu.item.pinned ? Commons.I18n.t("dock.removeFromDock") : Commons.I18n.t("dock.keepInDock")
        onTriggered: {
          window.dock.setPinned(menu.item.key, !menu.item.pinned)
          window.closeMenu()
        }
      }

      PopupMenuRow {
        visible: menu.running
        text: Commons.I18n.t("dock.quit")
        onTriggered: {
          window.dock.quit(menu.item)
          window.closeMenu()
        }
      }
    }
  }

  BorderSurface {
    id: submenu

    // Wide enough for its longest choice with its tick, which a translation
    // can make longer than any in English: of the choices showing, or of every
    // submenu's.
    function widestOf(showing) {
      var width = 0
      for (var i = 0; i < submenuColumn.children.length; i++) {
        var choice = submenuColumn.children[i]
        if ((choice.visible || !showing) && choice.contentWidth > width) width = choice.contentWidth
      }
      return width
    }
    readonly property Item row: window.openSubmenu === "position" ? positionRow
      : window.openSubmenu === "layout" ? layoutRow
      : window.openSubmenu === "visibility" ? visibilityRow
      : window.openSubmenu === "background" ? backgroundRow
      : null

    visible: menu.visible && window.settingsMenu && !!row
    width: Math.max(Style.space(140), Math.ceil(widestOf(true))) + padding * 2
    height: submenuColumn.implicitHeight + padding * 2
    x: window.submenuX(submenu)
    y: window.submenuY(row, submenu)
    radius: Style.cornerRadius
    color: Commons.Color.popups.background
    borderSpec: Border.surfaceSpec("popups", "border", Commons.Color.popups.border, Style.normalBorderWidth)
    padding: Style.spacing.sm

    Column {
      id: submenuColumn
      x: submenu.contentLeftInset
      y: submenu.contentTopInset
      width: submenu.width - submenu.contentLeftInset - submenu.contentRightInset

      Repeater {
        model: [["top", Commons.I18n.t("dock.positionTop")], ["bottom", Commons.I18n.t("dock.positionBottom")], ["left", Commons.I18n.t("dock.positionLeft")], ["right", Commons.I18n.t("dock.positionRight")]]

        // Each row acts, then closes the menu: the actions read its item.
        delegate: PopupMenuRow {
          required property var modelData

          // The bar's edge is no place for the dock, so it isn't offered.
          visible: window.openSubmenu === "position" && modelData[0] !== window.barEdge
          text: modelData[1]
          checked: window.position === modelData[0]
          onTriggered: {
            if (modelData[0] !== window.position) window.moveTo(modelData[0])
            window.closeMenu()
          }
        }
      }

      Repeater {
        model: [["dwindle", Commons.I18n.t("dock.layoutTiling")], ["floating", Commons.I18n.t("dock.layoutFloating")], ["scrolling", Commons.I18n.t("dock.layoutScrolling")]]

        delegate: PopupMenuRow {
          required property var modelData

          visible: window.openSubmenu === "layout"
          text: modelData[1]
          // The layout of the workspace being looked at, which picking one
          // switches along with the default.
          checked: !!window.dock && (window.dock.modes[window.workspaceId] || "dwindle") === modelData[0]
          onTriggered: {
            window.setLayout(modelData[0])
            window.closeMenu()
          }
        }
      }

      Repeater {
        model: [["always", Commons.I18n.t("dock.visibilityAlways")], ["first-app", Commons.I18n.t("dock.visibilityFirstApp")], ["hidden", Commons.I18n.t("dock.visibilityHidden")]]

        delegate: PopupMenuRow {
          required property var modelData

          visible: window.openSubmenu === "visibility"
          text: modelData[1]
          checked: !!window.dock && window.dock.visibility === modelData[0]
          onTriggered: {
            Util.execDetached("omarchy-dock visibility " + modelData[0])
            window.closeMenu()
          }
        }
      }

      Repeater {
        model: [["auto", Commons.I18n.t("dock.backgroundAuto")], ["glassy", Commons.I18n.t("dock.backgroundGlassy")], ["none", Commons.I18n.t("dock.backgroundClear")]]

        delegate: PopupMenuRow {
          required property var modelData

          visible: window.openSubmenu === "background"
          text: modelData[1]
          checked: !!window.dock && window.dock.background === modelData[0]
          onTriggered: {
            Util.execDetached("omarchy-dock background " + modelData[0])
            window.closeMenu()
          }
        }
      }
    }
  }
}
