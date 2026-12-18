// AxBar: a top bar in the style of Axenide/Ax-Shell, sitting on top of Caelestia
// and following its colours (Theme.qml is shared with ~/.config/quickshell/pebble).
//   left:   launcher button · workspace dots (active one stretches into a pill)
//   centre: dashboard button · notch (window title, or user@host) · screenshot button
//   right:  tray · clock · power
// Start: qs -c axbar -d   (autostarted from ~/.config/caelestia/hypr-user.lua)
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Services.Mpris
import QtQuick.Effects

ShellRoot {
    id: shell

    readonly property int pillH: 30
    // Super+J: show the bar even when windows are open (auto-hides after 8 s)
    property bool peek: false
    Timer { id: peekTimer; interval: 8000; onTriggered: shell.peek = false }
    onPeekChanged: if (peek) peekTimer.restart()
    readonly property int shownWs: 10
    readonly property string userHost: Quickshell.env("USER") + "@" + host.text

    function run(cmd: var): void { Quickshell.execDetached(cmd); }
    function drawer(name: string): void { run(["qs", "-c", "caelestia", "ipc", "call", "drawers", "toggle", name]); }

    Process {
        id: host
        property string text: "arch"
        running: true
        command: ["cat", "/etc/hostname"]
        stdout: StdioCollector { onStreamFinished: host.text = this.text.trim() || "arch" }
    }

    SystemClock { id: clock; precision: SystemClock.Minutes }

    // ── building blocks ────────────────────────────────────────────────────
    component Pill: Rectangle {
        implicitHeight: shell.pillH
        radius: height / 2
        color: Theme.frost
        border.width: 1
        border.color: Theme.rim
    }

    component RoundButton: Pill {
        id: rb
        property string icon
        signal clicked()
        signal rightClicked()
        implicitWidth: shell.pillH
        color: ma.containsMouse ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.25) : Theme.frost
        Behavior on color { ColorAnimation { duration: 150 } }
        Text {
            anchors.centerIn: parent
            text: rb.icon
            font.family: Theme.icons
            font.pixelSize: 18
            color: Theme.fg
        }
        MouseArea {
            id: ma
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: e => e.button === Qt.RightButton ? rb.rightClicked() : rb.clicked()
        }
    }

    // ── one bar per screen ────────────────────────────────────────────────
    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: bar
            required property var modelData
            screen: modelData

            readonly property var monitor: Hyprland.monitorFor(modelData)
            readonly property int activeWs: monitor?.activeWorkspace?.id ?? 1

            // Only on an empty desktop: hide as soon as the workspace has a window.
            readonly property var wsObj: Hyprland.workspaces.values.find(w => w.id === activeWs)
            // hidden while the wallpaper intro plays; slides in once it's done
            readonly property bool introBusy: intros.instances.some(i => i.screen === modelData && i.busy)
            readonly property bool shown: shell.peek || !introBusy && (!wsObj || (wsObj.toplevels?.values?.length ?? wsObj.lastIpcObject?.windows ?? 0) === 0)

            WlrLayershell.namespace: "axbar"
            // Top, above Caelestia's full-screen drawers layer: on an empty desktop Caelestia
            // widens its edge drag zone by the panels' dragThreshold (~50 px), which used to
            // swallow every click on this bar. The mask below keeps input to the pills only,
            // so the rest of the strip still reaches Caelestia (edge drags, dashboard hover).
            WlrLayershell.layer: WlrLayer.Top
            mask: Region {
                regions: [
                    Region { item: leftGroup },
                    Region { item: centre },
                    Region { item: rightGroup }
                ]
            }
            anchors { top: true; left: true; right: true }
            implicitHeight: shell.pillH + 6
            exclusiveZone: 0   // floats over the desktop; never pushes windows down
            color: "transparent"
            visible: shown || content.opacity > 0

            Item {
            id: content
            anchors.fill: parent
            opacity: bar.shown ? 1 : 0
            anchors.topMargin: bar.shown ? 0 : -16
            Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            Behavior on anchors.topMargin { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }

            // ── left: launcher + workspaces ──
            RowLayout {
                id: leftGroup
                anchors { left: parent.left; leftMargin: 6; top: parent.top; topMargin: 4 }
                spacing: 6

                RoundButton {
                    icon: "grid_view"
                    onClicked: shell.toggleOverview(bar.modelData)
                    onRightClicked: shell.drawer("launcher")
                }

                Pill {
                    implicitWidth: wsRow.implicitWidth + 20
                    Row {
                        id: wsRow
                        anchors.centerIn: parent
                        spacing: 7
                        Repeater {
                            model: shell.shownWs
                            Rectangle {
                                id: dot
                                required property int index
                                readonly property int ws: index + 1
                                readonly property bool active: bar.activeWs === ws
                                readonly property bool occupied: Hyprland.workspaces.values.some(w => w.id === ws && (w.toplevels?.values?.length ?? 1) > 0)
                                anchors.verticalCenter: parent.verticalCenter
                                width: active ? 44 : 8
                                height: 8
                                radius: 4
                                color: active ? Theme.fg : occupied ? Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.75) : Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.25)
                                Behavior on width { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
                                Behavior on color { ColorAnimation { duration: 200 } }
                                MouseArea {
                                    anchors.fill: parent
                                    anchors.margins: -5
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Hyprland.dispatch(`hl.dsp.focus({ workspace = ${dot.ws} })`)
                                }
                            }
                        }
                    }
                    WheelHandler {
                        onWheel: e => Hyprland.dispatch(`hl.dsp.focus({ workspace = "r${e.angleDelta.y > 0 ? "-" : "+"}1" })`)
                    }
                }
            }

            // ── centre: notch flush with the top edge ──
            RowLayout {
                id: centre
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: parent.top
                spacing: 6

                RoundButton {
                    Layout.topMargin: 4
                    icon: "dashboard"
                    onClicked: shell.drawer("dashboard")
                }

                // centre pill: now playing (mini vinyl + wavy line) or user@host. Click → notch panel
                Pill {
                    id: notch
                    readonly property var p: media.player
                    readonly property bool hasTrack: !!p && (p.trackTitle ?? "") !== ""
                    Layout.topMargin: 4
                    implicitWidth: hasTrack ? Math.min(nowRow.implicitWidth + 30, 360) : notchText.implicitWidth + 28
                    clip: true
                    color: notchMa.containsMouse ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22) : Theme.frost
                    Behavior on implicitWidth { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }

                    Text {
                        id: notchText
                        anchors.centerIn: parent
                        visible: !notch.hasTrack
                        text: shell.userHost
                        font.family: Theme.family
                        font.pixelSize: 12
                        color: Theme.fg
                    }

                    Row {
                        id: nowRow
                        visible: notch.hasTrack
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: -2
                        spacing: 8
                        // tiny spinning record
                        Item {
                            width: 20; height: 20
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.verticalCenterOffset: 2
                            NumberAnimation on rotation { loops: Animation.Infinite; from: 0; to: 360; duration: 4000; running: true; paused: !(notch.p?.isPlaying ?? false) }
                            Rectangle { anchors.fill: parent; radius: 10; color: "#1a1a1d" }
                            Image { id: miniArt; anchors.fill: parent; source: notch.p?.trackArtUrl ?? ""; sourceSize: Qt.size(40, 40); fillMode: Image.PreserveAspectCrop; visible: false }
                            Rectangle { id: miniMask; anchors.fill: parent; radius: 10; visible: false; layer.enabled: true }
                            MultiEffect { anchors.fill: parent; source: miniArt; maskEnabled: true; maskSource: miniMask; visible: miniArt.status === Image.Ready }
                            Rectangle { anchors.centerIn: parent; width: 5; height: 5; radius: 2.5; color: "#0c0c0e" }
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.min(implicitWidth, 290)
                            elide: Text.ElideRight
                            text: (notch.p?.trackTitle ?? "") + (notch.p?.trackArtist ? "  ·  " + notch.p.trackArtist : "")
                            font.family: Theme.family
                            font.pixelSize: 12
                            font.weight: Font.Medium
                            color: Theme.fg
                        }
                    }
                    Wavy {
                        visible: notch.hasTrack
                        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 16; rightMargin: 16; bottomMargin: 1 }
                        height: 6
                        amplitude: 1.3
                        wavelength: 12
                        lineWidth: 1.6
                        progress: (notch.p?.length ?? 0) > 0 ? notch.p.position / notch.p.length : 0
                        playing: notch.p?.isPlaying ?? false
                        color: Theme.accent
                        track: Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.12)
                    }
                    MouseArea {
                        id: notchMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                        onClicked: e => {
                            if (e.button === Qt.MiddleButton && notch.p) notch.p.togglePlaying();
                            else shell.toggleNotch(notch.hasTrack ? "music" : "claude", bar.modelData);
                        }
                    }
                }

                RoundButton {
                    Layout.topMargin: 4
                    icon: "edit"
                    onClicked: shell.run(["/home/yeab/.local/bin/gshot"])
                }
            }

            // ── right: script chips + ONE Claude pill for every session ──
            //   star: spins while any session works, pulses amber while one needs you
            //   dots: one per session (stretched + breathing = working, amber = waiting, faint = done); click a dot to jump
            //   label: the session that matters most right now
            //   click: jump to the session waiting on you, else open the notch's Claude tab · right-click: usage panel
            RowLayout {
                id: rightGroup
                anchors { right: parent.right; rightMargin: 6; top: parent.top; topMargin: 4 }
                spacing: 6

                // command-driven chips from ~/.config/axbar/chips.json
                RowLayout {
                    spacing: 6
                    Repeater {
                        model: chipsCfg.chips
                        ScriptChip { required property var modelData; spec: modelData }
                    }
                }

                Pill {
                    id: cl
                    readonly property var ss: claude.sessions
                    readonly property var waitingS: ss.filter(x => x.status === "waiting")
                    readonly property var workingS: ss.filter(x => x.status === "working")
                    readonly property string mood: waitingS.length ? "waiting" : workingS.length ? "working" : ss.length ? "done" : "idle"
                    readonly property var lead: waitingS[0] ?? workingS[0] ?? null
                    readonly property string label: mood === "waiting" ? "Needs you · " + (lead?.title ?? "")
                                                  : mood === "working" ? (lead?.title ?? "")
                                                  : ss.length === 1 ? "Done · " + ss[0].title
                                                  : ss.length + " sessions done"

                    implicitWidth: ss.length ? clRow.implicitWidth + 26 : shell.pillH
                    clip: true
                    color: clMa.containsMouse ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.25)
                         : mood === "waiting" ? Qt.rgba(Theme.warm.r, Theme.warm.g, Theme.warm.b, 0.18) : Theme.frost
                    border.color: mood === "waiting" ? Theme.warm : Theme.rim
                    Behavior on implicitWidth { NumberAnimation { duration: 380; easing.type: Easing.OutBack; easing.overshoot: 1.1 } }
                    Behavior on color { ColorAnimation { duration: 250 } }

                    MouseArea {
                        id: clMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: e => {
                            if (e.button === Qt.RightButton) shell.run(["qs", "-c", "pebble", "ipc", "call", "usage", "toggle"]);
                            else if (cl.waitingS.length) claude.jump(cl.waitingS[0].sid);
                            else shell.toggleNotch("claude", bar.modelData);
                        }
                    }

                    Row {
                        id: clRow
                        anchors.centerIn: parent
                        spacing: 9

                        Image {
                            id: star
                            anchors.verticalCenter: parent.verticalCenter
                            width: 18; height: 18
                            source: Qt.resolvedUrl("claude.svg")
                            sourceSize: Qt.size(36, 36)
                            smooth: true
                            RotationAnimation on rotation {
                                running: cl.mood === "working"
                                loops: Animation.Infinite
                                from: 0; to: 360; duration: 2400
                                onRunningChanged: if (!running) star.rotation = 0
                            }
                            SequentialAnimation on opacity {
                                running: cl.mood === "waiting"
                                loops: Animation.Infinite
                                onRunningChanged: if (!running) star.opacity = 1
                                NumberAnimation { to: 0.35; duration: 600 }
                                NumberAnimation { to: 1; duration: 600 }
                            }
                        }

                        Row {
                            visible: cl.ss.length > 0
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 4
                            Repeater {
                                model: cl.ss.slice(0, 8)
                                Rectangle {
                                    id: dot
                                    required property var modelData
                                    readonly property string st: modelData.status
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: st === "working" ? 14 : 7
                                    height: 7
                                    radius: 3.5
                                    color: st === "waiting" ? Theme.warm : st === "working" ? "#d97757"
                                         : Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, dotMa.containsMouse ? 0.9 : 0.4)
                                    scale: dotMa.containsMouse ? 1.35 : 1
                                    Behavior on width { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
                                    Behavior on scale { NumberAnimation { duration: 160 } }
                                    Behavior on color { ColorAnimation { duration: 250 } }
                                    SequentialAnimation on opacity {
                                        running: dot.st !== "done"
                                        loops: Animation.Infinite
                                        onRunningChanged: if (!running) dot.opacity = 1
                                        NumberAnimation { to: 0.45; duration: dot.st === "waiting" ? 500 : 900; easing.type: Easing.InOutSine }
                                        NumberAnimation { to: 1; duration: dot.st === "waiting" ? 500 : 900; easing.type: Easing.InOutSine }
                                    }
                                    MouseArea {
                                        id: dotMa
                                        anchors.fill: parent
                                        anchors.margins: -4
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: claude.jump(dot.modelData.sid)
                                    }
                                }
                            }
                        }

                        Text {
                            visible: cl.ss.length > 0
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.min(implicitWidth, 210)
                            elide: Text.ElideRight
                            text: cl.label
                            font.family: Theme.family
                            font.pixelSize: 12
                            font.weight: Font.Medium
                            color: cl.mood === "waiting" ? Theme.warm : Theme.fg
                        }
                    }
                }
            }
            }
        }
    }

    Overview { id: overview; screen: Quickshell.screens[0] }

    // the wallpaper's intro clip replays whenever you land on an empty workspace
    Variants {
        id: intros
        model: Quickshell.screens
        Intro { required property var modelData; screen: modelData }
    }
    IpcHandler {
        target: "intro"
        function play(): void { for (const i of intros.instances) i.play(); }
        function preview(): void { for (const i of intros.instances) { i.preview = true; i.play(); } }
    }

    // CPU · memory · disk gauges on the desktop under Caelestia's clock (one per screen)
    Variants {
        model: Quickshell.screens
        Vitals {
            required property var modelData
            screen: modelData
            hold: intros.instances.some(i => i.screen === modelData && i.busy)
        }
    }

    // ── media: the player we care about (playing > pinned > Spotify > anything) ──
    QtObject {
        id: media
        property var pinned: null
        readonly property var players: Mpris.players.values
        readonly property var player: players.find(p => p === pinned)
                                      ?? players.find(p => p.isPlaying)
                                      ?? players.find(p => /spotify/i.test(p.identity))
                                      ?? players[0] ?? null
        function cycle(): void {
            if (players.length < 2) return;
            const i = players.indexOf(player);
            pinned = players[(i + 1) % players.length];
        }
    }
    FileView {
        id: chipsCfg
        property var chips: []
        path: Quickshell.env("HOME") + "/.config/axbar/chips.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: { try { chips = JSON.parse(text()); } catch (e) { chips = []; } }
    }

    // MPRIS position isn't pushed; nudge it while something is playing
    Timer {
        interval: 500
        repeat: true
        running: media.player?.isPlaying ?? false
        onTriggered: media.player.positionChanged()
    }

    NotchPanel {
        id: notchPanel
        screen: Quickshell.screens[0]
        player: media.player
        playerCount: media.players.length
        sessions: claude.sessions
        onJump: sid => claude.jump(sid)
        onCyclePlayer: media.cycle()
    }
    function toggleNotch(tabName: string, scr: var): void {
        const t = Math.max(0, ["music", "claude", "keys"].indexOf(tabName || "music"));
        if (notchPanel.open && (notchPanel.tab === t || !tabName)) { notchPanel.open = false; return; }
        if (!notchPanel.open) notchPanel.screen = scr ?? focusedScreen();
        notchPanel.tab = t;
        notchPanel.open = true;
    }

    // ── Claude Code sessions (written by ~/.local/bin/claude-axbar-hook) ──
    QtObject {
        id: claude
        property var db: ({})
        property var prev: ({})
        property var toasts: []
        property var last: null

        // Super+H: bring back the most recent Claude message (silently)
        function showLast(): void {
            let e = last;
            if (!e) {   // nothing shown since the bar started: use the newest session with a message
                const s = sessions.find(x => x.message);
                if (s) e = { sid: s.sid, status: s.status, address: s.address, message: s.message, title: s.title };
            }
            if (!e) return;
            if (toasts.some(x => x.sid === e.sid)) { removeToast(e.sid); return; }   // press again to hide
            toasts = toasts.concat([e]).slice(-3);
            toastWin.screen = shell.focusedScreen();
        }

        function norm(a: string): string { return (a ?? "").replace(/^0x/, ""); }
        function win(addr: string): var { return Hyprland.toplevels.values.find(t => norm(t.address) === norm(addr)); }
        function cleanTitle(t: string): string { return (t ?? "").replace(/^[^\p{L}\p{N}~\/.]+/u, "").trim(); }

        readonly property var sessions: {
            const out = [];
            const tops = Hyprland.toplevels.values;   // dependency: re-evaluate when windows change
            for (const sid in db) {
                const s = db[sid];
                const w = win(s.address);
                if (!w) continue;
                const t = cleanTitle(w.title);
                out.push({ sid, status: s.status, address: s.address, updated: s.updated, message: s.message ?? "", agent: s.agent ?? "cc",
                           title: (t && !/^claude$/i.test(t)) ? t : (s.cwd ?? "").split("/").pop() || "claude" });
            }
            return out.sort((a, b) => b.updated - a.updated);
        }

        function load(text: string): void {
            let next = {};
            try { next = JSON.parse(text || "{}"); } catch (e) { return; }
            const activeAddr = norm(Hyprland.activeToplevel?.address ?? "");
            for (const sid in next) {
                const before = prev[sid];
                const now = next[sid].status;
                const finished = before === "working" && now === "done";
                const needs = now === "waiting" && before !== "waiting";
                if (now === "working") removeToast(sid);
                if ((finished || needs) && norm(next[sid].address) !== activeAddr) addToast(sid, next[sid]);
            }
            for (const sid in prev) if (!(sid in next)) removeToast(sid);
            const p = {};
            for (const sid in next) p[sid] = next[sid].status;
            prev = p;
            db = next;
        }

        function addToast(sid: string, s: var): void {
            const w = win(s.address);
            const t = cleanTitle(w?.title ?? "");
            const entry = { sid, status: s.status, address: s.address, message: s.message ?? "", agent: s.agent ?? "cc",
                            title: t || (s.cwd ?? "").split("/").pop() || "claude" };
            toasts = toasts.filter(x => x.sid !== sid).concat([entry]).slice(-3);
            toastWin.screen = shell.focusedScreen();
            last = entry;
            if (s.status === "waiting")   // no sound when it's simply done
                shell.run(["pw-play", "/usr/share/sounds/freedesktop/stereo/message-new-instant.oga"]);
        }
        function removeToast(sid: string): void { toasts = toasts.filter(x => x.sid !== sid); }

        // Where you were before jumping to a session (Super+Backspace takes you back)
        property var origin: null
        function jump(sid: string): void {
            const s = db[sid];
            removeToast(sid);
            if (!s) return;
            const here = Hyprland.activeToplevel;
            const ws = Hyprland.focusedMonitor?.activeWorkspace?.id;
            if (norm(here?.address ?? "") !== norm(s.address))
                origin = { address: norm(here?.address ?? ""), ws: ws };
            Hyprland.dispatch(`hl.dsp.focus({ window = "address:0x${norm(s.address)}" })`);
        }
        function back(): void {
            const o = origin;
            if (!o) { Hyprland.dispatch(`hl.dsp.focus({ workspace = "previous" })`); return; }
            origin = null;
            if (o.address && win(o.address)) Hyprland.dispatch(`hl.dsp.focus({ window = "address:0x${o.address}" })`);
            else if (o.ws) Hyprland.dispatch(`hl.dsp.focus({ workspace = ${o.ws} })`);
        }
    }

    FileView {
        path: Quickshell.env("HOME") + "/.cache/axbar/claude-sessions.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: claude.load(text())
    }

    // you went to the window yourself → no need to keep shouting
    Connections {
        target: Hyprland
        function onActiveToplevelChanged(): void {
            const a = claude.norm(Hyprland.activeToplevel?.address ?? "");
            const t = claude.toasts.find(x => claude.norm(x.address) === a);
            if (t) claude.removeToast(t.sid);
        }
    }

    ClaudeToast {
        id: toastWin
        screen: Quickshell.screens[0]
        toasts: claude.toasts
        onJump: sid => claude.jump(sid)
        onDismiss: sid => claude.removeToast(sid)
    }

    function focusedScreen(): var {
        const name = Hyprland.focusedMonitor?.name;
        return Quickshell.screens.find(s => s.name === name) ?? Quickshell.screens[0];
    }
    function toggleOverview(scr: var): void {
        if (overview.open) { overview.open = false; return; }
        overview.screen = scr ?? focusedScreen();
        overview.open = true;
    }

    IpcHandler {
        target: "overview"
        function toggle(): void { shell.toggleOverview(null); }
        function open(): void { if (!overview.open) shell.toggleOverview(null); }
        function close(): void { overview.open = false; }
    }

    IpcHandler {
        target: "notch"
        function toggle(): void { shell.toggleNotch("", null); }
        function open(tab: string): void { shell.toggleNotch(tab, null); }
        function close(): void { notchPanel.open = false; }
    }

    IpcHandler {
        target: "claude"
        function last(): void { claude.showLast(); }
        function back(): void { claude.back(); }
    }

    IpcHandler {
        target: "bar"
        function toggle(): void { shell.peek = !shell.peek; }
    }

    IpcHandler {
        target: "axbar"
        function reload(): void { Quickshell.reload(true); }
    }
}
