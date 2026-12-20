class_name Guards
extends Node3D
## From the 2D game's guards.gd: everyone who keeps you off private water (patrols, gate guards, a golf
## cart, an airport truck, cameras and floodlights), each with their own hours, route and cone of view.
## Also the things that open windows for sneaking: the Heron Lakes resident's car (the gate swings open
## behind it), the Sunsplash Jungle gate's hours, and the jets that drown everything out at the airport.
## The logic runs in 2D tile units as in the 2D game; this node draws it all in 3D.

signal busted(w: Dictionary)

const TS := Game.TS
const PLANE_CYCLE := 55.0
const HOA_CYCLE := 26.0
const HOA_GATE := Vector2i(61, 86)    # the Heron Lakes gate, in its wall
const PARK_GATE := Vector2i(20, 86)   # the Sunsplash Jungle Park gate, in its fence
const CATCH_SLOW := 2.0               # as in the 2D game: twice as long to break away once someone spots you

var player: Player
var fishing: Fishing
var watchers: Array = []
var exits := {}
var znames := {}
var detect := 0.0
var detect_by = null
var plane_t := 18.0
var hoa_t := 6.0
var hoa_open := false
var hoa_swing := 0.0
var park_swing := 0.0
var cone_mat: StandardMaterial3D
var hoa_car: Node3D
var plane: Node3D
var gates := {}        # "hoa" / "park" -> { leaves: [Node3D, Node3D], shape: CollisionShape3D }
var park_sign: Label3D

func setup() -> void:
	if Drains.on(): return   # nobody guards the storm drains (the 6 AM flush does that)
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(["res://data/watch.json", "res://data/watch2.json"][Town.level]))
	for k in d.exit: exits[int(k)] = Vector2(d.exit[k][0], d.exit[k][1])
	for k in d.zname: znames[int(k)] = d.zname[k]
	cone_mat = StandardMaterial3D.new()
	cone_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; cone_mat.vertex_color_use_as_albedo = true
	cone_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; cone_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	cone_mat.no_depth_test = false; cone_mat.render_priority = 1
	for src in d.watchers:
		var w: Dictionary = src.duplicate(true)
		var start: Array = w.fixed if w.has("fixed") else w.path[0]
		w.pos = Vector2(start[0], start[1])
		w.dir = float(w.get("dir", 0.0))
		w.wp = 1; w.alert = 0.0; w.seen = false
		_make_body(w)
		watchers.append(w)
	if Town.level != 0: return   # Heron Lakes' gate, Sunsplash's gate and the airport's jets are Port Mullet's
	_make_gate("hoa", HOA_GATE, Color("#22282c"), Color("#eadcc2"))
	_make_gate("park", PARK_GATE, Color("#2f8a5c"), Color("#e2b04a"))
	park_sign = Label3D.new(); park_sign.text = "CLOSED"; park_sign.font_size = 40; park_sign.pixel_size = 0.01
	park_sign.modulate = Color("#c93b2a"); park_sign.outline_size = 8; park_sign.outline_modulate = Color("#fbf3e2")
	park_sign.position = Vector3((PARK_GATE.x + 0.5) * TS, 1.3, PARK_GATE.y * TS - 0.05); park_sign.rotation.y = PI; add_child(park_sign)
	hoa_car = _box_car(Color("#f1f1ee")); hoa_car.visible = false; add_child(hoa_car)
	plane = _make_plane(); plane.visible = false; add_child(plane)

# ---------- the rules, as in the 2D game ----------
static func zone_at(p: Vector2) -> int:
	var x := floori(p.x)
	var y := floori(p.y)
	return Town.zone[Town.idx(x, y)] if Town.inb(x, y) else 0

func active(w: Dictionary) -> bool:
	if not w.has("hours"): return true
	var h := Game.hour()
	var a: float = w.hours[0]
	var b: float = w.hours[1]
	return (h >= a and h < b) if a < b else (h >= a or h < b)

func is_night() -> bool: return Game.darkness() > 0.3
## How far a guard can see: further with a floodlight at night, less through the rain.
func radius(w: Dictionary) -> float: return (float(w.rNight) if is_night() and w.has("rNight") else float(w.r)) * (1.0 - 0.3 * Game.wx.rain)

func in_hiding() -> bool:
	var p := player.tile_pos()
	var t := Town.t_at(floori(p.x), floori(p.y))
	return t == Town.T.BUSH or t == Town.T.HIDE

static func blocks(t: int) -> bool: return t == Town.T.BLD or t == Town.T.WALL or t == Town.T.TREE

static func los_clear(a: Vector2, b: Vector2) -> bool:
	var n := ceili(a.distance_to(b) * 2)
	for i in range(1, n):
		var p := a.lerp(b, float(i) / n)
		if blocks(Town.t_at(floori(p.x), floori(p.y))): return false
	return true

## Is this disguise working on w right now? (Not while you're fishing: that gives you away.)
func disguised(w: Dictionary) -> bool:
	if not w.has("disguise") or not Game.S.gear.has(w.disguise) or fishing.state != "idle": return false
	var h := Game.hour()
	return not w.has("dHours") or (h >= w.dHours[0] and h < w.dHours[1])

func can_see(w: Dictionary) -> bool:
	if not active(w): return false
	var pp := player.tile_pos()
	if zone_at(pp) != int(w.zone): return false
	var fishing_now := fishing.state != "idle"
	if in_hiding() and not fishing_now: return false
	if disguised(w): return false
	var d := pp.distance_to(w.pos)
	if d > radius(w): return false
	var a := wrapf((pp - w.pos).angle() - w.dir, -PI, PI)
	if absf(a) > deg_to_rad(w.fov) / 2 and d > 0.9: return false
	return los_clear(w.pos, pp)

func plane_x() -> Variant: return 130.0 - plane_t * 13.5 if plane_t < 5 else null
func plane_loud() -> bool:
	var x = plane_x()
	return x != null and x > 74 and x < 118
func hoa_car_pos() -> Variant:
	var k := hoa_t
	if k > 5: return null
	if k < 2.5: return [Vector2(44 + k / 2.5 * 17.5, 83.5), 0.0]
	return [Vector2(61.5, 83.5 + (k - 2.5) / 2.5 * 9.5), PI / 2]
func hoa_gate_open() -> bool: return hoa_t > 1.8 and hoa_t < 4.7
## Sunsplash Jungle Park keeps its gate open 9 AM to 6 PM (you can always walk out).
static func park_open() -> bool:
	var h := Game.hour()
	return h >= 9 and h < 18

## The watchers' own clock: patrols and camera sweeps stand still while the game is paused or a shop is open.
var clock := 0.0

func update(dt: float) -> void:
	if Drains.on(): return
	clock += dt
	var pp := player.tile_pos()
	if Town.level != 0: plane_t = 30.0; hoa_t = 20.0   # no jets or residents' cars in Ironwater
	var was_plane := plane_t < 5
	plane_t = fmod(plane_t + dt, PLANE_CYCLE)
	if plane_t < 5 and not was_plane and pp.distance_to(Vector2(96, 99)) < 45:
		Sound.play("jet", -2.0 if zone_at(pp) == 7 else -8.0)
	hoa_t = fmod(hoa_t + dt, HOA_CYCLE)
	hoa_open = hoa_gate_open()
	hoa_swing = move_toward(hoa_swing, 1.0 if hoa_open else 0.0, dt * 1.8)
	park_swing = move_toward(park_swing, 1.0 if park_open() else 0.0, dt * 1.2)
	var t := clock
	var seen_by = null
	var pz := zone_at(pp)
	for w in watchers:
		var on := active(w)
		var was: Vector2 = w.pos
		if w.kind == "cam":
			var k := (sin(t * TAU / w.period) + 1) / 2
			w.dir = lerpf(w.sweep[0], w.sweep[1], k)
		elif w.has("path"):
			if not on:
				if w.has("home"): w.pos = Vector2(w.home[0], w.home[1]); w.dir = -PI / 2; w.off = true
			elif w.get("off", false):
				w.off = false; w.pos = Vector2(w.path[0][0], w.path[0][1]); w.wp = 1 % w.path.size()
			elif w.alert < 0.25:
				var tp := Vector2(w.path[w.wp][0], w.path[w.wp][1])
				var to: Vector2 = tp - w.pos
				var s: float = w.speed * (0.8 if is_night() else 1.0) * dt
				if to.length() <= s:
					w.pos = tp; w.wp = (w.wp + 1) % w.path.size()
				else:
					w.pos += to.normalized() * s
					w.dir += wrapf(to.angle() - w.dir, -PI, PI) * minf(1.0, dt * 6)
		w.moving = w.pos.distance_squared_to(was) > 0.000001
		if w.moving: w.phase = w.get("phase", 0.0) + dt * 9.0
		w.seen = not (plane_loud() and pz == 7) and can_see(w)
		if w.seen:
			if w.kind != "cam": w.dir += wrapf((pp - w.pos).angle() - w.dir, -PI, PI) * minf(1.0, dt * 3)
			if seen_by == null or pp.distance_to(w.pos) < pp.distance_to(seen_by.pos): seen_by = w
		w.alert = minf(1.0, w.alert + dt) if w.seen else maxf(0.0, w.alert - dt * 0.5)
	if seen_by != null:
		var d := pp.distance_to(seen_by.pos)
		var was_d := detect
		detect += dt * (0.55 + 0.9 * (1 - d / radius(seen_by))) * (1.7 if fishing.state != "idle" else 1.0) / CATCH_SLOW
		if was_d <= 0.05 and detect > 0.05: Sound.play("alert", -4.0)
		detect_by = seen_by
		if detect >= 1:
			detect = 0
			for w in watchers: w.alert = 0.0
			busted.emit(seen_by)
	else:
		detect = maxf(0.0, detect - dt * 0.4)
	_draw_all(pp)

## The gates: closed ones stop you, except from inside (you can always walk out).
func gate_blocks(which: String) -> bool:
	if Town.level != 0: return false
	var pz := zone_at(player.tile_pos())
	if which == "hoa": return not hoa_open and pz != 6
	return not park_open() and pz != 5

# ---------- drawing ----------
func _mat(c: Color, emit := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = 0.8
	if emit > 0: m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = emit
	return m

func _boxm(parent: Node3D, size: Vector3, c: Color, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = size; mi.mesh = b
	mi.material_override = _mat(c); mi.position = pos; parent.add_child(mi)
	return mi

## A person facing -Z (see figure.gd). Uniforms (shirt and trousers the same colour) get a badge.
func _person(parent: Node3D, shirt: Color, pants: Color, hat := Color("#24365a"), extra := {}) -> Node3D:
	var o := { "shirt": shirt, "pants": pants, "hat": hat, "badge": shirt == pants }
	o.merge(extra, true)
	var p := Figure.person(o); parent.add_child(p)
	return p

func _box_car(c: Color) -> Node3D:
	var car := Node3D.new()
	_boxm(car, Vector3(3.8, 0.75, 1.8), c, Vector3(0, 0.6, 0))
	_boxm(car, Vector3(2.0, 0.6, 1.6), c.darkened(0.05), Vector3(-0.2, 1.25, 0))
	_boxm(car, Vector3(2.04, 0.42, 1.5), Color("#3a5566"), Vector3(-0.2, 1.25, 0))
	for x in [-1.2, 1.2]:
		for z in [-0.9, 0.9]:
			var wh := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.33; cm.bottom_radius = 0.33; cm.height = 0.25; wh.mesh = cm
			wh.material_override = _mat(Color("#222222")); wh.position = Vector3(x, 0.33, z); wh.rotation.x = PI / 2; car.add_child(wh)
	return car

func _make_plane() -> Node3D:
	var p := Node3D.new()
	var white := Color("#f4f6f8")
	_boxm(p, Vector3(14.0, 1.8, 1.8), white, Vector3.ZERO)
	_boxm(p, Vector3(3.2, 0.25, 15.0), white, Vector3(0.5, -0.2, 0))
	_boxm(p, Vector3(1.6, 0.2, 5.4), white, Vector3(6.0, 0.4, 0))
	_boxm(p, Vector3(1.6, 2.6, 0.2), Color("#e2583e"), Vector3(6.2, 1.6, 0))
	_boxm(p, Vector3(11.0, 0.3, 1.84), Color("#2b7ea6"), Vector3(-0.5, 0.2, 0))
	return p

func _make_body(w: Dictionary) -> void:
	var root := Node3D.new(); add_child(root)
	var navy := Color("#24365a")
	var body: Node3D = null
	match w.kind:
		"cam":
			var pole := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.06; cm.bottom_radius = 0.08; cm.height = 3.6; pole.mesh = cm
			pole.material_override = _mat(Color("#555555")); pole.position.y = 1.8; root.add_child(pole)
			body = Node3D.new(); body.position.y = 3.6; root.add_child(body)
			var big: bool = w.has("hours")    # the floodlights and spotlights: a lamp, not a camera
			_boxm(body, Vector3(0.3, 0.28, 0.6) if not big else Vector3(0.7, 0.5, 0.5), Color("#dfe3e6") if not big else Color("#3a3d41"), Vector3(0, 0, -0.2))
			var lens := _boxm(body, Vector3(0.14, 0.14, 0.04) if not big else Vector3(0.6, 0.4, 0.04), Color("#333333"), Vector3(0, 0, -0.5 if not big else -0.46))
			w.lens = lens
			if big:
				var sl := SpotLight3D.new(); sl.spot_range = float(w.r) * TS + 4; sl.spot_angle = float(w.fov) * 0.7; sl.light_energy = 6.0
				sl.light_color = Color("#fff4d6"); sl.shadow_enabled = false; sl.rotation.x = -0.35; body.add_child(sl); w.light = sl
		"booth":
			_boxm(root, Vector3(2.0, 2.4, 2.0), Color("#e9e4d8"), Vector3(0, 1.2, 0.6))
			_boxm(root, Vector3(2.1, 0.15, 2.1), Color("#c9c4b8"), Vector3(0, 2.45, 0.6))
			_boxm(root, Vector3(1.6, 0.9, 0.05), Color("#9fc4d6"), Vector3(0, 1.5, -0.42))
			body = _person(root, navy, navy)
		"desk":
			body = _person(root, navy, navy)
			_boxm(root, Vector3(2.4, 1.1, 0.7), Color("#3d4a52"), Vector3(0, 0.55, -0.6))
		"cart":
			body = Node3D.new(); root.add_child(body)
			_boxm(body, Vector3(1.3, 0.6, 2.3), Color("#f4f4f0"), Vector3(0, 0.6, 0))
			_boxm(body, Vector3(1.3, 0.06, 1.6), Color("#2f8a3e"), Vector3(0, 2.0, 0.1))
			for z in [-0.7, 0.8]: _boxm(body, Vector3(0.06, 1.1, 0.06), Color("#333333"), Vector3(0.6, 1.45, z)); _boxm(body, Vector3(0.06, 1.1, 0.06), Color("#333333"), Vector3(-0.6, 1.45, z))
			var dr := _person(body, Color("#2f8a3e"), Color("#d9c28a"), Color("#2f8a3e")); dr.position = Vector3(0, 0.2, 0.2); dr.scale = Vector3.ONE * 0.9
		"truck":
			body = _box_car(Color("#f1f1ee")); root.add_child(body)
			var bar := _boxm(body, Vector3(0.3, 0.15, 1.4), Color("#f2b134"), Vector3(-0.2, 1.62, 0)); w.bar = bar
		"staff": body = _person(root, Color("#2f8a3e"), Color("#d9c28a"), Color("#d9c28a"))
		"hoa":
			body = _person(root, Color("#f3a6a0"), Color("#f4efe4"), Color("#f4efe4"))
			var dog := _boxm(body, Vector3(0.28, 0.3, 0.6), Color("#f4efe4"), Vector3(0.5, 0.25, -0.7)); dog.name = "dog"
		"dog":
			body = _person(root, Color("#3d4a52"), navy)
			_boxm(body, Vector3(0.3, 0.35, 0.75), Color("#c98a5a"), Vector3(0.5, 0.3, -0.75))
			_boxm(body, Vector3(0.22, 0.22, 0.25), Color("#c98a5a"), Vector3(0.5, 0.55, -1.15))
		_: body = _person(root, navy, navy)
	w.root = root; w.body = body
	var tag := Label3D.new(); tag.font_size = 72; tag.pixel_size = 0.012; tag.outline_size = 14; tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.modulate = Color("#e2583e"); tag.outline_modulate = Color.WHITE; tag.no_depth_test = true
	tag.position.y = 4.6 if w.kind == "cam" else 2.6; tag.visible = false; root.add_child(tag); w.tag = tag
	var cone := MeshInstance3D.new(); cone.mesh = ImmediateMesh.new(); cone.material_override = cone_mat
	cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(cone); w.cone = cone

func _make_gate(which: String, at: Vector2i, iron: Color, post: Color) -> void:
	var g := { "leaves": [] }
	var x0 := at.x * TS
	var z := at.y * TS + TS * 0.5
	for side in [0, 1]:
		var hinge := Node3D.new(); hinge.position = Vector3(x0 + side * TS, 0, z); add_child(hinge)
		var leaf := Node3D.new(); hinge.add_child(leaf)
		var dirx := 1.0 if side == 0 else -1.0
		for i in 6:
			_boxm(leaf, Vector3(0.05, 1.7, 0.05), iron, Vector3(dirx * (0.08 + i * 0.17), 0.85, 0))
		for y in [0.2, 1.4]: _boxm(leaf, Vector3(0.96, 0.06, 0.06), iron, Vector3(dirx * 0.5, y, 0))
		g.leaves.append(hinge)
		_boxm(self, Vector3(0.4, 2.1, 0.4), post, Vector3(x0 + side * TS + (-0.2 if side == 0 else 0.2), 1.05, z))
	var body := StaticBody3D.new(); add_child(body)
	var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(TS, 3.0, 0.4)
	cs.shape = bs; cs.position = Vector3(x0 + TS / 2, 1.5, z); body.add_child(cs)
	g.shape = cs
	gates[which] = g

## A cone on the ground for each watcher on duty near you, cut short by walls, buildings and trees.
func _draw_all(pp: Vector2) -> void:
	var t := clock
	for w in watchers:
		var on := active(w)
		var root: Node3D = w.root
		var near: bool = pp.distance_to(w.pos) < 70
		root.visible = near and (on or w.kind in ["cam", "cart", "booth", "truck"] or w.has("home"))
		root.position = Town3D.w3(w.pos.x, w.pos.y, maxf(Town3D.top_h(floori(w.pos.x), floori(w.pos.y)), 0.0))
		# models face -Z; dir is an angle in the tile plane (x east, y south)
		var face: float = w.dir
		(w.body as Node3D).rotation.y = -face if w.kind == "truck" else atan2(-cos(face), -sin(face))
		if w.has("light"): (w.light as SpotLight3D).visible = on and near
		if w.has("bar"): (w.bar as MeshInstance3D).material_override = _mat(Color("#f2b134") if int(t * 3.3) % 2 else Color("#e2583e"), 1.5)
		if w.has("lens"): (w.lens as MeshInstance3D).material_override = _mat(Color("#e2583e") if w.seen else Color("#333333"), 1.0 if w.seen else 0.0)
		# walk the legs
		var b: Node3D = w.body
		if b.has_meta("legs"):
			var sw: float = sin(w.get("phase", 0.0)) * (0.5 if w.get("moving", false) else 0.0)
			var legs: Array = b.get_meta("legs")
			var knees: Array = b.get_meta("knees"); var arms: Array = b.get_meta("arms")
			for i in 2:
				var q := sw if i == 0 else -sw
				legs[i].rotation.x = q
				knees[i].rotation.x = -maxf(0.0, -q) * 1.1 - 0.04      # the trailing knee bends
				arms[i].rotation.x = -q * 0.7 + 0.05                    # the arms swing against the legs
		var tag: Label3D = w.tag
		tag.visible = on and w.alert > 0.05
		tag.text = "!" if w.alert > 0.6 else "?"
		var im: ImmediateMesh = (w.cone as MeshInstance3D).mesh
		im.clear_surfaces()
		if not on or not near: continue
		var r := radius(w)
		var fov := deg_to_rad(w.fov)
		var hot: float = w.alert
		var col := Color(0.89, 0.35, 0.24, 0.22 + hot * 0.25) if hot > 0.05 else Color(1, 0.89, 0.47, 0.25)
		var edge := Color(col.r, col.g, col.b, 0.0)
		var pts := []
		for i in 19:
			var a: float = w.dir - fov / 2 + fov * i / 18.0
			var rr := r
			var k := 0.5
			while k <= r:
				var p: Vector2 = w.pos + Vector2.from_angle(a) * k
				if blocks(Town.t_at(floori(p.x), floori(p.y))): rr = k; break
				k += 0.5
			pts.append(w.pos + Vector2.from_angle(a) * rr)
		im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		var c0 := _gpos(w.pos)
		for i in 18:
			im.surface_set_color(col); im.surface_add_vertex(c0)
			im.surface_set_color(edge.lerp(col, 0.45)); im.surface_add_vertex(_gpos(pts[i]))
			im.surface_set_color(edge.lerp(col, 0.45)); im.surface_add_vertex(_gpos(pts[i + 1]))
		im.surface_end()
	# the resident's car and the gates
	if Town.level != 0: return
	var c = hoa_car_pos()
	hoa_car.visible = c != null
	if c != null:
		hoa_car.position = Town3D.w3(c[0].x, c[0].y, 0.0)
		hoa_car.rotation.y = -float(c[1])
	_swing("hoa", hoa_swing); _swing("park", park_swing)
	park_sign.visible = park_swing < 0.15
	(gates.hoa.shape as CollisionShape3D).disabled = not gate_blocks("hoa")
	(gates.park.shape as CollisionShape3D).disabled = not gate_blocks("park")
	var x = plane_x()
	plane.visible = x != null
	if x != null: plane.position = Town3D.w3(x, 99.5, 16.0 - plane_t * 1.2)

func _swing(which: String, k: float) -> void:
	var a := k * PI / 2 * 0.92
	gates[which].leaves[0].rotation.y = -a
	gates[which].leaves[1].rotation.y = a

func _gpos(p: Vector2) -> Vector3:
	return Town3D.w3(p.x, p.y, maxf(Town3D.top_h(floori(p.x), floori(p.y)), -0.4) + 0.09)
