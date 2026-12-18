// Password prompt for sudo's askpass (run by ~/.local/bin/claude-askpass, one instance per prompt).
// Overlay on the focused monitor, whatever workspace you're on; grabs the keyboard.
// Enter → the password goes down the FIFO in $ASKPASS_FIFO (never touches disk) · Esc / Cancel → nothing.
//
// Look: blurred, dimmed desktop (Hyprland layer rule "askpass" in hypr/yeab.lua) · glass card with a
// slowly orbiting gradient rim and a breathing glow · Claude's star (or a lock) inside a wavy ring
// with orbiting sparks · password as dots that pop in · the command in a terminal chip ·
// wrong password → shake + red rim · authorise → the lock springs open and the card zooms away.
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

ShellRoot {
    id: shell

    readonly property string prompt: Quickshell.env("ASKPASS_PROMPT") || "Password"
    readonly property string what: Quickshell.env("ASKPASS_COMMAND") || ""
    readonly property string who: Quickshell.env("ASKPASS_WHO") || "A command"
    readonly property bool isClaude: who === "Claude"
    readonly property bool retry: Quickshell.env("ASKPASS_RETRY") === "1"
    readonly property color claude: "#d97757"
    readonly property color hue: isClaude ? claude : Theme.accent
    readonly property color hue2: Theme.warm

    property string state: "ask"        // ask · granted · cancelled

    function submit(pw: string): void {
        if (state !== "ask" || pw === "") return;
        out.setText(pw + "\n");          // sudo gets it right away; the rest is just the exit
        state = "granted";
        quitT.interval = 650;
        quitT.start();
    }
    function cancel(): void {
        if (state !== "ask") return;
        out.setText("");                 // closes the FIFO empty: sudo sees no password
        state = "cancelled";
        quitT.interval = 280;
        quitT.start();
    }
    Timer { id: quitT; onTriggered: Qt.quit() }

    FileView {
        id: out
        path: Quickshell.env("ASKPASS_FIFO")
        atomicWrites: false              // straight into the FIFO, never a temp file
        blockWrites: true
        printErrors: false
    }

    PanelWindow {
        id: win
        screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
        WlrLayershell.namespace: "askpass"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        exclusionMode: ExclusionMode.Ignore
        anchors { top: true; bottom: true; left: true; right: true }
        color: "transparent"

        property real appear: 0
        Component.onCompleted: appear = 1
        Behavior on appear { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }

        // ── backdrop: dim + vignette tinted with the accent (Hyprland blurs behind it) ──
        Rectangle {
            anchors.fill: parent
            opacity: shell.state === "ask" ? win.appear : 0
            Behavior on opacity { NumberAnimation { duration: 320 } }
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.rgba(0, 0, 0, 0.30) }
                GradientStop { position: 0.5; color: Qt.rgba(shell.hue.r * 0.15, shell.hue.g * 0.15, shell.hue.b * 0.15, 0.45) }
                GradientStop { position: 1; color: Qt.rgba(0, 0, 0, 0.55) }
            }
            MouseArea { anchors.fill: parent; onClicked: field.forceActiveFocus() }
        }

        // ── the card ──
        Item {
            id: stage
            anchors.centerIn: parent
            width: 460
            height: col.implicitHeight + 56

            opacity: shell.state === "cancelled" ? 0 : shell.state === "granted" ? 0 : win.appear
            scale: shell.state === "granted" ? 1.12 : shell.state === "cancelled" ? 0.92 : 0.9 + 0.1 * win.appear
            Behavior on opacity { NumberAnimation { duration: shell.state === "granted" ? 420 : 240; easing.type: Easing.InCubic } }
            Behavior on scale { NumberAnimation { duration: shell.state === "ask" ? 520 : 420; easing.type: shell.state === "ask" ? Easing.OutBack : Easing.InCubic } }
            transform: Translate { id: shove; y: (1 - win.appear) * 30 + (shell.state === "cancelled" ? 24 : 0) }

            // breathing glow
            RectangularShadow {
                anchors.fill: rim
                radius: rim.radius
                blur: 46
                spread: -4
                color: Qt.rgba(glowTone.r, glowTone.g, glowTone.b, 0.38 + 0.18 * breathe.v)
                readonly property color glowTone: shake.bad ? Theme.urgent : shell.hue
                QtObject { id: breathe; property real v: 0 }
                SequentialAnimation {
                    running: true; loops: Animation.Infinite
                    NumberAnimation { target: breathe; property: "v"; to: 1; duration: 1800; easing.type: Easing.InOutSine }
                    NumberAnimation { target: breathe; property: "v"; to: 0; duration: 1800; easing.type: Easing.InOutSine }
                }
            }

            // orbiting gradient rim: a spinning sweep, masked to a rounded frame
            Item {
                id: rim
                anchors.fill: parent
                property real radius: 30
                Item {
                    id: sweepSrc
                    anchors.fill: parent
                    visible: false
                    layer.enabled: true
                    Rectangle {
                        anchors.centerIn: parent
                        width: Math.hypot(parent.width, parent.height) + 20
                        height: width
                        rotation: spin.angle
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.00; color: shake.bad ? Theme.urgent : shell.hue }
                            GradientStop { position: 0.35; color: Qt.rgba(1, 1, 1, 0.06) }
                            GradientStop { position: 0.65; color: Qt.rgba(1, 1, 1, 0.06) }
                            GradientStop { position: 1.00; color: shake.bad ? Theme.urgent : shell.hue2 }
                        }
                    }
                }
                Rectangle {
                    id: rimMask
                    anchors.fill: parent
                    radius: rim.radius
                    visible: false
                    layer.enabled: true
                }
                MultiEffect {
                    anchors.fill: parent
                    source: sweepSrc
                    maskEnabled: true
                    maskSource: rimMask
                }
                QtObject { id: spin; property real angle: 0 }
                NumberAnimation { target: spin; property: "angle"; from: 0; to: 360; duration: 7000; loops: Animation.Infinite; running: true }
            }

            // glass face
            Rectangle {
                id: card
                anchors { fill: parent; margins: 1.6 }
                radius: rim.radius - 1.6
                color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.94)
                // soft highlight across the top
                Rectangle {
                    anchors { left: parent.left; right: parent.right; top: parent.top }
                    height: 90
                    radius: parent.radius
                    gradient: Gradient {
                        GradientStop { position: 0; color: Qt.rgba(shell.hue.r, shell.hue.g, shell.hue.b, 0.13) }
                        GradientStop { position: 1; color: "transparent" }
                    }
                }
            }

            // wrong password: shake + red rim (sudo re-runs askpass, so this plays on a fresh window)
            QtObject { id: shake; property real x: 0; property bool bad: shell.retry }
            Timer { running: shell.retry; interval: 1600; onTriggered: shake.bad = false }
            SequentialAnimation {
                running: shell.retry
                PauseAnimation { duration: 260 }
                NumberAnimation { target: shake; property: "x"; to: -14; duration: 55 }
                NumberAnimation { target: shake; property: "x"; to: 12; duration: 70 }
                NumberAnimation { target: shake; property: "x"; to: -8; duration: 60 }
                NumberAnimation { target: shake; property: "x"; to: 5; duration: 55 }
                NumberAnimation { target: shake; property: "x"; to: 0; duration: 50 }
            }

            ColumnLayout {
                id: col
                x: 30 + shake.x
                y: 28
                width: parent.width - 60
                spacing: 16

                // ── emblem: star / lock in a wavy ring, sparks orbiting ──
                Item {
                    Layout.alignment: Qt.AlignHCenter
                    implicitWidth: 96; implicitHeight: 96

                    WavyRing {
                        anchors.fill: parent
                        progress: 1
                        playing: true
                        amplitude: shell.state === "granted" ? 0 : 2.4
                        waves: 10
                        lineWidth: 2.6
                        color: shake.bad ? Theme.urgent : shell.hue
                        track: "transparent"
                        opacity: 0.9
                    }
                    // pulse rings
                    Repeater {
                        model: 2
                        Rectangle {
                            id: pulse
                            required property int index
                            anchors.centerIn: parent
                            width: 60; height: 60; radius: 30
                            color: "transparent"
                            border.width: 1.5
                            border.color: shell.hue
                            opacity: 0
                            SequentialAnimation {
                                running: true; loops: Animation.Infinite
                                PauseAnimation { duration: pulse.index * 1200 }
                                ParallelAnimation {
                                    NumberAnimation { target: pulse; property: "scale"; from: 0.9; to: 1.7; duration: 2400; easing.type: Easing.OutCubic }
                                    NumberAnimation { target: pulse; property: "opacity"; from: 0.55; to: 0; duration: 2400; easing.type: Easing.OutCubic }
                                }
                            }
                        }
                    }
                    // orbiting sparks
                    Repeater {
                        model: 3
                        Item {
                            id: orbit
                            required property int index
                            anchors.fill: parent
                            rotation: index * 120
                            NumberAnimation on rotation {
                                from: orbit.index * 120; to: orbit.index * 120 + 360
                                duration: 5200 + orbit.index * 900; loops: Animation.Infinite; running: true
                            }
                            Rectangle {
                                x: parent.width / 2 - width / 2
                                y: -2
                                width: 5 - orbit.index; height: width; radius: width / 2
                                color: orbit.index === 1 ? shell.hue2 : shell.hue
                                layer.enabled: true
                                layer.effect: MultiEffect { shadowEnabled: true; shadowColor: shell.hue; shadowBlur: 0.6; shadowVerticalOffset: 0 }
                            }
                        }
                    }
                    // the core
                    Rectangle {
                        anchors.centerIn: parent
                        width: 58; height: 58; radius: 29
                        color: Qt.rgba(shell.hue.r, shell.hue.g, shell.hue.b, 0.16)
                        border.width: 1
                        border.color: Qt.rgba(shell.hue.r, shell.hue.g, shell.hue.b, 0.45)

                        Image {
                            visible: shell.isClaude && shell.state !== "granted"
                            anchors.centerIn: parent
                            width: 30; height: 30
                            source: Qt.resolvedUrl("claude.svg")
                            sourceSize: Qt.size(60, 60)
                            smooth: true
                            NumberAnimation on rotation { from: 0; to: 360; duration: 6000; loops: Animation.Infinite; running: true }
                        }
                        Text {
                            id: lock
                            visible: !shell.isClaude || shell.state === "granted"
                            anchors.centerIn: parent
                            text: shell.state === "granted" ? "lock_open" : "lock"
                            font.family: Theme.icons
                            font.pixelSize: 28
                            color: shake.bad ? Theme.urgent : shell.hue
                            scale: shell.state === "granted" ? 1.25 : 1
                            Behavior on scale { NumberAnimation { duration: 380; easing.type: Easing.OutBack; easing.overshoot: 3 } }
                        }
                    }
                }

                // ── headline ──
                ColumnLayout {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: 3
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: shell.state === "granted" ? "Unlocked" : shell.who + " needs your password"
                        font.family: Theme.family; font.pixelSize: 18; font.weight: Font.DemiBold
                        color: Theme.fg
                    }
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: shake.bad ? "That didn't work, try again" : "ADMINISTRATOR ACCESS  ·  SUDO"
                        font.family: Theme.family
                        font.pixelSize: shake.bad ? 12 : 10
                        font.weight: Font.Bold
                        font.letterSpacing: shake.bad ? 0.5 : 2.6
                        color: shake.bad ? Theme.urgent : Qt.rgba(shell.hue.r, shell.hue.g, shell.hue.b, 0.9)
                    }
                }

                // ── terminal chip with the exact command ──
                Rectangle {
                    visible: shell.what !== ""
                    Layout.fillWidth: true
                    implicitHeight: chip.implicitHeight + 34
                    radius: 14
                    color: Qt.rgba(0, 0, 0, 0.32)
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, 0.07)
                    // traffic lights
                    Row {
                        x: 12; y: 9
                        spacing: 5
                        Repeater {
                            model: ["#ff5f57", "#febc2e", "#28c840"]
                            Rectangle { required property string modelData; width: 7; height: 7; radius: 3.5; color: modelData; opacity: 0.85 }
                        }
                    }
                    Row {
                        id: chip
                        x: 14; y: 24
                        width: parent.width - 28
                        spacing: 8
                        Text {
                            text: "#"
                            font.family: "monospace"; font.pixelSize: 13; font.weight: Font.Bold
                            color: shell.hue
                        }
                        Text {
                            width: parent.width - 20
                            text: shell.what
                            wrapMode: Text.WrapAnywhere
                            maximumLineCount: 4
                            elide: Text.ElideRight
                            font.family: "monospace"; font.pixelSize: 13
                            color: Theme.fg
                        }
                    }
                }

                // ── password: hidden input, drawn as popping dots ──
                Rectangle {
                    id: box
                    Layout.fillWidth: true
                    implicitHeight: 50
                    radius: 16
                    color: Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.06)
                    border.width: field.activeFocus ? 1.6 : 1
                    border.color: shake.bad ? Theme.urgent : field.activeFocus ? shell.hue : Theme.hair
                    Behavior on border.color { ColorAnimation { duration: 200 } }

                    Text {
                        x: 16
                        anchors.verticalCenter: parent.verticalCenter
                        text: "key"
                        font.family: Theme.icons; font.pixelSize: 19
                        color: field.text ? shell.hue : Theme.muted
                        Behavior on color { ColorAnimation { duration: 200 } }
                    }

                    TextInput {
                        id: field
                        anchors.fill: parent
                        opacity: 0                   // drawn by the dots below
                        echoMode: TextInput.Password
                        focus: true
                        Component.onCompleted: forceActiveFocus()
                        Keys.onReturnPressed: shell.submit(text)
                        Keys.onEnterPressed: shell.submit(text)
                        Keys.onEscapePressed: shell.cancel()
                    }

                    Text {
                        visible: !field.text
                        x: 46
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Type your password"
                        font.family: Theme.family; font.pixelSize: 13
                        color: Theme.muted
                    }

                    Row {
                        id: dots
                        x: 46
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 7
                        clip: false
                        Repeater {
                            model: Math.min(field.text.length, 22)
                            Rectangle {
                                id: dot
                                required property int index
                                width: 10; height: 10; radius: 5
                                anchors.verticalCenter: parent.verticalCenter
                                gradient: Gradient {
                                    GradientStop { position: 0; color: shell.hue }
                                    GradientStop { position: 1; color: shell.hue2 }
                                }
                                scale: 0
                                Component.onCompleted: scale = 1
                                Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutBack; easing.overshoot: 2.6 } }
                            }
                        }
                        // caret
                        Rectangle {
                            width: 2; height: 20; radius: 1
                            anchors.verticalCenter: parent.verticalCenter
                            color: shell.hue
                            visible: field.activeFocus
                            SequentialAnimation on opacity {
                                loops: Animation.Infinite; running: true
                                NumberAnimation { to: 0; duration: 520 }
                                NumberAnimation { to: 1; duration: 520 }
                            }
                        }
                    }
                }

                // ── actions ──
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    // keycap hints
                    Row {
                        spacing: 6
                        component Cap: Rectangle {
                            property string k
                            property string t
                            implicitWidth: capRow.implicitWidth + 12; implicitHeight: 22; radius: 6
                            color: Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.06)
                            border.width: 1; border.color: Theme.hair
                            Row {
                                id: capRow
                                anchors.centerIn: parent
                                spacing: 5
                                Text { text: parent.parent.k; font.family: Theme.family; font.pixelSize: 10; font.weight: Font.Bold; color: Theme.fg }
                                Text { text: parent.parent.t; font.family: Theme.family; font.pixelSize: 10; color: Theme.muted }
                            }
                        }
                        Cap { k: "↵"; t: "authorize" }
                        Cap { k: "esc"; t: "cancel" }
                    }

                    Item { Layout.fillWidth: true }

                    component Btn: Rectangle {
                        id: b
                        property string label
                        property bool primary: false
                        signal clicked()
                        implicitWidth: bt.implicitWidth + 34; implicitHeight: 38; radius: 19
                        scale: bm.pressed ? 0.95 : bm.containsMouse ? 1.04 : 1
                        Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack } }
                        color: primary ? "transparent" : (bm.containsMouse ? Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.10) : "transparent")
                        border.width: primary ? 0 : 1
                        border.color: Theme.hair
                        gradient: primary ? grad : null
                        Gradient {
                            id: grad
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0; color: Qt.lighter(shell.hue, bm.containsMouse ? 1.15 : 1) }
                            GradientStop { position: 1; color: Qt.lighter(shell.hue2, bm.containsMouse ? 1.15 : 1) }
                        }
                        Text {
                            id: bt
                            anchors.centerIn: parent
                            text: b.label
                            font.family: Theme.family; font.pixelSize: 13; font.weight: Font.DemiBold
                            color: b.primary ? "#1a1210" : Theme.fg
                        }
                        MouseArea { id: bm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: b.clicked() }
                    }
                    Btn { label: "Cancel"; onClicked: shell.cancel() }
                    Btn { label: "Authorize"; primary: true; onClicked: shell.submit(field.text) }
                }
            }
        }
    }
}
