-- Learn how to configure Hyprland: https://wiki.hypr.land/Configuring/Start/

-- Omarchy's bootstrap keeps path setup out of this user config.
dofile((os.getenv("OMARCHY_PATH") or "/usr/share/omarchy") .. "/default/hypr/bootstrap.lua")

-- Desktop mode: "omarchy" (stock) or "caelestia". Set by ~/.local/bin/desktop-switch
-- (Ctrl+Super+Alt+D toggles).
desktop_mode = "omarchy"
do local f = io.open(os.getenv("HOME") .. "/.local/state/desktop-mode"); if f then desktop_mode = (f:read("l") or "omarchy"); f:close() end end

if desktop_mode == "caelestia" then
  -- Caelestia: your full previous setup (CachyOS layer, glass, HyprMod, ...).
  dofile(os.getenv("HOME") .. "/.config/hypr/caelestia_mode/hyprland.lua")
else
  -- Stock Omarchy.
  require("default.hypr.omarchy")

  require("hypr.monitors")
  require("hypr.input")
  require("hypr.bindings")
  require("hypr.looknfeel")
  require("hypr.autostart")

  require("default.hypr.toggles")

  -- Ctrl+Super+Alt+D: switch to Caelestia.
  hl.unbind("CTRL + SUPER + ALT + D")
  hl.bind("CTRL + SUPER + ALT + D", hl.dsp.exec_cmd(os.getenv("HOME") .. "/.local/bin/desktop-switch toggle"))
  hl.on("hyprland.start", function()
    hl.exec_cmd(os.getenv("HOME") .. "/.local/bin/desktop-switch boot")
  end)
end
