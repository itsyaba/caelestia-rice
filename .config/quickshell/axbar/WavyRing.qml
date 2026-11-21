// Circular wavy progress ring (polar sine), drawn around the spinning vinyl.
import QtQuick

Canvas {
    id: root
    property real progress: 0
    property bool playing: true
    property color color: "#d97757"
    property color track: Qt.rgba(1, 1, 1, 0.14)
    property real amplitude: 2.6
    property int waves: 14
    property real lineWidth: 3.2
    property real phase: 0
    property real amp: playing ? amplitude : 0
    Behavior on amp { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }

    NumberAnimation on phase { running: root.playing && root.visible; loops: Animation.Infinite; from: 0; to: Math.PI * 2; duration: 2600 }
    onPhaseChanged: requestPaint()
    onAmpChanged: requestPaint()
    onProgressChanged: requestPaint()
    onColorChanged: requestPaint()

    onPaint: {
        const c = getContext("2d");
        c.reset();
        const cx = width / 2, cy = height / 2;
        const R = Math.min(width, height) / 2 - amplitude - lineWidth;
        const start = -Math.PI / 2;
        const end = start + Math.PI * 2 * Math.max(0, Math.min(1, progress));
        c.lineCap = "round";
        c.lineWidth = lineWidth * 0.6;
        c.strokeStyle = track;
        c.beginPath();
        c.arc(cx, cy, R, 0, Math.PI * 2);
        c.stroke();
        if (end - start < 0.01) return;
        c.lineWidth = lineWidth;
        c.strokeStyle = color;
        c.beginPath();
        for (let t = start; t <= end; t += 0.02) {
            const r = R + Math.sin((t - start) * waves - phase) * amp;
            const x = cx + Math.cos(t) * r, y = cy + Math.sin(t) * r;
            if (t === start) c.moveTo(x, y); else c.lineTo(x, y);
        }
        c.stroke();
        // glowing head
        const hr = R + Math.sin((end - start) * waves - phase) * amp;
        c.fillStyle = color;
        c.beginPath();
        c.arc(cx + Math.cos(end) * hr, cy + Math.sin(end) * hr, lineWidth * 1.3, 0, Math.PI * 2);
        c.fill();
    }
}
