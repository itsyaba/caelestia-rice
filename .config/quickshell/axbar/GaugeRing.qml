// smooth arc that fades in from its tail, with a glowing tip
import QtQuick

Canvas {
    id: ring
    property real progress: 0
    property color tone: Theme.accent
    property color ink: Theme.fg
    onInkChanged: requestPaint()
    onProgressChanged: requestPaint()
    onToneChanged: requestPaint()
    onPaint: {
        const c = getContext("2d");
        c.reset();
        const cx = width / 2, cy = height / 2, R = width / 2 - 6, lw = 4;
        const a0 = -Math.PI / 2, a1 = a0 + Math.PI * 2 * Math.max(0.001, Math.min(1, progress));
        c.lineCap = "round";
        c.lineWidth = lw;
        c.strokeStyle = Qt.rgba(ring.ink.r, ring.ink.g, ring.ink.b, 0.18);
        c.beginPath(); c.arc(cx, cy, R, 0, Math.PI * 2); c.stroke();
        // tail → tip: draw in short steps, alpha rising along the arc
        const steps = 48;
        for (let i = 0; i < steps; i++) {
            const t0 = a0 + (a1 - a0) * i / steps, t1 = a0 + (a1 - a0) * (i + 1) / steps;
            c.strokeStyle = Qt.rgba(ring.tone.r, ring.tone.g, ring.tone.b, 0.25 + 0.75 * (i + 1) / steps);
            c.beginPath(); c.arc(cx, cy, R, t0, t1 + 0.01); c.stroke();
        }
        // glowing tip
        const hx = cx + Math.cos(a1) * R, hy = cy + Math.sin(a1) * R;
        const glow = c.createRadialGradient(hx, hy, 0, hx, hy, 9);
        glow.addColorStop(0, Qt.rgba(ring.tone.r, ring.tone.g, ring.tone.b, 0.9));
        glow.addColorStop(1, Qt.rgba(ring.tone.r, ring.tone.g, ring.tone.b, 0));
        c.fillStyle = glow;
        c.beginPath(); c.arc(hx, hy, 9, 0, Math.PI * 2); c.fill();
        c.fillStyle = "white";
        c.beginPath(); c.arc(hx, hy, 2, 0, Math.PI * 2); c.fill();
    }
}
