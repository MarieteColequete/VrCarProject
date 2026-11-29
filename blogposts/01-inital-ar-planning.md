# Week Blog 1

**Author:** Dario Montes

## Starting the project

We began the development of our AR project for the XRD course. The first step was to come up with an idea to work on and implement. Our original proposal was a "reflex challenge" game in which the player would move around an AR room and shoot down different enemies. We liked it because it was simple to explain and it gave us a quick way to get a playable prototype on a phone.

## Reworking the idea

After receiving feedback from the teacher, we rethought the concept and arrived at a second version that would test the user's reflexes and memory, either by showing buttons with mismatched colors or by asking the player to shoot down targets quickly. It was mainly targeted at old people and children.

Further feedback made us realize that this idea did not suit an AR setup. The camera and the room were only a background, and the game gained little from the technology. We therefore decided to keep it for our VR project, where it fits better, and look for a new idea.

## The final idea

Our final idea is a QR scanner that displays 3D models on a phone screen. It is meant to be used as a tool in different settings:

* **Online furniture store.** The user could see the real dimensions of a desired couch inside their own house, placed on their own floor, before buying it.
* **Museum.** The system could show 3D renders of historical objects, either to present their real size or to show how they used to look.

## Technology choice

We originally planned to build the project in Godot, since two of the group members had not used it before and this was a chance to learn it. However, we could not get Godot to work for AR, so we had to switch to Unity. We decided to move the Godot development to the VR project instead.

The project is now built with:

* **Unity 6** (6000.6.7f1) with the Android module
* **AR Foundation**, over ARCore and ARKit, so the same code can run on Android and iOS
* **Universal Render Pipeline**, with Unity's Mobile AR template as the starting scene
* **glTFast** and **KTX for Unity** to load glTF 2.0 models and their textures
* **ZXing.Net** to decode the QR codes
* **BouncyCastle** for Ed25519 signatures

```
Unity -batchmode -quit -projectPath . -buildTarget Android -executeMethod AndroidBuild.Build
```

## The team

The project is developed by darioml22, Taggerkov and Mario Cuéllar.
