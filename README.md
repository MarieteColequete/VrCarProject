# VrCarProject

A seated car driving simulator for XR headsets, built in Godot 4.7 (Mobile renderer, Jolt physics)
with OpenXR for the XRD course. It turns the situations of the practical driving exam into
scenarios driven in VR, with a keyboard, a gamepad, the motion controllers, or a steering wheel,
and plays flat on a monitor for development.

All game logic is a functional ECS on a fixed 60 Hz tick, with the road users thinking on worker
threads. Godot handles rendering, physics, XR, and the editor, where the Map Kit add-on builds the
maps.

## Kerygma

The game uses [Kerygma](https://gitlab.com/taggerkov/kerygma), an IPC protocol through which a game
shares its public data with other programs on the same machine. Desktop builds share the drive and
the exam with tools such as stream overlays, bots and the Kerux inspector, which then need not read
the game's memory. It is currently available for testing only. The [User
Guide](docs/driving-guide.md#share-a-drive-with-local-applications) shows how to share a drive, and
the [Technical Reference](docs/technical.md#kerygma-telemetry) what is published.

## Authors

Taggerkov (VIA-343287), Mario Cuéllar, and darioml22. The GitHub-username to name to
student-number table is included in the WISEflow submission PDF.

## AR Project

Blogs 1 to 3 document the team's mobile AR project, a separate project built earlier in the course.
It lives in its own repositories, and their documentation, including third-party credits, is in
each repository's README:

- **Unity AR Client:** [darioml22/ARproject](https://github.com/darioml22/ARproject)
- **XRQR AR Backend:** [taggerkov/XRQR](https://gitlab.com/taggerkov/XRQR)

## Links

- **User Guide:** [docs/driving-guide.md](docs/driving-guide.md), every control and how to drive
  the game
- **Map Kit Guide:** [docs/map-guide.md](docs/map-guide.md), building a map in the editor
- **Technical Reference:** [docs/technical.md](docs/technical.md), how the game works
- **Example video:** [YouTube](https://youtu.be/c_VgFDwEgMQ)

## Blog Posts

1. [Initial AR Planning](blogposts/01-inital-ar-planning.md)
2. [XRQR Backend](blogposts/02-xrqr-backend.md)
3. [From a QR Code to a 3D Model in AR](blogposts/03-qr-to-3d-model-ar.md)
4. [Initial VR Planning](blogposts/04-inital-vr-planning.md)
5. [Menus, VR and the Steering Wheel](blogposts/05-menus-vr-steering-wheel.md)
6. [Driving](blogposts/06-driving.md)
7. [Maps and Detection system](blogposts/07-maps-and-detection-system.md)

## Third-Party Code

- [Godot OpenXR Vendors](https://github.com/GodotVR/godot_openxr_vendors) (5.2.0), in
  `addons/godotopenxrvendors/`: Meta's OpenXR loader for the Quest build

The Map Kit (`addons/map_kit/`) is the project's own.

## Third-Party Assets

Each pack is in `vr-project-[car-sim]/assets/` with its licence and credits.

- Kenney's [Car Kit](https://kenney.nl/assets/car-kit), [City Kit
  (Suburban)](https://kenney.nl/assets/city-kit-suburban), [City Kit
  (Roads)](https://kenney.nl/assets/city-kit-roads), [City Kit
  (Commercial)](https://kenney.nl/assets/city-kit-commercial), [City Kit
  (Industrial)](https://kenney.nl/assets/city-kit-industrial), [Train
  Kit](https://kenney.nl/assets/train-kit), [Animated Characters
  (Retro)](https://kenney.nl/assets/animated-characters-retro), [UI
  Pack](https://kenney.nl/assets/ui-pack), and [UI Audio](https://kenney.nl/assets/ui-audio), CC0
- ["Kiri '86 - Low poly model"](https://sketchfab.com/3d-models/5c17c582ef9549798f694b660feea42a)
  by Daniel Zhabotinsky, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/): the player's car
- [ambientCG](https://ambientcg.com) materials Fabric030, Fabric034, Leather026, Carpet012, and
  Plastic012A, CC0: the cabin
- Freesound recordings, CC0: [car_idle_loop.wav](https://freesound.org/people/AndrewAlexander/sounds/369053/)
  by AndrewAlexander, [Car Driving Interior](https://freesound.org/people/squareal/sounds/237374/)
  by squareal, [Nissan Sentra turning signal](https://freesound.org/people/MPierluissi/sounds/446322/)
  by MPierluissi, [Car rolling on asphalt](https://freesound.org/people/orlandorizo/sounds/591079/)
  by orlandorizo, [truck on a dirt road](https://freesound.org/people/kyles/sounds/637192/) by
  kyles, [tyre on gravel](https://freesound.org/people/TRP/sounds/577504/) by TRP, [tyres on a
  gravel shoulder](https://freesound.org/people/UnplugTheFridge/sounds/529225/) by
  UnplugTheFridge, and [Car Ignition Key - Engine Starting Running Idle
  2](https://freesound.org/people/RutgerMuller/sounds/50898/) by RutgerMuller
- [Car Ignition](https://freesound.org/people/iainmccurdy/sounds/433772/) by iainmccurdy, [CC BY
  4.0](https://creativecommons.org/licenses/by/4.0/): the starter's failed attempts

## Screenshots

![The cockpit from the driver's seat, with the mirrors, the instrument cluster and the GPS tablet](docs/images/driving-guide/02-cockpit.png)
![The player's car from the chase view](docs/images/driving-guide/06-chase.png)
![A map open in the Godot editor with the Map Kit dock](docs/images/map-guide/01-editor.png)

## Building

Open `vr-project-[car-sim]/` in Godot 4.7 (Mobile renderer). With an OpenXR runtime active the game
starts in the headset, and otherwise flat; `--xr-mode off` forces flat. The scenario tests run
headless:

```
godot --headless --xr-mode off --fixed-fps 60 --path 'vr-project-[car-sim]' -s res://tests/run_tests.gd
```

The Linux, Windows, macOS and Quest presets in `export_presets.cfg` export to `builds/`. They need Godot
4.7's export templates, and the Quest preset also Godot's Android build template, a JDK 17 or 21,
and an Android SDK with build-tools and platform 36:

```
godot --headless --path 'vr-project-[car-sim]' --export-release "Linux" ../builds/linux/VrCarSim.x86_64
godot --headless --path 'vr-project-[car-sim]' --export-release "Windows" ../builds/windows/VrCarSim.exe
godot --headless --path 'vr-project-[car-sim]' --export-release "macOS" ../builds/VrCarSim-macOS-Universal.zip
godot --headless --path 'vr-project-[car-sim]' --export-debug "Quest" ../builds/quest/VrCarSim.apk
```
