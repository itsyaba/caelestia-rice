// The notch panel: a black island that grows out of the top edge with three tabs.
//   Music  : spinning vinyl (album art) wrapped in a wavy progress ring, wavy seek bar,
//            shape-morphing play button, colours pulled from the album art
//   Claude : every Claude Code session, live status, click to jump
//   Keys   : searchable keyboard cheat sheet drawn as keycaps
// Open: click the bar's centre pill · Super+G · qs -c axbar ipc call notch toggle [music|claude|keys]
// Keys: Esc close · Tab next tab · Space play/pause · ←/→ previous/next track
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland

PanelWindow {
    id: root

    property bool open: false
    property int tab: 0                 // 0 music · 1 claude · 2 keys
    property var player: null
    property int playerCount: 0
    property var sessions: []
    signal jump(string sid)
    signal cyclePlayer()

    readonly property color ink: "#0c0c0e"
    readonly property color claudeOrange: "#d97757"

    // ── colour from the album art ──
    ColorQuantizer {
        id: quant
        source: root.player?.trackArtUrl ?? ""
        depth: 3
        rescaleSize: 48
    }
    readonly property color artTone: {
        const cs = quant.colors ?? [];
        let best = null, score = -1;
        for (const c of cs) {
            const s = c.hslSaturation * (1 - Math.abs(c.hslLightness - 0.55));
            if (s > score) { score = s; best = c; }
        }
        if (!best || best.hslSaturation < 0.12) return claudeOrange;
        return Qt.hsla(best.hslHue, Math.max(0.5, best.hslSaturation), Math.min(0.72, Math.max(0.6, best.hslLightness)), 1);
    }
    property color tone: tab === 0 && player ? artTone : claudeOrange
    Behavior on tone { ColorAnimation { duration: 500 } }

    function fmt(sec: real): string {
        if (!isFinite(sec) || sec < 0) sec = 0;
        const m = Math.floor(sec / 60), s = Math.floor(sec % 60);
        return m + ":" + (s < 10 ? "0" : "") + s;
    }

    // ── window ──
    visible: open || island.y > -island.height
    color: "transparent"
    anchors.top: true
    exclusionMode: ExclusionMode.Ignore
    implicitWidth: 820
    implicitHeight: 640
    mask: Region { item: hit }
    WlrLayershell.namespace: "axbar-notch"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    HyprlandFocusGrab {
        windows: [root]
        active: root.open
        onCleared: root.open = false
    }

    onOpenChanged: if (open) { keys.query = ""; focusScope.forceActiveFocus(); }
    onTabChanged: { swap.restart(); if (tab === 2) search.forceActiveFocus(); else focusScope.forceActiveFocus(); }

    Item { id: hit; x: island.x - 18; y: 0; width: island.width + 36; height: Math.max(0, island.y + island.height) }

    RectangularShadow {
        anchors.fill: island
        offset.y: 10
        radius: 30
        blur: 40
        spread: -8
        color: Qt.rgba(root.tone.r, root.tone.g, root.tone.b, root.open ? 0.35 : 0)
        Behavior on color { ColorAnimation { duration: 300 } }
    }

    component Ear: Canvas {
        property bool isLeft: true
        width: 20; height: 20
        y: island.y
        visible: island.y > -4
        onPaint: {
            const c = getContext("2d");
            c.reset();
            c.fillStyle = root.ink;
            c.beginPath();
            if (isLeft) { c.moveTo(0, 0); c.lineTo(20, 0); c.lineTo(20, 20); c.arc(0, 20, 20, 0, -Math.PI / 2, true); }
            else        { c.moveTo(20, 0); c.lineTo(0, 0); c.lineTo(0, 20); c.arc(20, 20, 20, Math.PI, -Math.PI / 2, false); }
            c.closePath();
            c.fill();
        }
    }
    Ear { isLeft: true;  x: island.x - 20 }
    Ear { isLeft: false; x: island.x + island.width }

    // mask used to round the blurred album-art backdrop to the island's shape
    Rectangle {
        id: islandMask
        width: island.width; height: island.height
        bottomLeftRadius: 32; bottomRightRadius: 32
        visible: false
        layer.enabled: true
    }

    Rectangle {
        id: island
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.open ? 0 : -height - 8
        readonly property real targetW: [660, 580, 720][root.tab]
        width: root.open ? targetW : 140
        height: root.open ? pages.height + 74 : 36
        color: root.ink
        bottomLeftRadius: 32
        bottomRightRadius: 32
        clip: true

        Behavior on y { NumberAnimation { duration: root.open ? 340 : 260; easing.type: root.open ? Easing.OutBack : Easing.InCubic; easing.overshoot: 1.1 } }
        Behavior on width { SpringAnimation { spring: 3.2; damping: 0.32; epsilon: 0.4 } }
        Behavior on height { SpringAnimation { spring: 3.2; damping: 0.34; epsilon: 0.4 } }

        // blurred album art backdrop (music tab)
        Image {
            id: bgArt
            anchors.fill: parent
            source: root.player?.trackArtUrl ?? ""
            fillMode: Image.PreserveAspectCrop
            sourceSize: Qt.size(128, 128)
            visible: false
        }
        MultiEffect {
            anchors.fill: parent
            source: bgArt
            blurEnabled: true
            blur: 1
            blurMax: 64
            saturation: 0.2
            maskEnabled: true
            maskSource: islandMask
            opacity: root.tab === 0 && bgArt.status === Image.Ready ? 0.42 : 0
            Behavior on opacity { NumberAnimation { duration: 400 } }
        }
        Rectangle {
            anchors.fill: parent
            bottomLeftRadius: 32; bottomRightRadius: 32
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.rgba(0.05, 0.05, 0.055, 0.55) }
                GradientStop { position: 1; color: Qt.rgba(0.05, 0.05, 0.055, 0.85) }
            }
        }

        FocusScope {
            id: focusScope
            anchors.fill: parent
            focus: true
            Keys.onPressed: e => {
                if (e.key === Qt.Key_Escape) { root.open = false; e.accepted = true; }
                else if (e.key === Qt.Key_Tab) { root.tab = (root.tab + 1) % 3; e.accepted = true; }
                else if (e.key === Qt.Key_Backtab) { root.tab = (root.tab + 2) % 3; e.accepted = true; }
                else if (root.tab === 0 && root.player) {
                    if (e.key === Qt.Key_Space) { root.player.togglePlaying(); e.accepted = true; }
                    else if (e.key === Qt.Key_Right) { root.player.next(); e.accepted = true; }
                    else if (e.key === Qt.Key_Left) { root.player.previous(); e.accepted = true; }
                }
                else if (root.tab === 2 && e.text.length === 1 && e.text.trim() !== "") {
                    search.forceActiveFocus(); keys.query += e.text; e.accepted = true;
                }
            }

            // ── tab switcher with a sliding highlight ──
            Item {
                id: tabs
                anchors.horizontalCenter: parent.horizontalCenter
                y: 14
                width: tabRow.width; height: 32
                opacity: root.open ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 200 } }

                Rectangle {
                    readonly property Item cur: tabRow.children[root.tab] ?? null
                    x: cur?.x ?? 0; width: cur?.width ?? 0
                    height: parent.height; radius: height / 2
                    color: Qt.rgba(1, 1, 1, 0.1)
                    border.width: 1
                    border.color: Qt.rgba(root.tone.r, root.tone.g, root.tone.b, 0.5)
                    Behavior on x { SpringAnimation { spring: 4; damping: 0.4 } }
                    Behavior on width { SpringAnimation { spring: 4; damping: 0.4 } }
                }

                Row {
                    id: tabRow
                    spacing: 2
                    Repeater {
                        model: [
                            { label: "Music", icon: "graphic_eq" },
                            { label: "Claude", icon: "" },
                            { label: "Keys", icon: "keyboard" }
                        ]
                        Item {
                            id: tb
                            required property var modelData
                            required property int index
                            readonly property bool active: root.tab === index
                            width: tbRow.implicitWidth + 28; height: 32
                            Row {
                                id: tbRow
                                anchors.centerIn: parent
                                spacing: 7
                                Text {
                                    visible: tb.modelData.icon !== ""
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: tb.modelData.icon
                                    font.family: Theme.icons; font.pixelSize: 16
                                    color: tb.active ? root.tone : Qt.rgba(1, 1, 1, 0.55)
                                }
                                Image {
                                    visible: tb.modelData.icon === ""
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 14; height: 14; sourceSize: Qt.size(28, 28)
                                    source: Qt.resolvedUrl("claude.svg")
                                    opacity: tb.active ? 1 : 0.6
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: tb.modelData.label
                                    font.family: Theme.family; font.pixelSize: 12; font.weight: Font.DemiBold
                                    color: tb.active ? "#f4f4f5" : Qt.rgba(1, 1, 1, 0.55)
                                }
                                // live count of sessions on the Claude tab
                                Rectangle {
                                    visible: tb.index === 1 && root.sessions.length > 0
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: Math.max(16, cnt.implicitWidth + 8); height: 16; radius: 8
                                    color: root.sessions.some(s => s.status === "waiting") ? "#f5b452" : root.claudeOrange
                                    Text {
                                        id: cnt
                                        anchors.centerIn: parent
                                        text: root.sessions.length
                                        font.family: Theme.family; font.pixelSize: 10; font.weight: Font.Bold
                                        color: root.ink
                                    }
                                }
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.tab = tb.index
                            }
                        }
                    }
                }
            }

            // ── pages ──
            Item {
                id: pages
                anchors { top: tabs.bottom; topMargin: 14; left: parent.left; right: parent.right; leftMargin: 22; rightMargin: 22 }
                height: [music.implicitHeight, claudePage.implicitHeight, keys.implicitHeight][root.tab]
                opacity: root.open ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: root.open ? 260 : 80 } }
                transform: Translate { id: pageShift; x: 0 }

                // ═════════ MUSIC ═════════
                Item {
                    id: music
                    width: parent.width
                    visible: root.tab === 0
                    implicitHeight: 176
                    readonly property var p: root.player
                    readonly property bool playing: p?.isPlaying ?? false
                    readonly property real len: p?.length ?? 0
                    readonly property real pos: p?.position ?? 0

                    RowLayout {
                        anchors.fill: parent
                        spacing: 26

                        // vinyl
                        Item {
                            Layout.preferredWidth: 168; Layout.preferredHeight: 168
                            Layout.alignment: Qt.AlignVCenter

                            WavyRing {
                                anchors.fill: parent
                                progress: music.len > 0 ? music.pos / music.len : 0
                                playing: music.playing
                                color: root.tone
                            }

                            Item {
                                id: disc
                                anchors.centerIn: parent
                                width: 132; height: 132
                                NumberAnimation on rotation {
                                    loops: Animation.Infinite; from: 0; to: 360; duration: 9000
                                    running: true; paused: !music.playing
                                }

                                Rectangle {   // record body when there's no art
                                    anchors.fill: parent; radius: width / 2
                                    gradient: Gradient {
                                        GradientStop { position: 0; color: "#26262b" }
                                        GradientStop { position: 1; color: "#111114" }
                                    }
                                }
                                Image {
                                    id: art
                                    anchors.fill: parent
                                    source: root.player?.trackArtUrl ?? ""
                                    fillMode: Image.PreserveAspectCrop
                                    sourceSize: Qt.size(264, 264)
                                    visible: false
                                }
                                Rectangle { id: discMask; anchors.fill: parent; radius: width / 2; visible: false; layer.enabled: true }
                                MultiEffect {
                                    anchors.fill: parent
                                    source: art
                                    maskEnabled: true
                                    maskSource: discMask
                                    visible: art.status === Image.Ready
                                }
                                // grooves
                                Repeater {
                                    model: [124, 108, 92, 76]
                                    Rectangle {
                                        required property var modelData
                                        anchors.centerIn: parent
                                        width: modelData; height: modelData; radius: modelData / 2
                                        color: "transparent"
                                        border.width: 1
                                        border.color: Qt.rgba(0, 0, 0, 0.28)
                                    }
                                }
                                // label + spindle hole
                                Rectangle {
                                    anchors.centerIn: parent
                                    width: 34; height: 34; radius: 17
                                    color: root.tone
                                    border.width: 2; border.color: Qt.rgba(0, 0, 0, 0.35)
                                    Rectangle { anchors.centerIn: parent; width: 7; height: 7; radius: 3.5; color: root.ink }
                                    Rectangle { x: 6; y: 15; width: 6; height: 3; radius: 1.5; color: Qt.rgba(0, 0, 0, 0.35) }
                                }
                            }
                            // light sheen that does not rotate: sells the "vinyl"
                            Rectangle {
                                anchors.centerIn: disc
                                width: disc.width; height: disc.height; radius: width / 2
                                rotation: -35
                                gradient: Gradient {
                                    GradientStop { position: 0.0; color: "transparent" }
                                    GradientStop { position: 0.42; color: Qt.rgba(1, 1, 1, 0.0) }
                                    GradientStop { position: 0.5; color: Qt.rgba(1, 1, 1, 0.13) }
                                    GradientStop { position: 0.58; color: Qt.rgba(1, 1, 1, 0.0) }
                                    GradientStop { position: 1.0; color: "transparent" }
                                }
                            }
                        }

                        // info + controls
                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignVCenter
                            spacing: 4

                            RowLayout {
                                spacing: 7
                                Text {
                                    text: music.p ? (music.playing ? "NOW PLAYING" : "PAUSED") : "SILENCE"
                                    font.family: Theme.family; font.pixelSize: 10; font.weight: Font.Bold; font.letterSpacing: 2.2
                                    color: root.tone
                                }
                                Rectangle { visible: !!music.p; width: 3; height: 3; radius: 1.5; color: Qt.rgba(1, 1, 1, 0.35) }
                                Text {
                                    visible: !!music.p
                                    text: (music.p?.identity ?? "").toUpperCase()
                                    font.family: Theme.family; font.pixelSize: 10; font.weight: Font.DemiBold; font.letterSpacing: 2.2
                                    color: Qt.rgba(1, 1, 1, 0.45)
                                }
                                Item { Layout.fillWidth: true }
                                // switch between players
                                Rectangle {
                                    visible: root.playerCount > 1
                                    implicitWidth: swRow.implicitWidth + 14; implicitHeight: 20; radius: 10
                                    color: Qt.rgba(1, 1, 1, swMa.containsMouse ? 0.16 : 0.07)
                                    Row {
                                        id: swRow
                                        anchors.centerIn: parent
                                        spacing: 4
                                        Text { text: "swap_horiz"; font.family: Theme.icons; font.pixelSize: 13; color: Qt.rgba(1, 1, 1, 0.7); anchors.verticalCenter: parent.verticalCenter }
                                        Text { text: root.playerCount + " players"; font.family: Theme.family; font.pixelSize: 10; color: Qt.rgba(1, 1, 1, 0.7); anchors.verticalCenter: parent.verticalCenter }
                                    }
                                    MouseArea { id: swMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.cyclePlayer() }
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: music.p?.trackTitle || (music.p ? "Unknown track" : "Nothing's spinning")
                                elide: Text.ElideRight
                                font.family: Theme.family; font.pixelSize: 22; font.weight: Font.Bold
                                color: "#f6f6f7"
                            }
                            Text {
                                Layout.fillWidth: true
                                text: music.p ? (music.p.trackArtist || music.p.trackAlbum || "") : "Put a record on: Super+M opens Spotify"
                                elide: Text.ElideRight
                                font.family: Theme.family; font.pixelSize: 13
                                color: Qt.rgba(1, 1, 1, 0.6)
                            }

                            // seek bar
                            Item {
                                Layout.fillWidth: true
                                Layout.topMargin: 10
                                implicitHeight: 16
                                opacity: music.p ? 1 : 0.35
                                Wavy {
                                    id: seek
                                    anchors.fill: parent
                                    progress: seekMa.pressed ? seekMa.preview : (music.len > 0 ? music.pos / music.len : 0)
                                    playing: music.playing
                                    color: root.tone
                                    amplitude: 3.2
                                    lineWidth: 3.5
                                }
                                MouseArea {
                                    id: seekMa
                                    anchors.fill: parent
                                    anchors.margins: -6
                                    enabled: music.p?.canSeek ?? false
                                    cursorShape: Qt.PointingHandCursor
                                    property real preview: 0
                                    onPressed: e => preview = Math.max(0, Math.min(1, (e.x - 6) / seek.width))
                                    onPositionChanged: e => preview = Math.max(0, Math.min(1, (e.x - 6) / seek.width))
                                    onReleased: if (music.p && music.len > 0) music.p.position = preview * music.len
                                }
                            }
                            RowLayout {
                                Layout.fillWidth: true
                                Text {
                                    text: root.fmt(seekMa.pressed ? seekMa.preview * music.len : music.pos)
                                    font.family: Theme.family; font.pixelSize: 11; font.features: { "tnum": 1 }
                                    color: Qt.rgba(1, 1, 1, 0.55)
                                }
                                Item { Layout.fillWidth: true }
                                Text {
                                    text: "-" + root.fmt(music.len - music.pos)
                                    font.family: Theme.family; font.pixelSize: 11; font.features: { "tnum": 1 }
                                    color: Qt.rgba(1, 1, 1, 0.55)
                                }
                            }

                            // controls
                            RowLayout {
                                Layout.topMargin: 2
                                spacing: 10

                                component Ctl: Rectangle {
                                    id: ctl
                                    property string icon
                                    property bool enabledCtl: true
                                    signal hit()
                                    implicitWidth: 38; implicitHeight: 38; radius: 19
                                    color: Qt.rgba(1, 1, 1, ctlMa.containsMouse ? 0.12 : 0.0)
                                    opacity: enabledCtl ? 1 : 0.35
                                    scale: ctlMa.pressed ? 0.88 : 1
                                    Behavior on scale { NumberAnimation { duration: 120 } }
                                    Text { anchors.centerIn: parent; text: ctl.icon; font.family: Theme.icons; font.pixelSize: 24; color: "#f4f4f5" }
                                    MouseArea { id: ctlMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; enabled: ctl.enabledCtl; onClicked: ctl.hit() }
                                }

                                Ctl { icon: "skip_previous"; enabledCtl: music.p?.canGoPrevious ?? false; onHit: music.p.previous() }

                                // play/pause: a circle while paused, a squircle while playing
                                Rectangle {
                                    implicitWidth: 52; implicitHeight: 52
                                    radius: music.playing ? 16 : 26
                                    color: root.tone
                                    opacity: music.p ? 1 : 0.4
                                    scale: ppMa.pressed ? 0.9 : ppMa.containsMouse ? 1.06 : 1
                                    rotation: music.playing ? 0 : 90
                                    Behavior on radius { SpringAnimation { spring: 4; damping: 0.35 } }
                                    Behavior on rotation { SpringAnimation { spring: 3; damping: 0.4 } }
                                    Behavior on scale { NumberAnimation { duration: 130 } }
                                    Text {
                                        anchors.centerIn: parent
                                        rotation: -parent.rotation
                                        text: music.playing ? "pause" : "play_arrow"
                                        font.family: Theme.icons; font.pixelSize: 30
                                        color: root.ink
                                    }
                                    MouseArea {
                                        id: ppMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: music.p ? music.p.togglePlaying() : Hyprland.dispatch(`hl.dsp.workspace.toggle_special("music")`)
                                    }
                                }

                                Ctl { icon: "skip_next"; enabledCtl: music.p?.canGoNext ?? false; onHit: music.p.next() }

                                Item { Layout.fillWidth: true }

                                Ctl {
                                    icon: "open_in_new"
                                    onHit: { root.open = false; Hyprland.dispatch(`hl.dsp.workspace.toggle_special("music")`); }
                                }
                            }
                        }
                    }
                }

                // ═════════ CLAUDE ═════════
                ColumnLayout {
                    id: claudePage
                    width: parent.width
                    visible: root.tab === 1
                    spacing: 6
                    readonly property int nWorking: root.sessions.filter(s => s.status === "working").length
                    readonly property int nWaiting: root.sessions.filter(s => s.status === "waiting").length

                    Text {
                        visible: root.sessions.length > 0
                        Layout.bottomMargin: 2
                        text: root.sessions.length + (root.sessions.length === 1 ? " session" : " sessions")
                              + (claudePage.nWorking ? "  ·  " + claudePage.nWorking + " thinking" : "")
                              + (claudePage.nWaiting ? "  ·  " + claudePage.nWaiting + " need you" : "")
                        font.family: Theme.family; font.pixelSize: 11; font.letterSpacing: 0.5
                        color: Qt.rgba(1, 1, 1, 0.5)
                    }

                    Repeater {
                        model: root.sessions.slice(0, 6)
                        Rectangle {
                            id: row
                            required property var modelData
                            readonly property string st: modelData.status
                            readonly property color stTone: st === "waiting" ? "#f5b452" : st === "working" ? root.claudeOrange : "#8bd5a0"
                            Layout.fillWidth: true
                            implicitHeight: 58
                            radius: 18
                            color: Qt.rgba(1, 1, 1, rowMa.containsMouse ? 0.09 : 0.045)
                            border.width: st === "waiting" ? 1 : 0
                            border.color: Qt.rgba(0.96, 0.7, 0.32, 0.5)
                            Behavior on color { ColorAnimation { duration: 120 } }

                            RowLayout {
                                anchors { fill: parent; leftMargin: 14; rightMargin: 14 }
                                spacing: 14

                                Item {
                                    Layout.preferredWidth: 30; Layout.preferredHeight: 30
                                    Rectangle { anchors.fill: parent; radius: 15; color: Qt.rgba(row.stTone.r, row.stTone.g, row.stTone.b, 0.14) }
                                    Image {
                                        anchors.centerIn: parent
                                        visible: row.st !== "done"
                                        width: 16; height: 16; sourceSize: Qt.size(32, 32)
                                        source: Qt.resolvedUrl(row.modelData.agent === "codex" ? "codex.svg" : "claude.svg")
                                        RotationAnimation on rotation { running: row.st === "working" && root.open; loops: Animation.Infinite; from: 0; to: 360; duration: 2200 }
                                        SequentialAnimation on scale {
                                            running: row.st === "waiting" && root.open; loops: Animation.Infinite
                                            NumberAnimation { to: 1.25; duration: 600; easing.type: Easing.InOutSine }
                                            NumberAnimation { to: 1; duration: 600; easing.type: Easing.InOutSine }
                                        }
                                    }
                                    Text {
                                        anchors.centerIn: parent
                                        visible: row.st === "done"
                                        text: "check"
                                        font.family: Theme.icons; font.pixelSize: 18; font.weight: Font.Bold
                                        color: row.stTone
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 1
                                    RowLayout {
                                        spacing: 8
                                        Text {
                                            Layout.fillWidth: true
                                            text: row.modelData.title
                                            elide: Text.ElideRight
                                            font.family: Theme.family; font.pixelSize: 14; font.weight: Font.DemiBold
                                            color: "#f4f4f5"
                                        }
                                        Text {
                                            text: row.st === "working" ? "thinking…" : row.st === "waiting" ? "needs you" : "ready"
                                            font.family: Theme.family; font.pixelSize: 10; font.weight: Font.Bold; font.letterSpacing: 1
                                            color: row.stTone
                                        }
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        text: row.modelData.message || (row.modelData.cwd ?? "").replace(/^\/home\/[^/]+/, "~")
                                        elide: Text.ElideRight
                                        font.family: Theme.family; font.pixelSize: 11
                                        color: Qt.rgba(1, 1, 1, 0.5)
                                    }
                                }

                                Text {
                                    text: "arrow_outward"
                                    font.family: Theme.icons; font.pixelSize: 18
                                    color: row.stTone
                                    opacity: rowMa.containsMouse ? 1 : 0
                                    Behavior on opacity { NumberAnimation { duration: 120 } }
                                }
                            }
                            MouseArea {
                                id: rowMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: { root.open = false; root.jump(row.modelData.sid); }
                            }
                        }
                    }

                    // empty state
                    ColumnLayout {
                        visible: root.sessions.length === 0
                        Layout.fillWidth: true
                        Layout.topMargin: 10
                        Layout.bottomMargin: 10
                        spacing: 6
                        Image {
                            Layout.alignment: Qt.AlignHCenter
                            width: 34; height: 34; sourceSize: Qt.size(68, 68)
                            source: Qt.resolvedUrl("claude.svg")
                            opacity: 0.5
                            RotationAnimation on rotation { running: root.open && root.tab === 1; loops: Animation.Infinite; from: 0; to: 360; duration: 14000 }
                        }
                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: "No Claude sessions connected"
                            font.family: Theme.family; font.pixelSize: 14; font.weight: Font.DemiBold
                            color: "#f4f4f5"
                        }
                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: "Sessions appear here after their next prompt"
                            font.family: Theme.family; font.pixelSize: 11
                            color: Qt.rgba(1, 1, 1, 0.5)
                        }
                    }
                }

                // ═════════ KEYS ═════════
                ColumnLayout {
                    id: keys
                    width: parent.width
                    visible: root.tab === 2
                    spacing: 12
                    property string query: ""

                    readonly property var groups: [
                        { name: "AxBar", items: [
                            ["Workspace overview", "Super Tab"], ["Peek the top bar", "Super J"], ["This panel", "Super G"],
                            ["Last Claude message", "Super H"], ["Back from Claude", "Super Backspace"], ["Pebble corner", "Super O"], ["Studio", "Super Shift O"], ["Claude usage", "Super Ctrl O"] ] },
                        { name: "Windows", items: [
                            ["Close", "Super Q"], ["Fullscreen", "Super F"], ["Float", "Super Alt Space"], ["Pin", "Super P"],
                            ["Center", "Ctrl Super \\"], ["Picture-in-picture", "Super Alt \\"], ["Cycle windows", "Alt Tab"] ] },
                        { name: "Workspaces", items: [
                            ["Go to workspace", "Super 1-0"], ["Move window there", "Super Alt 1-0"], ["Scratchpad", "Super S"],
                            ["Music", "Super M"], ["Slack", "Super A"], ["Todo", "Super R"], ["Show desktop", "Super D"] ] },
                        { name: "Apps", items: [
                            ["Launcher", "Super"], ["Terminal", "Super T"], ["Browser", "Super W"], ["Editor", "Super C"],
                            ["Files", "Super E"], ["Clipboard", "Super V"], ["Redat listen", "Super Y"] ] },
                        { name: "Capture", items: [
                            ["Screenshot tool", "Print"], ["Full screenshot", "Super Shift S"], ["Region screenshot", "Super Shift Alt S"],
                            ["Record screen", "Ctrl Alt R"], ["Colour picker", "Super Shift C"] ] },
                        { name: "Media & system", items: [
                            ["Play / pause", "Super Space"], ["Next track", "Ctrl Super ="], ["Previous track", "Ctrl Super -"],
                            ["Mute", "Super Shift M"], ["Sidebar", "Super N"], ["Lock", "Super L"], ["Session menu", "Ctrl Alt Del"],
                            ["Switch desktop", "Ctrl Super Alt D"] ] }
                    ]
                    readonly property var filtered: {
                        const q = query.trim().toLowerCase();
                        return groups.map(g => ({ name: g.name, items: g.items.filter(i => !q || i[0].toLowerCase().includes(q) || i[1].toLowerCase().includes(q) || g.name.toLowerCase().includes(q)) }))
                                     .filter(g => g.items.length > 0);
                    }

                    // search
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 38
                        radius: 19
                        color: Qt.rgba(1, 1, 1, 0.06)
                        border.width: 1
                        border.color: search.activeFocus ? Qt.rgba(root.tone.r, root.tone.g, root.tone.b, 0.6) : Qt.rgba(1, 1, 1, 0.08)
                        RowLayout {
                            anchors { fill: parent; leftMargin: 14; rightMargin: 14 }
                            spacing: 10
                            Text { text: "search"; font.family: Theme.icons; font.pixelSize: 18; color: Qt.rgba(1, 1, 1, 0.5) }
                            TextInput {
                                id: search
                                Layout.fillWidth: true
                                text: keys.query
                                onTextChanged: keys.query = text
                                font.family: Theme.family; font.pixelSize: 13
                                color: "#f4f4f5"
                                selectionColor: root.tone
                                Keys.onEscapePressed: root.open = false
                                Keys.onTabPressed: root.tab = 0
                                Text {
                                    visible: !search.text
                                    text: "Type to find a shortcut…"
                                    font: search.font
                                    color: Qt.rgba(1, 1, 1, 0.35)
                                }
                            }
                        }
                    }

                    Flickable {
                        Layout.fillWidth: true
                        implicitHeight: Math.min(380, keyFlow.implicitHeight)
                        contentHeight: keyFlow.implicitHeight
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds

                        Flow {
                            id: keyFlow
                            width: parent.width
                            spacing: 18

                            Repeater {
                                model: keys.filtered
                                ColumnLayout {
                                    id: grp
                                    required property var modelData
                                    width: (keyFlow.width - 18) / 2
                                    spacing: 4
                                    Text {
                                        text: grp.modelData.name.toUpperCase()
                                        font.family: Theme.family; font.pixelSize: 10; font.weight: Font.Bold; font.letterSpacing: 2
                                        color: root.tone
                                        Layout.bottomMargin: 2
                                    }
                                    Repeater {
                                        model: grp.modelData.items
                                        RowLayout {
                                            id: kr
                                            required property var modelData
                                            Layout.fillWidth: true
                                            spacing: 4
                                            Text {
                                                Layout.fillWidth: true
                                                text: kr.modelData[0]
                                                elide: Text.ElideRight
                                                font.family: Theme.family; font.pixelSize: 12
                                                color: Qt.rgba(1, 1, 1, 0.78)
                                            }
                                            Repeater {
                                                model: kr.modelData[1].split(" ")
                                                // keycap with a little 3D lip
                                                Item {
                                                    id: cap
                                                    required property string modelData
                                                    implicitWidth: Math.max(22, capText.implicitWidth + 12)
                                                    implicitHeight: 24
                                                    Rectangle { anchors.fill: parent; anchors.topMargin: 2; radius: 6; color: Qt.rgba(1, 1, 1, 0.05) }
                                                    Rectangle {
                                                        anchors { left: parent.left; right: parent.right; top: parent.top }
                                                        height: 21; radius: 6
                                                        color: cap.modelData === "Super" ? Qt.rgba(root.tone.r, root.tone.g, root.tone.b, 0.22) : Qt.rgba(1, 1, 1, 0.11)
                                                        border.width: 1
                                                        border.color: Qt.rgba(1, 1, 1, 0.08)
                                                        Text {
                                                            id: capText
                                                            anchors.centerIn: parent
                                                            text: cap.modelData === "Super" ? "◆" : cap.modelData
                                                            font.family: Theme.family; font.pixelSize: cap.modelData === "Super" ? 10 : 11; font.weight: Font.DemiBold
                                                            color: cap.modelData === "Super" ? root.tone : "#f4f4f5"
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Text {
                        visible: keys.filtered.length === 0
                        Layout.alignment: Qt.AlignHCenter
                        Layout.bottomMargin: 8
                        text: "No shortcut matches “" + keys.query + "”"
                        font.family: Theme.family; font.pixelSize: 12
                        color: Qt.rgba(1, 1, 1, 0.5)
                    }
                }
            }
        }
    }

    // little slide when switching tabs
    NumberAnimation { id: swap; target: pageShift; property: "x"; from: 14; to: 0; duration: 260; easing.type: Easing.OutCubic }
}
