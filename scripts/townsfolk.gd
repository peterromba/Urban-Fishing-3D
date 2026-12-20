class_name Townsfolk
extends Node3D
## The people of Port Mullet. Walkers are the 2D game's town_life.gd: people out on the sidewalks and
## park paths, keeping to the right, pausing now and then, some with a dog, umbrellas up when it rains,
## fewer after dark and hardly anyone late at night. They stop rather than walk into you. On top of that,
## a few locals fish the public water (the pond, the canals, the river and the bay) from the bank by day.
## Everyone is built by figure.gd, in their own clothes, hair and build.

const COUNT := 44
const ANGLERS := 11
const FISHED := [1, 2, 9, 13, 14, 20, 21, 22, 26]   # the public water: Maple Park Pond, the canals, the river, the bay; in Ironwater the reservoir, the tailwater, the river and Founders Park
const NEAR := 46.0                      # tiles: people farther off than this aren't drawn
const SHIRTS := ["#e2583e", "#2b7ea6", "#f2b134", "#5bb5a9", "#f4efe4", "#7a3b3b", "#9fd3c7", "#c9b6e4", "#3d4a52", "#f3a6a0", "#6d9a4a", "#e98a7b"]
const PANTS := ["#4a5a6a", "#c9b48a", "#3d5a73", "#6b5a48", "#22313a"]
const SKINS := ["#f0c8a4", "#d9a27c", "#c68b5f", "#a06a45", "#7a4e30", "#5a3a26"]
const HAIRS := ["#2a1e16", "#5d4331", "#8a5a35", "#c9a05a", "#b8452e", "#9a9a98", "#e9e6de"]
const UMBRELLAS := ["#e2583e", "#2b7ea6", "#f2b134", "#22313a", "#5bb5a9", "#c9b6e4"]
const TS := Game.TS

var player: Player
var walkers: Array = []
var anglers: Array = []
var t := 0.0

class Walker extends Node3D:
	var p := Vector2.ZERO        # where they are, in tiles
	var cell := Vector2i.ZERO
	var next := Vector2i.ZERO
	var d := Vector2i(1, 0)
	var face := 0.0
	var speed := 1.3
	var phase := 0.0
	var moving := true
	var pause := 0.0
	var wait := 0.0
	var owl := 0.0               # how likely they're still out late at night
	var out := true
	var body: Node3D
	var dog: Node3D
	var dog_legs: Array = []
	var dog_tail: Node3D
	var umbrella: Node3D

static func _walkable(c: Vector2i) -> bool:
	var tt := Town.t_at(c.x, c.y)
	return tt == Town.T.WALK or tt == Town.T.PATH

static func _side(d: Vector2i) -> Vector2:
	return Vector2(-d.y, d.x) * 0.2      # keep to the right, so people walking opposite ways pass each other

static func _exits(c: Vector2i, from: Vector2i) -> Array:
	var o := []
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if d == -from and from != Vector2i.ZERO: continue
		if _walkable(c + d): o.append(d)
	return o

## Someone's look: clothes, skin, hair and build, picked by rng.
static func look(rng: RandomNumberGenerator) -> Dictionary:
	var o := { "shirt": Color(SHIRTS[rng.randi() % SHIRTS.size()]), "pants": Color(PANTS[rng.randi() % PANTS.size()]),
		"skin": Color(SKINS[rng.randi() % SKINS.size()]), "hair": Color(HAIRS[rng.randi() % HAIRS.size()]),
		"girth": [1.0, 1.0, 1.0, 1.08, 1.18, 1.32][rng.randi() % 6], "shoes": Color(["#2b2b2b", "#f2f2f2", "#5a4632", "#3d5a73"][rng.randi() % 4]) }
	if rng.randf() < 0.3: o.hat = Color(SHIRTS[rng.randi() % SHIRTS.size()])
	if rng.randf() < 0.4: o.long_hair = true
	if rng.randf() < 0.45: o.shorts = true
	return o

func setup() -> void:
	if Drains.on(): return   # nobody else is down in the storm drains
	var rng := RandomNumberGenerator.new(); rng.seed = 20261205
	for i in COUNT:
		var w := Walker.new()
		w.body = Figure.person(look(rng)); w.add_child(w.body)
		w.body.scale = Vector3.ONE * rng.randf_range(0.93, 1.05)
		w.speed = rng.randf_range(1.0, 1.5)
		w.owl = rng.randf()
		if rng.randf() < 0.15: _add_dog(w, Color(["#c9a574", "#3a2a1e", "#f4efe4", "#8a5a35"][rng.randi() % 4]))
		_add_umbrella(w, Color(UMBRELLAS[rng.randi() % UMBRELLAS.size()]))
		add_child(w); walkers.append(w)
		_place(w, false)
	_place_anglers(rng)
	# the regulars who give you tips, out every day: Walt in Ironwater, the old-timer and Rosa in Port Mullet
	for r in Places.regulars():
		var a := _make_angler(rng, r.at, r.d, r.look)
		a.walt = true
		if r.has("hours"): a.hours = r.hours
		var bucket := CylinderMesh.new(); bucket.top_radius = 0.17; bucket.bottom_radius = 0.14; bucket.height = 0.42
		Figure._m(a.root, bucket, Figure.mat(Color(r.bucket), 0.7), Vector3(0.45, 0.21, 0.25))
		anglers.append(a)

## Put someone on a random bit of sidewalk or path: well away from you, unless anywhere is fine.
func _place(w: Walker, hidden := true) -> void:
	var pp := player.tile_pos() if player != null else Vector2(-99, -99)
	for tries in 300:
		var c := Vector2i(randi_range(1, Town.MW - 2), randi_range(1, Town.MH - 2))
		if not _walkable(c): continue
		var q := Vector2(c) + Vector2(0.5, 0.5)
		if pp.distance_to(q) < (22.0 if hidden else 3.0): continue
		var opts := _exits(c, Vector2i.ZERO)
		if opts.is_empty(): continue
		w.cell = c
		w.d = opts.pick_random()
		w.next = c + w.d
		w.p = q + _side(w.d)
		w.face = Vector2(w.d).angle()
		return

## A small dog on a lead: it trots at their left heel.
func _add_dog(w: Walker, col: Color) -> void:
	var m := Figure.mat(col, 0.9); var dk := Figure.mat(col.darkened(0.3), 0.9)
	var dg := Node3D.new(); dg.position = Vector3(-0.38, 0, 0.3); w.add_child(dg); w.dog = dg
	var cap := CapsuleMesh.new(); cap.radius = 0.085; cap.height = 0.42
	Figure._m(dg, cap, m, Vector3(0, 0.26, 0), Vector3(PI / 2, 0, 0))
	Figure._m(dg, Figure._sph(0.08), m, Vector3(0, 0.36, -0.24), Vector3.ZERO, Vector3(0.9, 0.9, 1.05))
	Figure._m(dg, Figure._sph(0.045), dk, Vector3(0, 0.34, -0.32), Vector3.ZERO, Vector3(0.8, 0.7, 1.2))       # snout
	for sx in [-1, 1]: Figure._m(dg, Figure._sph(0.035), dk, Vector3(0.055 * sx, 0.41, -0.2), Vector3.ZERO, Vector3(0.5, 1.0, 0.8))   # ears
	var leg := CylinderMesh.new(); leg.top_radius = 0.025; leg.bottom_radius = 0.02; leg.height = 0.2; leg.radial_segments = 6
	for i in 4:
		var h := Node3D.new(); h.position = Vector3(0.05 * (1 if i % 2 else -1), 0.2, -0.14 if i < 2 else 0.14); dg.add_child(h)
		Figure._m(h, leg, dk, Vector3(0, -0.1, 0)); w.dog_legs.append(h)
	w.dog_tail = Node3D.new(); w.dog_tail.position = Vector3(0, 0.3, 0.2); dg.add_child(w.dog_tail)
	Figure._m(w.dog_tail, leg, m, Vector3(0, 0.07, 0.03), Vector3(-0.5, 0, 0), Vector3(0.7, 0.8, 0.7))
	# the lead, from their left hand
	var lead := CylinderMesh.new(); lead.top_radius = 0.006; lead.bottom_radius = 0.006; lead.height = 0.62; lead.radial_segments = 4
	Figure._m(dg, lead, Figure.mat(Color("#3a2a1e")), Vector3(0.09, 0.6, -0.1), Vector3(-0.45, 0, -0.3))

## An umbrella, up only when it rains.
func _add_umbrella(w: Walker, col: Color) -> void:
	var u := Node3D.new(); u.visible = false; w.add_child(u); w.umbrella = u
	var pole := CylinderMesh.new(); pole.top_radius = 0.008; pole.bottom_radius = 0.008; pole.height = 0.95; pole.radial_segments = 5
	Figure._m(u, pole, Figure.mat(Color("#3a3a3a")), Vector3(0.2, 1.55, -0.2))
	var top := CylinderMesh.new(); top.top_radius = 0.02; top.bottom_radius = 0.6; top.height = 0.2; top.radial_segments = 8; top.rings = 1
	var cm := Figure.mat(col, 0.7); cm.cull_mode = BaseMaterial3D.CULL_DISABLED
	Figure._m(u, top, cm, Vector3(0.12, 2.05, -0.12))

## A few locals fishing the public water: on a bank tile, facing the water, a float out in front of them.
func _place_anglers(rng: RandomNumberGenerator) -> void:
	var cands := []
	for y in range(1, Town.MH - 1):
		for x in range(1, Town.MW - 1):
			var r: int = Town.region[Town.idx(x, y)]
			if not (r in FISHED) or not Town.is_water_t(Town.t_at(x, y)): continue
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = Vector2i(x, y) - d
				var tt := Town.t_at(q.x, q.y)
				if not (tt in [Town.T.GRASS, Town.T.WALK, Town.T.PATH, Town.T.SAND, Town.T.CONC, Town.T.PLAZA]): continue
				# open water for three tiles out, so the float lands in it
				if not (Town.is_water_t(Town.t_at(x + d.x, y + d.y)) and Town.is_water_t(Town.t_at(x + d.x * 2, y + d.y * 2))): continue
				if Town.in_bridge(q.x, q.y) or Town.in_bridge(x, y): continue
				cands.append([q, d, r])
	# spread them out: so many per water, and nobody close to anybody else, your start or a part on the bank
	var per := {}
	var taken: Array = [Vector2(10.0, 16.35)]
	for sp in Crafting.spots: taken.append(sp[0])
	for tries in 4000:
		if anglers.size() >= ANGLERS or cands.is_empty(): break
		var c: Array = cands[rng.randi() % cands.size()]
		var at := Vector2(c[0]) + Vector2(0.5, 0.5) + Vector2(c[1]) * 0.22
		if int(per.get(c[2], 0)) >= 3: continue
		if taken.any(func(o): return at.distance_to(o) < (7.0 if tries < 3000 else 3.5)): continue
		per[c[2]] = int(per.get(c[2], 0)) + 1; taken.append(at)
		anglers.append(_make_angler(rng, at, Vector2(c[1])))

func _make_angler(rng: RandomNumberGenerator, at: Vector2, d: Vector2, who := {}) -> Dictionary:
	var root := Node3D.new(); add_child(root)
	var o := look(rng) if who.is_empty() else who
	if who.is_empty() and not o.has("hat") and rng.randf() < 0.6: o.hat = Color(SHIRTS[rng.randi() % SHIRTS.size()])
	var body := Figure.person(o); root.add_child(body)
	body.scale = Vector3.ONE * rng.randf_range(0.93, 1.05)
	var cx := floori(at.x); var cy := floori(at.y)
	root.position = Town3D.w3(at.x, at.y, 0.05 if Town3D.is_deck(cx, cy) else Town3D.top_h(cx, cy))   # a pier or bridge deck, not the water's bottom
	root.rotation.y = atan2(-d.x, -d.y)       # the figure faces -Z; turn it to face the water
	# both hands out in front on the rod
	var arms: Array = body.get_meta("arms"); var elbows: Array = body.get_meta("elbows")
	for i in 2:
		arms[i].rotation = Vector3(0.5, 0, 0.22 * (-1 if i == 0 else 1)); elbows[i].rotation.x = 1.05
	var rod := Node3D.new(); rod.position = Vector3(0.04, 1.08, -0.3); rod.rotation.x = 0.55; root.add_child(rod)
	var blank := CylinderMesh.new(); blank.top_radius = 0.004; blank.bottom_radius = 0.013; blank.height = 2.1; blank.radial_segments = 6
	Figure._m(rod, blank, Figure.mat(Color(["#1d3b53", "#26292e", "#d1b04a", "#7a3b3b"][rng.randi() % 4]), 0.4), Vector3(0, 0, -0.85), Vector3(-PI / 2, 0, 0))
	var grip := CylinderMesh.new(); grip.top_radius = 0.017; grip.bottom_radius = 0.019; grip.height = 0.34; grip.radial_segments = 8
	Figure._m(rod, grip, Figure.mat(Color("#b8875a")), Vector3(0, 0, 0.1), Vector3(-PI / 2, 0, 0))
	Figure._m(rod, Figure._sph(0.035), Figure.mat(Color("#2e3338"), 0.4), Vector3(0, -0.05, -0.02))       # the reel
	var tip := Node3D.new(); tip.position = Vector3(0, 0, -1.9); rod.add_child(tip)
	# the float, out on the water, and the line down to it
	var fl := Node3D.new(); add_child(fl)
	var out := at + d * rng.randf_range(2.3, 3.2) + Vector2(-d.y, d.x) * rng.randf_range(-0.5, 0.5)
	if not Town.is_water_t(Town.t_at(floori(out.x), floori(out.y))): out = at + d * 1.6
	fl.position = Town3D.w3(out.x, out.y, Town3D.WL)
	Figure._m(fl, Figure._sph(0.06), Figure.mat(Color("#e2583e"), 0.4), Vector3(0, 0.03, 0))
	Figure._m(fl, Figure._sph(0.058), Figure.mat(Color("#f4f4f0"), 0.4), Vector3(0, -0.015, 0))
	var line := MeshInstance3D.new(); var lm := CylinderMesh.new(); lm.top_radius = 0.004; lm.bottom_radius = 0.004; lm.height = 1.0; lm.radial_segments = 3
	line.mesh = lm; var lmat := Figure.mat(Color(0.95, 0.95, 0.9, 0.7)); lmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; lmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	line.material_override = lmat; line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(line)
	return { "root": root, "body": body, "rod": rod, "tip": tip, "float": fl, "line": line, "at": at, "d": d, "seed": rng.randf() * 10.0,
		"early": rng.randf() < 0.4, "late": rng.randf() < 0.3, "fy": fl.position.y }

## Is this local out fishing at this hour? Most keep the daylight; a few start at dawn or stay into the evening.
static func _fishing_now(a: Dictionary, h: float) -> bool:
	if Game.wx.get("storm", false): return false
	return h >= (5.5 if a.early else 8.0) and h < (21.5 if a.late else 18.5)

func update(dt: float) -> void:
	if Drains.on(): return
	dt = minf(dt, 0.05)
	t += dt
	var pp := player.tile_pos()
	var dk := Game.darkness() / 0.62
	var h := Game.hour()
	var late := h >= 23 or h < 5.5
	var rain := float(Game.wx.get("rain", 0.0)) > 0.12
	var n: int = [14, 28, 44][clampi(int(Settings.v.get("quality", 2)), 0, 2)]
	var i := 0
	for w: Walker in walkers:
		i += 1
		var far := w.p.distance_to(pp) > 20.0
		# people come out and go in only while you're not close enough to watch them appear
		if far: w.out = w.owl < (0.12 if late else 0.45 if dk > 0.5 else 1.0) and i <= n
		if not w.out: w.visible = false; continue
		_walk(w, dt, pp)
		w.visible = w.p.distance_to(pp) < NEAR
		if not w.visible: continue
		w.position = Town3D.w3(w.p.x, w.p.y, maxf(Town3D.top_h(floori(w.p.x), floori(w.p.y)), 0.0))
		w.rotation.y = atan2(-cos(w.face), -sin(w.face))
		w.umbrella.visible = rain
		var sw := sin(w.phase) * (0.5 if w.moving else 0.0)
		var legs: Array = w.body.get_meta("legs"); var knees: Array = w.body.get_meta("knees")
		var arms: Array = w.body.get_meta("arms"); var elbows: Array = w.body.get_meta("elbows")
		for k in 2:
			var q := sw if k == 0 else -sw
			legs[k].rotation.x = q
			knees[k].rotation.x = -maxf(0.0, -q) * 1.1 - 0.04
			arms[k].rotation.x = -q * 0.7 + 0.05; elbows[k].rotation.x = 0.18
		if rain: arms[1].rotation.x = 0.75; elbows[1].rotation.x = 1.5      # the umbrella hand
		if w.dog != null:
			for k in 4: w.dog_legs[k].rotation.x = sin(w.phase * 1.4 + k * PI) * (0.5 if w.moving else 0.0)
			w.dog_tail.rotation.z = sin(t * 9.0 + w.owl * 10.0) * 0.5
	for a in anglers:
		var on: bool = (Places.in_hours(a.hours, h) if a.has("hours") else true) if a.has("walt") else _fishing_now(a, h)
		var near: bool = (a.at as Vector2).distance_to(pp) < NEAR
		# they pack up and turn up while you're away
		# (the locals with set hours keep to them, so they are there whenever you can talk to them)
		if a.has("hours") or (a.at as Vector2).distance_to(pp) > 12.0 or not a.has("on"): a.on = on
		var show: bool = a.on and near
		(a.root as Node3D).visible = show; (a.float as Node3D).visible = show; (a.line as MeshInstance3D).visible = show
		if not show: continue
		# the rod tip lifts a little now and then, and the float bobs
		var s: float = a.seed
		(a.rod as Node3D).rotation.x = 0.55 + sin(t * 0.6 + s) * 0.04 + maxf(0.0, sin(t * 0.23 + s * 3.0) - 0.93) * 2.5
		(a.float as Node3D).position.y = float(a.fy) + sin(t * 1.9 + s) * 0.012
		var p0: Vector3 = (a.tip as Node3D).global_position
		var p1: Vector3 = (a.float as Node3D).global_position + Vector3(0, 0.06, 0)
		var ln: MeshInstance3D = a.line
		ln.global_position = (p0 + p1) * 0.5
		ln.look_at(p1, Vector3.UP); ln.rotate_object_local(Vector3.RIGHT, PI / 2)
		ln.scale = Vector3(1, p0.distance_to(p1), 1)

func _walk(w: Walker, dt: float, pp: Vector2) -> void:
	w.face = lerp_angle(w.face, Vector2(w.d).angle(), minf(1.0, dt * 10.0))
	if w.pause > 0:
		w.pause -= dt
		w.moving = false
		return
	# don't walk into you
	var rel := pp - w.p
	if rel.dot(Vector2(w.d)) > 0 and rel.length() < 0.8:
		w.moving = false
		w.wait += dt
		if w.wait > 1.2:
			w.wait = 0.0
			w.d = -w.d
			var back := w.cell
			w.cell = w.next; w.next = back
		return
	w.wait = 0.0
	w.moving = true
	w.phase += dt * 7.5 * w.speed
	var goal := Vector2(w.next) + Vector2(0.5, 0.5) + _side(w.d)
	var step := w.speed * (0.85 if w.umbrella.visible else 1.0) * dt
	var to: Vector2 = goal - w.p
	if to.length() > step:
		w.p += to.normalized() * step
		return
	w.p = goal
	w.cell = w.next
	if randf() < 0.03: w.pause = randf_range(1.0, 3.0)
	var opts := _exits(w.cell, w.d)
	if opts.is_empty():
		w.d = -w.d
	elif w.d in opts and randf() < 0.75:
		pass
	else:
		w.d = opts.pick_random()
	w.next = w.cell + w.d
