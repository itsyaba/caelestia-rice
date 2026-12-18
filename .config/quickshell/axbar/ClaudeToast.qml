// Claude island: a Dynamic-Island-style notch that grows out of the top edge of the screen.
//   1. a small black pill slides down from the screen edge with the Claude star spinning
//   2. it springs open; the star blooms (ripple rings and a burst of sparks)
//   3. the session title lands and Claude's last words type themselves out
// Click → jump to the session · right-click / swipe up / ✕ → dismiss · "+N" → next one
// While Claude *needs you* it glows amber and keeps pulsing until you respond.
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: root

    // [{ sid, status, title, message, address, agent }]: newest last. agent: cc, ccb or codex
    property var toasts: []
    signal jump(string sid)
    signal dismiss(string sid)

    readonly property var cur: toasts.length ? toasts[toasts.length - 1] : null
    property var shown: null          // what's drawn (kept during the close animation)
    property int phase: 0             // 0 hidden · 1 pill · 2 open
    readonly property bool waiting: shown?.status === "waiting"
    readonly property bool codex: shown?.agent === "codex"
    readonly property color tone: waiting ? "#f5b452" : codex ? "#8fb4ff" : "#d97757"
    readonly property url icon: Qt.resolvedUrl(codex ? "codex.svg" : "claude.svg")
    readonly property string who: codex ? "CODEX" : "CLAUDE · " + (shown?.agent ?? "cc").toUpperCase()
    readonly property color ink: "#0c0c0e"

    onCurChanged: {
        if (cur) {
            const fresh = !shown || shown.sid !== cur.sid || phase === 0;
            shown = cur;
            if (fresh) { phase = 1; closeT.stop(); openT.restart(); }
        } else if (phase > 0) {
            phase = 1; openT.stop(); closeT.restart();
        }
    }
    Timer { id: openT; interval: 340; onTriggered: { root.phase = 2; bloom.restart(); } }
    Timer { id: closeT; interval: 300; onTriggered: root.phase = 0 }

    visible: phase > 0 || island.y > -island.height
    color: "transparent"
    anchors.top: true
    exclusionMode: ExclusionMode.Ignore      // sit on the real screen edge, over Caelestia's frame
    implicitWidth: 640
    implicitHeight: 220
    mask: Region { item: hit }
    WlrLayershell.namespace: "axbar-island"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    Item { id: hit; x: island.x - 18; y: 0; width: island.width + 36; height: Math.max(0, island.y + island.height) }

    // soft coloured glow under the island
    RectangularShadow {
        anchors.fill: island
        offset.y: 8
        radius: island.bottomLeftRadius
        blur: 34
        spread: -6
        color: Qt.rgba(root.tone.r, root.tone.g, root.tone.b, root.phase === 2 ? 0.45 : 0)
        Behavior on color { ColorAnimation { duration: 400 } }
    }

    // concave "ears" so the island melts into the top edge
    component Ear: Canvas {
        property bool isLeft: true
        width: 18; height: 18
        y: island.y
        visible: island.y > -4
        onPaint: {
            const c = getContext("2d");
            c.reset();
            c.fillStyle = root.ink;
            c.beginPath();
            if (isLeft) { c.moveTo(0, 0); c.lineTo(18, 0); c.lineTo(18, 18); c.arc(0, 18, 18, 0, -Math.PI / 2, true); }
            else      { c.moveTo(18, 0); c.lineTo(0, 0); c.lineTo(0, 18); c.arc(18, 18, 18, Math.PI, -Math.PI / 2, false); }
            c.closePath();
            c.fill();
        }
    }
    Ear { isLeft: true;  x: island.x - 18 }
    Ear { isLeft: false; x: island.x + island.width }

    Rectangle {
        id: island
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.phase === 0 ? -height - 6 : 0
        width: root.phase === 2 ? 560 : 132
        height: root.phase === 2 ? Math.max(92, body.implicitHeight + 30) : 36
        color: root.ink
        topLeftRadius: 0
        topRightRadius: 0
        bottomLeftRadius: root.phase === 2 ? 30 : 18
        bottomRightRadius: bottomLeftRadius
        clip: true
        scale: hover.hovered && root.phase === 2 ? 1.015 : 1

        Behavior on y { NumberAnimation { duration: 320; easing.type: Easing.OutBack; easing.overshoot: 1.2 } }
        Behavior on width { SpringAnimation { spring: 3.4; damping: 0.3; epsilon: 0.4 } }
        Behavior on height { SpringAnimation { spring: 3.4; damping: 0.32; epsilon: 0.4 } }
        Behavior on bottomLeftRadius { NumberAnimation { duration: 260 } }
        Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

        HoverHandler { id: hover }

        // swipe up to dismiss · click to jump · right-click to dismiss
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            property real startY: 0
            onPressed: e => startY = e.y
            onReleased: e => {
                if (!root.shown) return;
                if (e.button === Qt.RightButton || startY - e.y > 24) root.dismiss(root.shown.sid);
                else root.jump(root.shown.sid);
            }
        }

        // ── collapsed pill: spinning star ──
        Image {
            anchors.centerIn: parent
            width: 18; height: 18
            sourceSize: Qt.size(36, 36)
            source: root.icon
            opacity: root.phase === 1 ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 150 } }
            RotationAnimation on rotation { running: root.phase === 1; loops: Animation.Infinite; from: 0; to: 360; duration: 900 }
        }

        // ── open island ──
        RowLayout {
            id: body
            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; verticalCenterOffset: 3; leftMargin: 20; rightMargin: 16 }
            spacing: 16
            opacity: root.phase === 2 ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: root.phase === 2 ? 260 : 90 } }

            // star with ripples + sparks
            Item {
                id: starBox
                Layout.preferredWidth: 52; Layout.preferredHeight: 52
                Layout.alignment: Qt.AlignVCenter

                Repeater {
                    model: 2
                    Rectangle {
                        id: ring
                        required property int index
                        anchors.centerIn: parent
                        width: 40; height: 40; radius: 20
                        color: "transparent"
                        border.width: 1.5
                        border.color: root.tone
                        opacity: 0
                        SequentialAnimation {
                            id: ripple
                            loops: root.waiting ? Animation.Infinite : 1
                            PauseAnimation { duration: ring.index * 420 }
                            ParallelAnimation {
                                NumberAnimation { target: ring; property: "scale"; from: 0.6; to: 2.1; duration: 1100; easing.type: Easing.OutCubic }
                                NumberAnimation { target: ring; property: "opacity"; from: 0.8; to: 0; duration: 1100; easing.type: Easing.OutCubic }
                            }
                        }
                        Connections { target: bloom; function onStarted() { ripple.restart(); } }
                    }
                }

                Repeater {
                    model: 10
                    Rectangle {
                        id: spark
                        required property int index
                        readonly property real ang: index / 10 * Math.PI * 2 + 0.3
                        property real dist: 0
                        x: starBox.width / 2 + Math.cos(ang) * dist - width / 2
                        y: starBox.height / 2 + Math.sin(ang) * dist - height / 2
                        width: index % 2 ? 3 : 4; height: width; radius: width / 2
                        color: index % 3 === 0 ? "#ffd9c7" : root.tone
                        opacity: 0
                        ParallelAnimation {
                            id: burst
                            NumberAnimation { target: spark; property: "dist"; from: 8; to: 30 + (spark.index % 3) * 5; duration: 720; easing.type: Easing.OutQuart }
                            SequentialAnimation {
                                NumberAnimation { target: spark; property: "opacity"; to: 1; duration: 90 }
                                NumberAnimation { target: spark; property: "opacity"; to: 0; duration: 620; easing.type: Easing.InQuad }
                            }
                        }
                        Connections { target: bloom; function onStarted() { burst.restart(); } }
                    }
                }

                Rectangle {
                    anchors.centerIn: parent
                    width: 44; height: 44; radius: 22
                    color: Qt.rgba(root.tone.r, root.tone.g, root.tone.b, 0.14)
                }
                Image {
                    id: star
                    anchors.centerIn: parent
                    width: 28; height: 28
                    sourceSize: Qt.size(56, 56)
                    source: root.icon
                    SequentialAnimation on scale {
                        running: root.waiting && root.phase === 2
                        loops: Animation.Infinite
                        NumberAnimation { to: 1.14; duration: 700; easing.type: Easing.InOutSine }
                        NumberAnimation { to: 1.0; duration: 700; easing.type: Easing.InOutSine }
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 3

                RowLayout {
                    spacing: 7
                    Text {
                        text: root.who
                        font.family: Theme.family; font.pixelSize: 10; font.weight: Font.DemiBold
                        font.letterSpacing: 2.2
                        color: Qt.rgba(1, 1, 1, 0.45)
                    }
                    Rectangle { width: 3; height: 3; radius: 1.5; color: Qt.rgba(1, 1, 1, 0.35) }
                    Text {
                        text: root.waiting ? "NEEDS YOU" : "YOUR TURN"
                        font.family: Theme.family; font.pixelSize: 10; font.weight: Font.Bold
                        font.letterSpacing: 2.2
                        color: root.tone
                    }
                }

                Text {
                    id: titleText
                    Layout.fillWidth: true
                    text: root.shown?.title ?? ""
                    elide: Text.ElideRight
                    font.family: Theme.family; font.pixelSize: 17; font.weight: Font.DemiBold
                    color: "#f4f4f5"
                    transform: Translate { id: titleShift; y: 0 }
                }

                Text {
                    id: msg
                    Layout.fillWidth: true
                    Layout.topMargin: 1
                    property string full: root.shown?.message?.trim() ?? ""
                    property real typed: full.length
                    visible: full !== ""
                    text: full.slice(0, Math.round(typed)) + (typed < full.length ? "▍" : "")
                    wrapMode: Text.WordWrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    lineHeight: 1.15
                    font.family: Theme.family; font.pixelSize: 13
                    color: Qt.rgba(1, 1, 1, 0.62)
                }
            }

            ColumnLayout {
                Layout.alignment: Qt.AlignVCenter
                spacing: 6

                // jump button
                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    width: 40; height: 40; radius: 20
                    color: root.tone
                    scale: jumpMa.pressed ? 0.92 : jumpMa.containsMouse ? 1.08 : 1
                    Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                    Text {
                        anchors.centerIn: parent
                        text: "arrow_outward"
                        font.family: Theme.icons; font.pixelSize: 22; font.weight: Font.DemiBold
                        color: root.ink
                    }
                    MouseArea {
                        id: jumpMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: if (root.shown) root.jump(root.shown.sid)
                    }
                }

                // "+N" more finished sessions: click to see the next one
                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    visible: root.toasts.length > 1
                    implicitWidth: moreText.implicitWidth + 12; implicitHeight: 18; radius: 9
                    color: Qt.rgba(1, 1, 1, moreMa.containsMouse ? 0.16 : 0.08)
                    Text {
                        id: moreText
                        anchors.centerIn: parent
                        text: "+" + (root.toasts.length - 1)
                        font.family: Theme.family; font.pixelSize: 10; font.weight: Font.DemiBold
                        color: Qt.rgba(1, 1, 1, 0.7)
                    }
                    MouseArea {
                        id: moreMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: if (root.shown) root.dismiss(root.shown.sid)
                    }
                }
            }
        }

        // ✕ appears on hover
        Rectangle {
            anchors { top: parent.top; right: parent.right; topMargin: 6; rightMargin: 12 }
            width: 18; height: 18; radius: 9
            visible: root.phase === 2
            opacity: hover.hovered ? 1 : 0
            color: Qt.rgba(1, 1, 1, xMa.containsMouse ? 0.18 : 0.08)
            Behavior on opacity { NumberAnimation { duration: 150 } }
            Text {
                anchors.centerIn: parent
                text: "close"
                font.family: Theme.icons; font.pixelSize: 12
                color: Qt.rgba(1, 1, 1, 0.75)
            }
            MouseArea {
                id: xMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: if (root.shown) root.dismiss(root.shown.sid)
            }
        }

        // a thin line of light along the bottom rim
        Rectangle {
            anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter; bottomMargin: 1 }
            width: parent.width * 0.42; height: 1.5; radius: 1
            visible: root.phase === 2
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: "transparent" }
                GradientStop { position: 0.5; color: root.tone }
                GradientStop { position: 1; color: "transparent" }
            }
            opacity: 0.8
        }
    }

    // the "bloom" sequence that plays each time the island opens
    SequentialAnimation {
        id: bloom
        ParallelAnimation {
            NumberAnimation { target: star; property: "rotation"; from: -200; to: 0; duration: 900; easing.type: Easing.OutCubic }
            SequentialAnimation {
                NumberAnimation { target: star; property: "scale"; from: 0.2; to: 1.3; duration: 320; easing.type: Easing.OutCubic }
                NumberAnimation { target: star; property: "scale"; to: 1; duration: 500; easing.type: Easing.OutElastic }
            }
            NumberAnimation { target: titleShift; property: "y"; from: 10; to: 0; duration: 420; easing.type: Easing.OutCubic }
            SequentialAnimation {
                PropertyAction { target: msg; property: "typed"; value: 0 }
                PauseAnimation { duration: 280 }
                NumberAnimation {
                    target: msg; property: "typed"; to: msg.full.length
                    duration: Math.min(1600, msg.full.length * 14)
                }
            }
        }
    }
}
