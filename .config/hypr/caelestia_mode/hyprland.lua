-- Learn how to configure Hyprland: https://wiki.hypr.land/Configuring/Start/

-- Omarchy's bootstrap keeps path setup out of this user config.

-- Disable all Omarchy default bindings. Add your own in hypr/bindings.lua.
-- omarchy_default_bindings = false
--
-- Or disable only bindings for Omarchy's preinstalled apps/web apps while
-- keeping core window-manager bindings:
-- omarchy_preinstalled_bindings = false

-- Pebble keeps its own touchpad swipes: Tricky Tiles owns three fingers and
-- hypr/brave-tabs.lua owns four. Omarchy 4.6 adds default swipes on the same
-- fingers, and Hyprland refuses a second swipe on the same fingers and
-- direction, so turn Omarchy's off. (Omarchy 4.5 ignores this line.)
-- Delete it to use Omarchy's swipes instead of Pebble's.
omarchy_default_gestures = false

-- Desktop mode: "omarchy" (Pebble) or "caelestia". Set by ~/.local/bin/desktop-switch.
desktop_mode = "omarchy"
do local f = io.open(os.getenv("HOME") .. "/.local/state/desktop-mode"); if f then desktop_mode = (f:read("l") or "omarchy"); f:close() end end
-- Caelestia brings its own full keymap (your CachyOS one), so Omarchy's is off there.
if desktop_mode == "caelestia" then omarchy_default_bindings = false end

-- Load Omarchy defaults.
require("default.hypr.omarchy")
-- One shared set of workspaces across monitors (see the file).
require("hypr.global-workspaces")

-- Put your personal overrides in these files. They're loaded after Omarchy's
-- defaults so package updates can improve the defaults without rewriting your
-- ~/.config/hypr files.
require("hypr.monitors")
require("hypr.caelestia_mode.input")
if desktop_mode ~= "caelestia" then require("hypr.caelestia_mode.bindings") end
require("hypr.caelestia_mode.looknfeel")
require("hypr.autostart")


-- Toggle config flags dynamically.
require("default.hypr.toggles")

-- Add any other personal Hyprland configuration below.
-- o.window("qemu", { workspace = "5" })

-- Glass surfaces: summoned shell popups (polkit, clipboard, emojis) use the
-- bar's sans instead of monospace. Takes effect on the next shell start.
hl.env("OMARCHY_MENU_FONT", "Adwaita Sans")

do local p = os.getenv("HOME") .. "/.config/hypr/theme_studio_border.lua"; local f = io.open(p); if f then f:close(); dofile(p) end end  -- Theme Studio: window border colors (written by its panel)
do local p = os.getenv("HOME") .. "/.config/hypr/recessed_windows.lua"; local f = io.open(p); if f then f:close(); dofile(p) end end  -- Depth: recessed/raised windows (written by its panel)

do local d = debug.getinfo(1, "S").source:match("^@(.*/)") or os.getenv("HOME") .. "/.config/hypr/"; local p = d .. "tricky-tiles.lua"; local f = io.open(p); if f then f:close(); dofile(p) end end -- Tricky Tiles (remove via its panel)
do local d = debug.getinfo(1, "S").source:match("^@(.*/)") or os.getenv("HOME") .. "/.config/hypr/"; local p = d .. "softly.lua"; local f = io.open(p); if f then f:close(); dofile(p) end end -- Softly (remove via its panel)

-- Settings → Windows → Shape writes the override on the first save.
do
  local path = os.getenv("HOME") .. "/.config/hypr/shape.lua"
  local file = io.open(path)
  if file then
    file:close()
    dofile(path)
  end
end

-- Personal layer ported from CachyOS (keep last).
require("hypr.yeab")

-- Caelestia mode (keep last).
if desktop_mode == "caelestia" then require("hypr.caelestia.init") end

-- HyprMod settings (written by the HyprMod app). Loaded last so its changes win.
do local p = os.getenv("HOME") .. "/.config/hypr/hyprland-gui.lua"; local f = io.open(p); if f then f:close(); dofile(p) end end

-- HyprMod managed settings
require("hyprland-gui")
