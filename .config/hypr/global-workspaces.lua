-- Shared workspaces: one set 1-10 across both monitors, like CachyOS + Caelestia.
-- Omarchy 4.5+ gives each monitor its own block (laptop 1-10, Dell 11-20) via
-- default/hypr/monitor-workspaces.lua. This turns that numbering off without
-- editing Omarchy: loaded right after require("default.hypr.omarchy").
-- Delete the require line in hyprland.lua to go back to per-monitor workspaces.
local ws = o.workspaces
ws.reconcile = function() end                       -- stop renumbering into blocks
ws.workspace_id = function(_, slot) return slot end -- slot N is workspace N everywhere

if _G.omarchy_default_bindings ~= false then
  -- Plain global workspace keys (Omarchy's pull the workspace onto the focused monitor)
  for i = 1, 10 do
    local key = "code:" .. (i + 9)
    for _, mods in ipairs({ "SUPER + ", "SUPER + SHIFT + ", "SUPER + SHIFT + ALT + " }) do hl.unbind(mods .. key) end
    o.bind("SUPER + " .. key, "Switch to workspace " .. i, hl.dsp.focus({ workspace = tostring(i) }))
    o.bind("SUPER + SHIFT + " .. key, "Move window to workspace " .. i, hl.dsp.window.move({ workspace = tostring(i) }))
    o.bind("SUPER + SHIFT + ALT + " .. key, "Move window silently to workspace " .. i,
      hl.dsp.window.move({ workspace = tostring(i), follow = false }))
  end
  -- Moving a workspace to another monitor keeps its number
  for _, d in ipairs({ { "LEFT", "l" }, { "RIGHT", "r" }, { "UP", "u" }, { "DOWN", "d" } }) do
    hl.unbind("SUPER + SHIFT + ALT + " .. d[1])
    o.bind("SUPER + SHIFT + ALT + " .. d[1], "Move workspace to " .. d[1]:lower() .. " monitor", function()
      local target = hl.get_monitor(d[2])
      if target then hl.dispatch(hl.dsp.workspace.move({ monitor = target.name })) end
    end)
  end
end

-- Fold any workspace left numbered 11+ back into 1-10
local function fold()
  for _, w in ipairs(hl.get_workspaces()) do
    if not w.special and w.id > 10 then
      for id = 1, 10 do
        if not hl.get_workspace(id) then
          hl.dispatch(hl.dsp.workspace.change_id({ workspace = tostring(w.id), id = id }))
          break
        end
      end
    end
  end
end
hl.on("hyprland.start", fold)
hl.on("config.reloaded", fold)
hl.on("monitor.added", function() hl.timer(fold, { type = "oneshot", timeout = 500 }) end)
