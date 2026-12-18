-- Yeab's personal layer, ported from the CachyOS + Caelestia setup
-- (github.com/itsyaba/dotfiles). Loaded last from hyprland.lua so it wins
-- over both Omarchy defaults and Pebble.

-- Snappier key repeat (same as CachyOS)
hl.config({ input = { repeat_delay = 250, repeat_rate = 35 } })

-- Pressing Super+N for the workspace you're on jumps back to the previous one;
-- switching workspace hides an open special (scratchpad) workspace.
hl.config({
  binds = {
    workspace_back_and_forth = true,
    hide_special_on_workspace_change = true,
  },
})

-- Media keys control the most recently active player (playerctld), not just one app.
hl.on("hyprland.start", function() hl.exec_cmd("playerctld daemon") end)
local media_keys = {
  ["play-pause"] = { "XF86AudioPlay", "XF86AudioPause" },
  ["next"]       = { "XF86AudioNext", "CTRL + SUPER + Equal" },
  ["previous"]   = { "XF86AudioPrev", "CTRL + SUPER + Minus" },
  ["stop"]       = { "XF86AudioStop" },
}
for cmd, keys in pairs(media_keys) do
  for _, key in ipairs(keys) do
    hl.unbind(key)
    hl.bind(key, hl.dsp.exec_cmd("playerctl -p playerctld " .. cmd), { locked = true })
  end
end

-- Software cursor so the pointer shows in screen shares (Google Meet etc.)
hl.config({ cursor = { no_hardware_cursors = 1 } })

-- Ctrl+Super+Alt+D: switch between Omarchy (Pebble) and Caelestia
hl.unbind("CTRL + SUPER + ALT + D")
hl.bind("CTRL + SUPER + ALT + D", hl.dsp.exec_cmd(os.getenv("HOME") .. "/.local/bin/desktop-switch toggle"))
hl.on("hyprland.start", function()
  hl.exec_cmd(os.getenv("HOME") .. "/.local/bin/desktop-switch boot")
end)

-- Window layout from CachyOS + Caelestia: dwindle tiling, 5px between windows,
-- 10px from the screen edge, rounding 15. (Default layout itself is set with
-- `omarchy hyprland workspace layout default dwindle`; back to Pebble's strip
-- with `... default scrolling`.)
hl.config({
  general  = { gaps_in = 3, gaps_out = 3, gaps_workspaces = 20 },
  decoration = { rounding = 15, rounding_power = 2 },
  dwindle  = { preserve_split = true, smart_split = false, smart_resizing = true },
})
-- A lone window sits close to the screen edge
hl.workspace_rule({ workspace = "w[tv1]s[false]", gaps_out = 3 })
hl.workspace_rule({ workspace = "f[1]s[false]", gaps_out = 3 })

-- Cursor: Sweet (as on CachyOS)
hl.env("XCURSOR_THEME", "Sweet-cursors")
hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_THEME", "Sweet-cursors-hyprcursor")
hl.on("hyprland.start", function()
  hl.exec_cmd("hyprctl setcursor Sweet-cursors-hyprcursor 24")
  hl.exec_cmd("gsettings set org.gnome.desktop.interface cursor-theme Sweet-cursors")
end)

-- sudo password modal (~/.local/bin/claude-askpass → ~/.config/quickshell/askpass): blur the desktop behind it
hl.layer_rule({ match = { namespace = "askpass" }, blur = true, ignore_alpha = 0.1, animation = "fade" })

-- Satty screenshot editor (~/.local/bin/shot): centred, 85% of the screen, opaque
o.window("^com[.]gabm[.]satty$", { float = true, center = true, size = "(monitor_w*0.85) (monitor_h*0.85)", tag = "-default-opacity" })
