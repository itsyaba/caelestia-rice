// A bar chip whose text comes from any shell command (idea from Noctalia's script widgets).
// Configure in ~/.config/axbar/chips.json:
//   [{ "icon": "<material symbol>", "command": "<sh>", "interval": <seconds>, "click": "<sh, optional>" }]
// A command may also print JSON: {"text": "...", "alert": true} (alert tints the chip).
import QtQuick
import Quickshell
import Quickshell.Io

Rectangle {
    id: chip
    property var spec: ({})
    property string out: "…"
    property bool alert: false

    implicitHeight: 30
    implicitWidth: row.implicitWidth + 22
    radius: 15
    color: alert ? Qt.rgba(Theme.urgent.r, Theme.urgent.g, Theme.urgent.b, 0.25)
         : ma.containsMouse ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22) : Theme.frost
    border.width: 1
    border.color: Theme.rim
    Behavior on implicitWidth { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 6
        Text {
            visible: !!chip.spec.icon
            anchors.verticalCenter: parent.verticalCenter
            text: chip.spec.icon ?? ""
            font.family: Theme.icons; font.pixelSize: 16
            color: Theme.accent
        }
        Text {
            id: label
            anchors.verticalCenter: parent.verticalCenter
            text: chip.out
            font.family: Theme.family; font.pixelSize: 12; font.weight: Font.Medium
            font.features: { "tnum": 1 }
            color: Theme.fg
        }
    }

    Process {
        id: proc
        command: ["sh", "-c", chip.spec.command ?? "true"]
        stdout: StdioCollector {
            onStreamFinished: {
                const t = this.text.trim();
                try {
                    const j = JSON.parse(t);
                    if (j && typeof j === "object") { chip.out = String(j.text ?? ""); chip.alert = !!j.alert; return; }
                } catch (e) {}
                chip.out = t.split("\n")[0];
            }
        }
    }
    Timer {
        interval: Math.max(1, chip.spec.interval ?? 30) * 1000
        repeat: true
        running: chip.visible
        triggeredOnStart: true
        onTriggered: if (!proc.running) proc.running = true
    }
    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: chip.spec.click ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: if (chip.spec.click) Quickshell.execDetached(["sh", "-c", "uwsm app -- " + chip.spec.click])
    }
}
