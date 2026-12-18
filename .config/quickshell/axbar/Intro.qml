// Intro: replays the wallpaper's animated intro every time you land on an empty workspace.
// Works for any background that ships an intro clip, Omarchy-style: <dir>/intros/<stem>.<mp4|m4v|mov|webm|mkv>
// next to <dir>/<stem>.<webp|jpg|png…> (every Omarchy theme's backgrounds follow this).
// The clip fades in over Caelestia's wallpaper, plays once (muted) and fades out onto the
// still it ends on. Skipped when `omarchy theme bg intro disable` is set, when the workspace
// has windows, or while a window opens mid-play (it fades straight out).
pragma ComponentBehavior: Bound

import QtQuick
import QtMultimedia
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

PanelWindow {
    id: root

    readonly property var monitor: Hyprland.monitorFor(screen)
    readonly property int activeWs: monitor?.activeWorkspace?.id ?? 1
    readonly property var wsObj: Hyprland.workspaces.values.find(w => w.id === activeWs)
    readonly property bool empty: !wsObj || (wsObj.toplevels?.values?.length ?? wsObj.lastIpcObject?.windows ?? 0) === 0

    property string intro: ""        // resolved clip for the current wallpaper ("" = none)
    property bool active: false      // a play is in progress (window mapped)
    property bool started: false
    // true from the moment you land on a workspace until the intro has faded out,
    // so the bar and gauges can stay out of its way (and come in after it)
    readonly property bool busy: active || (settle.running && intro !== "")
    property bool preview: false     // ipc intro preview: play above windows, ignoring the empty check

    WlrLayershell.namespace: "axbar-intro"
    WlrLayershell.layer: preview ? WlrLayer.Overlay : WlrLayer.Background
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    mask: Region {}                  // never takes clicks
    visible: active

    function play(): void {
        if (!intro || (!empty && !preview)) return;
        fadeOut.stop();
        video.opacity = 0;
        started = false;
        active = true;
        player.source = "file://" + intro;
        player.position = 0;
        player.play();
    }
    function finish(): void {
        if (!active) return;
        fadeIn.stop();
        fadeOut.restart();
    }
    function reset(): void {
        player.stop();
        player.source = "";
        active = false;
        started = false;
        preview = false;
    }

    // the "empty" binding still describes the previous workspace when this fires: decide a beat later
    onActiveWsChanged: { preview = false; settle.restart(); }
    Timer {
        id: settle
        interval: 60
        onTriggered: if (root.empty) root.play(); else if (root.active) root.finish()
    }
    onEmptyChanged: if (!empty && active && !preview) finish()

    // ── which clip belongs to the wallpaper Caelestia is showing ──
    FileView {
        id: wallPath
        path: Quickshell.env("HOME") + "/.local/state/caelestia/wallpaper/path.txt"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            // a new wallpaper (not the first read at startup) plays its own intro right away
            const p = text().trim();
            // (switching to a live loop is the second half of a "live-" pick: its intro already played)
            if (root.lastWall !== "" && p !== root.lastWall && !/\/loops\//.test(p)) root.playWhenResolved = true;
            root.lastWall = p;
            resolver.running = true;
            // a "live-" entry from omarchy-walls-sync: play the still's intro, and meanwhile
            // swap Caelestia's wallpaper for the looping video so it keeps moving after
            if (/\/live-[^\/]+$/.test(p)) { goLive.command = ["sh", "-c", root.liveScript, "sh", p]; goLive.running = true; }
        }
    }
    property string lastWall: ""
    readonly property string liveScript: `
        bg=$(readlink -f "$(dirname "$1")/$(basename "$1" | sed 's/^live-//')") || exit 0
        stem=$(basename "$bg"); stem=\${stem%.*}
        for e in mp4 webm mkv mov; do
          loop="$(dirname "$bg")/loops/$stem.$e"
          [ -f "$loop" ] && exec caelestia wallpaper -f "$loop"
        done`
    Process { id: goLive }
    property bool playWhenResolved: false
    Process {
        id: resolver
        command: ["sh", "-c", `
            [ -f "$HOME/.local/state/omarchy/toggles/background-intros-off" ] && exit 0
            case "$(basename "$1")" in live-*) set -- "$(dirname "$1")/$(basename "$1" | sed 's/^live-//')" ;; esac
            bg=$(readlink -f "$1") || exit 0
            # an intro belongs to the still, and a loop's still is its namesake one folder up
            case "$bg" in */loops/*) bg="$(dirname "$(dirname "$bg")")/$(basename "\${bg%.*}")"; for x in webp jpg jpeg png; do [ -f "$bg.$x" ] && { bg="$bg.$x"; break; }; done ;; esac
            case "$bg" in *.jpg|*.jpeg|*.png|*.bmp|*.webp|*.JPG|*.JPEG|*.PNG|*.WEBP) ;; *) exit 0 ;; esac
            stem=$(basename "$bg"); stem=\${stem%.*}
            for e in mp4 m4v mov webm mkv; do
              [ -f "$(dirname "$bg")/intros/$stem.$e" ] && { echo "$(dirname "$bg")/intros/$stem.$e"; exit 0; }
            done`, "sh", root.lastWall]
        stdout: StdioCollector {
            onStreamFinished: {
                root.intro = this.text.trim();
                if (root.playWhenResolved) { root.playWhenResolved = false; root.play(); }
            }
        }
    }
    // the intros toggle can change at any time: re-check before each play is cheap enough
    onActiveChanged: if (!active) resolver.running = true

    // ── playback ──
    MediaPlayer {
        id: player
        videoOutput: video
        // no AudioOutput: intros play muted
        onPositionChanged: {
            if (!root.started && player.position > 0) {     // first real frame is up: reveal
                root.started = true;
                fadeIn.restart();
            }
            if (player.duration > 0 && player.position >= player.duration - 450) root.finish();
        }
        onMediaStatusChanged: {
            if (mediaStatus === MediaPlayer.EndOfMedia) root.finish();
            else if (mediaStatus === MediaPlayer.InvalidMedia) root.reset();
        }
        onErrorOccurred: root.reset()
    }

    VideoOutput {
        id: video
        anchors.fill: parent
        fillMode: VideoOutput.PreserveAspectCrop
        opacity: 0
        NumberAnimation on opacity { id: fadeIn; running: false; to: 1; duration: 260; easing.type: Easing.OutCubic }
        SequentialAnimation {
            id: fadeOut
            NumberAnimation { target: video; property: "opacity"; to: 0; duration: 450; easing.type: Easing.InOutCubic }
            ScriptAction { script: root.reset() }
        }
    }

    // safety net: never leave a frozen frame up
    Timer {
        running: root.active
        interval: Math.max(4000, player.duration + 3000)
        onTriggered: root.finish()
    }
}
