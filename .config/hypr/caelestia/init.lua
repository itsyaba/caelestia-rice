-- Caelestia mode: loaded by ~/.config/hypr/hyprland.lua when
-- ~/.local/state/desktop-mode says "caelestia". Switch with Ctrl+Super+Alt+D
-- (~/.local/bin/desktop-switch). Ported from github.com/itsyaba/dotfiles.
local home = os.getenv("HOME")
package.path = home .. "/.config/hypr/caelestia/?.lua;" .. home .. "/.config/hypr/?.lua;" .. package.path

-- Your Caelestia overrides (same file as on CachyOS)
local f = io.open(home .. "/.config/caelestia/hypr-vars.lua")
if f then
  f:close()
  local ok, overrides = pcall(dofile, home .. "/.config/caelestia/hypr-vars.lua")
  if ok and type(overrides) == "table" then
    local vars = require("variables")
    for k, v in pairs(overrides) do vars[k] = v end
  end
end

require("rules")
require("keybinds")

-- Personal binds from CachyOS hypr-user.lua ---------------------------------

-- Super+Shift+S: instant full-screen screenshot
hl.unbind("SUPER + SHIFT + S")
hl.bind("SUPER + SHIFT + S", hl.dsp.exec_cmd("caelestia screenshot"))

-- Media keys follow the most recently active player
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

-- Half-screen: Super+[ / Super+] float the window on the left/right half;
-- press the same key again to tile it back.
local half_side = {}
local function half_screen(side)
  return function()
    local w = hl.get_active_window()
    local m = hl.get_active_monitor()
    if not (w and m) then return end
    if w.floating and half_side[w.address] == side then
      half_side[w.address] = nil
      return hl.dispatch(hl.dsp.window.float({ action = "toggle" }))
    end
    local r  = m.reserved or {}
    local g  = 10
    local s  = m.scale or 1
    local x0 = m.x + (r.left or 0) + g
    local y0 = m.y + (r.top or 0) + g
    local uw = m.width / s - (r.left or 0) - (r.right or 0) - 2 * g
    local uh = m.height / s - (r.top or 0) - (r.bottom or 0) - 2 * g
    local hw = math.floor(uw / 2)
    local x  = side == "left" and x0 or (x0 + uw - hw)
    if not w.floating then hl.dispatch(hl.dsp.window.float({ action = "toggle" })) end
    hl.dispatch(hl.dsp.window.resize({ x = hw, y = math.floor(uh), relative = false, window = w }))
    hl.dispatch(hl.dsp.window.move({ x = math.floor(x), y = math.floor(y0), relative = false, window = w }))
    half_side[w.address] = side
  end
end
hl.unbind("SUPER + bracketleft")
hl.unbind("SUPER + bracketright")
hl.bind("SUPER + bracketleft", half_screen("left"))
hl.bind("SUPER + bracketright", half_screen("right"))

-- Switch back to Omarchy + Pebble
hl.unbind("CTRL + SUPER + ALT + D")
hl.bind("CTRL + SUPER + ALT + D", hl.dsp.exec_cmd(home .. "/.local/bin/desktop-switch toggle"))

-- Caelestia gestures: 3 fingers up = Telegram, down = toggle scratchpad
local fn = require("utils.functions")
hl.gesture({ fingers = 3, direction = "up", action = "special", workspace_name = "telegram" })
hl.gesture({ fingers = 3, direction = "down", action = fn.toggle("specialws") })

-- Shell layers
hl.layer_rule({ match = { namespace = "caelestia-drawers" }, xray = true })

-- Pebble panels (~/.config/quickshell/pebble): control corner (Super+O or bottom-left
-- hot corner), Studio (Super+Shift+O), Claude/Codex usage limits (Super+Ctrl+O or Super+Alt+O)
hl.on("hyprland.start", function() hl.exec_cmd("qs -c pebble -d") end)
for key, panel in pairs({ ["SUPER + O"] = "corner", ["SUPER + SHIFT + O"] = "studio", ["SUPER + CTRL + O"] = "usage", ["SUPER + ALT + O"] = "usage" }) do
  hl.unbind(key)
  hl.bind(key, hl.dsp.exec_cmd("qs -c pebble ipc call " .. panel .. " toggle"))
end
hl.layer_rule({ name = "pebble-panels", match = { namespace = "^pebble-(corner|studio|usage)$" },
                blur = true, ignore_alpha = 0.3, xray = true, no_anim = true })
hl.layer_rule({ name = "pebble-hotcorner", match = { namespace = "^pebble-hotcorner$" }, no_anim = true })

-- axbar (~/.config/quickshell/axbar): Claude Island toasts, session chips, notch, overview
hl.on("hyprland.start", function() hl.exec_cmd("qs -c axbar -d") end)
hl.layer_rule({ match = { namespace = "axbar" }, blur = true, ignore_alpha = 0.3 })
hl.layer_rule({ match = { namespace = "axbar-overview" }, blur = true, ignore_alpha = 0.5, no_anim = true })
hl.layer_rule({ match = { namespace = "axbar-island" }, no_anim = true })
hl.layer_rule({ match = { namespace = "axbar-vitals" }, no_anim = true })
hl.layer_rule({ match = { namespace = "axbar-intro" }, no_anim = true })
hl.layer_rule({ match = { namespace = "axbar-notch" }, no_anim = true })
for key, call in pairs({
  ["SUPER + TAB"]       = "overview toggle", -- workspace overview with live previews
  ["SUPER + J"]         = "bar toggle",      -- peek the top bar
  ["SUPER + H"]         = "claude last",     -- show the last Claude message again
  ["SUPER + G"]         = "notch toggle",    -- notch: music, Claude sessions, keys
  ["SUPER + BACKSPACE"] = "claude back",     -- back to where you were before jumping to Claude
}) do
  hl.unbind(key)
  hl.bind(key, hl.dsp.exec_cmd("qs -c axbar ipc call " .. call))
end
