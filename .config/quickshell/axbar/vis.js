.pragma library
// Brightness (mean) and busyness (std dev) of the wallpaper behind a rectangle,
// read from a gw×gh grey grid (values 0..1) of the centre-cropped wallpaper.
function spot(grid, gw, gh, sw, sh, x, y, w, h) {
    if (!grid || grid.length !== gw * gh) return { lum: 0.3, busy: 0.2 };
    const x0 = Math.max(0, Math.floor(x / sw * gw)), x1 = Math.min(gw - 1, Math.ceil((x + w) / sw * gw));
    const y0 = Math.max(0, Math.floor(y / sh * gh)), y1 = Math.min(gh - 1, Math.ceil((y + h) / sh * gh));
    let n = 0, sum = 0, sq = 0;
    for (let j = y0; j <= y1; j++)
        for (let i = x0; i <= x1; i++) { const v = grid[j * gw + i]; sum += v; sq += v * v; n++; }
    if (!n) return { lum: 0.3, busy: 0.2 };
    const mean = sum / n;
    return { lum: mean, busy: Math.sqrt(Math.max(0, sq / n - mean * mean)) };
}
