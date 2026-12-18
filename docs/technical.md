# Technical Reference

How VrCarProject works, for those working on it. Playing it is in the [User Guide](driving-guide.md),
and building maps in the [Map Kit Guide](map-guide.md).

## Menus

The game starts in the main menu (`scenes/main_menu/`), which offers Play, Options, and Quit. Play
lists the scenarios of `scenarios/catalogue.tres` with each one's category, difficulty, time limit,
and briefing. Choosing one opens the drive scene (`scenes/drive/`), which runs it on an
`ExamRunner`, shows the briefing before the attempt and the result after it, and offers Retry, the
scenario list, and the main menu. The drive scene reaches the attempt only through the
`ExamSession` signals and commands, and changes no scenario or car scene.

The pause menu (`autoload/pause_menu.gd`) pauses any scene whose root is not in the `no_pause`
group: the scene tree stops, freezing the car, the traffic, and the exam clock, and a menu offers
Resume, Options, and Main menu. The `menu` action opens and closes it; in VR that is the left
controller's menu button, which `DriverView` turns into the action while driving and
`VRControllerInput` while the tree is paused. It stays closed during the briefing and the result.

Options apply game wide and are saved to `user://settings.cfg`. They set the volume of the Master,
Music, and SFX buses, the 3D resolution scale and multisample anti-aliasing of the root viewport,
and, on a monitor, the window mode, resolution, and V-Sync. A sound follows the volume options when
it plays on one of those buses. In VR a 3D scale of 1.0 is applied as 0.99: once the driver's view
gives the headset its own viewport, Godot fails every frame the window draws its 3D at exactly 1.0
("Layers of our texture doesn't match view count for this framebuffer"), and the flood of errors
takes the headset down to a few frames a second.

In a headset each menu is a panel in front of the player, used with a laser pointer on each
controller and the trigger. The panel and the pointers are added under the scene's current
`XROrigin3D`, so they follow the car, and are removed when the menu closes; pointers find panels by
geometry, so they work while the tree is paused. In the main menu the monitor shows one eye of the
headset, which Godot mirrors to the window on PC VR; while driving it shows the instructor's view
(see Virtual reality). A standalone headset has no such window.

## Kerygma telemetry

The [desktop sharing setting, enabled by default](driving-guide.md#settings) controls the `DrivingTelemetry` autoload. The game ships with the scripts, GDExtension manifest and native libraries under `addons/kerygma`. A separate Rust checkout is unnecessary to run the game. For a temporary session use `godot -- --kerygma` from the directory containing `project.godot`.

| Source | Published data |
| --- | --- |
| CarSignals and VehicleProbe | Indicated speed, drivetrain, wheel dynamics, pedals, lights and assistance transitions |
| ExamRunner and ExamSession | Attempt number, phase, pause, steps, clock, faults and retry |
| ScenarioResult and ScoringPolicy | Verdict, reason, duration, tier limits and counts |
| Tablet and active speed rules | Instruction, distance and current zone limit when available |

The autoload keeps one endpoint across scenes. It observes runner signals and samples the car on the scene thread. Sharing off disables its physics callback. Each enabled tick drains bounded requests, even during pause. Only changed readings are emitted. Query the current state after joining or missing events. A filtered reply means the reading is unavailable. Use `game.phase` and `exam.id` to invalidate old displays. Each new exam gets a random UTF-8 identifier, also sent as `exam_id` on events. The human-facing `exam.attempt` counter can repeat across launches. KerBot stores the exam under a separate short `VRC-` code. Choose VRCarProject in KerOBS for the interactive frame and in KerBot for `/live` and `/exam`.

The canonical source is in the Kerygma repository under `code/suite/kergodot`. From there use `python3 code/suite/kergodot/install.py "/path/to/vr-project-[car-sim]"` to refresh the current desktop library. Close the editor first. The Quest preset excludes the native binaries and extension manifest. Keep the two GDScript classes in all exports.

For a reproducible 30-second source, run `godot --headless --xr-mode off -s res://tests/driving_host.gd -- --kerygma`. This fixture drives the car, reports two scripted faults and retries. The normal scenario suite exercises the actual scoring rules. For Linux timing trials build release Kerux and Kerygma OBS and run `python3 tests/telemetry_bench.py /path/to/Kerygma`. The Kerygma repository contains the full catalogue and measured results in `docs/Kerygma_Godot_Guide.md`.

For an OpenXR comparison use the same runtime and eye resolution in both runs. First switch sharing off, then repeat with the temporary flag. Run these from the project directory.

```sh
XR_SCALE=2.2 godot -s res://tests/xr_check.gd
XR_SCALE=2.2 godot -s res://tests/xr_check.gd -- --kerygma
```

Connect Kerux and the Driving Exam companion during the second warm-up. Check the scenario name and live readings alongside the XR timing output. The XR check verifies the headset view and focus independently of the telemetry link. When testing the Windows export under Wine, run the Windows consumers in the same Wine prefix so they can open the game's named pipe.

## Virtual reality

OpenXR is enabled in `project.godot` together with the Mobile renderer, the renderer Godot
recommends for XR, standalone headsets included. When an OpenXR runtime is active and a headset is
available, the game starts in the headset and `DriverView` follows the head. Otherwise it starts
flat, without an alert, and the mouse and the right stick turn the view. `--xr-mode off` forces the
flat mode on a machine whose active runtime would otherwise launch, such as SteamVR. Closing the
application from the headset's menu quits the game. The seat is centred on the head, keeping the
headset's tilt (`XRServer.center_on_hmd`), when the game starts, when the driver recentres
(`look_reset`), and when the runtime reports a recentre.

The action map (`openxr_action_map.tres`) is Godot's stock map with a Valve Index profile added.
`DriverView` converts the motion controllers' inputs into the car's input actions, which the car
reads in the same way as keyboard or gamepad input. All device bindings are input actions in
`project.godot`, so devices are added or remapped there without code changes. The car reads them
through `DriverInput`, and a steering wheel through `WheelInput`, whose `PROFILES` configure the
wheels that Godot reports as unknown joypads. While a wheel is connected, the `WheelGuard` autoload
restricts every joypad axis binding to the other connected joypads, so pedals resting at the end of
an axis neither turn the view nor move the menu focus. The bindings are restored when the wheel is
disconnected.

```mermaid
flowchart LR
    K[Keyboard] --> A
    G[Gamepad] --> A
    C[Motion controllers] -->|DriverView| A
    W[Steering wheel] -->|WheelGuard keeps its axes out| A
    A[Input actions<br/>project.godot] --> D[DriverInput]
    W -->|WheelInput, PROFILES| D
    D --> Car[Player's car]
```

*Every device reaches the car through the same input actions. A wheel's rim and pedals are read
through `WheelInput` instead of the joypad axes.*

With a physical steering wheel connected, gripping the virtual wheel is disabled, and the seat's
alignment with the physical rim is stored in `user://controls.cfg`, section `vr`.

A grip within 10 cm of the rim holds the wheel at that point (`WheelGrab`), and the glove is drawn
on the rim while it holds. The wheel follows the holding hands around the rim, averaging both when
both hold, and recentres once released. The controllers vibrate on the events `CarFeedback`
reports (a gear change, the lever reaching its end, the starter, a stall, ABS engaging, a kerb
strike) and on a left stick flick, a mirror grip, and recentring. The gloves are generated shapes
on a dedicated visual layer, which the mirrors exclude.

On a desktop, the window shows an instructor's view while the driver uses the headset
(`SpectatorView`), following Godot's OpenXR spectator demo. The headset renders its own viewport
of the shared world, and the window follows the car either from behind and above or from behind
the driver's shoulder, stabilised to turn with the car without pitching or rolling. `toggle_view`
(V, Select) switches between the two, and the debug HUD and the Dev HUD draw over it. The audio
listener is the headset camera. Standalone headsets have no window and therefore no spectator
view.

The world ticks at a fixed 60 Hz regardless of the headset's refresh rate (typically 72 to
144 Hz). Physics interpolation draws every body between ticks at the headset's rate, while scoring
and traffic stay on the fixed tick. The headset camera is never interpolated and follows the
runtime's pose directly.

`tests/xr_check.gd` runs the busy junction with 200 additional road users through the active
runtime, without `--headless`, and reports late frames:

```
godot --path 'vr-project-[car-sim]' -s res://tests/xr_check.gd
```

It prints `XR CHECK PASS` or `XR CHECK FAIL` and exits with code 1 on failure.
`Research/scenario-detection/performance.md` describes running it against Monado's simulated
headset.

## Simulation

The simulation consists of data and pure functions, separate from rendering. Its state lives in a
`World` (`scenarios/ecs/`). Entities are ids, and each component is a table of plain columns, one
packed array per field, such as the car's motion, a zone's box, a rule's state, or the road users'
progress and speeds. Systems are static functions that read the world and return a `Delta` (values
to write, entities to add or remove, events) instead of writing to it. No other code changes the
world. Events (`WorldEvent`) are values, such as a fault, a reaction, a light change, or the car
entering a zone.

A `WorldRunner` executes each tick in a fixed order:

1. Apply the traffic decisions made on worker threads during the previous tick.
2. Read the car's pose through its `VehicleProbe`.
3. Run the systems in stages and apply their deltas in order.
4. Start the next traffic work.
5. Publish the tick's events and run the views.

The stages (`Simulation`, `scenarios/sim/`) are the car's motion, then zones, contacts and crashes,
then lights and traffic sources, then the rules and the session. All systems within a stage read
the same world state.

```mermaid
flowchart TB
    S[Scenario scene<br/>authoring nodes] -->|Bake, on load| W[(World<br/>packed columns)]
    W --> S1[Car motion]
    S1 --> S2[Zones, contacts,<br/>crashes]
    S2 --> S3[Lights, traffic<br/>sources]
    S3 --> S4[Rules, session]
    S4 --> D[Deltas applied<br/>in order]
    D --> W
    D --> E[WorldEvents]
    E --> V[Views<br/>nodes and servers]
```

*One tick. Systems read the world and return deltas, and only the views touch nodes and servers.*

Scenario scenes are the authoring format. On load, a `Bake` (`scenarios/shell/`) reads a scene's
markings, zones, bays, obstacles, lights, lanes, road users, sources, steps, and checks into the
world, converting every node reference into an entity id. Detection is geometric, not physics
based. The car is in a zone while its body box overlaps the zone's box, and touches a road user or
obstacle while its contact hull overlaps that body, so the same drive always scores the same.
Views draw the world and are the only code that touches nodes and servers. Road users are drawn as
one `MultiMesh`, interpolated between ticks, with one kinematic body each in the physics server.
The player's car collides with pedestrians there, and with road users' cars only through the
crash system (`Impacts`). Lights drive their lamps, and parked cars are placed once.

Solid objects collide by kind, defined by a `BodyType` (`scenarios/data/body_types/`): the ground
and asphalt (both on the world layer, asphalt with the higher grip), pavements and kerbs, obstacles
(houses, poles, fences, props), vehicles (parked cars and road users, on the traffic layer),
pedestrians, and the player's car. A type sets the layer, its collision mask, and the surface's
grip and bounce. The player's car reads the grip
under each wheel. The layer also decides judging. The bake converts the boxes of obstacles,
vehicles, and pedestrians into obstacle entities, which road users avoid and `ContactCheck`
judges, and excludes pavements. The player's car collides as a body box 0.25 m above the ground,
so the bodywork clears and may overhang a kerb, plus one box per tyre, which kerbs stop. A tyre
touching or crossing a kerb line counts as a kerb strike, from the side or, when driven straight
at it, from the front or back.

## Threads

The simulation runs on several cores. Within a tick, `WorldRunner` runs first
(`process_physics_priority = -1000`), so the systems read the car's pose from the previous physics
step, and the player's car then steps its plant, sensors, and control units in its own
`_physics_process`. The physics step runs last, on its own thread (`project.godot`), overlapping
the rendering of the frames that follow, and is synchronised at the start of the next tick. Jolt
distributes the step over its own workers. Rendering stays on the main thread, since Godot's
separate render thread is experimental and crashed the game at exit under OpenXR.

Road users think on worker threads. Each tick, the `TrafficPipeline` copies the road users'
columns into an `AgentTable`, evaluates the lane rules into flags over the `RouteTable` (the lanes
as columns, baked once), and captures the bodies in a `TrafficSnapshot`. Batches of rows then
decide in parallel while the main thread renders and runs the rest of the tick, and the decisions
are committed in a fixed order at the start of the next tick. Road users therefore react one tick
after they observe, and their decisions are independent of thread timing. With detection and
scoring also geometric, scoring is reproducible by construction, and only the player's car physics
is best effort. The method and measurements are in `Research/scenario-detection/performance.md`.

```mermaid
sequenceDiagram
    participant M as Main thread
    participant W as Worker threads
    participant P as Physics thread

    Note over M: Tick n starts
    M->>M: Commit traffic decided in tick n-1, in a fixed order
    M->>M: Systems return deltas, applied in order
    M->>M: TrafficPipeline fills AgentTable,<br/>lane flags and TrafficSnapshot
    M->>W: Batches of rows
    M->>M: Events and views
    M->>M: Player's car: plant, sensors, control units
    M->>P: Physics step
    par Road users think
        W-->>M: Decisions, kept for tick n+1
    and Physics steps the bodies
        P-->>M: Bodies, synchronised at tick n+1
    and Frames until the next tick
        M->>M: Rendering, bodies interpolated
    end
    Note over M: Tick n+1 starts
```

*One 60 Hz tick across threads. `par`: the workers decide and the physics steps while the main
thread renders.*

## Models

Third-party models, materials, and recordings are credited in the [README](../README.md#third-party-assets),
and each pack is kept with its licence and credits under `vr-project-[car-sim]/assets/`.

### Kenney kits

The cars, trains, houses, shops, factories, trees, fences, paths, roads, and street furniture come
from Kenney's Car Kit (3.1), City Kit (Suburban) (2.0), City Kit (Roads) (2.2), City Kit
(Commercial), City Kit (Industrial), Train Kit, and Animated Characters (Retro), in
`assets/kenney/` with their textures and previews. Each kit is an asset pack (see Maps).
`KitModels` merges each model into a single mesh at its pack's scale in metres, facing -Z like the
project's cars. Parked cars, road users, props, and scenery use these meshes.

A road user is drawn as a kit car stretched to its body, or as a lorry or van when longer than a
car, and keeps that look for its whole drive. Pedestrians use the survivor models of Animated
Characters (Retro), a man or a woman chosen per road user (`PedestrianModel`) and scaled to the
body's height. They idle when still and play the run animation slowed to walking pace when
moving, since the kit has no walk. Only the survivor skins are imported.

### The player's car

The player's car is the "Kiri '86 - Low poly model" by Daniel Zhabotinsky (CC BY 4.0), in
`assets/sketchfab/kiri86/`, a fictional 1980s compact with a modelled cockpit. `PlayerCarModel`
builds its materials from the model's textures. The model is scaled to the car's wheelbase, is
left-hand drive, and places the driver's eyes behind its steering wheel.

All information the car reports is shown inside the car:

- The wheels roll, the front wheels steer, and the steering wheel turns with the steering.
- The indicators, brake lights, reversing lights, and headlights follow the car's state, and the
  headlamps cast dipped beams on the road.
- The instrument cluster (`InstrumentCluster`) is drawn on the model's gauge face behind the wheel,
  cut out of the cabin in the same way as the mirror glass. It shows the speed on a dial and in
  figures, the engine speed and gear, the indicator arrows, the handbrake, headlight, and reverse
  tell-tales, fuel and coolant gauges at its ends, and the warning lights. Needles follow their
  readings without overshoot.

Fuel, coolant, and the warning lights are cosmetic (`DashState`). With the key on and the engine
stopped, the engine, oil, battery, and ABS lights are lit. They go out once the engine runs, the
engine and ABS lights after their self-test. The stability light flashes while stability or
traction control intervenes. Fuel drains with engine work (about 1% per minute in town) and lights
a low-fuel warning below 12%. Coolant warms to 90 °C over a few minutes and cools with the engine
off.

A tablet on an arm behind the dash, right of the instruments and facing the driver, runs a GPS
(`CarTablet`). Its road map is read from the scenario's asphalt and painted lines on load
(`GpsReader`). The map rotates and scrolls under the car heading up and zooms out with speed. The
scenario's intended route is a blue line from the car to the goal pin, and the top bar names the
step (or the scenario) with its instruction and the remaining distance in metres. In free drive
the tablet shows the map only. The screen redraws at most 15 times per second, and only when its
content changes.

The paint has a clear coat. The number plate lettering, the badges, and the tyre walls use normal
maps generated from the model's height maps by `tools/kiri86_normals.gd`.

The cabin is the model's single interior mesh. When the car is built, `PlayerCarModel.cabin_zone`
splits it into the seats, their leather bolsters, the carpet, the headliner, the door cards, and
the dash, by each triangle's position and facing, and the steering wheel is trimmed in leather.
The model's cabin UVs form a trim sheet, so each part receives its own UVs, projected in car space
along the axis each triangle faces, with one texture read per map to stay within a standalone
headset's budget. The materials are CC0 sets from ambientCG in `assets/ambientcg/`: Fabric030 for
the seats, Leather026 for the bolsters and the wheel, Carpet012 for the carpet (made grey by
`tools/cabin_textures.gd`), Fabric034 for the headliner, and Plastic012A for the dash and doors.
Each is tinted to the black cabin.

### Vehicle model

The vehicle model (`scenarios/vehicle/`) targets controllable, forgiving handling rather than full
simulation. The car is a rigid body of the spec's mass (`CarSpec`; the Kiri '86 is a rear-wheel
drive coupé of 1250 kg) on four suspended wheels. Each wheel casts down to the road for its
spring, damper, anti-roll bar, and bump stop (`Suspension`). The engine torque curve, a six-speed
gearbox, a limited-slip differential, the brakes, the handbrake, and each tyre's rolling
resistance drive each wheel (`Powertrain`, `CarDynamics`).

Each tyre's tread is a brush model with a relaxation length (`TyreModel.contact`). It deflects only
while its contact patch slides over the road, and at rolling speed its force settles to a
simplified Pacejka magic formula over the combined slip. Hard braking or acceleration therefore
leaves less grip for cornering, grip grows less than linearly with load, and a tyre past its peak
slides. A stationary patch produces no force, and a wheel held by its brake grips with static
friction.

Steering (`Steering`) is purely geometric. The steering wheel moves the rack, and the rack turns
the front wheels by Ackermann geometry, the inner wheel further. It applies no force, and nothing
else steers, so a car steered at rest stays in place and turns only through tyre grip while
rolling (`WheelContacts` measures each patch's motion along and across its wheel). Load transfers
between the wheels under braking, acceleration, and cornering. The friction under each wheel comes
from the body it rests on (`BodyType`).

The body is free. Each spring pushes its own corner along the road's normal, so the body pitches
under braking and acceleration, rolls in corners, follows hills and crests, and can roll over (the
attempt's restart recovers it). The driver's view is fixed to the car, so in a headset the world
tilts around the driver. Each tyre grips along the ground beneath it, so a slope pulls the car
downhill, and a wheel held by the brake or the park pawl holds it in place. The cockpit,
instruments, and mirrors move with the body's dive, squat, and roll.

The driving aids (`Assists`) have three presets, set by the project setting `car/assists`:

- `exam`: the default, always used in exam attempts. Anti-lock brakes, traction control, and
  stability control.
- `sport`: anti-lock brakes and late traction control.
- `sim`: anti-lock brakes only.

The aids act through the brakes and the engine and never steer. A physical steering wheel, and the
virtual wheel held in VR, turn the front wheels directly. Keys and sticks turn the wheel at a fixed
hand rate, independent of speed, so a small input at speed has a large effect.

### Car layers

The player's car is structured in layers:

- **Plant**: the physics, meaning the body, suspension, steering, contacts, wheels, and tyres
  (`Suspension`, `Steering`, `WheelContacts`, `CarDynamics`, `TyreModel`).
- **Sensors** (`CarSensors`): measure the plant into one `CarSignals` record per step, containing
  each wheel's speed from its own spin, the output shaft, the crank, a yaw-rate gyro, an
  accelerometer (1 g upward at rest, zero in free fall), the steering angle, the throttle position,
  and the brake, handbrake, and reverse switches.
- **Control units** (`CarSystems`): decide from those signals alone, one step behind.
  - `AbsModule` estimates the car's speed from the wheels and the accelerometer, each wheel's slip,
    the rear's slide, and the road's grip, and runs the anti-lock brakes, traction control, and
    stability control on those estimates.
  - `TransmissionUnit` holds the automatic's gear while the driven wheels flare, for example in the
    air.
  - `BodyController` lights the brake lamps from the pedal switch and the reversing lamps from the
    reverse switch.

Everything the driver reads or feels follows the signals. The speedometer shows the ABS module's
wheel-based speed, so a falling car shows its wheel speed rather than its fall speed, and the
lamps, the dash, and controller vibration read the same record. Physical effects follow the plant:
tyre sounds come from the contact points, each wheel turns at its own spin, and the body leans with
its motion. The exam judges the car from its pose only.

```mermaid
flowchart LR
    P[Plant<br/>Suspension, Steering,<br/>WheelContacts, CarDynamics,<br/>TyreModel] --> S[CarSensors]
    S --> R[(CarSignals)]
    R --> U[Control units<br/>AbsModule, TransmissionUnit,<br/>BodyController]
    U -. brakes, throttle share,<br/>gear hold, next step .-> P
    R --> O[Speedometer, dash,<br/>lamps, vibration]
    P --> X[Tyre sounds, wheel spin,<br/>body lean]
    P -->|pose, through VehicleProbe| E[Exam]
```

*The car's layers. The control units act one step behind the sensors, and the exam reads only the
pose and the driver's switches.*

### Gearbox and engine

The gearbox (`Gearbox`) is automatic by default. Its lever runs D, N, R from top to bottom and moves
one notch at a time with `shift_up` and `shift_down`. Park has its own button (`park`, or
`shift_down` held for half a second on a gamepad or the right stick in VR), and leaving P moves the
lever directly to D (up) or R (down). The car starts in P, held by the park pawl, which ratchets
while the car rolls and engages once it is slow. The brake only brakes, and the throttle drives in
the lever's direction, backward in R. The lever is never locked out. Selecting R while rolling
forward, or D while rolling backward, above walking pace stalls the engine with a jolt. Below
walking pace the torque converter absorbs it.

```mermaid
stateDiagram-v2
    direction LR
    [*] --> P
    P --> D: shift_up
    P --> R: shift_down
    D --> N: shift_down
    N --> D: shift_up
    N --> R: shift_down
    R --> N: shift_up
    D --> P: park
    N --> P: park
    R --> P: park
```

*The automatic's lever, D at the top and R at the bottom. No move is locked out. Moving against
the car's motion above walking pace stalls the engine.*

In D the automatic selects the gear from the driven wheels' speed. It shifts up later under more
throttle, kicks down at full throttle, and holds each gear briefly to prevent hunting. With the
driven wheels off the road (airborne or upside down), it holds its gear. The accelerator follows
the pedal or key at a limited rate, opening fully in 0.625 s and closing in 0.125 s, so tapping a key
cruises in top gear (6th from about 80 km/h) and holding it kicks down to overtake.

With `car/gearbox` set to `manual`, the same actions shift through R, N, and 1 to 6. A downshift
past the redline stalls the engine, as does stopping in gear with the throttle closed and the
clutch engaged.

The engine is off, cranking, or running. Holding the key (`ignition`) cranks it with the starter,
in P or N only (N for the manual), and it starts after one second (`crank_time` in the `CarSpec`).
Releasing earlier does not start it. A press stops a running engine. A stopped engine delivers no
torque, and its speed runs down to zero. A scenario sets the car's initial state with a `CarStart`
on its `ScenarioDefinition`: engine off or running, lever position, and an initial speed for a
moving start. Without one, the car starts running, in P.

```mermaid
stateDiagram-v2
    direction LR
    [*] --> Running: no CarStart
    Off --> Cranking: ignition held, in P or N
    Cranking --> Running: held for crank_time
    Cranking --> Off: released early
    Running --> Off: ignition pressed, or a stall
```

*The engine's states. A `CarStart` can also start the car with the engine off.*

The engine has its own inertia (`CarDynamics`). Out of gear it revs freely and settles back to
idle. In gear, a torque converter (or the clutch, for the manual) slips to pull away and locks once
the driven wheels catch up, so the engine speed is its own, held at the redline by the limiter,
and rises or falls at the engine's rate when the wheels leave the ground. The tyres squeal when
sliding sideways past their grip and skid when locked or spinning, and the controllers vibrate
while the anti-lock brakes work.

### Road users' cars

Road users drive on the same model as two axles on the lane's grade (`PlanarVehicle`), each with the
spec chosen by its size (`TrafficSpecs`: hatchback, saloon, van, or lorry). The Intelligent Driver
Model sets their desired speed. They slow before a bend to their cornering speed, steer to hold
their lane, and steer across to change lanes. A collision with a road user's car exchanges an
impulse between the two by their masses (`Impacts`). A hard hit crashes the road user, which
brakes to a halt where the impact leaves it, and following road users pass around it. Road users'
driving is reproducible and runs on their worker threads. Crashes are computed on the main thread
from the car's state, geometrically, so the same car state always produces the same crash.

### Mirrors

The car has an interior mirror and two door mirrors (`CarMirror`), rendered onto the model's own
glass. When the car is built, `PlayerCarModel` cuts each housing's face out of the model
(`MeshCut`), as it does for the indicators, and gives it UVs across the face. Each mirror's camera
is the driver's eye reflected across the glass, looking back through it and clipped to the glass
edges, so the image follows head movement. The door mirrors have a slightly wider field of view
than flat glass, as convex mirrors. The reflecting plane is rotated within the glass, so the
surrounding housing is also cut out onto a visual layer the mirrors exclude, and the image starts
beyond the glass's far corner. No mirror shows its own housing.

In VR, a grip within 8 cm of a mirror's glass holds it (`MirrorGrab`), and moving the hand across
the glass tilts it: right to see further right, up to see higher. On the keyboard, gamepad, or
controllers, the mirror switch (`MirrorAdjust`, action `mirror_adjust`) cycles the interior, left,
and right mirrors. The selected mirror's glass brightens slightly, and the arrow keys, the D-pad,
or the look stick tilt it, at rest or while driving, while the mouse still turns the head.
Selection ends after 6 s without input. Each mirror tilts up to 20° either way from its default
for the seat, and the tilts persist in `user://car.cfg`.

To save frame time, the interior mirror renders on one frame and the door mirrors on the next. The
project setting `car/mirrors` selects `full`, `low` (half resolution, one mirror per frame, for
standalone headsets), or `off`. The gaze check counts a mirror look when the driver's gaze stays
within 12° of the eye-to-mirror direction for 0.2 s, so an eye glance counts as well as a head
turn. A car without mirrors is judged on head rotation.

### Sound

The car's sound plays from the cabin (`CarSound`) on its own audio bus, `Car`. Engine pitch and
volume follow the engine speed and throttle and dip during gear changes. A start plays one
recording of a complete start: the key, the starter, the engine catching near the end of the one
second the key is held, and settling toward idle, with the running sound fading in beneath it.
Releasing the key before the engine catches fades into a recording of a failed attempt, short or
long by how long the key was held. A start refused in gear plays a dry key click. The indicator
ticks while blinking, the road rumble rises with speed, and a tyre thumps on a kerb.

The tyres have three voices, each driven by its own slip and smoothed so that a single step's
spike is inaudible (`CarSound.tyre_voices`):

- **Scrub**: soft, growing as the tyres approach their grip limit, present through any turn or
  stop.
- **Squeal**: only when sliding sideways well past the peak slip angle. A full-lock turn at
  20 km/h stays quiet, while one at 30 km/h or a handbrake slide squeals.
- **Skid**: lower and rougher, when the wheels lock or spin, pulsing softly while the anti-lock
  brakes work through a hard stop.

A gentle stop produces neither squeal nor skid. Each surface has its own sound set, crossfaded by
the share of wheels on it. On roads, the scrub is tyre roar on asphalt. On loose ground (grass and
dirt), the rolling sound is a dirt road, the scrub is tyres on gravel, and any slide, sideways or
locked, sprays gravel instead of squealing.

The idle engine, the cabin road noise, the indicator relay, the tyre sounds on asphalt and loose
ground, and the engine start are Freesound recordings in `assets/freesound/`, cut from the
downloaded previews by `tools/car_recordings.gd`. The failed start attempts are under CC BY 4.0
and must be credited wherever the game is distributed. All other sounds are synthesised when the
car is built, as is a stand-in for any missing recording. The fast engine loop is a four-cylinder
firing pulse with its harmonics, crossfaded with the idle as engine speed rises. The squeal is
noise filtered through a few tread resonances, giving a rubber rasp rather than a whistle, and the
skid is unfiltered broadband noise.

### Map Kit roads

Map Kit roads use the look of City Kit (Roads) (`RoadKit`). The kit's straight road tile is used as
a cross-section (asphalt, a darker band along the kerb, the kerb, and the pavement) swept along
each `RoadSegment`'s curve, and its crossroads and T tiles are fitted over each `RoadJunction`'s
pad. The tiles are fitted, not scaled: the asphalt spans the road's lanes, the band and pavement
keep their widths in metres, and the kerb matches the height of the judged kerb line. The kit's
own centre line is painted over, since the road's `RoadMarking`s draw the judged lines. A kerb line
along a kit road is judged but not drawn, as the road draws the kerb. Each road and junction pad
has one continuous solid pavement body at kerb height following the curve, which stops the car's
tyres. The car drives on the ground beneath the asphalt. A hand-drawn kerb line is a thin solid
wall. A road with a plain `surface` material is drawn flat in it instead, and a road without kerbs
has no pavement body.

## Scenarios

A scenario is a map plus the rules judged on it. The map is the world: roads, markings, lanes,
lights, other road users, signs, props, and the car's possible start points (see Maps). The
scenario is a scene under `vr-project-[car-sim]/scenarios/scenes/<name>/` that inherits
`scenarios/kit/map_scenario_base.tscn`, instances its map as the `Map` child, and adds the checks,
the zones used only by checks, and any steps. The base provides the `Scenario` root and a `Checks`
node that already holds `ContactCheck`, `LineCheck`, and `TrafficConflictCheck`. The car starts at
the scenario's `spawn_point`, or otherwise at the map's first `MapSpawn`. Scenarios are laid out
with the car driving towards -Z on the right-hand side of the road, in the lane centred on
x = 1.75. Each scenario uses the map of the same name in `maps/`.

The scenario's `ScenarioDefinition` (`definition.tres`, next to the scene) holds the id, the title,
the menu category and difficulty, the briefing, the time limit, the scenario scene's path, the
scoring policy, the car scene to spawn, and an optional `CarStart`. `scenarios/catalogue.tres`, a
`ScenarioCatalogue`, lists every definition in menu order. Menus read it and start a scenario with
`ExamRunner.load_definition`.

```mermaid
flowchart TB
    C[ScenarioCatalogue<br/>catalogue.tres] -->|menu order| Def[ScenarioDefinition<br/>definition.tres]
    Def --> Pol[ScoringPolicy]
    Pol --> Tiers[Severity tiers]
    Def --> Scene[Scenario scene<br/>inherits map_scenario_base.tscn]
    Scene --> Map[Map child<br/>RoadMap from maps/]
    Scene --> Checks[Checks<br/>with their zones]
    Scene --> Steps[ScenarioSteps<br/>optional]
    Checks --> Faults[FaultDefs]
    Faults --> Tiers
```

*How a scenario is put together. The map is the world only, and the scenario adds what is judged.*

Checks are nodes placed in the scene, each authoring one rule. On load, each becomes a rule entity
judged by the rule's pure functions (`scenarios/rules/`):

| Check | Rule |
|---|---|
| `StopCheck` | A complete stop inside the approach zone before entering the line zone |
| `SpeedLimitCheck` | The speed limit over a zone, with a grace time and a serious margin |
| `RouteCheck` | Staying in the lane of a `Path3D` centreline, on the road, and not against traffic |
| `LineCheck` | Crossing a solid line, crossing a dashed line without indicating that way, riding on a line, hitting a kerb (a tyre touching or crossing it) |
| `ParkingCheck` | Once settled in a `ParkingBay`: overhanging it, facing the wrong way, too many direction changes, taking too long |
| `TrafficLightCheck` | Crossing the stop line on red, or on amber when the car could have stopped at the change |
| `CrossingCheck` | Driving onto a pedestrian crossing while a pedestrian on it, or about to cross, is in the car's path or walking toward it (not once past it and walking away), and stopping on it |
| `GazeCheck` | Changing lanes (or moving off) without first checking the mirror and the shoulder on that side; optionally the interior mirror, and eyes off the road for too long |
| `FollowingDistanceCheck` | Keeping a time gap of under two seconds behind a road user in the same lane |
| `YieldCheck` | Entering a conflict zone while a road user with priority is in it or due within a safe gap, and waiting too long when the way is clear |
| `JunctionCheck` | Leaving a junction or roundabout by a `JunctionExit` the route does not take, or without indicating that way, read on approach or, at a roundabout, on exit |
| `ParkingChoiceCheck` | Once settled: parking in a `NoParkingZone` or by a no-parking line, in a reserved bay, or in an occupied one |
| `ContactCheck` | No contact with obstacles or pedestrians |
| `TrafficConflictCheck` | Forcing another road user to brake hard |
| `GoalCheck` | Reaching the goal zone completes the attempt |

Zones are `TriggerZone` boxes, a box collision shape drawn in the editor and judged geometrically.
Road markings are `RoadMarking` paths (solid, dashed, double solid, stop and give way lines, zebra,
bay edge, no-parking line, kerb). The curve both draws the paint and defines what `LineCheck`
judges, against the car's wheels rather than its centre. A `ParkingBay` is a parking space,
nose-in, reversed, or either, optionally reserved or occupied. A kerbside space for parallel
parking is a bay along the road. The car counts as parked once it stops with the handbrake on, or
stays stopped for a few seconds.

A scenario can run as ordered `ScenarioStep`s, each ended by its own `GoalCheck`, and a check can be
limited to specific steps. The route the GPS shows is a `GpsRoute`, a path along the road from the
spawn to the goal zone, for the whole attempt or for one step. It judges nothing. Each fault a
check reports is a `FaultDef` resource in `scenarios/data/faults/` that names a severity tier. A
`ScoringPolicy` resource defines the tiers, which tiers eliminate immediately, and how many faults
of each tier an attempt may collect and still pass. `default_policy.tres` is a generic policy, and
a specific exam is a separate policy file.


### Road users

Road users follow their script exactly until forced to react. A `ScriptedAgent` authors a car or a
pedestrian following a `Path3D` at a set speed, starting after a delay or when the car enters a
trigger zone, with an optional pause and loop. The bake converts it into a row of the road users'
columns, and `AgentTable` drives it, including the time it needs to reach any point of its path.
While its way is clear it moves exactly as scripted, so an attempt plays out identically every
time. A `TrafficSensor` sweeps the path ahead every tick. When something is in the way (the
player's car, another road user, a pedestrian, an obstacle), the road user slows or stops by the
Intelligent Driver Model, then resumes its script. Road users think on worker threads (see
Threads). Each change emits a `reacted` event, and braking harder than its `hard_brake` emits a
`forced_to_brake` event. A pedestrian waits for a car standing in its way.

```mermaid
stateDiagram-v2
    direction LR
    [*] --> Waiting: delay, or trigger zone
    Waiting --> Scripted
    Scripted --> Reacting: TrafficSensor finds something ahead
    Reacting --> Scripted: way clear
    Scripted --> [*]: path end, or loop
    note right of Reacting
        Slows or stops by the Intelligent Driver Model,
        emits reacted, and forced_to_brake past hard_brake
    end note
```

*A scripted road user. While its way is clear it follows its script exactly, so every attempt plays
out the same.*

A road user can also drive to a point. With a `destination` (usually a `Checkpoint`) and a lane as
its path, it starts from its position on that lane, takes the shortest route along the lanes to the
lane passing nearest the destination (`LaneRouter`, computed when the map is baked), reacts to
traffic on the way, and stops there.

`TrafficLane` paths describe the roads for road users, each along a lane's centre in the direction
of traffic. A lane defines its speed limit, the lanes it continues onto, its light and stop line,
the lanes it gives way to, its pedestrian crossings, and its neighbouring lanes. An agent whose
path is a lane:

- keeps to the limit;
- stops at the line on red, and on amber where it can still stop;
- waits at the line until the priority lanes are clear of road users and of the player's car for
  the lane's safe gap;
- waits before a crossing in use;
- continues onto the next lane named in its `route`, or one picked from its `route_seed`.

When blocked by something other than traffic, such as a parked van, for longer than its
`patience`, an agent moves into the lane's left or right neighbour if that lane is clear around it
and no solid line or kerb lies in between. Behind a solid line it waits. In the editor, a lane
shows its direction and its stop line.

A `TrafficSource` feeds a lane with a flow of reactive cars, with headways and routes drawn from its
seed, each entering only with room to stop. The `busy_junction` scenario combines flows, lights, a
lane blocked by a van, a crossing, and a side road. A `TrafficLight` cycles on timers, or holds
green until the car approaches and then changes, so a scenario can place the change at a chosen
distance. Its pole and housing are solid, of the obstacle type, like a sign's pole. An
`AgentSpawner` fills parking bays with parked cars chosen from a seed, and the same seed always
gives the same car park.

### Runner and session

The car needs only a `VehicleProbe` child. The simulation reads the car's pose through it, together
with the indicator and handbrake state the car reports, and derives speed, direction, and stops
from the pose alone. `ExamRunner` (`scenarios/scenes/exam_runner.tscn`) spawns a scenario and its
car, bakes them into a world, and runs it. `add_road_user` and `add_obstacle` bake nodes added
during an attempt. The attempt itself is `ExamLogic`, a pure reducer over the rules' results. The
`ExamSession` node converts its events into signals (`briefing_started`, `started`,
`step_changed`, `fault_committed`, `finished`) and the UI's calls (`begin`, `abort`, `restart`,
`report_fault`) into commands, and forms the interface for any UI. `finished` carries a
`ScenarioResult` with the outcome and every fault. Its `to_dict()` returns the same as plain data:
the scenario, the outcome, each fault with its description, and each tier's count against the
policy's limit.

```mermaid
sequenceDiagram
    participant UI
    participant S as ExamSession
    participant R as ExamRunner
    participant L as ExamLogic

    R->>R: Spawn scenario and car, bake the world
    S-->>UI: briefing_started
    UI->>S: begin
    S->>L: begin
    S-->>UI: started
    loop Every tick
        R->>L: Rules' results
        opt
            S-->>UI: step_changed
        end
        opt
            S-->>UI: fault_committed
        end
    end
    S-->>UI: finished(ScenarioResult)
```

*An attempt from the UI's side. `loop`: every tick. `opt`: only when a step changes or a fault is
committed. `restart`, `abort`, and `report_fault` reach `ExamLogic` the same way as `begin`.*

`scenarios/debug/scenario_sandbox.tscn` runs any catalogued scenario, and any map in free drive,
with the `DebugHud`, a flat overlay showing the briefing, the current step, the time against the
limit, faults as they are committed, road users' reactions, the frame and physics times with the
traffic pipeline's share of the main thread, and the result. It runs from the editor. The HUD only
listens to the runner, the session, and the world's events, so it also serves as a reference UI
built on them. It hides itself in a headset.

### Maps

The [Map Kit Guide](map-guide.md) covers building a map with the Map Kit and the Asset Library step
by step, for readers new to Godot. This section is the reference.

A map is a scene `vr-project-[car-sim]/maps/<name>/<name>.tscn` whose root is a `RoadMap` with an id,
a title, and a description. `MapCatalogue.scan()` finds every map by its folder, so adding a folder
adds a map, with no list to edit. A folder without the matching scene is skipped with a warning. A
map holds no checks. Any map can be driven alone in free drive (`ExamRunner.load_map`), judged only
by the checks that need nothing beyond the map: contact, road markings, parking places, and
conflicts with other road users. Free drive has no goal or time limit and ends on a restart or an
eliminating fault.

Every map starts from `scenarios/kit/map_base.tscn`: the `RoadMap` root, the shared
`RoadEnvironment` (daylight, sky, and a grass ground sized per map), a `MapSpawn` named `Spawn`, and
empty `Roads`, `Markings`, `Lanes`, `Traffic`, `Signs`, `Props`, and `Zones` nodes that organise the
tree. A `MapSpawn` draws a car outline in the editor, facing its direction of travel. A pedestrian
crossing is a `Crossing`, defining its zone, the pedestrians who use it, and the margin around it.
Lanes reference it so their traffic waits while it is in use, and a scenario's `CrossingCheck`
references it to judge the player there.

The authoring nodes in `scenarios/map/` build the common parts of a map from a few settings:

| Node | What it builds |
|---|---|
| `RoadSegment` | The road along its curve, in the roads kit's look (see Models), from the lanes in each direction, the lane width, one-way or two-way, and the kerbs with their pavement width. Its buttons generate the `TrafficLane`s, on the right of their direction of travel, with speed limit and neighbours set, and the kerbs, centre line, and lane lines as `RoadMarking`s |
| `RoadJunction` | A crossroads or T junction pad for roads of a given width, in the roads kit's look. Its buttons generate a stop or give way line on each controlled arm, and the lanes through the pad from each arm to every other, for one lane in each direction. Priority and lights are set on those lanes manually. `arm_end` is where a road leaving by an arm starts |
| `RoadSign` | A sign on a pole: stop, give way, speed limit with its number, no entry, pedestrian crossing, roundabout, no parking, or one way. The pole is solid, of the obstacle type, so the car collides with it, road users avoid it, and `ContactCheck` judges contact with it. The rule it shows is enforced by a lane or a check |
| `Prop` | Not in the palette, since the Asset Library places models. A parked car, van, cone, barrier, bollard, house, tree, small tree, fence panel, planter, or crate, solid and of the obstacle type (the vehicle type for cars and vans), so the car collides with it, road users avoid it, and `ContactCheck` judges contact with it. Most use a Kenney kit model. `variant` selects among the cars, vans, and houses, and a building's house is stretched to its `building_size` |
| `Scenery` | Not in the palette. A footpath, stone path, or driveway from the suburban kit, lying on the ground. Visual only: nothing collides with it or judges it |
| `Checkpoint` | A target point for road users. It draws a ring and a flag in the editor and nothing in the game |
| `MapAsset` | Any model under `assets/`, as placed by the Asset Library: solid with its category's body type (a box, or the model's own surface for road tiles) or visual only, and stretched or scaled, as its category defines. Its settings are saved with the map |

Generated content consists of ordinary child nodes, saved with the map and editable like any other.
Generating again replaces only what the node generated previously.

#### Terrain

A map with non-flat land has a `Terrain` (`scenarios/map/terrain.gd`), and its environment's
`ground` is turned off. The land is a height grid of `cell` metres over `size`, built in order from:

1. A heightmap image, where white is `heightmap_height` metres.
2. Each `TerrainShape` of the map in tree order: a hill, a valley, a ramp, or a plateau, each with a
   height, a radius or a size, and a falloff over which it blends into the land.
3. Road flattening. Under every road and junction, and every hand-drawn road (a flat mesh with the
   asphalt material, along its longer side), the land lies 5 cm below the asphalt across the
   pavements and a 1 m shoulder, and blends back to its own height over `road_blend`.

The land is drawn in chunks and is solid ground. A road rises and falls with its curve's height and
never banks. A junction is a flat pad at its own height.

In the Map Kit, **Add terrain** adds the node, the palette's Terrain section places the shapes, and
**Drape on terrain** places the selected roads, lanes, markings, spawns, props, and assets (or the
whole map's) on the land in one undoable step, with roads limited to a 12% gradient. In the 3D view,
each shape's outline lies on the land, its full effect bright and its falloff beyond, with a marker
from the land to its target height. A selected shape has handles for its radius and falloff on the
land and its height on the marker (for a ramp, its length, width, height, and falloff), snapped to
0.5 m, or 0.1 m with Shift held, each drag one undo step. While a shape changes, the terrain rebuilds
only the land it covered and now covers, and the collider updates shortly after the last change, so
dragging a shape across a large map stays responsive.

```mermaid
flowchart LR
    H[Heightmap image] --> T[TerrainShapes<br/>in tree order]
    T --> F[Flattened under roads<br/>5 cm below the asphalt,<br/>blended over road_blend]
    F --> C[Chunks and<br/>solid collider]
    C -. Drape on terrain,<br/>roads at most 12% .-> Rd[Roads, lanes, markings,<br/>spawns, props, assets]
```

*How the land is built, and how the Map Kit sets a map's pieces on it.*

#### Map Kit dock

The Map Kit editor plugin (`addons/map_kit/`, enabled in `project.godot`) provides a dock beside the
inspector, in foldable sections that keep their state:

- **Open map**: edits the open map's title and description, and saves or plays it.
- **Maps**: lists every map the scan finds. Creating a map by name makes
  `maps/<name>/<name>.tscn`, an inherited scene of the map base with its id and title, and opens
  it. The selected map can be opened, played, renamed, duplicated, or deleted from the buttons or
  its context menu. Renaming moves the folder and scene, sets the id, and rewrites the path in the
  scenarios that use the map. A duplicate gets its own scene. Deleting moves the folder to the
  trash, and a map used by a scenario cannot be deleted. **Play** saves the map and drives it in
  free drive in `scenarios/debug/map_sandbox.tscn`.
- **Problems**: lists the open map's problems live, warnings before notices, and the dock's tab
  shows the warning count. Problems with a fix: a missing spawn, a zone without a box, a road
  without lanes or markings, a lane whose end meets another's start without a link, a loose model
  dragged in from the FileSystem dock (converted to a map asset), and a solid map asset in road
  users' way (made visual only). A solid prop, sign, or traffic light in road users' way is flagged.
  Notices: a lane leading nowhere, a spawn off the road, overlapping spawns, and a mesh that shows
  nothing (deleted). Selecting a problem selects its node, and **Fix all** applies every fix at
  once.
- **Selection**: sets the selected meshes as road (the asphalt material), gives them a solid body on
  the obstacle layer, converts loose models into equivalent map assets, links lanes whose ends meet
  (the selected ones, or all of the map's), snaps them to the grid, adds terrain, or drapes them on
  it (see Terrain). **Next look** switches the selected map assets to the next model of their
  category, and props and scenery to their next look.
- **Terrain shape**: shown while one terrain shape is selected. Sliders set its kind, height, radius
  (or a ramp's length and width), and falloff, each slider drag one undo step. **Stand on the
  land** moves the shape's base onto the land beneath it, excluding the shape itself, so a
  plateau's or ramp's height counts from the ground.
- **Road users**: converts selected cars into road users that drive to a checkpoint. With the cars
  (map assets, props, or existing road users) and the checkpoint selected (optional when the map
  has only one), **Drive to checkpoint** replaces each car with a `ScriptedAgent` on the adjacent
  lane running in its direction, with its model, size, and the lane's speed limit. The overlay
  draws a dashed line from each to its checkpoint, and **Problems** flags any that cannot reach it
  along the lanes. Driving behaviour comes from the traffic code, which follows the rules and
  reacts to traffic, so nothing is scripted.
- **Palette**: a road, one-way road, crossroads, T junction, lane, any marking except a bay edge
  (a `ParkingBay` draws its own), traffic light, traffic source, checkpoint, any sign, a spawn, a
  trigger zone, a no-parking zone, a crossing area, a parking bay, and the terrain shapes, with a
  search box. Cars, houses, trees, and other models are in the Asset Library. A picked piece is
  placed by clicking in the 3D view, under the map's matching node, on the grid. A road or junction
  placed near an open road end joins it. Shift-click keeps placing, R rotates the piece by 90°
  (Shift+R by 15°), and Escape or a right click stops. Double-clicking a piece drops it where the
  centre of the 3D view meets the ground.
- **View**: toggles the overlay and the Dev HUD, and sets the grid step.

#### Asset Library

The **Asset Library** pane, a bottom panel beside Output, lists every model in
`vr-project-[car-sim]/assets/`. The left side lists the sources, **Favourites**, **Recent** (the
last 20 models placed), all packs, and each pack (Car Kit, Suburban, Roads, Commercial, Industrial,
Trains) with its colour, and below them the selected source's categories (Cars, Houses, Shops and
offices, Shipping containers, and more). The right side has a search box, chips that filter by body
type (obstacle, vehicle, pavement, visual only), a thumbnail or list view switch, and the thumbnail
size. Search matches every word as part of a model's name, category, or pack. `pack:`, `cat:`, and
`body:` restrict a word to that field, as in `pack:trains body:vehicle tram`.

The pane renders its own thumbnails (`AssetThumbnails`), each model alone from the same angle and
lighting, cached under `.godot/`. A pack's own preview shows until the model's render is ready.
Each thumbnail is faintly tinted with its pack's colour, and a model whose name also exists in
another pack is labelled with its pack's short name, as in "Building a · Commercial". Hovering a
model shows its category, pack, and body type, and selecting it also shows its size and triangle
count.

A selected model is placed as a `MapAsset` by clicking in the 3D view or by dragging it into the
view. Shift-click keeps placing, and a double click or Enter drops it where the centre of the view
meets the ground. While placing, a translucent ghost rests on the solid surface under the mouse (a
road tile, a pavement, another model), or otherwise on the ground, snapped to the grid. R rotates
it by 90°, Shift+R by 15°, and Shift+E straightens it. Each model keeps its last rotation, and
Space in the 3D view places the last piece again. A model's context menu places it at the view's
centre, marks it as a favourite (also F), replaces the selected map assets with it, shows it in
the FileSystem, or copies its path. **Next look** in the Map Kit dock switches a map asset to the
next model of its category. The pane stores its source, category, search, chips, view, size,
favourites, recent models, and rotations per project, and rescans for packs when a model or pack
file under `assets/` changes, or on **Refresh**.

Assets come in packs: a folder of `.glb` models with a `pack.tres` (an `AssetPack`), and optional
`previews/<model>.png` thumbnails. The pack file sets:

- the title, and a short name for the pane (`tag`, by default the bracketed part of the title);
- the credit;
- the scale to metres, and the rotation that turns the models' fronts to -Z;
- the categories (`AssetCategory`): the member models by name pattern such as `building-type-*`,
  their body type (obstacle, vehicle, pavement, or none for visual only), a target size to stretch
  to, an extra scale, the solid part of their box (a tree's trunk), and the listing order.

Categories with the same name in several packs are listed as one. A pack folder placed anywhere
under `assets/` is found on the next filesystem change or on **Refresh**. A folder of models without
a pack file is listed under Other, at the models' own size and solid, and the editor renders
thumbnails for models without previews.

#### Overlay and Dev HUD

The overlay, also on the 3D view's toolbar, draws over the open map: arrows along the lanes, each
lane end green when it leads on and red when it leads nowhere, a plus on each open road end, the
spawn numbers, the zone names, and the map's title with its problem count.

With **Dev HUD when playing** enabled, **Play** adds the Dev HUD (`scenarios/debug/dev_hud.tscn`)
to the sandbox. It shows the frame rate with a graph of recent frame times, the car's speed,
position, heading, and nearest lane with its limit, nearby road users, the lights, and the session,
plus tools for testing the map:

| Key | Action |
|---|---|
| F3 | Hide the HUD |
| F4 | Free camera, pausing the drive until F4 returns the view (mouse to turn, W, A, S, D to move, Q and E down and up, Shift faster) |
| F5, F6 | Slow down or speed up time, from a quarter to double |
| F7 | Pause |
| F8 | Step one tick while paused |
| F9 | Move the car to the next spawn |

A check box on its panel draws the world's trigger zones and lanes in 3D.

Every change the dock makes to the open map is one undo step. Creating, renaming, duplicating, and
deleting maps, and the save before playing, are not undoable. The logic is in `MapKitTools` and its
modules (`MapFiles`, `MapPalette`, `RoadNetwork`, `MapProblems`, `TerrainAuthoring`,
`AssetTools`), which run without the editor. The dock only connects them to its controls.
`maps/sample_town/` is built with the kit alone: a main road crossed by two give-way side roads,
oncoming traffic, signs, parked cars, buildings, and trees.

```mermaid
flowchart LR
    Dock[Map Kit dock] --> T[MapKitTools]
    Lib[Asset Library pane] --> T
    T --> M1[MapFiles]
    T --> M2[MapPalette]
    T --> M3[RoadNetwork]
    T --> M4[MapProblems]
    T --> M5[TerrainAuthoring]
    T --> M6[AssetTools]
```

*The Map Kit's structure. The modules run without the editor, which keeps them testable, and the
dock and the pane only connect them to their controls.*

#### Building a map

The workflow, in more detail in the [Map Kit Guide](map-guide.md):

1. Create the map under **Maps**, and size the environment's ground to cover the roads.
2. Place a road, shape its curve, and place further roads and junctions on its open ends, which
   they join when placed near one. Generate each road's lanes and markings and each junction's
   lines and lanes with the inspector buttons, or draw `TrafficLane` and `RoadMarking` paths by hand
   and link them with **Connect lanes**. Place lights, sources, signs, the trigger zones that start
   lights and road users, and models from the Asset Library. For a road user, place a car and a
   checkpoint and press **Drive to checkpoint**. For a steady flow, place a traffic source.
3. Move `Spawn` to the car's start, and add spawns for other starts.
4. Clear the **Problems**, then **Play**. In the sandbox, N moves to the next map.

### Building a scenario

1. Create the map the scenario uses, or choose an existing one.
2. Create `scenarios/scenes/<name>/<name>.tscn` as an inherited scene of
   `scenarios/kit/map_scenario_base.tscn`, instance the map as its `Map` child, and set the root's
   `map` to it. Enable editable children of `Map` when a check references a map node, or when a map
   node changes for this scenario only.
3. Add the checks under `Checks`, each with its zones as children. Faults default to the matching
   `FaultDef`, so only a different fault needs setting. The editor flags a check with a missing
   zone and colours each zone by role: green for a goal, blue for a junction exit, yellow for no
   parking, and red where the car must give way or stop.
4. Create `definition.tres` next to the scene, set the scene root's `definition` to it, and add it
   to `scenarios/catalogue.tres`.
5. Add `tests/cases/scenario_<name>_test.gd` with one clean drive and one failing drive per rule.

### Tests

The scenario tests run headless, with one case file per framework area and per scenario under
`tests/cases/`. Scenario cases drive a car through a loaded scenario. Framework cases build and
step a world by hand (`TestCase.sim`), without any scene:

```
godot --headless --xr-mode off --fixed-fps 60 --path 'vr-project-[car-sim]' -s res://tests/run_tests.gd
```

`TESTS_FILTER=<name>` runs only the cases whose file name contains `<name>`, and `TESTS_VERBOSE=1`
prints each passing test.

## Builds

`export_presets.cfg` defines Linux and Windows presets, both x86_64. They export the game without
its tests and tools to `builds/linux/` and `builds/windows/` (ignored by git), as an executable
with its `.pck` alongside. Both require Godot 4.7's export templates (Editor > Manage Export
Templates):

```
godot --headless --path 'vr-project-[car-sim]' --export-release "Linux" ../builds/linux/VrCarSim.x86_64
godot --headless --path 'vr-project-[car-sim]' --export-release "Windows" ../builds/windows/VrCarSim.exe
```

The Quest preset exports an Android APK for Meta Quest 2, 3, 3S, and Pro (arm64) to
`builds/quest/`. It depends on Godot's OpenXR vendors plugin (`addons/godotopenxrvendors/`, from
GodotVR's `godot_openxr_vendors`), which provides Meta's OpenXR loader and marks the app as VR, and
therefore builds with Gradle. Requirements:

- Godot's Android build template in `android/build` (Project > Install Android Build Template,
  ignored by git).
- JDK 17 or 21. The template's Gradle 8.11 does not run on newer versions.
- An Android SDK with build-tools and platform 36, set in the editor's Export > Android settings
  together with a debug keystore.

Textures are imported in the ETC2/ASTC formats in addition to the desktop formats. The plugin also
loads on the desktop, and the desktop builds ship its library next to the executable.

```
godot --headless --path 'vr-project-[car-sim]' --export-debug "Quest" ../builds/quest/VrCarSim.apk
adb install -r builds/quest/VrCarSim.apk
```

The game starts without a splash image, on black, in borderless full screen until another window
mode is chosen in the options. The main menu fades in from black. The window opens with the mode
and size last set in the options and is never resized at runtime. The options write the window
settings to `user://boot_display.cfg`, which the project reads before the window opens
(`application/config/project_settings_override`).
