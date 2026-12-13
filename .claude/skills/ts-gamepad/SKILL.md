---
name: ts-gamepad
description: Full controller support for the Godot 4.7 PC game - Xbox/PlayStation/generic pads, InputMap actions with deadzones, analogue throttle and brake on triggers, steering curves, button prompts that switch with the last device, menu focus navigation, rebinding, rumble and Steam Input notes. Use when adding or fixing gamepad play.
---

# Gamepad support

## Actions, not buttons
All gameplay reads InputMap actions (`accelerate`, `brake`, `steer_left`, `steer_right`,
`handbrake`, `enter_exit`, `phone`, `camera_look_*`, `ui_*`). Bind keyboard and pad to the same
action. Read analogue with `Input.get_action_strength` / `Input.get_axis` / `Input.get_vector`.

## Default layout (Xbox names)
| Action | Pad |
|---|---|
| Gas / brake-reverse | RT / LT (analogue) |
| Steer | Left stick X |
| Camera | Right stick |
| Handbrake | A (or RB) |
| Enter/exit car | Y |
| Horn | L3 |
| Phone | D-pad up |
| Map | View/Back |
| Pause | Menu/Start |
On foot: A jump, X action/talk, B crouch/back, RT attack, LT aim.

## Feel
- Deadzones: sticks 0.15 radial (use `Input.get_vector` which applies a radial deadzone), triggers
  0.05.
- Steering response curve: `steer = sign(x) * pow(abs(x), 1.6)` for fine control near centre; less
  smoothing than keyboard.
- Camera stick: acceleration ramp over 0.2 s, separate sensitivity and invert settings.
- Rumble: `Input.start_joy_vibration(device, weak, strong, duration)`; engine idle very weak, crash
  strong 0.15 s, road surface patterns; setting to turn off.

## Prompts
Track the last used device in `_input` (InputEventJoypad* vs key/mouse). Swap icons immediately:
Xbox, PlayStation (`Input.get_joy_name` contains "PS"/"DualSense"/"DualShock"), keyboard. Never show
both.

## Menus
Every UI screen must work without a mouse: set `focus_neighbor_*` or rely on containers, call
`grab_focus()` on the first button when a screen opens, B/Esc = back (UI spec rule "Esc = back").
Phone UI: D-pad moves between apps.

## Rebinding
Settings screen lists actions; press to rebind, save to `user://input.cfg`, load at start with
`InputMap.action_erase_events` + `action_add_event`. Keep a "reset defaults" button.

## Steam Input (later, if on Steam)
Ship Godot-native support anyway; Steam Input can remap on top. Provide a default config.

## Sources
- Godot docs: InputMap, InputEventJoypadMotion, Controllers/gamepads, Input.start_joy_vibration
- Xbox Accessibility Guidelines (input remapping, hold vs toggle)
