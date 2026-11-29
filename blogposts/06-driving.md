# Blog Post 6: Driving

**Author:** Taggerkov
**Date:** November 2026

The driving side of VrCarProject, a seated driving simulator for XR built in Godot 4.7 with OpenXR.
Every car drives on one vehicle core, and a threaded functional ECS keeps the player's car
responsive in crowded NPC traffic and every run reproducible.

## The problem

A car sim is a perfect use case for XR technologies. The player sits in real life as in the game, so
no locomotion breaks immersion by reminding the player that the world around them is bounded by a
room.

Yet traditional car games focus on the comfort of driving on a keyboard and a controller, and favour
UX and spectacle over immersion and realism.

I had to design a way of driving that keeps the Sensation of a real car's feeling, with enough
immersion for the Fantasy of being its driver, without going into real simulation.

## Design decisions

### VR Interface

The game is designed to be played with or without a headset, by abstracting the camera and the input
bindings. This suits a game whose character does not move. For a seated driver, the headset changes
only the point of view and the source of the controls. It also lets the game be built and tested
without checking every change in a headset, and isolates what the medium itself adds to the game,
which is presence.

### Functional ECS & Multithreading

The state lives in a `World` of packed arrays, and systems are pure functions returning deltas. Only
a thin shell touches the headset, input and the engine. NPC traffic thinks on up to eight worker
threads and its decisions are applied in a fixed order, so traffic is the same on every run, and the
player's car never waits for it. Workers read only plain arrays, since shared script objects queue
threads on the engine's locks. Physics has a thread of its own, while rendering stays on the main
thread because the separate render thread aborts at exit under OpenXR.

```mermaid
sequenceDiagram
    participant M as Main thread
    participant W as Worker threads
    participant P as Physics thread
    participant H as Headset

    Note over M: Tick n starts
    M->>M: Apply NPC traffic decided in tick n-1
    M->>M: Systems return deltas, applied in order
    M->>W: Copy columns into plain arrays
    M->>M: Player's car: plant, sensors, control units
    M->>P: Physics step
    par NPC traffic thinks
        W-->>M: Decisions, kept for tick n+1
    and Physics steps the bodies
        P-->>M: Bodies, synced at tick n+1
    and Frames between ticks
        M->>H: Render, bodies interpolated
        M->>H: Render, bodies interpolated
    end
    Note over M: Tick n+1 starts
```

*One 60 Hz tick. `par`: the NPC traffic thinks and the physics steps while the main thread renders
the frames between ticks.*

Measured through an emulated headset at 90 Hz and a current headset's eye size, with 200 NPC cars
added to the busy junction:

| Setup | Late frames |
|---|---|
| Everything on the main thread | 62 to 100% |
| NPC traffic on worker threads | 0 to 0.04% |
| Plus the physics thread | none |

*A frame is counted late past 1.5 times its 11.1 ms budget, which a headset always shows repeated
or reprojected. Two runs of 30 s each.*

### Frame Budget

A headset draws two eyes at 72 to 144 Hz, and a frame that misses its budget shows as judder, which
is where sickness starts. The world ticks at a fixed 60 Hz, and each tick is where the threads meet,
while the headset camera follows the tracked pose and is never interpolated. The project runs on the
Mobile renderer, the one Godot recommends for XR headsets, standalone ones included.

```mermaid
gantt
    title World at 60 Hz against headset frames at 90 Hz
    dateFormat x
    axisFormat %-L ms
    tickInterval 10millisecond
    section World
    Tick n          :0, 17
    Tick n+1        :17, 33
    Tick n+2        :33, 50
    section Headset
    Frame :0, 11
    Frame :11, 22
    Frame :22, 33
    Late frame, reprojected :crit, 33, 50
    section Budget
    11.1 ms :milestone, 44, 0ms
```

*Three headset frames per two world ticks, each drawing the bodies by physics interpolation between
ticks. A frame past its 11.1 ms budget is reprojected.*

### Abstract Cars

Every car drives on one core, a `CarSpec` of plain numbers with tyre, powertrain and aids as pure
functions. The player's car runs it on four wheels on a free rigid body. The view turns with it, so
the world tilts around the driver, which keeps the Fantasy of driving a real car. NPC cars run it on
two axles, and the player's car meets them only through geometry.

![The player's car from the chase view at a roundabout's give way line, with three NPC cars on and around the roundabout](images/06-roundabout.png)

*The player's car at a roundabout's give way line, from the chase view, with NPC cars on the
roundabout and its other arms.*

### Player Car Simulation

The car has four layers:

- **Plant**: the only part that reads the physics, with springs along the road's normal, geometric
  steering, and a brush tyre that pushes only as its patch slides.
- **Sensors**: wheel speeds, a gyro, an accelerometer, pedals and switches, in one record a step.
- **Control units**: ABS, traction and stability control and the gearbox, deciding from that
  record one step behind.
- **Outputs**: the dash reads the sensors, the sounds and animation read the plant.

No aid steers, so the hands on the rim are never overruled.

### Spatial Interaction

The headset is tracked in six degrees of freedom from a fixed seat, so mirror and shoulder checks
can be tested. The hands grip the rim to steer and a mirror's glass to tilt it, and a real wheel can
be lined up with the virtual one. Haptics and positional sound add to presence.

Small details add to the Challenge. The automatic's lever is stepped through D, N and R, and
reversing takes the same pedal as driving forward, which can catch players used to other games by
surprise. The GPS is a tablet on the dash, its map read from the roads' asphalt and painted lines.

![The cockpit from the driver's seat, with the mirrors, the instrument cluster and the GPS tablet on the dash](images/06-cockpit.png)

*The driver's view in a flat window, with the door and interior mirrors, the instrument cluster and
the GPS tablet showing the route.*

### Map Kit In-Editor

Land is a heightfield flattened under the roads, while traffic stays planar so the NPCs' thinking
stays cheap. The Map Kit, a self-made editor add-on, builds maps from a palette, lists their
problems and drapes roads onto the land. Its Asset Library places the curated model packs by drag
and drop.

![The busy junction map open in the Godot editor, with its generated lanes, the Map Kit dock on the right and the Asset Library below the 3D view](images/06-map-kit-busy-junction.webp)

*The busy junction in the editor, with the lanes generated from its roads, the Map Kit dock on the
right and the Asset Library's Car Kit below.*

## The criteria behind the decisions

The main criteria were the Sensation of being in the car, which adds immersion to the driving test,
and the Fantasy of being a driver under examination. Reproducibility was targeted for accurate test
triggers and cheaper test rounds.

## How it is judged and tested

A scenario judges a drive by faults, and every check is pure maths on the ECS world rather than a
physics query. The car is in a zone while its body box overlaps the zone's box. Each rule is a
system that reads these overlaps and returns its faults as events in a fixed order, which costs less
than asking the physics engine and judges the same drive the same way on every run.

That determinism lets the code be tested headlessly. The runner steps each frame as one physics tick
without waiting for the clock, so minutes of driving run in seconds with the same result on any
machine. A scenario test moves the car exactly along a script of legs, since the exam reads only the
car's pose and switches, and asserts the faults the drive must earn and no others. The busy junction
is driven twice, and both logs of NPC reactions must match.

## Status

The framework and the base of the game are ready, and the game stands as a proof of concept.

## External Links

- User Guide: <https://github.com/MarieteColequete/VrCarProject/blob/main/docs/driving-guide.md>
- Map Kit Guide: <https://github.com/MarieteColequete/VrCarProject/blob/main/docs/map-guide.md>
