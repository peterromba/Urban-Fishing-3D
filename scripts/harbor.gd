class_name Harbor
extends Node3D
## The boats tied up at Mullet Bay Marina, from the 2D game's harbor.gd. Now and then, by day, one
## backs out of its slip and heads out: across Mullet Bay to the east or west, or straight out offshore.
## A while later it comes back and ties up again. A boat under way sounds its horn when your kayak or
## skiff is in its path, slows a little and keeps coming; stay in its way and it rolls you over
## (main.gd handles that). It never hits you without blowing the horn first, it waits for you while it's
## easing in and out of its slip, and if you sit in its way for a while it swings out around you.
## Positions are 2D tile units, like the rest of the game logic.

signal hit_player(boat)

const TS := Game.TS
const WL := Town3D.WL
## The marina's boats: [slip x, slip y, colour, kind, what the 2D game calls it].
const SLIPS := [[94.0, 161.6, "#f4f1ea", "center", "center console"], [99.0, 161.5, "#dfe9f0", "cabin", "cabin cruiser"],
	[104.0, 161.7, "#f4f1ea", "center", "fishing boat"], [109.0, 161.5, "#f2e6c9", "cabin", "cabin cruiser"]]
const HL := 1.6          # half length and half width of a hull, in tiles
const HW := 0.6
const CRUISE := 3.0
const SLOW := 1.1        # backing out, or easing into the slip
const OUT_Y := 167.0     # where a boat backing out stops and turns
const LANE_Y := 168.5    # the line boats take across the bay
const WARN := 1.3
const HIT_SPEED := 1.5

var player: Player
var fishing: Fishing
var busy := Callable()
var boats: Array = []
var leave_t := 0.0
var test_go := false
var test_route := -1
var test_hold := false

class Boat extends Node3D:
	var slip := Vector2.ZERO
	var what := "boat"
	var centre := Vector2.ZERO
	var heading := -PI / 2      # the way the bow points (north, into the slip)
	var speed := 0.0
	var state := "moored"       # moored, out, away, back
	var route: Array = []       # [point, reverse, speed] legs still to go
	var out_route: Array = []
	var reverse := false
	var away_t := 0.0
	var horn_age := -1.0
	var horn_cd := 0.0
	var waiting := false
	var wait_t := 0.0
	var body: StaticBody3D
	var wake: GPUParticles3D

	func out_of_sight() -> bool: return state == "away"

func setup(boats_node: Boats) -> void:
	if Town.level != 0: return   # the marina's boats are in Port Mullet
	for s in SLIPS:
		var b := Boat.new()
		b.slip = Vector2(s[0], s[1])
		b.centre = b.slip
		b.what = s[4]
		b.add_child(boats_node.moored_model(s[2], s[3]))
		# you bump into it in your own boat
		b.body = StaticBody3D.new(); b.body.collision_layer = 8 | 16; b.body.collision_mask = 0
		var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(2.4, 3.0, 6.4)
		cs.shape = bx; cs.position.y = 1.35; b.body.add_child(cs); b.add_child(b.body)
		b.wake = _wake(); b.add_child(b.wake)
		add_child(b)
		boats.append(b)
	leave_t = randf_range(25.0, 70.0)

func _wake() -> GPUParticles3D:
	var w := GPUParticles3D.new()
	w.amount = 80; w.lifetime = 2.2; w.local_coords = false; w.emitting = false
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 0, 1); pm.spread = 25.0
	pm.initial_velocity_min = 0.4; pm.initial_velocity_max = 1.0; pm.gravity = Vector3.ZERO
	pm.scale_min = 0.8; pm.scale_max = 1.6
	var g := Gradient.new(); g.colors = PackedColorArray([Color(1, 1, 1, 0.6), Color(1, 1, 1, 0)])
	var gt := GradientTexture1D.new(); gt.gradient = g; pm.color_ramp = gt
	w.process_material = pm
	var q := QuadMesh.new(); q.size = Vector2(0.5, 0.5); q.orientation = PlaneMesh.FACE_Y
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true; m.albedo_color = Color(0.95, 0.97, 1.0)
	q.material = m; w.draw_pass_1 = q
	w.position = Vector3(0, 0.05, 3.4)
	return w

## The way out from a slip: back out, then across the bay one way or the other, or out to sea.
func _route_out(b: Boat) -> Array:
	var x := b.slip.x
	var legs := [[Vector2(x, OUT_Y), true, SLOW]]
	match test_route if test_route >= 0 else randi() % 3:
		0: legs.append_array([[Vector2(x - 7.0, LANE_Y), false, CRUISE], [Vector2(-5.0, LANE_Y + randf_range(-0.4, 0.6)), false, CRUISE]])
		1: legs.append_array([[Vector2(minf(x + 4.0, 112.0), LANE_Y), false, CRUISE], [Vector2(Town.MW + 5.0, LANE_Y + randf_range(-0.4, 0.6)), false, CRUISE]])
		_: legs.append_array([[Vector2(x - 3.0, 172.0), false, CRUISE], [Vector2(x - 6.0 + randf_range(-4, 4), Town.MH + 5.0), false, CRUISE]])
	return legs

## And back in: the same way, turned around, ending bow first in the slip.
func _route_in(b: Boat, from: Array) -> Array:
	var legs := []
	for i in range(from.size() - 2, 0, -1): legs.append([from[i][0], false, CRUISE])
	legs.append([Vector2(b.slip.x, OUT_Y + 0.5), false, CRUISE * 0.6])
	legs.append([b.slip, false, SLOW])
	return legs

func update(dt: float) -> void:
	dt = minf(dt, 0.05)
	if player == null or boats.is_empty(): return
	var h := Game.hour()
	var any_out := boats.any(func(o): return o.state != "moored")
	leave_t -= dt
	if (leave_t <= 0.0 or test_go) and not any_out and (test_go or (h >= 6.5 and h < 19.5)):
		var b: Boat = boats[0] if test_go else boats.pick_random()
		test_go = false
		b.route = _route_out(b)
		b.out_route = b.route.duplicate(true)
		b.state = "out"
		leave_t = randf_range(70.0, 160.0)
	var t := Time.get_ticks_msec() / 1000.0
	for i in boats.size():
		var b: Boat = boats[i]
		if not test_hold: _run(b, dt)
		b.visible = b.state != "away"
		b.position = Vector3(b.centre.x * TS, WL + sin(t * 1.1 + i) * 0.035, b.centre.y * TS)
		b.rotation = Vector3(-0.04 if b.speed > 2.0 else 0.0, -(b.heading + PI / 2), sin(t * 1.3 + i) * 0.02)
		b.wake.emitting = b.speed > 1.0 and not b.reverse
		b.body.process_mode = Node.PROCESS_MODE_INHERIT if b.visible else Node.PROCESS_MODE_DISABLED

func _run(b: Boat, dt: float) -> void:
	match b.state:
		"moored":
			b.speed = 0.0; b.horn_age = -1.0
			b.heading = -PI / 2
			b.centre = b.slip
			return
		"away":
			b.away_t -= dt
			if b.away_t <= 0.0:
				var out: Array = b.out_route
				b.centre = out[-1][0]
				b.heading = (out[-2][0] - b.centre).angle()
				b.route = _route_in(b, out)
				b.state = "back"
			return
	if b.route.is_empty():
		if b.state == "out": b.state = "away"; b.away_t = randf_range(40.0, 110.0)
		else: b.state = "moored"
		return
	var leg: Array = b.route[0]
	var to: Vector2 = leg[0] - b.centre
	b.reverse = leg[1]
	var target: float = leg[2]
	if not b.reverse:
		var want := to.angle()
		var diff := absf(angle_difference(b.heading, want))
		b.heading = rotate_toward(b.heading, want, 0.9 * dt)
		if diff > PI / 2: target *= 0.2
		elif diff > 0.4: target *= 0.6
	# what's in the way: your kayak or skiff
	b.waiting = false
	var mv := Vector2.from_angle(b.heading) * (-1.0 if b.reverse else 1.0)
	b.horn_cd = maxf(b.horn_cd - dt, 0.0)
	var in_path := false
	var you_busy: bool = (busy.is_valid() and busy.call()) or (fishing != null and fishing.state in ["bite", "reel", "lift"])
	if player.in_boat():
		var you := player.tile_pos()
		var look := mv if b.reverse or to.length() < 0.5 else to.normalized()
		var rel := you - b.centre
		var ahead := rel.dot(look)
		var lat := absf(rel.dot(look.orthogonal()))
		in_path = ahead > 0.0 and ahead < 10.0 and lat < 1.7
		if in_path:
			if b.horn_cd <= 0.0 and (target >= CRUISE * 0.5 or ahead < HL + 3.0):
				b.horn_cd = 3.0
				if b.horn_age < 0.0: b.horn_age = 0.0
				Sound.play("boathorn", clampf(-2.0 - b.centre.distance_to(you) * 0.8, -14.0, -2.0), 0.02)
			var close := ahead - HL - (1.0 if player.boat_kind() == "skiff" else 0.8)
			var warned := b.horn_age >= WARN and not you_busy
			if close < 2.0 and (target < CRUISE * 0.5 or not warned):
				target = 0.0; b.waiting = true
			elif warned: target = minf(target, CRUISE * 0.8)
			# you've been sitting in its way a while (fishing, say): it swings out around you
			if b.waiting and b.wait_t > 5.0 and not b.reverse:
				b.wait_t = 0.0
				var sd := -1.0 if rel.dot(mv.orthogonal()) > 0.0 else 1.0
				for k in [3.5, 5.0]:
					var around: Vector2 = b.centre + mv * 3.0 + mv.orthogonal() * sd * k
					if Boats.boatable(floori(around.x), floori(around.y), "skiff"):
						b.route.insert(0, [around + mv * 3.0, false, CRUISE * 0.6])
						b.route.insert(0, [around, false, CRUISE * 0.6])
						break
	b.wait_t = b.wait_t + dt if b.waiting else 0.0
	if b.horn_age >= 0.0: b.horn_age += dt
	if not in_path and b.horn_age > 3.0: b.horn_age = -1.0
	b.speed = move_toward(b.speed, target, (3.0 if target < b.speed else 1.2) * dt)
	b.centre += mv * b.speed * dt
	if to.length() < (0.15 if b.route.size() == 1 else 0.7):
		if b.route.size() == 1 and b.state == "back": b.centre = leg[0]
		b.route.remove_at(0)
	# ran into you
	if player.in_boat() and b.speed >= HIT_SPEED and b.horn_age >= WARN and not you_busy \
			and Traffic.box_hit(player.tile_pos(), 0.75 if player.boat_kind() == "skiff" else 0.55, b.centre, b.heading, HL, HW):
		b.speed = 0.6
		hit_player.emit(b)
