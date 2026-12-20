class_name Wildlife
extends Node3D
## Life on the water: mallards paddling about the natural ponds and lakes (they swim off if you come
## too close), a heron standing in the shallows that flaps off when you walk up, and now and then a
## fish jumping clear of the water and splashing back, from one of the fish swimming near you.
## Only the look: nothing here changes the fishing. Positions are tile units, like the rest of the game.

const TS := Game.TS
const WL := Town3D.WL
const NEAR := 70.0         # only what's this close to you is shown and moved

var player: Player
var fishing: Fishing
var town: Town3D
var ducks: Array = []      # { node, pos, dir, speed, t, flock }
var herons: Array = []     # { node, home, pos, state, t, wings }
var jump: Dictionary = {}  # the fish in the air: { node, a, b, t, len }
var jump_t := 3.0
var rings: Array = []
var t := 0.0

func setup() -> void:
	if Drains.on(): return   # no ducks or herons in the storm drains
	var rng := RandomNumberGenerator.new(); rng.seed = 7071 + Town.level
	# the natural water, by region
	var by_reg := {}
	for y in Town.MH:
		for x in Town.MW:
			var i := Town.idx(x, y)
			if town.natural.size() > i and town.natural[i] and Town.is_water_t(Town.tile[i]):
				var r := Town.region[i]
				if not by_reg.has(r): by_reg[r] = []
				by_reg[r].append(Vector2(x + 0.5, y + 0.5))
	for r in by_reg:
		var tiles: Array = by_reg[r]
		# a flock or two of mallards, more on the big water
		var flocks := clampi(tiles.size() / 60, 1, 3)
		for f in flocks:
			var c: Vector2 = tiles[rng.randi() % tiles.size()]
			for k in rng.randi_range(2, 5):
				var d := { "pos": c + Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 0.8, "dir": rng.randf() * TAU, "speed": 0.0, "t": rng.randf() * 5.0, "flock": c, "drake": k % 2 == 0 }
				if not _swimmable(d.pos): d.pos = c
				d.node = _duck(d.drake); d.node.scale = Vector3.ONE * 1.3; add_child(d.node)
				ducks.append(d)
		# a heron in the shallows of the bigger ponds
		if tiles.size() >= 30:
			var edge: Array = tiles.filter(func(p): return _shore_near(p))
			if not edge.is_empty():
				var h: Vector2 = edge[rng.randi() % edge.size()]
				var hn := _heron()
				add_child(hn)
				herons.append({ "node": hn, "home": h, "pos": h, "state": "stand", "t": rng.randf() * 4.0, "face": rng.randf() * TAU })

static func _swimmable(p: Vector2) -> bool:
	return Town.is_water_t(Town.t_at(floori(p.x), floori(p.y))) and not Town3D.is_deck(floori(p.x), floori(p.y))

static func _shore_near(p: Vector2) -> bool:
	for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		if not Town.is_water_t(Town.t_at(floori(p.x + d.x), floori(p.y + d.y))): return true
	return false

# ---------- the models ----------
static func _m(parent: Node3D, mesh: Mesh, col: Color, pos: Vector3, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.mesh = mesh
	var m := StandardMaterial3D.new(); m.albedo_color = col; m.roughness = 0.8
	mi.material_override = m; mi.position = pos; mi.rotation = rot; mi.scale = scl
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

static func _sph(r: float) -> SphereMesh:
	var s := SphereMesh.new(); s.radius = r; s.height = r * 2.0; s.radial_segments = 10; s.rings = 6
	return s

## A mallard: a drake has the green head and white collar, a hen is all speckled brown. Faces -Z.
static func _duck(drake: bool) -> Node3D:
	var n := Node3D.new()
	var body := Color("#8a8f94") if drake else Color("#8a6a48")
	_m(n, _sph(0.16), body, Vector3(0, 0.05, 0), Vector3.ZERO, Vector3(0.85, 0.6, 1.25))
	_m(n, _sph(0.1), Color("#4a3426") if drake else body.darkened(0.2), Vector3(0, 0.1, 0.17), Vector3.ZERO, Vector3(0.9, 0.7, 1.1))   # the tail end
	if drake: _m(n, _sph(0.075), Color("#f4f1ea"), Vector3(0, 0.15, -0.15), Vector3.ZERO, Vector3(1, 0.4, 1))   # the white collar
	_m(n, _sph(0.075), Color("#1f6b3a") if drake else body.lightened(0.05), Vector3(0, 0.22, -0.17))      # head
	_m(n, _sph(0.035), Color("#e9b13b"), Vector3(0, 0.205, -0.25), Vector3.ZERO, Vector3(1, 0.5, 1.6))    # bill
	return n

## A great blue heron: long legs, a long neck folded in an S, a dagger of a bill. Wings for flying off.
static func _heron() -> Node3D:
	var n := Node3D.new()
	var grey := Color("#7d8a96")
	var body := Node3D.new(); body.name = "Body"; n.add_child(body)
	_m(body, _sph(0.2), grey, Vector3(0, 0.95, 0), Vector3(0.3, 0, 0), Vector3(0.8, 0.75, 1.5))
	for s in [-1, 1]:
		var leg := CylinderMesh.new(); leg.top_radius = 0.015; leg.bottom_radius = 0.012; leg.height = 0.8; leg.radial_segments = 5
		_m(body, leg, Color("#5a5040"), Vector3(s * 0.06, 0.4, 0.05))
	var neck := CylinderMesh.new(); neck.top_radius = 0.035; neck.bottom_radius = 0.05; neck.height = 0.45; neck.radial_segments = 6
	_m(body, neck, grey.lightened(0.15), Vector3(0, 1.22, -0.2), Vector3(-0.5, 0, 0))
	_m(body, _sph(0.06), Color("#e8e6e0"), Vector3(0, 1.45, -0.32))
	var bill := CylinderMesh.new(); bill.top_radius = 0.0; bill.bottom_radius = 0.018; bill.height = 0.2; bill.radial_segments = 5
	_m(body, bill, Color("#d9a521"), Vector3(0, 1.44, -0.45), Vector3(-PI / 2, 0, 0))
	for s in [-1, 1]:
		var w := Node3D.new(); w.name = "Wing%d" % (s + 1); w.position = Vector3(s * 0.12, 1.0, 0); body.add_child(w)
		_m(w, BoxMesh.new(), grey.darkened(0.1), Vector3(s * 0.4, 0, 0.05), Vector3.ZERO, Vector3(0.8, 0.03, 0.4))
		w.visible = false
	return n

## A fish in the air: a silvery body and tail, sized to the fish.
static func _jumper(len: float, col: Color) -> Node3D:
	var n := Node3D.new()
	var c := CapsuleMesh.new(); c.radius = 0.5; c.height = 2.4; c.radial_segments = 10; c.rings = 3
	_m(n, c, col, Vector3.ZERO, Vector3(PI / 2, 0, 0), Vector3(0.32, 0.42, 1.0) * len * 0.42)
	var tail := PrismMesh.new(); tail.size = Vector3(0.6, 0.6, 0.05)
	_m(n, tail, col.darkened(0.2), Vector3(0, 0, len * 0.55), Vector3(-PI / 2, 0, 0), Vector3.ONE * len * 0.5)
	return n

# ---------- every frame ----------
func update(dt: float) -> void:
	if Drains.on(): return
	dt = minf(dt, 0.05)
	t += dt
	if player == null: return
	var pp := player.tile_pos()
	_ducks(dt, pp)
	_herons(dt, pp)
	_jumps(dt, pp)

func _ducks(dt: float, pp: Vector2) -> void:
	var night := Game.darkness() > 0.5
	for d in ducks:
		var n: Node3D = d.node
		var near: bool = (d.pos as Vector2).distance_to(pp) < NEAR
		n.visible = near
		if not near: continue
		d.t -= dt
		var away: Vector2 = d.pos - pp
		var scared := away.length() < 3.2 and not player.in_boat() or away.length() < 4.5 and player.in_boat()
		if scared:
			d.dir = lerp_angle(d.dir, away.angle(), minf(1.0, dt * 4.0)); d.speed = 1.1
		elif d.t <= 0.0:
			# drift about near the flock's spot, now and then turning; at night they tuck in and sit still
			d.t = randf_range(2.0, 6.0)
			var home: Vector2 = d.flock - d.pos
			d.dir = (home.angle() + randf_range(-1.2, 1.2)) if home.length() > 3.0 else randf() * TAU
			d.speed = 0.0 if night or randf() < 0.35 else randf_range(0.12, 0.35)
		var step: Vector2 = Vector2.from_angle(d.dir) * d.speed * dt
		if _swimmable(d.pos + step * 6.0): d.pos += step
		else: d.dir += PI * 0.6; d.speed *= 0.5
		d.speed = move_toward(d.speed, 0.0, dt * 0.25)
		n.position = Town3D.w3(d.pos.x, d.pos.y, WL + sin(t * 2.0 + d.t) * 0.012)
		n.rotation.y = -(d.dir) - PI / 2

func _herons(dt: float, pp: Vector2) -> void:
	for h in herons:
		var n: Node3D = h.node
		var body: Node3D = n.get_node("Body")
		h.t -= dt
		match h.state:
			"stand":
				n.visible = (h.pos as Vector2).distance_to(pp) < NEAR
				if (h.pos as Vector2).distance_to(pp) < 4.0:
					h.state = "fly"; h.t = 6.0; h.face = (h.pos - pp).angle()
					for w in [body.get_node("Wing0"), body.get_node("Wing2")]: w.visible = true
					Sound.play("splash", -16.0)
				elif h.t <= 0.0:
					h.t = randf_range(3.0, 8.0); h.face += randf_range(-0.8, 0.8)
				n.position = Town3D.w3(h.pos.x, h.pos.y, WL - 0.25)
			"fly":
				# up and away over the trees, wings beating
				var up: float = 6.0 - h.t
				h.pos += Vector2.from_angle(h.face) * dt * 4.0
				n.position = Town3D.w3(h.pos.x, h.pos.y, WL - 0.25 + minf(up * 1.6, 9.0))
				var flap := sin(t * 10.0) * 0.7
				body.get_node("Wing0").rotation.z = flap; body.get_node("Wing2").rotation.z = -flap
				if h.t <= 0.0: h.state = "gone"; h.t = randf_range(60.0, 120.0); n.visible = false
			"gone":
				# back to its spot a while later, when you're not right there
				if h.t <= 0.0 and (h.home as Vector2).distance_to(pp) > 12.0:
					h.state = "stand"; h.pos = h.home; h.t = 3.0
					for w in [body.get_node("Wing0"), body.get_node("Wing2")]: w.visible = false
		n.rotation.y = -(h.face) - PI / 2

func _jumps(dt: float, pp: Vector2) -> void:
	# the rings left by splashes spread and fade
	for r in rings.duplicate():
		r.t += dt
		var k: float = r.t / 1.6
		(r.node as Node3D).scale = Vector3.ONE * (0.4 + k * 2.2)
		((r.node as MeshInstance3D).material_override as StandardMaterial3D).albedo_color.a = 0.55 * (1.0 - k)
		if k >= 1.0: (r.node as Node3D).queue_free(); rings.erase(r)
	if not jump.is_empty():
		jump.t += dt
		var u: float = jump.t / jump.len
		var p: Vector2 = (jump.a as Vector2).lerp(jump.b, u)
		var h: float = sin(u * PI) * jump.hgt
		var n: Node3D = jump.node
		n.position = Town3D.w3(p.x, p.y, WL + h)
		var dirv: Vector2 = jump.b - jump.a
		n.rotation = Vector3(cos(u * PI) * 0.9, -dirv.angle() - PI / 2, sin(t * 20.0) * 0.15)
		if u >= 1.0:
			_splash(jump.b, jump.big); n.queue_free(); jump = {}
		return
	jump_t -= dt
	if jump_t > 0.0 or fishing == null: return
	jump_t = randf_range(4.0, 11.0)
	# one of the fish near you, not one on your line and not a legend giving itself away
	var cands := fishing.shadows.filter(func(s): return not s.fish.get("junk", false) and not s.fish.get("legend", false) \
		and (s.pos as Vector2).distance_to(pp) < 24.0 and (s.pos as Vector2).distance_to(pp) > 2.5 and _swimmable(s.pos))
	if cands.is_empty(): return
	var s: Dictionary = cands.pick_random()
	var w: float = float(s.get("w", 2.0))
	var len := clampf(0.18 + sqrt(w) * 0.12, 0.2, 1.1)
	var a: Vector2 = s.pos
	var b := a + Vector2.from_angle(randf() * TAU) * (0.3 + len * 0.6)
	if not _swimmable(b): b = a
	var col := Color("#c9d2d6") if randf() < 0.6 else Color("#8a9a6a")
	var n := _jumper(len, col); add_child(n)
	jump = { "node": n, "a": a, "b": b, "t": 0.0, "len": 0.45 + len * 0.35, "hgt": 0.35 + len * 0.8, "big": len > 0.6 }
	_splash(a, false)

func _splash(p: Vector2, big: bool) -> void:
	var r := MeshInstance3D.new()
	var tm := TorusMesh.new(); tm.inner_radius = 0.42; tm.outer_radius = 0.5; tm.rings = 20; tm.ring_segments = 3
	r.mesh = tm
	var m := StandardMaterial3D.new(); m.albedo_color = Color(1, 1, 1, 0.55); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	r.material_override = m; r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	r.position = Town3D.w3(p.x, p.y, WL + 0.02); r.scale = Vector3(0.4, 0.05, 0.4)
	add_child(r)
	rings.append({ "node": r, "t": 0.0 })
	var dist := p.distance_to(player.tile_pos())
	Sound.play("splash", clampf((-6.0 if big else -12.0) - dist * 0.6, -30.0, -6.0), 0.15)
