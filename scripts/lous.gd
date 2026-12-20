class_name Lous
extends Node3D
## Lou's Bait & Tackle, built so you can walk in: a shell with a door you walk through, a wooden floor,
## the counter with Lou behind it, the bait chart, a mounted fish, rod racks, shelves of tackle, the live
## bait tank and the freezer. Walk up to the counter and press F to open the shop (scripts/shop.gd).
## Town3D leaves Lou's tiles out of its own buildings and collision, and this fills them in.

const TS := Game.TS
const RECT := Rect2i(45, 27, 8, 5)      # Lou's tiles (the building in town.gd)
const DOOR_X := 48                       # the door tile, on the south wall
const H := 4.5                           # wall height
const CEIL := 3.6                        # the ceiling inside
const T := 0.25                          # wall thickness
const IN := 0.15                         # walls sit this far in from the tile edge

var town: Town3D
var o: Vector3            # the north-west corner of Lou's tiles, in metres
var sz: Vector3           # the size of Lou's tiles, in metres
var lou: Node3D           # Lou himself
var lou_head: Node3D
var lou_head_y := 0.0
var body: StaticBody3D
var lights: Array[OmniLight3D] = []
var tv: Node3D            # the TV over the counter, from Act II on: Trent Marlowe's REEL DEAL
var tv_label: Label3D
var t := 0.0
var fame: Node3D          # Lou's Wall of Fame: plaques on the east wall, mounted legends on the west wall
var fame_sig := ""
var fame_t := 0.0

func build(town_3d: Town3D) -> void:
	town = town_3d
	if Town.level != 0: return   # Lou's is in Port Mullet
	o = Town3D.w3(RECT.position.x, RECT.position.y)
	sz = Vector3(RECT.size.x * TS, 0, RECT.size.y * TS)
	body = StaticBody3D.new(); add_child(body)
	_shell()
	_inside()
	_lou()
	_lights()
	_tv()
	_fame()

## Inside Lou's (in tile units), for the camera and the prompts.
func inside(p: Vector2) -> bool:
	if Town.level != 0: return false
	return Rect2(Vector2(RECT.position) + Vector2(0.1, 0.1), Vector2(RECT.size) - Vector2(0.2, 0.2)).has_point(p)

## Where you stand to talk to Lou: in front of the counter, in tile units.
func counter_spot() -> Vector2: return Vector2(o.x + sz.x / 2, o.z + 4.5) / TS
func at_counter(p: Vector2) -> bool: return inside(p) and p.distance_to(counter_spot()) < 1.1

# ---------- the building ----------
func _solid(bx: AABB) -> void:
	var cs := CollisionShape3D.new(); var b := BoxShape3D.new(); b.size = bx.size
	cs.shape = b; cs.position = bx.get_center(); body.add_child(cs)

## A wall from a to b (a box), painted inside, with the outside face in the shop's stucco and windows.
## out is which way is outside.
func _wall(st: SurfaceTool, bx: AABB, out: Vector3, inner: Color, outer: Color, seed: float, windows := true) -> void:
	town._box(st, bx, inner, Vector2.ZERO, true)
	_solid(bx)
	# the outside face, a hair proud of the wall, with the house-window pattern
	var p := bx.position
	var s := bx.size
	var e := 0.01
	var k := Vector2(1, seed) if windows else Vector2.ZERO
	if out.z > 0:
		var z := p.z + s.z + e
		town._quad(st, Vector3(p.x, p.y + s.y, z), Vector3(p.x + s.x, p.y + s.y, z), Vector3(p.x + s.x, p.y, z), Vector3(p.x, p.y, z), outer, Rect2(0, s.y, s.x, -s.y), k)
	elif out.z < 0:
		var z := p.z - e
		town._quad(st, Vector3(p.x + s.x, p.y + s.y, z), Vector3(p.x, p.y + s.y, z), Vector3(p.x, p.y, z), Vector3(p.x + s.x, p.y, z), outer, Rect2(0, s.y, s.x, -s.y), k)
	elif out.x > 0:
		var x := p.x + s.x + e
		town._quad(st, Vector3(x, p.y + s.y, p.z + s.z), Vector3(x, p.y + s.y, p.z), Vector3(x, p.y, p.z), Vector3(x, p.y, p.z + s.z), outer, Rect2(0, s.y, s.z, -s.y), k)
	else:
		var x := p.x - e
		town._quad(st, Vector3(x, p.y + s.y, p.z), Vector3(x, p.y + s.y, p.z + s.z), Vector3(x, p.y, p.z + s.z), Vector3(x, p.y, p.z), outer, Rect2(0, s.y, s.z, -s.y), k)

func _shell() -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var outer := Color("#f3e6cc")         # sandy stucco
	var red := Color("#e2583e")           # Lou's red, as on the 2D map
	var inner := Color("#dfe9e4")          # pale sea-green paint inside
	var seed := 23.0
	var x0 := o.x + IN
	var x1 := o.x + sz.x - IN
	var z0 := o.z + IN
	var z1 := o.z + sz.z - IN
	# north, west and east walls
	_wall(st, AABB(Vector3(x0, 0, z0), Vector3(x1 - x0, H, T)), Vector3(0, 0, -1), inner, outer, seed)
	_wall(st, AABB(Vector3(x0, 0, z0 + T), Vector3(T, H, z1 - z0 - T * 2)), Vector3(-1, 0, 0), inner, outer, seed)
	_wall(st, AABB(Vector3(x1 - T, 0, z0 + T), Vector3(T, H, z1 - z0 - T * 2)), Vector3(1, 0, 0), inner, outer, seed)
	# the south wall, in three pieces round the door
	var dc := (DOOR_X + 0.5) * TS
	var dw := 1.7
	var dh := 2.5
	_wall(st, AABB(Vector3(x0, 0, z1 - T), Vector3(dc - dw / 2 - x0, H, T)), Vector3(0, 0, 1), inner, outer, seed)
	_wall(st, AABB(Vector3(dc + dw / 2, 0, z1 - T), Vector3(x1 - dc - dw / 2, H, T)), Vector3(0, 0, 1), inner, outer, seed)
	_wall(st, AABB(Vector3(dc - dw / 2, dh, z1 - T), Vector3(dw, H - dh, T)), Vector3(0, 0, 1), inner, outer, seed, false)
	# the door frame (Lou props the door open all day)
	var trim := Color("#f8f6f0")
	town._box(st, AABB(Vector3(dc - dw / 2 - 0.1, 0, z1 + 0.0), Vector3(0.1, dh + 0.1, 0.06)), trim)
	town._box(st, AABB(Vector3(dc + dw / 2, 0, z1 + 0.0), Vector3(0.1, dh + 0.1, 0.06)), trim)
	town._box(st, AABB(Vector3(dc - dw / 2 - 0.1, dh, z1 + 0.0), Vector3(dw + 0.2, 0.1, 0.06)), trim)
	# the roof slab (it also keeps the camera out of the walls from above), the ceiling and a red parapet
	var roof := AABB(Vector3(x0, CEIL, z0), Vector3(x1 - x0, H - CEIL - 0.3, z1 - z0))
	town._box(st, roof, Color("#a7a39a"), Vector2(1, seed))
	_solid(roof)
	town._quad(st, Vector3(x0 + T, CEIL - 0.01, z1 - T), Vector3(x1 - T, CEIL - 0.01, z1 - T), Vector3(x1 - T, CEIL - 0.01, z0 + T), Vector3(x0 + T, CEIL - 0.01, z0 + T), Color("#f2eee4"))
	# (a little thicker than the walls, so its inner faces don't sit on the walls' and flicker, and the
	# side pieces fit between the front and back ones instead of overlapping them)
	var pt := T + 0.12
	for bx in [AABB(Vector3(x0 - 0.05, H - 0.32, z0 - 0.05), Vector3(x1 - x0 + 0.1, 0.57, pt)), AABB(Vector3(x0 - 0.05, H - 0.32, z1 + 0.05 - pt), Vector3(x1 - x0 + 0.1, 0.57, pt)),
			AABB(Vector3(x0 - 0.05, H - 0.32, z0 - 0.05 + pt), Vector3(pt, 0.57, z1 - z0 + 0.1 - 2.0 * pt)), AABB(Vector3(x1 + 0.05 - pt, H - 0.32, z0 - 0.05 + pt), Vector3(pt, 0.57, z1 - z0 + 0.1 - 2.0 * pt))]:
		town._box(st, bx, red)
	# a red-and-white striped awning over the front
	for i in 16:
		var ax := x0 + (x1 - x0) * i / 16.0
		var aw := (x1 - x0) / 16.0
		var a0 := Vector3(ax, 3.0, z1 + 0.01)
		town._quad(st, a0, a0 + Vector3(aw, 0, 0), a0 + Vector3(aw, -0.6, 1.4), a0 + Vector3(0, -0.6, 1.4), red if i % 2 == 0 else Color("#f8f4ea"))
		town._quad(st, a0 + Vector3(0, -0.6, 1.4), a0 + Vector3(aw, -0.6, 1.4), a0 + Vector3(aw, 0, 0), a0, Color("#d8d0c0"))
	town._mesh_node(st, town.bld_mat)
	# the sign over the awning, and OPEN on the door
	var lb := Label3D.new()
	lb.text = "LOU'S BAIT & TACKLE"; lb.font_size = 64; lb.pixel_size = 0.01; lb.outline_size = 12
	lb.modulate = Color("#c8402a"); lb.outline_modulate = Color(1, 1, 1, 0.9)
	lb.position = Vector3(o.x + sz.x / 2, 3.65, z1 + 0.05); add_child(lb)
	var op := Label3D.new()
	op.text = "OPEN · SINCE 1977"; op.font_size = 28; op.pixel_size = 0.01; op.outline_size = 6
	op.modulate = Color("#f6c86d"); op.outline_modulate = Color(0, 0, 0, 0.7)
	op.position = Vector3(dc, 2.8, z1 + 0.08); add_child(op)

# ---------- inside ----------
func _inside() -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var x0 := o.x + IN + T
	var x1 := o.x + sz.x - IN - T
	var z0 := o.z + IN + T
	var z1 := o.z + sz.z - IN - T
	var cx := o.x + sz.x / 2
	# the counter: dark wood, a pale top, across the back third of the shop, with a gap at the east end
	var wood := Color("#7a4a2a")
	var top := Color("#d6c29a")
	var cz := o.z + 3.1
	var counter := AABB(Vector3(x0 + 3.0, 0, cz), Vector3(x1 - x0 - 5.6, 1.0, 0.8))
	town._box(st, counter, wood); _solid(counter)
	town._box(st, AABB(counter.position + Vector3(-0.05, 1.0, -0.05), Vector3(counter.size.x + 0.1, 0.06, 0.9)), top)
	# the register, a jar of lures and a little bell on the counter
	town._box(st, AABB(Vector3(cx - 2.6, 1.06, cz + 0.15), Vector3(0.5, 0.3, 0.45)), Color("#3a3d41"))
	town._box(st, AABB(Vector3(cx - 2.55, 1.36, cz + 0.2), Vector3(0.4, 0.14, 0.2)), Color("#55595e"))
	town._box(st, AABB(Vector3(cx + 0.6, 1.06, cz + 0.3), Vector3(0.22, 0.28, 0.22)), Color("#bfe0f2"))
	town._box(st, AABB(Vector3(cx - 0.1, 1.06, cz + 0.4), Vector3(0.14, 0.08, 0.14)), Color("#d4b04a"))
	# shelves behind the counter, full of boxes
	var cols := ["#e2583e", "#2b7ea6", "#f6c86d", "#2a9d8f", "#f4efe4", "#8e6bbf", "#e9a03b", "#5aa05a"]
	for sx in [x0 + 1.0, x1 - 4.2]:
		var sh := AABB(Vector3(sx, 0, z0), Vector3(3.2, 2.6, 0.5))
		_solid(sh)
		for k in 4:
			var y := 0.35 + k * 0.62
			town._box(st, AABB(Vector3(sx, y - 0.05, z0), Vector3(3.2, 0.05, 0.5)), wood.lightened(0.15))
			var xx: float = sx + 0.08
			var n := 0
			while xx < sx + 3.0:
				var w := 0.18 + Town.hash2(int(xx * 10), k * 7 + int(sx)) * 0.3
				var hh := 0.2 + Town.hash2(int(xx * 13), k * 3) * 0.3
				town._box(st, AABB(Vector3(xx, y, z0 + 0.06), Vector3(minf(w, sx + 3.12 - xx), hh, 0.36)), Color(cols[(n + k * 3 + int(sx)) % cols.size()]))
				xx += w + 0.05; n += 1
		town._box(st, AABB(Vector3(sx - 0.05, 0, z0), Vector3(0.05, 2.6, 0.5)), wood)
		town._box(st, AABB(Vector3(sx + 3.2, 0, z0), Vector3(0.05, 2.6, 0.5)), wood)
	# a wall unit of tackle against the south wall, east of the door, out of the way of the bait tank
	var wu := AABB(Vector3(x1 - 4.7, 0, z1 - 0.75), Vector3(3.4, 1.5, 0.75))
	town._box(st, wu, Color("#cfd4d6")); _solid(wu)
	for k in 3:
		for j in 6:
			var c := Color(cols[(j + k * 2 + 1) % cols.size()])
			town._box(st, AABB(Vector3(wu.position.x + 0.1 + j * 0.55, 0.25 + k * 0.42, wu.position.z - 0.12), Vector3(0.42, 0.3, 0.12)), c)
	# an aisle of tackle on the west side: low shelves, colourful packs on both sides
	for ax in [x0 + 1.2]:
		var a := AABB(Vector3(ax, 0, z1 - 4.4), Vector3(1.4, 1.5, 3.4))
		town._box(st, a, Color("#cfd4d6")); _solid(a)
		for side in [-1, 1]:
			for k in 3:
				for j in 6:
					var px: float = ax - 0.12 if side < 0 else ax + 1.4
					var c := Color(cols[(j + k * 2 + (1 if side > 0 else 0)) % cols.size()])
					town._box(st, AABB(Vector3(px, 0.25 + k * 0.42, z1 - 4.3 + j * 0.55), Vector3(0.12, 0.3, 0.42)), c)
	# rods in a rack along the west wall, tips up
	for i in 7:
		var rz := z0 + 3.2 + i * 0.4
		town._box(st, AABB(Vector3(x0 + 0.08, 0.1, rz), Vector3(0.05, 2.9 - (i % 3) * 0.2, 0.05)), Color(["#c9a227", "#2b2b2b", "#d8d2c4", "#2b7ea6"][i % 4]))
	town._box(st, AABB(Vector3(x0, 1.2, z0 + 3.0), Vector3(0.2, 0.08, 3.0)), wood)
	town._box(st, AABB(Vector3(x0, 0, z0 + 3.0), Vector3(0.25, 0.12, 3.0)), wood)
	# the live bait tank on the east side: a steel stand with a glass tank of water on it
	var tank := AABB(Vector3(x1 - 1.0, 0, z0 + 3.4), Vector3(0.95, 0.9, 1.8))
	town._box(st, tank, Color("#8a9094")); _solid(AABB(tank.position, tank.size + Vector3(0, 0.6, 0)))
	# the bait freezer by the door
	var fr := AABB(Vector3(x1 - 1.1, 0, z1 - 1.4), Vector3(1.05, 0.95, 1.2))
	town._box(st, fr, Color("#f4f4f0")); _solid(fr)
	town._box(st, AABB(fr.position + Vector3(0, 0.95, 0), Vector3(1.05, 0.05, 1.2)), Color("#d8dadb"))
	# a doormat
	town._box(st, AABB(Vector3((DOOR_X + 0.5) * TS - 0.8, 0.0, z1 - 1.0), Vector3(1.6, 0.075, 0.9)), Color("#5a4a3a"))
	var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.vertex_color_is_srgb = true; m.roughness = 0.75
	town._mesh_node(st, m)
	# the wooden floor, with the ground shader's planks (only just above the ground, so shoes don't sink into it)
	var fs := SurfaceTool.new(); fs.begin(Mesh.PRIMITIVE_TRIANGLES)
	town._quad(fs, Vector3(x0, 0.02, z0), Vector3(x1, 0.02, z0), Vector3(x1, 0.02, z1), Vector3(x0, 0.02, z1), Color("#b07e52"), Rect2(0, 0, 1, 1), Vector2(11, 0))
	town._quad(fs, Vector3((DOOR_X + 0.5) * TS - 0.85, 0.02, z1), Vector3((DOOR_X + 0.5) * TS + 0.85, 0.02, z1), Vector3((DOOR_X + 0.5) * TS + 0.85, 0.02, z1 + T), Vector3((DOOR_X + 0.5) * TS - 0.85, 0.02, z1 + T), Color("#b07e52"), Rect2(0, 0, 1, 1), Vector2(11, 0))
	var gm := ShaderMaterial.new(); gm.shader = load("res://scripts/ground.gdshader")
	town._mesh_node(fs, gm)
	# the glass and water of the bait tank
	var water := MeshInstance3D.new(); var wb := BoxMesh.new(); wb.size = Vector3(0.9, 0.5, 1.75); water.mesh = wb
	var wm := StandardMaterial3D.new(); wm.albedo_color = Color(0.35, 0.7, 0.85, 0.55); wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.emission_enabled = true; wm.emission = Color("#3a9fc9"); wm.emission_energy_multiplier = 0.6; wm.roughness = 0.05
	water.material_override = wm; water.position = tank.position + Vector3(0.475, 0.9 + 0.25, 0.9); add_child(water)
	var tl := Label3D.new(); tl.text = "LIVE SHRIMP"; tl.font_size = 26; tl.pixel_size = 0.01; tl.outline_size = 6
	tl.position = tank.position + Vector3(-0.02, 0.55, 0.9); tl.rotation.y = -PI / 2; add_child(tl)
	var fl := Label3D.new(); fl.text = "BAIT · ICE"; fl.font_size = 24; fl.pixel_size = 0.01; fl.modulate = Color("#2b7ea6"); fl.outline_size = 0
	fl.position = fr.position + Vector3(-0.02, 0.6, 0.6); fl.rotation.y = -PI / 2; add_child(fl)
	# Lou's bait chart on the back wall, and the big one that didn't get away over it
	var chart := Label3D.new()
	chart.text = "LOU'S BAIT CHART\nWorms · a bit of everything\nBread · mullet, tilapia, koi\nHot dogs · catfish\nLures · bass\nLive shrimp · snook, tarpon, redfish"
	chart.font_size = 26; chart.pixel_size = 0.0062; chart.modulate = Color("#1d3b4f"); chart.outline_size = 0
	chart.position = Vector3(cx + 1.9, 1.75, z0 + 0.02); add_child(chart)
	var board := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(2.5, 1.2, 0.03); board.mesh = bm
	var bmat := StandardMaterial3D.new(); bmat.albedo_color = Color("#f4efe4"); board.material_override = bmat
	board.position = Vector3(cx + 1.9, 1.75, z0 + 0.0); add_child(board)
	var plaque := MeshInstance3D.new(); var pm := BoxMesh.new(); pm.size = Vector3(2.2, 0.7, 0.05); plaque.mesh = pm
	var pmat := StandardMaterial3D.new(); pmat.albedo_color = Color("#5a3a22"); plaque.material_override = pmat
	plaque.position = Vector3(cx, 3.0, z0 + 0.02); add_child(plaque)
	var fish := FishModels.make("Tarpon", 1.9)
	fish.position = Vector3(cx, 3.0, z0 + 0.25); fish.rotation = Vector3(0, 0, 0.12); add_child(fish)
	var cap := Label3D.new(); cap.text = "LOU · 1983 · 112 LB"; cap.font_size = 18; cap.pixel_size = 0.008; cap.modulate = Color("#f6c86d"); cap.outline_size = 0
	cap.position = Vector3(cx, 2.68, z0 + 0.06); add_child(cap)

## Lou: older, a white beard and a green apron, leaning on the counter.
func _lou() -> void:
	lou = Node3D.new(); add_child(lou)
	lou.position = Vector3(o.x + sz.x / 2 - 1.0, 0.02, o.z + 2.75)
	# an older, stouter man: white hair and a full white beard, a khaki shirt under the green apron, the blue cap
	var body := Figure.person({ "shirt": Color("#d8c9a6"), "pants": Color("#4a4f57"), "shoes": Color("#5a4632"), "hat": Color("#2b7ea6"),
		"hair": Color("#e9e6de"), "brow": Color("#cfcbc2"), "beard": Color("#f2f0ea"), "apron": Color("#3f7d3a"), "girth": 1.5, "skin": Color("#d9a07a") })
	body.rotation.y = PI; lou.add_child(body)      # the figure faces -Z; Lou faces the door
	lou_head = body.get_meta("head")
	lou_head_y = lou_head.position.y
	# his hands rest on the counter
	var arms: Array = body.get_meta("arms"); var elbows: Array = body.get_meta("elbows")
	# (worked out so the palms land flat on the counter top, a hand's width in from its back edge)
	var top_y := 1.06 + 0.03
	var reach_z := o.z + 3.1 + 0.22
	for i in 2:
		arms[i].rotation = Vector3(0, 0, 0.12 * (-1 if i == 0 else 1))
		var sh: Vector3 = (arms[i] as Node3D).global_position
		var f := reach_z - sh.z        # forward (Lou faces +Z), and up, from the shoulder
		var u := top_y - sh.y
		var a := Figure.UPPER; var b := Figure.FORE + 0.06
		var d := clampf(sqrt(f * f + u * u), absf(a - b) + 0.01, a + b - 0.005)
		var phi := atan2(f, -u)
		var alpha := acos(clampf((a * a + d * d - b * b) / (2.0 * a * d), -1.0, 1.0))
		var bend := PI - acos(clampf((a * a + b * b - d * d) / (2.0 * a * b), -1.0, 1.0))
		arms[i].rotation.x = phi - alpha; elbows[i].rotation.x = bend
	var tag := Label3D.new(); tag.text = "Lou"; tag.font_size = 40; tag.pixel_size = 0.008; tag.outline_size = 8
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED; tag.position = Vector3(0, 2.2, 0); lou.add_child(tag)

func _lights() -> void:
	for lx in [0.3, 0.7]:
		var l := OmniLight3D.new()
		l.position = Vector3(o.x + sz.x * lx, CEIL - 0.4, o.z + sz.z * 0.5)
		l.omni_range = 9.0; l.omni_attenuation = 1.0; l.light_energy = 1.6; l.light_color = Color("#fff1d8")
		l.shadow_enabled = false
		add_child(l); lights.append(l)
		var panel := MeshInstance3D.new(); var pm := BoxMesh.new(); pm.size = Vector3(1.4, 0.05, 0.4); panel.mesh = pm
		var mat := StandardMaterial3D.new(); mat.albedo_color = Color("#fff8ea"); mat.emission_enabled = true; mat.emission = Color("#fff1d8"); mat.emission_energy_multiplier = 2.0
		panel.material_override = mat; panel.position = Vector3(l.position.x, CEIL - 0.04, l.position.z); add_child(panel)

## The TV Lou bolts up over the counter in Act II, with REEL DEAL on it.
func _tv() -> void:
	tv = Node3D.new(); add_child(tv)
	tv.position = Vector3(o.x + sz.x / 2 + 1.6, 2.75, o.z + 3.4)
	var mk := func(size: Vector3, col: Color, pos: Vector3, glow := false) -> void:
		var mi := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = size; mi.mesh = b
		var m := StandardMaterial3D.new(); m.albedo_color = col; m.roughness = 0.5
		if glow: m.emission_enabled = true; m.emission = col; m.emission_energy_multiplier = 1.4
		mi.material_override = m; mi.position = pos; tv.add_child(mi)
	mk.call(Vector3(1.1, 0.68, 0.14), Color("#202326"), Vector3.ZERO)
	mk.call(Vector3(0.98, 0.56, 0.01), Color("#2e6fa3"), Vector3(0, 0, 0.075), true)
	mk.call(Vector3(0.05, 0.75, 0.05), Color("#55595e"), Vector3(0, 0.7, -0.02))
	tv_label = Label3D.new(); tv_label.font_size = 40; tv_label.pixel_size = 0.004; tv_label.outline_size = 8
	tv_label.modulate = Color("#ffe36e"); tv_label.outline_modulate = Color("#1d3b4f")
	tv_label.position = Vector3(0, 0, 0.09); tv.add_child(tv_label)
	tv.visible = false

## Lou's Wall of Fame. On the east wall, the 2D game's plaques: dark until you earn one, then brass
## with its name and the day. On the west wall past the rod rack, a board for every Port Mullet
## legend, with the fish mounted on it once you've landed it. Rebuilt when something changes.
func _fame() -> void:
	var legends: Array = Story.all_fish().filter(func(f): return f.get("legend", false))
	var sig := str(Game.S.ach.keys()) + "|" + str(legends.map(func(f): return Game.S.journal.has(f.n)))
	if sig == fame_sig: return
	fame_sig = sig
	if fame: fame.queue_free()
	fame = Node3D.new(); add_child(fame)
	var x0 := o.x + IN + T
	var x1 := o.x + sz.x - IN - T
	var z0 := o.z + IN + T
	var z1 := o.z + sz.z - IN - T
	var box := func(size: Vector3, col: Color, pos: Vector3, glow := 0.0) -> void:
		var mi := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = size; mi.mesh = b
		var m := StandardMaterial3D.new(); m.albedo_color = col; m.roughness = 0.45 if glow > 0 else 0.8
		if glow > 0: m.metallic = 0.6; m.emission_enabled = true; m.emission = col; m.emission_energy_multiplier = glow
		mi.material_override = m; mi.position = pos; fame.add_child(mi)
	var text := func(s: String, size: int, col: Color, pos: Vector3, rot: float, px := 0.0045, wide := 0.7) -> void:
		var l := Label3D.new(); l.text = s; l.font_size = size; l.pixel_size = px; l.modulate = col; l.outline_size = 0
		l.position = pos; l.rotation.y = rot; l.width = wide / px; l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; fame.add_child(l)
	# the plaques: two rows along the east wall, facing into the shop
	var wx := x1 - 0.02
	var za := z0 + 0.5
	var zb := z1 - 0.5
	var per := ceili(Story.ACH.size() / 2.0)   # two rows
	var cw := (zb - za) / per
	text.call("LOU'S WALL OF FAME", 44, Color("#7a4a2a"), Vector3(wx - 0.03, 3.38, (za + zb) / 2), -PI / 2, 0.006, 6.0)
	for i in Story.ACH.size():
		var a: Array = Story.ACH[i]
		var got: bool = Game.S.ach.has(a[0])
		var zc := za + cw * (i % per + 0.5)
		var yc := 2.85 - (i / per) * 0.78
		box.call(Vector3(0.04, 0.62, cw - 0.12), Color("#5a3a22"), Vector3(wx - 0.02, yc, zc))
		box.call(Vector3(0.02, 0.46, cw - 0.26), Color("#d4a84a") if got else Color("#3b3f44"), Vector3(wx - 0.05, yc, zc), 0.25 if got else 0.0)
		text.call(a[1].to_upper(), 22, Color("#3a2410") if got else Color("#8b9096"), Vector3(wx - 0.065, yc + 0.08, zc), -PI / 2, 0.0045, cw - 0.3)
		text.call(("DAY %d" % int(Game.S.ach[a[0]])) if got else "· · ·", 18, Color("#5a3a22") if got else Color("#6b7075"), Vector3(wx - 0.065, yc - 0.13, zc), -PI / 2)
	# the legends: a board for each, four across, past the rod rack on the west wall
	var lx := x0 + 0.02
	var lza := z0 + 6.25
	var lzb := z1 - 0.3
	var cols := 5
	var lw := (lzb - lza) / cols
	var rows := ceili(legends.size() / float(cols))
	var lh := 1.6 / rows     # above the tackle aisle, which stands 1.5 m tall
	text.call("THE ONES THAT DIDN'T GET AWAY", 30, Color("#7a4a2a"), Vector3(lx + 0.03, 3.42, (lza + lzb) / 2), PI / 2, 0.005, 3.0)
	for i in legends.size():
		var f: Dictionary = legends[i]
		var got: bool = Game.S.journal.has(f.n)
		var zc := lza + lw * (i % cols + 0.5)
		var yc := 3.25 - lh * (i / cols + 0.5)
		box.call(Vector3(0.04, lh - 0.1, lw - 0.08), Color("#6b4426") if got else Color("#4a3420"), Vector3(lx + 0.02, yc, zc))
		if got:
			var fish := FishModels.make(f.n, lw - 0.1)
			fish.position = Vector3(lx + 0.13, yc + 0.04, zc); fish.rotation.y = -PI / 2
			fame.add_child(fish)
			text.call("%s · %s LB" % [String(f.n).to_upper(), Hud._lb(float(Game.S.journal[f.n].w))], 16, Color("#f6c86d"), Vector3(lx + 0.05, yc - lh / 2 + 0.07, zc), PI / 2, 0.0028, lw - 0.06)
		else:
			text.call("?", 40, Color("#8b7a66"), Vector3(lx + 0.05, yc, zc), PI / 2, 0.006)

## Lou watches you when you come in, and bobs a little.
func update(dt: float, you: Vector3) -> void:
	if lou == null: return
	t += dt
	fame_t -= dt
	if fame_t <= 0.0: fame_t = 1.0; _fame()
	var d := you - lou.global_position
	var want := atan2(d.x, d.z) if Vector2(d.x, d.z).length() < 9.0 else 0.0
	lou.rotation.y = lerp_angle(lou.rotation.y, clampf(wrapf(want, -PI, PI), -1.2, 1.2), minf(1.0, dt * 3.0))
	lou_head.position.y = lou_head_y + sin(t * 1.6) * 0.004
	lou_head.rotation.x = sin(t * 0.7) * 0.03
	var A: Dictionary = Game.S.act2
	tv.visible = int(A.ch) >= 1 or A.finished
	if tv.visible:
		tv_label.text = "REEL DEAL\nCANCELLED" if A.finished else ["REEL DEAL", "with TRENT\nMARLOWE", "FINTASTIC!\n40 AISLES"][int(t / 3.0) % 3]
