class_name FishModels
## The Blender fish and junk models (made by the 2D repo's tools/blender scripts, slimmed down by
## tools/slim_glb.py and gltfpack). Each one comes wrapped so it faces +X, centred, at a given length.

static var _scenes := {}

static func path_for(n: String) -> String:
	return "res://models/%s.glb" % Game.fish_models.get(n, "fish/other")

## A new model of the fish (or junk) named n, length metres long, facing +X with its middle at the origin.
static func make(n: String, length: float) -> Node3D:
	var p := path_for(n)
	if not ResourceLoader.exists(p): p = "res://models/fish/bass.glb"
	if not _scenes.has(p): _scenes[p] = load(p)
	var inner: Node3D = (_scenes[p] as PackedScene).instantiate()
	var box := _aabb(inner, Transform3D())
	var wrap := Node3D.new()
	wrap.add_child(inner)
	var junk: bool = String(Game.fish_models.get(n, "")).begins_with("junk/")
	var long := maxf(box.size.x, maxf(box.size.y, box.size.z)) if junk else box.size.x
	var s := length / maxf(0.001, long)
	# the fish are modelled head toward -X, so turn them round to face +X
	inner.transform = Transform3D(Basis(Vector3.UP, 0.0 if junk else PI).scaled(Vector3(s, s, s)), Vector3.ZERO)
	inner.position = -(inner.transform.basis * box.get_center())
	return wrap

static func _aabb(n: Node, xf: Transform3D) -> AABB:
	var box := AABB()
	var first := true
	var t := xf
	if n is Node3D: t = xf * (n as Node3D).transform
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		var b := t * (n as MeshInstance3D).mesh.get_aabb()
		box = b; first = false
	for c in n.get_children():
		var cb := _aabb(c, t)
		if cb.size == Vector3.ZERO: continue
		if first: box = cb; first = false
		else: box = box.merge(cb)
	return box

## How long a fish of weight w lb is, in inches: the 2D game's formula (fish_art.gd), with an
## ordinary fish shape.
static func length_in(w: float, aspect := 2.5) -> float:
	return 12.0 * pow(maxf(w, 0.01) * aspect / 2.5, 1.0 / 3.0)

## Length in metres to show a fish at in the water: about twice real size, like the 2D game's
## shadows, so a bluegill still reads from the bank.
static func show_len(f: Dictionary, w: float) -> float:
	if f.get("junk", false): return 0.6
	return clampf(length_in(w) * 0.0254 * 2.0, 0.45, 4.5)
