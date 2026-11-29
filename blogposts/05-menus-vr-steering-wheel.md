# Implementation: Menus, VR and the Steering Wheel

**Author:** Mario Cuéllar
## Tech stack

- **Godot 4.7** (Mobile renderer) with GDScript

- **OpenXR**, for PC VR headsets and standalone headsets

- **Logitech G29** steering wheel, in its native (G HUB) mode and its PS3 mode

- **Kenney UI Audio** for the menu click sounds
## One menu, two ways to show it

We did not want to build every menu twice. Each menu (main, pause, options, scenario picker, briefing and result) is a normal Godot `Control`. A `MenuOverlay` node decides how to show it:

- **On a monitor**, the menu goes on a `CanvasLayer` over the game, with a dimmed background.

- **In VR**, it goes on a 3D panel 1.3 m in front of the head, with a laser pointer on each controller.

The panel and the pointers are added under the current `XROrigin3D`, so they move with the car. We only copy the head's yaw when placing the panel, so it stays upright even if the player is looking down.

The VR panel (`ui_panel_3d.gd`) draws a `SubViewport` on a quad. The material has `no_depth_test` turned on, so the car's cabin never hides the menu. The laser does not use physics: it intersects its ray with the panel's plane, turns the hit point into pixels, and sends normal mouse events to the viewport:

```gdscript
func _to_viewport(global_point: Vector3) -> Vector2:

    var local := _mesh.global_transform.affine_inverse() * global_point

    var uv := Vector2(local.x / panel_size.x + 0.5, 0.5 - local.y / panel_size.y)

    return uv * Vector2(_viewport.size)
```

Because the menu only sees mouse events, every button, slider and list works in VR without any changes. And because there is no physics, the laser still works while the game is paused. Only one hand is active at a time. Pulling the trigger on the other hand makes that hand active.

The pause menu is an autoload, so no scene needs any setup. It stops the scene tree, which freezes the car, the traffic and the exam clock. There was one problem in VR: the controllers stop being read when the tree pauses, so you could open the menu but not close it. A small node that keeps running while paused reads the menu button and closes the menu.
## The Logitech G29

Most wheels look like a gamepad to Godot, so their buttons already work. The rim and pedals are read in `WheelInput`. The rim turns the car's steering wheel 1:1, with 900° lock to lock like a real car. Each pedal is calibrated by where it rests and where it is fully pressed. A G29 in native mode is an "unknown joypad", so we added a profile per USB vendor and product ID.

Testing on the real wheel found three bugs that the code alone did not show:

1. **The car went into D on its own.** Godot reports the wheel's D-pad as buttons 11 to 14, the same numbers as the shifter's 1st to 3rd gears. Some D-pad buttons can also read as held until they are first pressed. We had 3rd gear as "Drive", so the car started in gear, the engine refused to start, and the throttle did nothing. Now 5th gear is D, 4th is P and reverse is R, away from the D-pad.

2. **Pedals that read half pressed.** Until the wheel sends its first report, Godot gives every axis as 0. The G29's pedals rest at 1, so 0 looks like half pressed. A pedal now reads as released until its axis has moved.

3. **The camera turned to the bottom right.** The input actions bind the right stick (axes 2 and 3) for every joypad. On the G29 those axes are the brake and clutch, which rest at 1. So without a headset, the view turned and stayed there. We added a `WheelGuard` autoload: while a wheel is connected, it moves the axis bindings to the other joypads only, and puts them back when the wheel is removed.
## The VR frame rate bug

Driving in VR ran at a few frames per second. While driving, the headset gets its own viewport, so the monitor can show a chase view for the instructor. When the window then rendered its 3D at a scale of **exactly 1.0**, Godot failed every frame. We saw about 250 errors per second, and they slowed the headset down. Any other scale renders through a separate buffer and works. So in VR, a chosen scale of 1.0 is applied as 0.99:

```gdscript
static func window_scale(scale: float, vr: bool) -> float:

    return VR_FULL_SCALE if vr and is_equal_approx(scale, 1.0) else scale
```

The menus never had this problem, because there the headset renders through the window itself.
## Testing

We kept the logic in small static functions (`pedal`, `turn`, `shifter_step`, `WheelGuard.devices`, `window_scale`), so headless tests can check them without a wheel or a headset. Everything else was tested on the hardware: the G29 with and without G HUB, and a headset over OpenXR.
## Limitations and next steps

- **No force feedback.** The G29 can push back on the rim, but Godot's joypad API only offers rumble.

- **The clutch is not read**, because the car is an automatic.

- **Only the G29 has a profile.** Other wheels work if Godot sees them as a gamepad. If not, their axes have to be set in `user://controls.cfg`.
