-- touchpad-control-state: {"disable_while_typing": true, "drag_lock": 0, "pointer": 0.0, "scroll": 0.4, "t3_scroll": 0.28, "tap_and_drag": true, "tap_to_click": true}
-- Managed by ~/.local/share/touchpad-control/control.py; use the bar controls.
-- Only this laptop's touchpad is changed. Mouse settings are preserved.
hl.device({
  name = "elan072b:00-04f3:31bf-touchpad",
  sensitivity = 0.0,
  scroll_factor = 0.4,
  tap_to_click = true,
  tap_and_drag = true,
  disable_while_typing = true,
  drag_lock = 0,
})

-- This is an absolute app scroll factor, not a multiplier.
o.window("com[.]t3tools[.]T3Code", { scroll_touchpad = 0.28 })
-- Readback of configuration accepted by Lua; not a libinput hardware measurement.
_G.touchpad_control_loaded = '{"disable_while_typing": true, "drag_lock": 0, "pointer": 0.0, "scroll": 0.4, "t3_scroll": 0.28, "tap_and_drag": true, "tap_to_click": true}'
