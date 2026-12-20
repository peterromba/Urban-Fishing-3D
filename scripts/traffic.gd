class_name Traffic
extends Node3D
## Cars driving around Port Mullet, from the 2D game's traffic.gd. Each car keeps to the right-hand
## lane of its street, picks a way at each crossing and slows behind other cars. Step out in front of
## one and it honks. A few drivers stop and wait for you; most slow a little and keep coming, and if
## you're still in the lane a moment after the horn they bump you onto the sidewalk or knock you down
## (main.gd handles that). A car never hits you without honking first, and every car stops for you
## while you have a line in the water. Cars leave at the map edge or a dead end, and a new one pulls in
## somewhere out of sight. They keep off Low Street while the king tide is over it.
## The driving works in 2D tile units, like the rest of the game logic; the cars are drawn in 3D.

signal hit_player(car)

const WARN := 0.9          # seconds between the horn and a car being able to hit you
const HIT_SPEED := 1.2     # slower than this, a car just nudges you
const COUNT := 34
const SHUT_IN_MAX := 2     # cars at most on roads with no way out to the map edge (the Heron Lakes loop)
const COLORS := ["#e2583e", "#f1f1ee", "#2b7ea6", "#3d4a52", "#f2b134", "#9aa6ad", "#5bb5a9", "#7a3b3b", "#f4efe4", "#22313a"]
const TS := Game.TS

var player: Player
var fishing: Fishing
var busy := Callable()          # true while a card or the shop is open: nobody gets hit then
var test_hold := false          # test hook: the first car stands still where it was put
var cars: Array = []
var shut_in := PackedByteArray()  # 1 on road tiles that don't join up with a road off the map edge
var head_mat: StandardMaterial3D
var tail_mat: StandardMaterial3D
var brake_mat: StandardMaterial3D

class Car extends Node3D:
	var p := Vector2.ZERO        # where it is, in tiles
	var d := Vector2i(1, 0)      # heading, one of the four directions
	var speed := 0.0
	var cruise := 3.6
	var ang := 0.0
	var col := Color.WHITE
	var L := 1.7
	var W := 0.82
	var turn_at := INF
	var turn_d := Vector2i.ZERO
	var skip_to := -INF
	var last_cell := Vector2i(-99, -99)
	var fade := 0.0
	var leaving := false
	var braking := false
	var stuck := 0.0
	var squeeze := 0.0
	var careful := false
	var horn_age := -1.0
	var horn_cd := 0.0
	var pickup := false
	var tails: Array[MeshInstance3D] = []
	var body: StaticBody3D

	func along() -> float: return p.dot(Vector2(d))

func _road(x: int, y: int) -> bool:
	if Town.t_at(x, y) != Town.T.ROAD: return false
	return not (Town.floodable[Town.idx(x, y)] and Game.flood_level() > 0.0)

## How many road tiles in a row run through (x, y) along step s: tiles before and after.
func _run(x: int, y: int, s: Vector2i, cap := 8) -> Vector2i:
	var a := 0
	while a < cap and _road(x - s.x * (a + 1), y - s.y * (a + 1)): a += 1
	var b := 0
	while b < cap and _road(x + s.x * (b + 1), y + s.y * (b + 1)): b += 1
	return Vector2i(a, b)

static func _right(d: Vector2i) -> Vector2i: return Vector2i(-d.y, d.x)

func _find_shut_in() -> void:
	shut_in.resize(Town.MW * Town.MH)
	shut_in.fill(1)
	var todo: Array[Vector2i] = []
	for y in Town.MH:
		for x in Town.MW:
			if (x == 0 or y == 0 or x == Town.MW - 1 or y == Town.MH - 1) and Town.t_at(x, y) == Town.T.ROAD:
				shut_in[Town.idx(x, y)] = 0; todo.append(Vector2i(x, y))
	while not todo.is_empty():
		var q0: Vector2i = todo.pop_back()
		for s in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q: Vector2i = q0 + s
			if Town.inb(q.x, q.y) and shut_in[Town.idx(q.x, q.y)] == 1 and Town.t_at(q.x, q.y) == Town.T.ROAD:
				shut_in[Town.idx(q.x, q.y)] = 0; todo.append(q)

func is_shut_in(q: Vector2) -> bool:
	var x := floori(q.x); var y := floori(q.y)
	return Town.inb(x, y) and shut_in[Town.idx(x, y)] == 1 and Town.t_at(x, y) == Town.T.ROAD

func setup() -> void:
	if Drains.on(): return   # no cars in the storm drains
	_find_shut_in()
	head_mat = _glow("#fff4d6", 1.2)
	tail_mat = _glow("#c4241c", 0.3)
	brake_mat = _glow("#ff3b2e", 3.0)
	for i in COUNT:
		var c := Car.new()
		c.col = Color(COLORS[i % COLORS.size()])
		c.cruise = randf_range(3.0, 4.2)
		c.pickup = randf() < 0.15
		c.L = 2.05 if c.pickup else randf_range(1.6, 1.8)
		c.W = 0.92 if c.pickup else 0.82
		_model(c)
		add_child(c)
		cars.append(c)
		_spawn(c, false)

static func _glow(col: String, e: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = Color(col); m.emission_enabled = true; m.emission = Color(col); m.emission_energy_multiplier = e
	return m

## A car (or a pickup) made of boxes: the body, the cabin with its windows, wheels, and lights.
func _model(c: Car) -> void:
	var l := c.L * TS
	var w := c.W * TS
	var paint := StandardMaterial3D.new(); paint.albedo_color = c.col; paint.roughness = 0.3; paint.metallic = 0.35
	var glass := StandardMaterial3D.new(); glass.albedo_color = Color("#22303a"); glass.roughness = 0.08; glass.metallic = 0.5
	var dark := StandardMaterial3D.new(); dark.albedo_color = Color("#1c1d1f"); dark.roughness = 0.9
	var box := func(size: Vector3, pos: Vector3, m: Material) -> MeshInstance3D:
		var mi := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = size; mi.mesh = b
		mi.material_override = m; mi.position = pos; c.add_child(mi); return mi
	# the car points along +X
	box.call(Vector3(l, 0.62, w), Vector3(0, 0.62, 0), paint)
	if c.pickup:
		box.call(Vector3(l * 0.36, 0.62, w * 0.94), Vector3(l * 0.06, 1.24, 0), paint)
		box.call(Vector3(l * 0.37, 0.42, w * 0.96), Vector3(l * 0.06, 1.26, 0), glass)
		box.call(Vector3(l * 0.42, 0.3, w * 0.9), Vector3(-l * 0.27, 1.02, 0), dark)          # the bed
	else:
		box.call(Vector3(l * 0.52, 0.56, w * 0.9), Vector3(-l * 0.04, 1.2, 0), paint)
		box.call(Vector3(l * 0.53, 0.38, w * 0.92), Vector3(-l * 0.04, 1.2, 0), glass)
	box.call(Vector3(0.12, 0.2, w * 1.01), Vector3(l / 2 - 0.02, 0.45, 0), dark)               # bumpers
	box.call(Vector3(0.12, 0.2, w * 1.01), Vector3(-l / 2 + 0.02, 0.45, 0), dark)
	for sz in [-1, 1]:
		box.call(Vector3(0.05, 0.14, 0.32), Vector3(l / 2 + 0.01, 0.72, sz * w * 0.33), head_mat)
		c.tails.append(box.call(Vector3(0.05, 0.14, 0.3), Vector3(-l / 2 - 0.01, 0.72, sz * w * 0.33), tail_mat))
		for sx in [-1, 1]:
			var wh := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.34; cm.bottom_radius = 0.34; cm.height = 0.24
			wh.mesh = cm; wh.material_override = dark; wh.rotation.x = PI / 2
			wh.position = Vector3(sx * l * 0.31, 0.34, sz * (w / 2 - 0.08)); c.add_child(wh)
	# a solid box you can't walk through (layer 32: the player bumps into it, the camera doesn't)
	c.body = StaticBody3D.new(); c.body.collision_layer = 32; c.body.collision_mask = 0
	var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(l, 1.4, w); cs.shape = bs; cs.position.y = 0.8
	c.body.add_child(cs); c.add_child(c.body)

func _place(c: Car) -> void:
	c.position = Vector3(c.p.x * TS, 0.0, c.p.y * TS)
	c.rotation.y = -c.ang
	c.visible = c.fade > 0.02
	var s := clampf(c.fade, 0.01, 1.0)
	c.scale = Vector3(1, s, 1)   # pulls in by rising out of nothing, rather than popping
	for t in c.tails: t.material_override = brake_mat if c.braking else tail_mat

## Put a car on a random straight bit of road, in its lane, out of sight unless anywhere is fine.
func _spawn(c: Car, hidden := true) -> void:
	var you := player.tile_pos() if player else Vector2(-999, -999)
	for tries in 200:
		var x := randi_range(1, Town.MW - 2)
		var y := randi_range(1, Town.MH - 2)
		if not _road(x, y): continue
		if shut_in[Town.idx(x, y)] == 1:
			var inside := 0
			for o in cars:
				if o != c and not o.leaving and is_shut_in(o.p): inside += 1
			if inside >= SHUT_IN_MAX: continue
		var hr := _run(x, y, Vector2i(1, 0))
		var vr := _run(x, y, Vector2i(0, 1))
		var d := Vector2i.ZERO
		var span := Vector2i.ZERO
		if vr.x + vr.y + 1 in [2, 3] and hr.x >= 3 and hr.y >= 3:
			d = Vector2i(1, 0) if randf() < 0.5 else Vector2i(-1, 0); span = Vector2i(y - vr.x, y + vr.y)
		elif hr.x + hr.y + 1 in [2, 3] and vr.x >= 3 and vr.y >= 3:
			d = Vector2i(0, 1) if randf() < 0.5 else Vector2i(0, -1); span = Vector2i(x - hr.x, x + hr.y)
		else: continue
		var w := float(span.y - span.x + 1)
		var centre := (span.x + span.y + 1) / 2.0
		var r := _right(d)
		var lane := centre + float(r.x + r.y) * w / 4.0
		var q := Vector2(x + 0.5, lane) if d.y == 0 else Vector2(lane, y + 0.5)
		# out of sight: well away from you (in 3D you can see a long way down a street)
		if hidden and q.distance_to(you) < 28.0: continue
		var clear := true
		for o in cars:
			if o != c and o.p.distance_to(q) < 3.0: clear = false; break
		if not clear or q.distance_to(you) < 4.0: continue
		c.p = q
		c.d = d
		c.ang = Vector2(d).angle()
		c.speed = c.cruise
		c.turn_at = INF; c.skip_to = -INF; c.last_cell = Vector2i(-99, -99)
		c.leaving = false
		c.careful = randf() < 0.3
		c.horn_age = -1.0
		c.fade = 0.0 if hidden else 1.0
		_place(c)
		return

func update(dt: float) -> void:
	if Drains.on(): return
	dt = minf(dt, 0.05)
	for i in cars.size():
		var c: Car = cars[i]
		if not (test_hold and i == 0): _drive(c, dt)
		_place(c)

## Is the player standing in the street, free to be honked at?
func _you_on_foot() -> bool: return player != null and not player.in_boat()
func _you_busy() -> bool: return busy.is_valid() and busy.call()

func _drive(c: Car, dt: float) -> void:
	var fw := Vector2(c.d)
	var side := Vector2(_right(c.d))
	if c.leaving:
		c.fade -= dt * 2.0
		c.p += fw * c.speed * dt
		if c.fade <= 0: _spawn(c)
		return
	c.fade = minf(c.fade + dt * 1.5, 1.0)
	var target := c.cruise
	var front_gap := INF
	for o in cars:
		if o == c or o.leaving or c.squeeze > 0.0: continue
		var rel: Vector2 = o.p - c.p
		var ahead := rel.dot(fw)
		if ahead > 0.2 and absf(rel.dot(side)) < 0.75: front_gap = minf(front_gap, ahead - (c.L + o.L) * 0.5)
	c.squeeze = maxf(c.squeeze - dt, 0.0)
	c.stuck = c.stuck + dt if (front_gap < 0.5 and c.speed < 0.1) else 0.0
	if c.stuck > 6.0: c.stuck = 0.0; c.squeeze = 1.5
	# you, in the street in front of it: honk, then stop (careful drivers, or you're fishing, or there
	# hasn't been time to warn you) or slow a little and keep coming
	c.horn_cd = maxf(c.horn_cd - dt, 0.0)
	var in_lane := false
	var fishing_now := fishing != null and fishing.state != "idle"
	if _you_on_foot():
		var you := player.tile_pos()
		var rel := you - c.p
		var ahead := rel.dot(fw)
		in_lane = ahead > 0.0 and ahead < 8.0 and absf(rel.dot(side)) < 0.9
		if in_lane:
			var gap := ahead - c.L * 0.5 - 0.3
			if c.horn_cd <= 0.0 and c.fade > 0.8:
				c.horn_cd = 2.2
				if c.horn_age < 0.0: c.horn_age = 0.0
				Sound.play("horn", clampf(-1.0 - ahead * 1.2, -12.0, -1.0), 0.06)
			if c.careful or fishing_now or _you_busy() or c.horn_age < WARN: front_gap = minf(front_gap, gap)
			else: target = minf(target, c.cruise * 0.75)
	if c.horn_age >= 0.0: c.horn_age += dt
	if not in_lane and c.horn_age > 3.0: c.horn_age = -1.0
	if front_gap < 2.5: target = minf(target, c.cruise * clampf((front_gap - 0.4) / 2.1, 0.0, 1.0))
	var to_turn := c.turn_at - c.along()
	if to_turn < 2.5: target = minf(target, 1.8)
	c.braking = target < c.speed - 0.3
	c.speed = move_toward(c.speed, target, (9.0 if c.braking else 2.5) * dt)
	c.p += fw * c.speed * dt
	c.ang = lerp_angle(c.ang, fw.angle(), minf(1.0, dt * 7.0))
	# drove into you
	if _you_on_foot() and c.speed >= HIT_SPEED and c.horn_age >= WARN and not c.careful and not fishing_now and not _you_busy() \
			and box_hit(player.tile_pos(), 0.32, c.p, c.ang, c.L * 0.5, c.W * 0.5):
		c.speed *= 0.4
		hit_player.emit(c)
	# turn when we reach the lane of the cross street
	if c.along() >= c.turn_at:
		var over := c.along() - c.turn_at
		c.p -= fw * over
		c.d = c.turn_d
		c.p += Vector2(c.d) * over
		c.turn_at = INF
		c.skip_to = c.along() + 1.5
		return
	# look at the tile under the front bumper
	var nose := c.p + fw * (c.L * 0.5 + 0.2)
	var cell := Vector2i(floori(nose.x), floori(nose.y))
	if cell == c.last_cell: return
	c.last_cell = cell
	if not _road(cell.x, cell.y):
		if c.turn_at == INF: c.leaving = true
		return
	if c.turn_at != INF or c.along() < c.skip_to: return
	# a crossing: road carries on to the side, well past this street's width
	var opts := []
	var span_end := -INF
	for d2 in [_right(c.d), -_right(c.d)]:
		var dv: Vector2i = d2
		var open := true
		for k in range(1, 5): open = open and _road(cell.x + dv.x * k, cell.y + dv.y * k)
		if not open: continue
		var probe := cell + dv * 4
		var run := _run(probe.x, probe.y, c.d, 4)
		var cw := run.x + run.y + 1
		if cw < 2 or cw > 3: continue
		var lo: Vector2i = probe - c.d * run.x
		var hi: Vector2i = probe + c.d * run.y
		var centre_pt := (Vector2(lo) + Vector2(hi)) * 0.5 + Vector2(0.5, 0.5)
		var cc := centre_pt.dot(Vector2(c.d))
		var r2 := _right(dv)
		var at := cc + float(r2.x * c.d.x + r2.y * c.d.y) * float(cw) / 4.0
		if at <= c.along() + 0.3: continue
		opts.append([dv, at])
		span_end = maxf(span_end, cc + cw * 0.5)
	if opts.is_empty(): return
	c.skip_to = span_end + 0.5
	var past := c.p + fw * (span_end - c.along() + 1.5)
	if _road(floori(past.x), floori(past.y)) and randf() < 0.55: return
	var pick: Array = opts.pick_random()
	c.turn_d = pick[0]
	c.turn_at = pick[1]

## Does a circle (p, r) touch a box centred at c, turned to ang, with half length hl and half width hw?
static func box_hit(p: Vector2, r: float, c: Vector2, ang: float, hl: float, hw: float) -> bool:
	var rel := (p - c).rotated(-ang)
	var cl := Vector2(clampf(rel.x, -hl, hl), clampf(rel.y, -hw, hw))
	return rel.distance_to(cl) < r

## The colour a driver's car is, for "the red car bumps you".
static func colour_name(c: Color) -> String:
	var names := { "#e2583e": "red", "#f1f1ee": "white", "#2b7ea6": "blue", "#3d4a52": "gray", "#f2b134": "yellow", "#9aa6ad": "silver", "#5bb5a9": "teal", "#7a3b3b": "maroon", "#f4efe4": "cream", "#22313a": "black" }
	for k in names:
		if Color(k).is_equal_approx(c): return names[k]
	return "passing"
