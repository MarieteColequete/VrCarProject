# Week blog 4

## Author: Dario Montes

This documents cover the initial planning of the VR project. From the beginning, we had a very clear idea of what we wanted to do: a driving simulator game. The idea behind it was to make some sort of playable experience that would let the player test their driving skills, mainly aimed at people who are planning to get a driver's license. We consider this idea to be a good fit for VR. In a headset the player sits inside the car, looks over their shoulder before changing lane and checks the mirrors, which is much closer to a real driving lesson than looking at a flat screen.

## Tech stack

* Godot 4 with GDScript
* OpenXR, so the same project runs on PC VR headsets and standalone headsets
* Keyboard, gamepad and VR controller input, with steering wheel support planned
* Headless tests for the game logic

## Design goals

Before writing any code we agreed on three rules that would shape the project:

* **It must work without a headset.** Everything has to be playable with keyboard and monitor, so each of us can test at any time, and so the game is never blocked by a missing headset.
* **Scenarios are exams, not free play.** The player is given a task, such as a roundabout or a hill start, and is judged on how they do it.
* **Logic apart from presentation.** Rules, traffic and scoring should not depend on the VR rig or on the editor, so they can be tested automatically.

## Systems

When it comes to the implementation, we agreed that our project should contain the following systems:

* **Driving system.** The player should be able to move, either with keyboard or VR inputs, like a car: moving forward, backwards and steering to the sides. Information such as speed or blinker selection should be displayed on the car, so the player reads it from the dashboard and not from a floating HUD. The car is an automatic, so there is no clutch, and the gear selector only needs park, reverse and drive.
* **Traffic system.** To add realism and challenge, other cars should be roaming around the map, driving according to the standard rules. Instead of free physics-driven AI, we chose cars that follow a graph of lanes. Each lane is a curve with a link to the lane that comes after it, and a car is given a destination and finds a route over that graph. This makes traffic predictable, which matters when the player is judged by how they interact with it.
* **Map.** A map has to be created with different scenarios, such as multiple street crossings, highways and roundabouts, for the player to test their knowledge and skills. Every map is its own scene in its own folder, and a catalogue scans the project for them. Roads are built from curves, and the lanes and road markings are generated from them.
* **Interface.** The game should have an interface that lets the player change settings, and play the game. We did not want to build every menu twice, once for the monitor and once for VR. Each menu is a normal Godot `Control`, and the only thing that changes is where it is shown: on a `CanvasLayer` for the monitor, or on a 3D panel in front of the player's head in VR.

## A first look at the code

The map and the traffic share one idea: everything is built from curves. A road is a `Curve3D`, and the placement tools start from a straight one:

```gdscript
static func straight(length: float) -> Curve3D:
	var curve := Curve3D.new()
	curve.add_point(Vector3(0, 0, length / 2.0))
	curve.add_point(Vector3(0, 0, -length / 2.0))
	return curve
```

A road piece is then a few lines on top of that, as is any other piece of the map:

```gdscript
static func road(one_way: bool) -> RoadSegment:
	var road := RoadSegment.new()
	road.name = "OneWayRoad" if one_way else "Road"
	road.one_way = one_way
	road.curve = MapKitTools.straight(20.0)
	return road
```

For the interface, the VR laser pointer does not use physics. It intersects its ray with the plane of the menu and turns the hit point into pixels, which are sent to the menu as normal mouse events:

```gdscript
func _to_viewport(global_point: Vector3) -> Vector2:
	var local := _mesh.global_transform.affine_inverse() * global_point
	var uv := Vector2(local.x / panel_size.x + 0.5, 0.5 - local.y / panel_size.y)
	return uv * Vector2(_viewport.size)
```

Because the menu only sees mouse events, every button, slider and list works in VR without any changes.

## Scenarios and scoring

The map and the traffic exist to support the scenarios. We planned a set of ten: bay parking, parallel parking, a busy junction, give way, stop sign, roundabout, traffic lights, a pedestrian crossing, lane change and hill start. The score works like a real driving test, with faults on three levels:

* **Minor faults**, like drifting over a lane line. Ten of them fail the test.
* **Serious faults**, like speeding seriously or going off route. Two of them fail the test.
* **Critical faults**, like not stopping at a stop sign, failing to give way or hitting an obstacle. One is enough to fail.

## Testing

Because the rules do not depend on the headset, we can simulate a drive with a script ("go to this point at 8 m/s, wait one second, continue") at a fixed 60 ticks per second, and check which faults come out. This lets us run minutes of driving in seconds, and gives the same result every time.

## Splitting the work

With this in mind, we decided to split tasks and started working on the implementation of this game, with the driving and VR input, the traffic, the maps and the interface each handled by a different person.
