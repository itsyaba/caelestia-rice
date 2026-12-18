// Vitals: the desktop dashboard under Caelestia's big clock, styled like it
// (bold spaced labels, thin dividers).
//   row 1: CPU · memory · disk
//   row 2: Claude: 5-hour session · weekly limit (with reset countdowns) · today's tokens
//          with a 7-day sparkline; one set per Claude account when there are several
// Waits for the wallpaper intro (hold) to finish, then the tiles cascade in: each fades up,
// its ring sweeps round and its number counts up. Bottom layer, so windows cover it;
// polling stops while it can't be seen.
// Click: CPU/memory → btop, disk → Folio, Claude → Pebble's usage panel.
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "vis.js" as Vis

PanelWindow {
    id: root

    property bool peek: false
    property bool hold: false            // wallpaper intro playing: stay hidden
    // Just below the clock (Caelestia desktopClock: top-center, scale 1.4).
    property int topOffset: 186

    readonly property var monitor: Hyprland.monitorFor(screen)
    readonly property int activeWs: monitor?.activeWorkspace?.id ?? 1
    readonly property var wsObj: Hyprland.workspaces.values.find(w => w.id === activeWs)
    readonly property bool shown: peek || !wsObj || (wsObj.toplevels?.values?.length ?? wsObj.lastIpcObject?.windows ?? 0) === 0

    // `reveal` drives the entrance. It waits a beat after landing on the desktop so a
    // starting intro can claim the screen first, and re-fires once the intro is done.
    property bool reveal: false
    onShownChanged: if (!shown) reveal = false; else revealT.restart()
    onHoldChanged: if (hold) reveal = false; else if (shown) revealT.restart()
    Timer { id: revealT; interval: 160; onTriggered: root.reveal = root.shown && !root.hold }

    WlrLayershell.namespace: "axbar-vitals"
    WlrLayershell.layer: peek ? WlrLayer.Top : WlrLayer.Bottom
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors.top: true
    margins.top: topOffset
    implicitWidth: panel.implicitWidth + 100
    implicitHeight: panel.implicitHeight + 70
    color: "transparent"
    visible: shown
    mask: Region { item: panel }

    readonly property color claudeTone: "#ffb08a"   // Claude orange, lifted so it reads over warm wallpapers
    property real now: Date.now()

    // ── text colour follows the wallpaper, tile by tile ──
    // ImageMagick turns the wallpaper (centre-cropped like Caelestia shows it) into a 160×90
    // grey grid once per wallpaper change. Each tile reads the cells right behind it:
    // bright patch → dark ink + light halo, dark patch → light ink + dark halo; the busier
    // the patch (std dev), the stronger the halo.
    property var grid: []
    readonly property int gw: 160
    readonly property int gh: 90
    readonly property real winX: ((screen?.width ?? 1536) - width) / 2

    readonly property real sw: screen?.width ?? 1536
    readonly property real sh: screen?.height ?? 864
    readonly property real cut: 0.56     // brighter than this → dark ink
    readonly property color darkInk: Qt.tint("#16121c", Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18))
    readonly property color lightInk: Qt.tint("#ffffff", Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.10))
    readonly property color lightHalo: Qt.rgba(1, 1, 1, 1)
    readonly property color darkHalo: Qt.rgba(0.03, 0.02, 0.06, 1)

    // the whole panel's patch, for dividers and the header
    readonly property var panelSpot: Vis.spot(grid, gw, gh, sw, sh, winX + panel.x, topOffset + panel.y, panel.width, panel.height)
    readonly property color ink: panelSpot.lum > cut ? darkInk : lightInk

    FileView {
        id: wallFile
        path: Quickshell.env("HOME") + "/.local/state/caelestia/wallpaper/path.txt"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: if (!sampler.running) sampler.running = true
    }
    Process {
        id: sampler
        // video wallpapers (live loops): measure their first frame
        command: ["sh", "-c", 'case "$1" in *.mp4|*.webm|*.mkv|*.mov|*.avi) src=$(ffmpeg -loglevel error -i "$1" -frames:v 1 -f image2pipe -vcodec png - | base64 -w0); echo "$src" | base64 -d | magick - -resize 160x90^ -gravity center -extent 160x90 +repage -colorspace Gray -depth 8 -compress none pgm:- ;; *) magick "$1" -resize 160x90^ -gravity center -extent 160x90 +repage -colorspace Gray -depth 8 -compress none pgm:- ;; esac',
                  "sh", wallFile.text().trim()]
        stdout: StdioCollector {
            onStreamFinished: {
                // plain PGM: P2 <w> <h> <max> then the values
                const t = this.text.replace(/#[^\n]*/g, "").trim().split(/\s+/);
                if (t[0] !== "P2") return;
                const max = Number(t[3]) || 255;
                const v = t.slice(4).map(x => Number(x) / max);
                if (v.length === root.gw * root.gh) root.grid = v;
            }
        }
    }

    // ── system readings ───────────────────────────────────────────────────
    property real cpu: 0
    property real mem: 0
    property real memUsed: 0      // GiB
    property real disk: 0
    property real diskFree: 0     // GiB
    property var prevCpu: null

    function gib(kb: real): real { return kb / 1048576; }

    FileView {
        id: stat
        path: "/proc/stat"
        onLoaded: {
            const f = text().split("\n")[0].trim().split(/\s+/).slice(1).map(Number);
            const idle = f[3] + (f[4] ?? 0);
            const total = f.reduce((a, b) => a + b, 0);
            if (root.prevCpu) {
                const dt = total - root.prevCpu.total;
                if (dt > 0) root.cpu = 1 - (idle - root.prevCpu.idle) / dt;
            }
            root.prevCpu = { idle, total };
        }
    }
    FileView {
        id: meminfo
        path: "/proc/meminfo"
        onLoaded: {
            const m = {};
            for (const l of text().split("\n")) {
                const p = l.split(/:\s+/);
                if (p.length === 2) m[p[0]] = parseInt(p[1]);
            }
            const used = m.MemTotal - m.MemAvailable;
            root.mem = used / m.MemTotal;
            root.memUsed = root.gib(used);
        }
    }
    Process {
        id: df
        command: ["df", "-k", "--output=used,size,avail", "/"]
        stdout: StdioCollector {
            onStreamFinished: {
                const f = this.text.trim().split("\n")[1]?.trim().split(/\s+/).map(Number);
                if (!f) return;
                root.disk = f[0] / f[1];
                root.diskFree = root.gib(f[2]);
            }
        }
    }
    Timer {
        interval: 2000; repeat: true; triggeredOnStart: true
        running: root.shown
        onTriggered: { stat.reload(); meminfo.reload(); root.now = Date.now(); }
    }
    Timer {
        interval: 60000; repeat: true; triggeredOnStart: true
        running: root.shown
        onTriggered: if (!df.running) df.running = true
    }

    // ── Claude usage (Omarchy's record; refreshed here since its panel isn't running) ──
    property var claudeRec: null
    readonly property var claudeAccounts: {
        const r = claudeRec;
        if (!r) return [];
        const multi = (r.accounts ?? []).length > 1;
        const list = multi ? r.accounts.map(a => ({ label: a.label ?? a.id ?? "", limits: a.limits ?? [] }))
                           : [{ label: "", limits: r.limits ?? [] }];
        return list.map(a => ({
            label: a.label,
            session: a.limits.find(l => /session/i.test(l.label ?? "")) ?? null,
            weekly: a.limits.find(l => /^weekly/i.test(l.label ?? "")) ?? null
        }));
    }
    readonly property var spark: (claudeRec?.recentDays ?? []).slice(-7).map(d => d.messageCount ?? 0)

    FileView {
        path: Quickshell.env("HOME") + "/.local/state/omarchy/agents/usage/claude.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: { try { root.claudeRec = JSON.parse(text()); } catch (e) {} }
    }
    property real lastUsageRun: 0
    Process {
        id: usageUpd
        command: ["omarchy-agent-usage-update", "claude"]
    }
    function refreshUsage(): void {
        if (usageUpd.running || Date.now() - lastUsageRun < 120000) return;
        lastUsageRun = Date.now();
        usageUpd.running = true;
    }
    onRevealChanged: if (reveal) refreshUsage()
    Timer { interval: 300000; repeat: true; running: root.shown; onTriggered: root.refreshUsage() }

    function untilText(iso: string): string {
        if (!iso) return "";
        const ms = new Date(iso).getTime() - now;
        if (ms <= 0) return "NOW";
        const m = Math.floor(ms / 60000);
        if (m < 60) return m + "M";
        if (m < 24 * 60) return Math.floor(m / 60) + "H " + (m % 60) + "M";
        return new Date(iso).toLocaleDateString(Qt.locale("en_US"), "ddd").toUpperCase();
    }
    function compact(n: real): var {
        if (n >= 1e9) return { v: n / 1e9, u: "B" };
        if (n >= 1e6) return { v: n / 1e6, u: "M" };
        if (n >= 1e3) return { v: n / 1e3, u: "K" };
        return { v: n, u: "" };
    }

    // ── one tile ──────────────────────────────────────────────────────────
    component Gauge: Item {
        id: g
        property real value: 0                 // ring fill 0..1
        property real amount: 0                // the number, counted up on entrance
        property int decimals: 0
        property string unit: ""
        property string icon
        property url image
        property var bars: []                  // sparkline instead of a ring
        property string label
        property var click: []
        property int order: 0
        property color base: Theme.accent
        readonly property color tone: value > 0.9 ? Theme.urgent : value > 0.75 ? Theme.warm : base
        // what's behind this tile decides its ink
        readonly property var spot: {
            root.grid; g.width; g.height; panel.width; panel.height;
            const pt = g.mapToItem(null, 0, 0);
            return Vis.spot(root.grid, root.gw, root.gh, root.sw, root.sh, root.winX + pt.x, root.topOffset + pt.y, g.width, g.height);
        }
        readonly property color ink: spot.lum > root.cut ? root.darkInk : root.lightInk
        layer.enabled: true
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: g.spot.lum > root.cut ? root.lightHalo : root.darkHalo
            shadowBlur: 1.0
            blurMax: 20 + Math.round(Math.min(1, g.spot.busy * 2.5) * 28)
            shadowVerticalOffset: 0
            shadowOpacity: 0.6 + Math.min(0.4, g.spot.busy * 1.5)
        }
        Behavior on value { NumberAnimation { duration: 700; easing.type: Easing.OutCubic } }

        // entrance: fade/slide up after `order` beats, ring sweeps, number counts
        property real enter: 0
        property real sweep: 0
        readonly property bool live: root.reveal
        onLiveChanged: {
            if (live) { enter = 0; sweep = 0; outAnim.stop(); inAnim.restart(); }
            else { inAnim.stop(); outAnim.restart(); }
        }
        Component.onCompleted: if (live) { enter = 1; sweep = 1; }
        SequentialAnimation {
            id: inAnim
            PauseAnimation { duration: g.order * 85 }
            ParallelAnimation {
                NumberAnimation { target: g; property: "enter"; to: 1; duration: 460; easing.type: Easing.OutCubic }
                NumberAnimation { target: g; property: "sweep"; to: 1; duration: 1100; easing.type: Easing.OutQuart }
            }
        }
        NumberAnimation { id: outAnim; target: g; property: "enter"; to: 0; duration: 160 }

        opacity: enter
        transform: Translate { y: (1 - g.enter) * 16 }

        implicitWidth: gRow.implicitWidth
        implicitHeight: 60
        scale: gMa.containsMouse ? 1.06 : 1
        Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutBack } }

        RowLayout {
            id: gRow
            anchors.verticalCenter: parent.verticalCenter
            spacing: 12

            Item {
                implicitWidth: 56; implicitHeight: 56
                GaugeRing {
                    visible: g.bars.length === 0
                    anchors.fill: parent
                    progress: g.value * g.sweep
                    tone: g.tone
                    ink: g.ink
                }
                Text {
                    visible: g.bars.length === 0 && !g.image.toString()
                    anchors.centerIn: parent
                    text: g.icon
                    font.family: Theme.icons
                    font.pixelSize: 20
                    color: g.ink
                }
                Image {
                    visible: g.bars.length === 0 && !!g.image.toString()
                    anchors.centerIn: parent
                    width: 20; height: 20
                    source: g.image
                    sourceSize: Qt.size(40, 40)
                    smooth: true
                }
                // 7-day sparkline: bars grow with the sweep, today's bar glows
                Row {
                    visible: g.bars.length > 0
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 9
                    height: 38
                    spacing: 3
                    Repeater {
                        model: g.bars
                        Rectangle {
                            id: bar
                            required property var modelData
                            required property int index
                            readonly property real peak: Math.max(1, ...g.bars)
                            readonly property bool today: index === g.bars.length - 1
                            y: 38 - height
                            width: 5
                            height: Math.max(3, 38 * (modelData / peak) * g.sweep)
                            radius: 2.5
                            color: today ? g.tone : Qt.rgba(g.ink.r, g.ink.g, g.ink.b, 0.35)
                        }
                    }
                }
            }
            ColumnLayout {
                spacing: 3
                Text {
                    text: (g.amount * g.sweep).toFixed(g.decimals) + g.unit
                    font.family: Theme.family
                    font.pixelSize: 24
                    font.weight: Font.DemiBold
                    font.features: { "tnum": 1 }
                    color: g.ink
                }
                Text {
                    text: g.label
                    font.family: Theme.family
                    font.pixelSize: 11
                    font.weight: Font.Bold
                    font.letterSpacing: 2.2
                    color: Qt.rgba(g.ink.r, g.ink.g, g.ink.b, 0.78)
                }
            }
        }
        MouseArea {
            id: gMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: if (g.click.length) Quickshell.execDetached(g.click)
        }
    }

    component Divider: Rectangle {
        property int order: 0
        implicitWidth: 2; implicitHeight: 40
        radius: 1
        color: Qt.rgba(root.ink.r, root.ink.g, root.ink.b, 0.35)
        opacity: root.reveal ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 500 } }
    }

    // ── layout ────────────────────────────────────────────────────────────
    ColumnLayout {
        id: panel
        anchors.horizontalCenter: parent.horizontalCenter
        y: 24
        spacing: 12


        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: 26
            Gauge {
                order: 0
                value: root.cpu; amount: root.cpu * 100; unit: "%"
                icon: "memory"
                label: "CPU"
                click: ["uwsm", "app", "--", "kitty", "-e", "btop"]
            }
            Divider {}
            Gauge {
                order: 1
                value: root.mem; amount: root.memUsed; decimals: 1; unit: " GB"
                icon: "memory_alt"
                label: "MEMORY · " + Math.round(root.mem * 100) + "%"
                click: ["uwsm", "app", "--", "kitty", "-e", "btop"]
            }
            Divider {}
            Gauge {
                order: 2
                value: root.disk; amount: root.disk * 100; unit: "%"
                icon: "hard_drive"
                label: "DISK · " + Math.round(root.diskFree) + " GB FREE"
                click: ["uwsm", "app", "--", "folio", "/"]
            }
        }

        // ── Claude header: hairline · star · CLAUDE · PLAN · hairline ──
        RowLayout {
            id: hdr
            visible: root.claudeRec !== null
            readonly property var spot: {
                root.grid; hdr.width; panel.width; panel.height;
                const pt = hdr.mapToItem(null, 0, 0);
                return Vis.spot(root.grid, root.gw, root.gh, root.sw, root.sh, root.winX + pt.x, root.topOffset + pt.y, hdr.width, hdr.height);
            }
            readonly property color ink: spot.lum > root.cut ? root.darkInk : root.lightInk
            layer.enabled: true
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowColor: hdr.spot.lum > root.cut ? root.lightHalo : root.darkHalo
                shadowBlur: 1.0
                blurMax: 20 + Math.round(Math.min(1, hdr.spot.busy * 2.5) * 28)
                shadowVerticalOffset: 0
                shadowOpacity: 0.6 + Math.min(0.4, hdr.spot.busy * 1.5)
            }
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: 4
            spacing: 10
            opacity: root.reveal ? 1 : 0
            Behavior on opacity { SequentialAnimation { PauseAnimation { duration: root.reveal ? 240 : 0 } NumberAnimation { duration: 500 } } }
            Rectangle {
                implicitWidth: 90; implicitHeight: 1
                gradient: Gradient { orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: "transparent" }
                    GradientStop { position: 1; color: Qt.rgba(root.claudeTone.r, root.claudeTone.g, root.claudeTone.b, 0.8) } }
            }
            Image {
                Layout.preferredWidth: 13; Layout.preferredHeight: 13
                source: Qt.resolvedUrl("claude.svg")
                sourceSize: Qt.size(26, 26)
                RotationAnimation on rotation { running: root.reveal; loops: Animation.Infinite; from: 0; to: 360; duration: 9000 }
            }
            Text {
                text: "CLAUDE" + (root.claudeRec?.tierLabel ? "  ·  " + root.claudeRec.tierLabel.toUpperCase() : "")
                font.family: Theme.family
                font.pixelSize: 11
                font.weight: Font.Bold
                font.letterSpacing: 3
                color: Qt.rgba(hdr.ink.r, hdr.ink.g, hdr.ink.b, 0.9)
            }
            Rectangle {
                implicitWidth: 90; implicitHeight: 1
                gradient: Gradient { orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: Qt.rgba(root.claudeTone.r, root.claudeTone.g, root.claudeTone.b, 0.8) }
                    GradientStop { position: 1; color: "transparent" } }
            }
        }

        Repeater {
            model: root.claudeAccounts
            RowLayout {
                id: acc
                required property var modelData
                required property int index
                readonly property string prefix: modelData.label ? modelData.label.toUpperCase() + " · " : ""
                readonly property var usageCmd: ["qs", "-c", "pebble", "ipc", "call", "usage", "toggle"]
                Layout.alignment: Qt.AlignHCenter
                spacing: 26
                Gauge {
                    order: 3 + acc.index * 3
                    base: root.claudeTone
                    value: acc.modelData.session?.percent ?? 0
                    amount: (acc.modelData.session?.percent ?? 0) * 100; unit: "%"
                    image: Qt.resolvedUrl("claude.svg")
                    label: acc.prefix + "SESSION · " + (acc.modelData.session ? "RESETS " + root.untilText(acc.modelData.session.resetsAt) : "—")
                    click: acc.usageCmd
                }
                Divider {}
                Gauge {
                    order: 4 + acc.index * 3
                    base: root.claudeTone
                    value: acc.modelData.weekly?.percent ?? 0
                    amount: (acc.modelData.weekly?.percent ?? 0) * 100; unit: "%"
                    icon: "date_range"
                    label: acc.prefix + "WEEK · " + (acc.modelData.weekly ? "RESETS " + root.untilText(acc.modelData.weekly.resetsAt) : "—")
                    click: acc.usageCmd
                }
                Divider { visible: acc.index === 0 }
                Gauge {
                    visible: acc.index === 0          // tokens are per machine, not per account
                    order: 5
                    base: root.claudeTone
                    readonly property var tk: root.compact(root.claudeRec?.todayTotalTokens ?? 0)
                    amount: tk.v; decimals: tk.u ? 1 : 0; unit: tk.u
                    bars: root.spark.length ? root.spark : [0]
                    label: "TODAY · " + (root.claudeRec?.todayPrompts ?? 0) + " PROMPTS"
                    click: acc.usageCmd
                }
            }
        }
    }
}
