// Material-expressive wavy progress line: the played part is a travelling sine wave,
// the rest is a flat faint track. The wave calms to a straight line when paused.
import QtQuick

Canvas {
    id: root
    property real progress: 0          // 0..1
    property bool playing: true
    property color color: "#d97757"
    property color track: Qt.rgba(1, 1, 1, 0.16)
    property real amplitude: 3
    property real wavelength: 22
    property real lineWidth: 3
    property real phase: 0
    property real amp: playing ? amplitude : 0
    Behavior on amp { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }

    implicitHeight: amplitude * 2 + lineWidth + 4
    NumberAnimation on phase { running: root.playing && root.visible; loops: Animation.Infinite; from: 0; to: Math.PI * 2; duration: 1300 }
    onPhaseChanged: requestPaint()
    onAmpChanged: requestPaint()
    onProgressChanged: requestPaint()
    onColorChanged: requestPaint()
    onWidthChanged: requestPaint()

    onPaint: {
        const c = getContext("2d");
        c.reset();
        const mid = height / 2;
        const px = Math.max(0, Math.min(1, progress)) * width;
        c.lineCap = "round";
        c.lineWidth = lineWidth;
        // remaining track
        if (px < width - 6) {
            c.strokeStyle = track;
            c.beginPath();
            c.moveTo(Math.min(width, px + 6), mid);
            c.lineTo(width - lineWidth / 2, mid);
            c.stroke();
        }
        // played wave
        if (px > 1) {
            c.strokeStyle = color;
            c.beginPath();
            const k = Math.PI * 2 / wavelength;
            for (let x = lineWidth / 2; x <= px; x += 1.5) {
                const y = mid + Math.sin(x * k - phase) * amp;
                if (x === lineWidth / 2) c.moveTo(x, y); else c.lineTo(x, y);
            }
            c.stroke();
            // playhead
            c.fillStyle = color;
            c.beginPath();
            c.roundedRect(px - 2, mid - amplitude - 3, 4, amplitude * 2 + 6, 2, 2);
            c.fill();
        }
    }
}
