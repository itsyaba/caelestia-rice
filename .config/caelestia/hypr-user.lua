-- Look & feel + depth (ported from omarchy-dotfiles, see ~/.config/caelestia/hypr-look.lua)
require("hypr-look")
require("hypr-recess")

-- GNOME-style screenshot UI (~/.config/quickshell/gshot)
hl.on("hyprland.start", function()
    hl.exec_cmd("qs -c gshot -d")
end)
hl.unbind("Print")
hl.bind("Print", hl.dsp.exec_cmd("/home/yeab/.local/bin/gshot"))

-- Super+Shift+S: instant full-screen screenshot
hl.unbind("SUPER + SHIFT + S")
hl.bind("SUPER + SHIFT + S", hl.dsp.exec_cmd("caelestia screenshot"))

-- Ignore maximize requests so new windows (e.g. kitty) tile normally
hl.window_rule({
    name  = "suppress-maximize-events",
    match = { class = ".*" },
    suppress_event = "maximize",
})

-- Vicinae: launcher server + clipboard history on Super+V
hl.on("hyprland.start", function()
    hl.exec_cmd("vicinae server")
end)
hl.unbind("SUPER + V")
hl.bind("SUPER + V", hl.dsp.exec_cmd("vicinae cmd launch clipboard:history"))

-- >>> redat (Amharic voice assistant, ~/projects/redat) >>>
-- SUPER+Y: start listening; press again to stop recording early, or to interrupt a spoken reply
hl.bind("SUPER + Y", hl.dsp.exec_cmd("/home/yeab/.local/bin/redat listen"))
-- SUPER+SHIFT+Y: show/hide the Redat panel (focuses its text box, Esc closes)
hl.bind("SUPER + SHIFT + Y", hl.dsp.exec_cmd("/home/yeab/.local/bin/redat panel"))
-- Panel: blur behind it like Caelestia's drawers; it animates itself, so no Hyprland animation
hl.layer_rule({ match = { namespace = "redat-panel" }, blur = true, ignore_alpha = 0.82, no_anim = true })
-- <<< redat <<<

-- Zen: no padding when it's the only tiled window on a workspace
-- (Caelestia's singleWindowGapsOut). Bar and notifications stay visible.
local zen_gap_rules = {}

local function update_zen_gaps()
    for _, ws in ipairs(hl.get_workspaces()) do
        local tiled = {}
        for _, w in ipairs(ws:get_windows()) do
            if w.mapped and not w.hidden and not w.floating then
                table.insert(tiled, w)
            end
        end
        local zen_alone = #tiled == 1 and tiled[1].class == "zen"

        local rule = zen_gap_rules[ws.name]
        if zen_alone and not rule then
            zen_gap_rules[ws.name] = hl.workspace_rule({ workspace = "name:" .. ws.name, gaps_out = 0 })
        elseif rule and rule:is_enabled() ~= zen_alone then
            rule:set_enabled(zen_alone)
        end
    end
end

for _, ev in ipairs({ "window.open", "window.close", "window.destroy", "window.move_to_workspace", "window.update_rules" }) do
    hl.on(ev, update_zen_gaps)
end

-- Super+N on the workspace you're already on jumps back to the previous one;
-- switching workspace also hides an open special workspace (Telegram, Slack, ...)
hl.config({
    binds = {
        workspace_back_and_forth = true,
        hide_special_on_workspace_change = true,
    },
})

-- Workspace 2 (Zen) lives on the external monitor
hl.workspace_rule({ workspace = "2", monitor = "HDMI-A-1" })

-- Caelestia bar: shown on an empty workspace, hidden once windows are open
for _, ev in ipairs({ "window.open", "window.close", "window.destroy", "window.move_to_workspace",
                      "workspace.active", "workspace.special_active", "monitor.focused" }) do
    hl.on(ev, function() hl.exec_cmd("/home/yeab/.local/bin/caelestia-bar-autoshow") end)
end

-- Desktop music card (~/.config/quickshell/desktop-media), blurred like Caelestia's panels
-- Hidden by default; Super+Alt+P shows/hides it.
-- (To autostart it again, restore: hl.on("hyprland.start", function() hl.exec_cmd("qs -c desktop-media -d") end))
hl.bind("SUPER + ALT + P", hl.dsp.exec_cmd("sh -c 'qs kill -c desktop-media || qs -c desktop-media -d'"))
hl.layer_rule({ match = { namespace = "desktop-media" }, blur = true, ignore_alpha = 0.3 })

-- Media keys control the most recently active player (playerctld tracks it),
-- instead of Caelestia's default player (Spotify)
hl.on("hyprland.start", function()
    hl.exec_cmd("playerctld daemon")
end)
local media_keys = {
    ["play-pause"] = { "SUPER + Space", "XF86AudioPlay", "XF86AudioPause" },
    ["next"]       = { "CTRL + SUPER + Equal", "XF86AudioNext" },
    ["previous"]   = { "CTRL + SUPER + Minus", "XF86AudioPrev" },
    ["stop"]       = { "CTRL + SUPER + Backspace", "XF86AudioStop" },
}
for cmd, keys in pairs(media_keys) do
    for _, key in ipairs(keys) do
        hl.unbind(key)
        hl.bind(key, hl.dsp.exec_cmd("playerctl -p playerctld " .. cmd), { locked = true })
    end
end

-- Super+I: Hyprland settings window (~/.config/quickshell/hypr-settings), press again to close
hl.unbind("SUPER + I")
hl.bind("SUPER + I", hl.dsp.exec_cmd("if qs list -c hypr-settings | grep -q 'Process ID'; then qs -c hypr-settings kill; else qs -c hypr-settings -d; fi"))

-- Monitor layout: Dell above the laptop, laptop centered under it
-- Monitor 2 (Dell S2725QS)
hl.monitor({
    output   = "HDMI-A-1",
    mode     = "2560x1440@120",
    position = "0x0",
    scale    = 1,
})
-- Laptop screen
hl.monitor({
    output   = "eDP-1",
    mode     = "1920x1080@60",
    position = "320x1440",
    scale    = 1,
})

-- Pebble panels (~/.config/quickshell/pebble): control corner on Super+O or the bottom-left hot corner,
-- Studio (glass + depth) on Super+Shift+O, Usage limits (Claude Code + Codex) on Super+Ctrl+O
hl.on("hyprland.start", function()
    hl.exec_cmd("qs -c pebble -d")
end)
hl.bind("SUPER + O", hl.dsp.exec_cmd("qs -c pebble ipc call corner toggle"))
hl.bind("SUPER + SHIFT + O", hl.dsp.exec_cmd("qs -c pebble ipc call studio toggle"))
hl.bind("SUPER + CTRL + O", hl.dsp.exec_cmd("qs -c pebble ipc call usage toggle"))

-- Switch desktop: Caelestia <-> end-4 (ii)
hl.bind("CTRL + SUPER + ALT + D", hl.dsp.exec_cmd("/home/yeab/.local/bin/desktop-switch toggle"))

-- Half-screen: Super+[ puts the focused window on the left half, Super+] on the right half,
-- floating so the other half shows the wallpaper. Press the same key again to tile it back.
local half_side = {} -- window address -> { side = "left"|"right", x, y, w, h } (absolute target rect)

local function half_screen(side)
    return function()
        local w = hl.get_active_window()
        local m = hl.get_active_monitor()
        if not (w and m) then return end

        if w.floating and half_side[w.address] and half_side[w.address].side == side then
            half_side[w.address] = nil
            return hl.dispatch(hl.dsp.window.float({ action = "toggle" }))
        end

        local r   = m.reserved or {}
        local g   = (hl.get_config and hl.get_config("general.gaps_out")) or {}
        local gl  = type(g) == "table" and (g.left or 0) or (tonumber(g) or 0)
        local gt  = type(g) == "table" and (g.top or 0) or gl
        local gr  = type(g) == "table" and (g.right or 0) or gl
        local gb  = type(g) == "table" and (g.bottom or 0) or gt
        local s   = m.scale or 1
        local x0  = m.x + (r.left or 0) + gl
        local y0  = m.y + (r.top or 0) + gt
        local uw  = m.width / s - (r.left or 0) - (r.right or 0) - gl - gr
        local uh  = m.height / s - (r.top or 0) - (r.bottom or 0) - gt - gb
        local hw  = math.floor(uw / 2)
        local x   = side == "left" and x0 or (x0 + uw - hw)

        if not w.floating then hl.dispatch(hl.dsp.window.float({ action = "toggle" })) end
        hl.dispatch(hl.dsp.window.resize({ x = hw, y = math.floor(uh), relative = false, window = w }))
        hl.dispatch(hl.dsp.window.move({ x = math.floor(x), y = math.floor(y0), relative = false, window = w }))
        half_side[w.address] = { side = side, x = math.floor(x), y = math.floor(y0), w = hw, h = math.floor(uh) }
    end
end

-- Wallpaper peek (~/.config/quickshell/wallpeek): while a halved window is visible, the rest
-- of the screen shows the wallpaper instead of the workspace underneath
local peek_state = "close"

local function update_peek()
    local m = hl.get_active_monitor()
    local ws = m and (hl.get_active_special_workspace() or hl.get_active_workspace())
    local cmd = "close"

    if ws then
        for _, w in ipairs(ws:get_windows()) do
            if half_side[w.address] and not w.floating then
                half_side[w.address] = nil -- tiled again some other way
            elseif half_side[w.address] and w.mapped and not w.hidden then
                local h = half_side[w.address]
                local r = m.reserved or {}
                local rounding = tonumber(hl.get_config and hl.get_config("decoration.rounding")) or 0
                cmd = string.format("open %s %d %d %d %d %d %d %d %d %d", m.name,
                    r.left or 0, r.top or 0, r.right or 0, r.bottom or 0,
                    h.x - m.x, h.y - m.y, h.w, h.h, rounding)
                break
            end
        end
    end

    if cmd ~= peek_state then
        peek_state = cmd
        hl.exec_cmd("qs -c wallpeek ipc call peek " .. cmd)
    end
end

hl.bind("SUPER + bracketleft", function() half_screen("left")(); update_peek() end)
hl.bind("SUPER + bracketright", function() half_screen("right")(); update_peek() end)

hl.on("hyprland.start", function() hl.exec_cmd("qs -c wallpeek -d") end)
for _, ev in ipairs({ "window.close", "window.destroy", "window.move_to_workspace", "window.update_state",
                      "window.fullscreen", "workspace.active", "workspace.special_active", "monitor.focused" }) do
    hl.on(ev, update_peek)
end
hl.layer_rule({ match = { namespace = "wallpeek" }, no_anim = true })

-- >>> axbar (Ax-Shell style top bar, ~/.config/quickshell/axbar) >>>
hl.on("hyprland.start", function()
    hl.exec_cmd("qs -c axbar -d")
end)
hl.layer_rule({ match = { namespace = "axbar" }, blur = true, ignore_alpha = 0.3 })
-- Super+Tab: workspace overview with live window previews
hl.bind("SUPER + TAB", hl.dsp.exec_cmd("qs -c axbar ipc call overview toggle"))
-- Super+J: peek the top bar (workspaces + Claude sessions) over open windows
hl.bind("SUPER + J", hl.dsp.exec_cmd("qs -c axbar ipc call bar toggle"))
-- Super+H: show the last Claude message again (press again to hide)
hl.bind("SUPER + H", hl.dsp.exec_cmd("qs -c axbar ipc call claude last"))
hl.layer_rule({ match = { namespace = "axbar-overview" }, blur = true, ignore_alpha = 0.5, no_anim = true })
hl.layer_rule({ match = { namespace = "axbar-island" }, no_anim = true })
-- Super+G: notch panel (music · Claude sessions · keys)
hl.bind("SUPER + G", hl.dsp.exec_cmd("qs -c axbar ipc call notch toggle"))
hl.layer_rule({ match = { namespace = "axbar-notch" }, no_anim = true })
-- Super+Backspace: back to where you were before jumping to a Claude session
hl.bind("SUPER + BACKSPACE", hl.dsp.exec_cmd("qs -c axbar ipc call claude back"))
-- <<< axbar <<<
