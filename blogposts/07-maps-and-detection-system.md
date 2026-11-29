# Week blog post nr 5

##Author: Dario Montes

This post covers the different scenarios, as well as the systems needed to make them work. Building every road, junction and marking by hand in the Godot editor was slow and easy to get wrong, so we wrote an editor plugin, called Map Kit, to simplify and speed up map creation.

## Tech stack

* Godot 4 with GDScript
* `@tool` scripts, so the plugin code runs inside the editor
* `EditorPlugin`, `EditorDock` and a custom gizmo for the editor integration
* Headless tests for the plugin logic

## Three layers

The plugin architecture is divided into 3 sections:

* **MapKitPlugin:** The only part that communicates directly with Godot. It connects the rest of the components, applies changes with undo/redo and listens for changes in the open map.
* **Interface:** `MapKitDock` (the side panel with maps, problems and the palette), `MapKitPlacer` (used to place assets with the mouse), `MapKitOverlay` (drawn over the 3D view) and `AssetLibraryDock` are just interfaces. They hold no map logic.
* **MapKitTools:** Together with its modules (such as `MapFiles`, `MapPalette` or `RoadNetwork`) it is the core component. These create the tools used to set up maps without doing it manually: creating streets, different terrains, signs, crosswalks or traffic spawn points.

Since the core never calls the editor, we can test almost all of it headless, without opening Godot.

## Tools return edits

Tools don't alter the map directly. They return an `Edit` object with three arrays: nodes to remove, nodes to add, and properties to change. The plugin turns it into a single undo action, so one click is always one Ctrl+Z.

```gdscript
class Edit:
	var adds: Array[Add] = []
	var removes: Array[Node] = []
	var sets: Array[Set] = []

	func apply(scene_owner: Node) -> void:
		for node in removes:
			node.get_parent().remove_child(node)
			node.free()
		for added in adds:
			added.parent.add_child(added.node, true)
			MapKitTools.own(added.node, scene_owner)
		for change in sets:
			change.object.set(change.property, change.value)
```

The order matters: removes, then adds, then sets. Every added node, and its children, gets the map as its owner. Without that, Godot would not save them with the scene. Dragging a slider reuses the same mechanism but merges its steps, so a whole drag is one undo step. In the tests we call `apply()` directly, with no editor and no undo.

## The palette

`MapPalette` is a list of `Piece` objects. Each one has a label, a section, the map group it gets added to, an icon, a tooltip and a function that builds the node:

```gdscript
var road := MapKitTools.Piece.new("Road", "Roads", "Roads",
	func() -> Node3D: return road(false), _icon("road"),
	"A two-way road along a curve; shape it, then generate its lanes.")
```

These pieces are roads, junctions, lanes, 8 kinds of road markings (solid, dashed, double solid, stop line, give way line, zebra, no-parking line and kerb), traffic lights, traffic sources, checkpoints, signs, terrain shapes, spawns and zones. Roads and junctions are flagged as pieces that join other roads.

## Placing pieces

When a piece is picked, `MapKitPlacer` creates a ghost that follows the mouse. The ghost is added to the map as an internal node, so it never ends up saved in the scene. A ray from the mouse is cast against the terrain, or against the ground plane if there is no terrain. Models also use a physics ray, resolved on the next physics frame, so they can stand on a pavement, a road tile or another model.

All pieces snap to a grid of 0.5 m, with the height left untouched:

```gdscript
static func snapped(position: Vector3, step := 0.5) -> Vector3:
	if step <= 0.0:
		return position
	return Vector3(snappedf(position.x, step), position.y, snappedf(position.z, step))
```

A road or junction placed within 3 m of an open road end snaps onto it instead, adopting its position, direction and width. Left click places the piece, Shift+click keeps placing, R turns it 90° and Space arms the last piece again.

## RoadNetwork

`RoadNetwork` contains a set of actions that can be performed on the roads:

* **Extending a road.** It adds 20 m in a straight line from an open end, copying the lanes, speed limit and kerbs.
* **Regeneration.** It deletes the lanes and markings it generated before and builds them again from the road's curve. It only touches its own nodes, so anything placed by hand is kept.
* **Linking lanes.** For each lane it takes the end point and the heading. Then it looks for another lane that starts within 1 m and points roughly the same way (dot product above 0.5, about 60°) and stores it as the `next` lane. This builds the lane graph that the traffic follows.

## Checking the map

`MapProblems` checks the open map 0.5 s after the last edit. It reports things like roads without lanes, lanes that touch but are not linked, a map without a spawn or a car whose destination cannot be reached. Most problems come with a fix, such as Generate or Connect, and there is also a "fix all" button. `MapKitOverlay` shows the result in the 3D view: an arrow every 10 m along each lane, a green dot where a lane continues, a red one where it leads nowhere, and a yellow cross on every open road end.
