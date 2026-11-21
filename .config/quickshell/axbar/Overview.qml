// Workspace overview: 2×5 grid of workspaces with live window previews.
//   click window  → focus it         middle-click window → close it
//   drag window   → move it to another workspace (stays where you are)
//   click a cell  → go to that workspace          Esc / click outside → close
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland

PanelWindow {
    id: root

    property bool open: false
    readonly property int cols: 5
    readonly property int rows: 2
    readonly property int gap: 10

    readonly property var mon: Hyprland.monitorFor(screen)
    readonly property real monW: (mon?.width ?? 1920) / (mon?.scale ?? 1)
    readonly property real monH: (mon?.height ?? 1080) / (mon?.scale ?? 1)
    readonly property real cellW: Math.floor((width * 0.92 - gap * (cols + 1)) / cols)
    readonly property real cellH: Math.round(cellW * monH / monW)
    readonly property real s: cellW / monW
    readonly property int activeWs: mon?.activeWorkspace?.id ?? 1

    function close(): void { open = false; }

    // ── search: type anywhere; matches glow, everything else fades; Enter jumps ──
    property string query: ""
    function matches(t: var): bool {
        const q = query.trim().toLowerCase();
        if (!q) return true;
        const ipc = t.lastIpcObject ?? {};
        return (t.title ?? "").toLowerCase().includes(q) || (ipc.class ?? "").toLowerCase().includes(q);
    }
    readonly property var hits: query.trim() === "" ? [] : Hyprland.toplevels.values.filter(t => {
        const id = t.workspace?.id ?? 0;
        return id >= 1 && id <= cols * rows && matches(t);
    }).sort((a, b) => (a.workspace.id - b.workspace.id))
    readonly property var firstHit: hits.length ? hits[0] : null
    function dispatch(cmd: string): void { Hyprland.dispatch(cmd); }

    onOpenChanged: if (open) {
        query = "";
        Hyprland.refreshToplevels();
        Hyprland.refreshWorkspaces();
        Hyprland.refreshMonitors();
    }

    visible: open || panel.opacity > 0
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "axbar-overview"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // backdrop
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, root.open ? 0.35 : 0)
        Behavior on color { ColorAnimation { duration: 200 } }
        MouseArea { anchors.fill: parent; onClicked: root.close() }
    }

    Item {
        anchors.fill: parent
        focus: root.open
        Keys.onPressed: e => {
            const q = root.query;
            if (e.key === Qt.Key_Escape) { if (q) root.query = ""; else root.close(); }
            else if (e.key === Qt.Key_Backspace) root.query = q.slice(0, -1);
            else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) {
                if (root.firstHit) { root.dispatch(`hl.dsp.focus({ window = "address:0x${root.firstHit.address}" })`); root.close(); }
            }
            else if (!q && e.key >= Qt.Key_0 && e.key <= Qt.Key_9) {   // digits jump while not searching
                const n = e.key === Qt.Key_0 ? 10 : e.key - Qt.Key_0;
                root.dispatch(`hl.dsp.focus({ workspace = ${n} })`); root.close();
            }
            else if (e.text.length === 1 && e.text.charCodeAt(0) >= 32) root.query = q + e.text;
            e.accepted = true;
        }
    }

    // search capsule floating above the grid
    Rectangle {
        id: searchPill
        anchors.horizontalCenter: parent.horizontalCenter
        y: panel.y - height - 12
        width: Math.max(320, searchRow.implicitWidth + 40)
        height: 44
        radius: 22
        color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, Math.min(1, Theme.frost.a + 0.35))
        border.width: 1
        border.color: root.query ? (root.hits.length ? Theme.accent : Theme.urgent) : Theme.rim
        opacity: panel.opacity
        Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on border.color { ColorAnimation { duration: 150 } }
        Row {
            id: searchRow
            anchors.centerIn: parent
            spacing: 10
            Text { anchors.verticalCenter: parent.verticalCenter; text: "search"; font.family: Theme.icons; font.pixelSize: 20; color: Theme.muted }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.query || "Type to search windows…"
                font.family: Theme.family; font.pixelSize: 15
                color: root.query ? Theme.fg : Theme.muted
            }
            Rectangle {   // blinking caret
                visible: !!root.query
                anchors.verticalCenter: parent.verticalCenter
                width: 2; height: 18; radius: 1
                color: Theme.accent
                SequentialAnimation on opacity { running: root.open; loops: Animation.Infinite; NumberAnimation { to: 0; duration: 500 } NumberAnimation { to: 1; duration: 500 } }
            }
            Rectangle {
                visible: !!root.query
                anchors.verticalCenter: parent.verticalCenter
                width: hitText.implicitWidth + 14; height: 22; radius: 11
                color: root.hits.length ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.2) : Qt.rgba(Theme.urgent.r, Theme.urgent.g, Theme.urgent.b, 0.2)
                Text {
                    id: hitText
                    anchors.centerIn: parent
                    text: root.hits.length ? root.hits.length + (root.hits.length === 1 ? " match · ↵" : " matches · ↵") : "no match"
                    font.family: Theme.family; font.pixelSize: 11; font.weight: Font.DemiBold
                    color: root.hits.length ? Theme.accent : Theme.urgent
                }
            }
        }
    }

    Rectangle {
        id: panel
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.open ? 110 : 90
        width: grid.width + root.gap * 2
        height: grid.height + root.gap * 2
        radius: 22
        color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, Math.min(1, Theme.frost.a + 0.3))
        border.width: 1
        border.color: Theme.rim
        opacity: root.open ? 1 : 0
        scale: root.open ? 1 : 0.96
        Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
        Behavior on y { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }

        MouseArea { anchors.fill: parent }  // swallow clicks so they don't close

        Grid {
            id: grid
            x: root.gap; y: root.gap
            columns: root.cols
            spacing: root.gap

            Repeater {
                model: root.cols * root.rows

                Rectangle {
                    id: cell
                    required property int index
                    readonly property int ws: index + 1
                    readonly property bool current: root.activeWs === ws
                    readonly property bool dropHover: dropArea.containsDrag
                    width: root.cellW
                    height: root.cellH
                    radius: 14
                    clip: true
                    color: dropHover ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22)
                         : cellMa.containsMouse ? Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.1)
                         : Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.05)
                    border.width: current ? 2 : 1
                    border.color: current ? Theme.accent : Theme.hair
                    Behavior on color { ColorAnimation { duration: 120 } }

                    MouseArea {
                        id: cellMa
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: { root.dispatch(`hl.dsp.focus({ workspace = ${cell.ws} })`); root.close(); }
                    }

                    DropArea { id: dropArea; anchors.fill: parent; keys: ["axwin"] }

                    Text {
                        x: 10; y: 6
                        text: cell.ws
                        font.family: Theme.family
                        font.pixelSize: 14
                        font.weight: Font.DemiBold
                        color: cell.current ? Theme.accent : Theme.muted
                    }

                    Repeater {
                        model: Hyprland.toplevels.values.filter(t => t.workspace?.id === cell.ws && t.lastIpcObject?.at)

                        Item {
                            id: win
                            required property var modelData
                            readonly property var ipc: modelData.lastIpcObject
                            readonly property var wsMon: modelData.workspace?.monitor ?? root.mon
                            readonly property string cls: ipc?.class ?? ""
                            readonly property var entry: DesktopEntries.applications.values.length >= 0 ? DesktopEntries.heuristicLookup(cls) : null
                            readonly property real homeX: Math.max(0, (ipc.at[0] - (wsMon?.x ?? 0)) * root.s)
                            readonly property real homeY: Math.max(0, (ipc.at[1] - (wsMon?.y ?? 0)) * root.s)

                            readonly property bool hit: root.matches(modelData)
                            readonly property bool first: root.firstHit === modelData
                            opacity: hit ? 1 : 0.15
                            scale: root.query && first ? 1.04 : 1
                            Behavior on opacity { NumberAnimation { duration: 160 } }
                            Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                            x: homeX; y: homeY
                            z: winMa.drag.active ? 100 : (ipc?.floating ? 2 : 1)
                            width: Math.max(24, ipc.size[0] * root.s)
                            height: Math.max(24, ipc.size[1] * root.s)

                            Drag.active: winMa.drag.active
                            Drag.keys: ["axwin"]
                            Drag.hotSpot.x: width / 2
                            Drag.hotSpot.y: height / 2

                            Rectangle {
                                anchors.fill: parent
                                radius: 8
                                color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.9)
                                clip: true

                                ScreencopyView {
                                    anchors.fill: parent
                                    captureSource: root.open ? win.modelData.wayland : null
                                    live: true
                                }
                            }

                            Rectangle {
                                anchors.fill: parent
                                radius: 8
                                color: winMa.containsMouse ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.12) : "transparent"
                                border.width: winMa.containsMouse || win.first || win.modelData.activated ? 2 : 1
                                border.color: winMa.containsMouse || win.first ? Theme.accent : (root.query && win.hit ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.5) : Theme.rim)
                            }

                            Image {
                                anchors.centerIn: parent
                                readonly property real sz: Math.min(36, parent.width * 0.4, parent.height * 0.4)
                                width: sz; height: sz
                                sourceSize: Qt.size(64, 64)
                                source: Quickshell.iconPath(win.entry?.icon ?? win.cls.toLowerCase(), true)
                                opacity: winMa.containsMouse ? 1 : 0.9
                                Text {
                                    anchors.centerIn: parent
                                    visible: parent.status !== Image.Ready
                                    text: "web_asset"
                                    font.family: Theme.icons
                                    font.pixelSize: parent.width
                                    color: Theme.fg
                                }
                            }

                            MouseArea {
                                id: winMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: drag.active ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                                acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                                drag.target: win
                                drag.threshold: 8
                                property var hoverTip
                                onClicked: e => {
                                    const a = win.modelData.address;
                                    if (e.button === Qt.MiddleButton) {
                                        root.dispatch(`hl.dsp.window.close({ window = "address:0x${a}" })`);
                                        Qt.callLater(Hyprland.refreshToplevels);
                                    } else {
                                        root.dispatch(`hl.dsp.focus({ window = "address:0x${a}" })`);
                                        root.close();
                                    }
                                }
                                onReleased: {
                                    if (!drag.active) return;
                                    const target = win.Drag.target;
                                    win.Drag.drop();
                                    const p = win.mapToItem(grid, win.width / 2, win.height / 2);
                                    const col = Math.floor(p.x / (root.cellW + root.gap));
                                    const row = Math.floor(p.y / (root.cellH + root.gap));
                                    const dest = row * root.cols + col + 1;
                                    win.x = Qt.binding(() => win.homeX);
                                    win.y = Qt.binding(() => win.homeY);
                                    if (col >= 0 && col < root.cols && row >= 0 && row < root.rows && dest !== cell.ws) {
                                        root.dispatch(`hl.dsp.window.move({ window = "address:0x${win.modelData.address}", workspace = ${dest}, follow = false })`);
                                        refresh.restart();
                                    }
                                }
                            }

                            // title tooltip
                            Rectangle {
                                visible: winMa.containsMouse && !winMa.drag.active
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 4
                                width: Math.min(tip.implicitWidth + 14, root.cellW - 10)
                                height: tip.implicitHeight + 6
                                radius: height / 2
                                color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.92)
                                Text {
                                    id: tip
                                    anchors.centerIn: parent
                                    width: parent.width - 14
                                    elide: Text.ElideRight
                                    horizontalAlignment: Text.AlignHCenter
                                    text: win.modelData.title || win.cls
                                    font.family: Theme.family
                                    font.pixelSize: 11
                                    color: Theme.fg
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Timer {
        id: refresh
        interval: 120
        onTriggered: { Hyprland.refreshToplevels(); Hyprland.refreshWorkspaces(); }
    }
}
