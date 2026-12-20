class_name Drain
extends Node3D
## The storm drain under the office park, from the 2D game: a concrete culvert with a channel of storm
## water down the middle (the Storm Drain spot). You get in through the grate in its north wall, and only
## with a flashlight and waders from Lou's, as in the 2D game. Inside it's dark: your flashlight lights it.

const TS := Game.TS
const RECT := Rect2i(44, 57, 13, 18)    # the drain's walls, in tiles (town.gd)
const GRATE := Vector2i(46, 57)          # the grate in the north wall
const ROOF := 3.0                        # the culvert's ceiling, in metres
const OPEN_H := 2.3                      # how tall the grate opening is

var town: Town3D
var gate_body: StaticBody3D
var bars: Node3D
var open := false

func build(town_3d: Town3D) -> void:
	town = town_3d
	if Town.level != 0: return   # the storm drain is in Port Mullet
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var conc := Color("#9a978d")
	var x0 := float(RECT.position.x)
	var y0 := float(RECT.position.y)
	var x1 := float(RECT.end.x)
	var y1 := float(RECT.end.y)
	# the walls carry on up from the low wall (1.3 m) to the roof, leaving the grate opening
	var lo := 1.3
	var gx := float(GRATE.x)
	for seg in [[x0, y0, gx, y0 + 1], [gx + 1, y0, x1, y0 + 1], [x0, y1 - 1, x1, y1], [x0, y0, x0 + 1, y1], [x1 - 1, y0, x1, y1]]:
		town._box(st, AABB(Town3D.w3(seg[0], seg[1], lo), Vector3((seg[2] - seg[0]) * TS, ROOF - lo, (seg[3] - seg[1]) * TS)), conc)
	# above the grate: a lintel, and the low wall under the opening is cut away by the town already
	town._box(st, AABB(Town3D.w3(gx, y0, OPEN_H), Vector3(TS, ROOF - OPEN_H, TS)), conc.darkened(0.05))
	# the roof slab, with a lip
	town._box(st, AABB(Town3D.w3(x0 - 0.1, y0 - 0.1, ROOF), Vector3((x1 - x0 + 0.2) * TS, 0.35, (y1 - y0 + 0.2) * TS)), Color("#a8a59b"))
	# and its underside, the culvert's ceiling (boxes have no bottom face)
	var a := Town3D.w3(x0, y0, ROOF - 0.01)
	var b := Town3D.w3(x1, y1, ROOF - 0.01)
	town._quad(st, Vector3(a.x, a.y, b.z), Vector3(b.x, a.y, b.z), Vector3(b.x, a.y, a.z), a, Color("#6f6d66"), Rect2(0, 0, b.x - a.x, b.z - a.z))
	var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.vertex_color_is_srgb = true; m.roughness = 0.95
	town._mesh_node(st, m)
	# the roof stops the camera, so it stays inside with you
	var rb := StaticBody3D.new(); add_child(rb)
	var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3((x1 - x0) * TS, 0.35, (y1 - y0) * TS)
	cs.shape = bs; cs.position = Town3D.w3((x0 + x1) / 2, (y0 + y1) / 2, ROOF + 0.17); rb.add_child(cs)
	# the sign over the grate
	var sign := Label3D.new(); sign.text = "STORM DRAIN\nNO ENTRY"; sign.font_size = 48; sign.pixel_size = 0.008
	sign.modulate = Color("#f2e6c9"); sign.outline_size = 8; sign.outline_modulate = Color("#3a3d41")
	sign.position = Town3D.w3(gx + 0.5, y0 - 0.02, OPEN_H + 0.35); sign.rotation.y = PI
	add_child(sign)
	# the grate: iron bars in the opening, and a gate that stops you until you have the gear
	bars = Node3D.new(); add_child(bars)
	bars.position = Town3D.w3(gx, y0 + 0.05, 0.0)
	var bm := StandardMaterial3D.new(); bm.albedo_color = Color("#3a3d41"); bm.metallic = 0.5; bm.roughness = 0.5
	for i in 9:
		var bar := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.025; cm.bottom_radius = 0.025; cm.height = OPEN_H
		cm.material = bm; bar.mesh = cm; bar.position = Vector3(0.2 + i * 0.2, OPEN_H / 2, 0); bars.add_child(bar)
	for h in [0.3, OPEN_H - 0.15]:
		var rail := MeshInstance3D.new(); var b2 := BoxMesh.new(); b2.size = Vector3(TS, 0.06, 0.06); b2.material = bm
		rail.mesh = b2; rail.position = Vector3(TS / 2, h, 0); bars.add_child(rail)
	gate_body = StaticBody3D.new(); add_child(gate_body)
	var gs := CollisionShape3D.new(); var gb := BoxShape3D.new(); gb.size = Vector3(TS, 4.0, 0.4)
	gs.shape = gb; gs.position = Town3D.w3(gx + 0.5, y0 + 0.1, 1.0); gate_body.add_child(gs)
	_hatch()
	update()

## The way down to the storm drains (the bonus level, drains.gd): a big square steel hatch on the apron,
## painted round in hazard stripes, with the city's stencil on it.
func _hatch() -> void:
	var at := Town3D.w3(Drains.HATCH.x, Drains.HATCH.y, 0.04)
	var steel := StandardMaterial3D.new(); steel.albedo_color = Color("#4d5154"); steel.metallic = 0.7; steel.roughness = 0.45
	var lid := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(1.25, 0.05, 1.25); lid.mesh = bm; lid.material_override = steel
	lid.position = at + Vector3(0, 0.025, 0); add_child(lid)
	# the diamond plate's ridges
	var ridge := StandardMaterial3D.new(); ridge.albedo_color = Color("#6a6f72"); ridge.metallic = 0.8; ridge.roughness = 0.35
	for i in 5:
		for j in 5:
			var r := MeshInstance3D.new(); var rm := BoxMesh.new(); rm.size = Vector3(0.12, 0.015, 0.03); r.mesh = rm; r.material_override = ridge
			r.position = at + Vector3(-0.44 + i * 0.22, 0.055, -0.44 + j * 0.22); r.rotation.y = PI / 4 if (i + j) % 2 == 0 else -PI / 4; add_child(r)
	# hazard stripes round it
	var img := Image.create(16, 2, false, Image.FORMAT_RGB8)
	for x in 16: for y in 2: img.set_pixel(x, y, Color("#f2c230") if (x / 4) % 2 == 0 else Color("#1d1f21"))
	var hz := StandardMaterial3D.new(); hz.albedo_texture = ImageTexture.create_from_image(img); hz.roughness = 0.8
	hz.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	for k in 4:
		var e := MeshInstance3D.new(); var em := BoxMesh.new(); em.size = Vector3(1.65, 0.02, 0.2); e.mesh = em; e.material_override = hz
		var dirv := Vector3.FORWARD.rotated(Vector3.UP, k * PI / 2)
		e.position = at + dirv * 0.72 + Vector3(0, 0.01, 0); e.rotation.y = k * PI / 2; add_child(e)
	var l := Label3D.new(); l.text = "DRAIN ACCESS\nPMSD"; l.font_size = 40; l.pixel_size = 0.0055; l.modulate = Color("#e8dcb0")
	l.position = at + Vector3(0, 0.06, 0); l.rotation.x = -PI / 2; l.rotation.y = PI; l.outline_size = 0; add_child(l)

## Opens the grate (swung back against the wall inside) once you have a flashlight and waders.
func update() -> void:
	if bars == null: return
	var want: bool = Game.S.gear.has("flashlight") and Game.S.gear.has("waders")
	if want == open and bars.get_meta("set", false): return
	bars.set_meta("set", true)
	open = want
	gate_body.process_mode = Node.PROCESS_MODE_DISABLED if open else Node.PROCESS_MODE_INHERIT
	(gate_body.get_child(0) as CollisionShape3D).disabled = open
	bars.rotation.y = -PI / 2 * 0.92 if open else 0.0

## Inside the culvert (tile units).
static func inside(p: Vector2) -> bool:
	if Town.level != 0: return false
	return Rect2(Vector2(RECT.position) + Vector2(1, 1), Vector2(RECT.size) - Vector2(2, 2)).has_point(p)

## Standing at the grate without the gear: why you can't go in.
static func block_reason() -> String:
	var miss := []
	if not Game.S.gear.has("flashlight"): miss.append("a flashlight")
	if not Game.S.gear.has("waders"): miss.append("waders")
	if miss.is_empty(): return ""
	return "The storm drain grate. You need %s to go down there. Lou sells %s." % [" and ".join(miss), "both" if miss.size() > 1 else "it"]

static func near_grate(p: Vector2) -> bool: return Town.level == 0 and p.distance_to(Vector2(GRATE.x + 0.5, GRATE.y - 0.3)) < 1.4
