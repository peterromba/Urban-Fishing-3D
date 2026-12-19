class_name Player
extends CharacterBody3D
## You: an angler built from simple shapes, walking round town with a third-person camera, or out on the
## water in the kayak or the skiff (as in the 2D game: K at the edge of a canal, the river or the bay).
## The fishing code works in 2D tile units like the 2D game, so tile_pos() and face give it the
## same position and facing the 2D player has (face is an angle in the tile plane: x east, y south).

const WALK := 4.2
const RUN := 7.0

var face := PI / 2               # facing, as in the 2D game (PI/2 is south)
var cam_lock := false   # C: the camera swings round behind you as you walk forward (the game remembers it)
var locked := false              # true while fishing: the arrows work the line instead
var fishing_pose := false
var rod_pull := 0                # -1 / 0 / 1 while pulling against a fish
var rod_bend := 0.0
var cast_t := -1.0               # the casting swing, 0..1, or < 0

var reeling := false             # turning the reel handle
var rod_state := "idle"          # the fishing state, for the pose
var cast_power := 0.0            # how far the cast is wound up

var model: Node3D
var angler: Angler               # the jointed figure and its poses (angler.gd)
var legs: Array[Node3D] = []
var rod_root: Node3D
var tip: Node3D
var step_t := 0.0

# the boats
const KAYAK_SPEED := 3.3      # m/s, about what the 2D kayak does next to walking
const SKIFF_SPEED := 6.6
var body_shape: CollisionShape3D
var boat_shape: CollisionShape3D
var boat_node: Node3D         # the kayak or skiff you're sitting in
var boat_mode := ""           # "" on foot, or "kayak" / "skiff", what the model is set up for
var paddle: Node3D
var boat_v := Vector2.ZERO    # the boat's speed in m/s, which keeps going for a bit when you stop paddling
var duck := 0.0               # 0 sitting up, 1 lying back to get under a bridge
var paddle_t := 0.0
var stroke_t := 0.0
var wake: CPUParticles3D
var ride_node: Node3D          # the skateboard or bicycle under you
var ride_mode := ""
var ride_v := 0.0             # how fast you're rolling, which carries on a little when you let go
var flashlight: SpotLight3D    # Lou's flashlight: on in the storm drain and after dark

# the camera
var yaw := 0.0
var pitch := -0.42
var dist := 9.0
var max_dist := 99.0          # the camera comes in closer indoors
var arm: SpringArm3D
var cam: Camera3D

func _ready() -> void:
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new(); cap.radius = 0.35; cap.height = 1.75
	cs.shape = cap; cs.position.y = 0.88
	add_child(cs)
	body_shape = cs
	boat_shape = CollisionShape3D.new(); boat_shape.disabled = true; add_child(boat_shape)
	floor_snap_length = 0.3
	collision_mask = 3 | 32    # buildings and walls (1), water (2) and cars (32)
	_build_model()
	arm = SpringArm3D.new()
	arm.spring_length = dist
	arm.position = Vector3(0, 1.6, 0)
	arm.collision_mask = 5   # buildings (1) and porch roofs (4), not water
	arm.margin = 0.3
	add_child(arm)
	arm.add_excluded_object(get_rid())
	cam = Camera3D.new(); cam.fov = float(Settings.v.fov); cam.far = 600.0
	Settings.changed.connect(_on_settings)
	arm.add_child(cam)
	cam.current = true
	yaw = -face + PI / 2 + PI   # start behind you
	_apply_cam()

func _build_model() -> void:
	angler = Angler.new(); add_child(angler)
	model = angler
	legs = angler.hips
	rod_root = angler.rod_root
	tip = angler.tip
	flashlight = angler.flashlight

## Lou's gear on you: the flashlight comes on in the drain and after dark, and you're in waders in the drain.
func set_gear(lamp_on: bool, waders: bool) -> void:
	flashlight.light_energy = move_toward(flashlight.light_energy, 3.0 if lamp_on else 0.0, 0.25)
	flashlight.visible = flashlight.light_energy > 0.01
	angler.pool.light_energy = flashlight.light_energy * 0.35; angler.pool.visible = flashlight.visible
	if waders != angler.bib.visible: angler.set_waders(waders)

## Where you are in 2D tile units, like the 2D player's position.
func tile_pos() -> Vector2: return Vector2(global_position.x, global_position.z) / Game.TS
func set_tile_pos(p: Vector2) -> void: global_position = Vector3(p.x * Game.TS, 0.1, p.y * Game.TS)
func rod_tip() -> Vector3: return tip.global_position

## The camera's flat right and forward directions in the tile plane, for camera-relative controls.
func cam_right() -> Vector2:
	var r := cam.global_transform.basis.x
	return Vector2(r.x, r.z).normalized()
func cam_fwd() -> Vector2:
	var f := -cam.global_transform.basis.z
	return Vector2(f.x, f.z).normalized()

func _on_settings() -> void: cam.fov = float(Settings.v.fov)

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= e.relative.x * 0.004 * Settings.mouse_k()
		pitch = clampf(pitch - e.relative.y * 0.003 * Settings.mouse_k() * Settings.invert_k(), -1.25, 0.15)
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP: dist = maxf(3.0, dist - 0.8)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN: dist = minf(22.0, dist + 0.8)

## A finger dragged on the right of a touch screen turns the camera, like the mouse.
func touch_look(rel: Vector2) -> void:
	yaw -= rel.x * 0.006 * Settings.mouse_k()
	pitch = clampf(pitch - rel.y * 0.005 * Settings.mouse_k() * Settings.invert_k(), -1.25, 0.15)

## Camera lock: while you walk (or paddle) forward the camera swings round behind you, faster the
## harder you push, so you can get about without the mouse. Walking sideways or backward leaves it be.
func _follow_cam(dt: float) -> void:
	if not cam_lock or locked: return
	var fwd := clampf(-Input.get_vector("left", "right", "up", "down").y, 0.0, 1.0)
	if fwd <= 0.0: return
	yaw = lerp_angle(yaw, -face + PI / 2 + PI, minf(1.0, dt * 2.6 * fwd))
	pitch = lerpf(pitch, -0.42, minf(1.0, dt * 1.2 * fwd))

func _apply_cam() -> void:
	arm.rotation = Vector3(pitch, yaw, 0)
	arm.spring_length = lerpf(arm.spring_length, minf(dist, max_dist), 0.2)

func _physics_process(dt: float) -> void:
	# the right stick turns the camera
	var rs := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if rs.length() > 0.2:
		yaw -= rs.x * dt * 2.6 * Settings.pad_k(); pitch = clampf(pitch - rs.y * dt * 1.8 * Settings.pad_k() * Settings.invert_k(), -1.25, 0.15)
	_follow_cam(dt)
	_apply_cam()
	_sync_boat()
	var input := Input.get_vector("left", "right", "up", "down")
	if boat_mode != "": _boat_physics(dt, input); return
	_sync_ride()
	if ride_mode != "": _ride_physics(dt, input); return
	var v := Vector2.ZERO
	if not locked and input.length() > 0.05:
		var dir := cam_right() * input.x + cam_fwd() * -input.y
		v = dir.normalized() * minf(1.0, input.length()) * (RUN if Input.is_action_pressed("run") else WALK)
		if Game.flooded() and Town.inb(floori(tile_pos().x), floori(tile_pos().y)) and Town.floodable[Town.idx(floori(tile_pos().x), floori(tile_pos().y))]:
			v *= 0.6   # wading down Low Street on the king tide
		face = lerp_angle(face, dir.angle(), minf(1.0, dt * 12.0))
	velocity.x = v.x; velocity.z = v.y
	velocity.y = 0.0 if is_on_floor() else velocity.y - 20.0 * dt
	move_and_slide()
	_animate(dt, v.length())

# ---------- the skateboard and the bike ----------
func riding() -> String: return String(Game.S.get("ride", ""))
func set_ride(r: String) -> void: Game.S.ride = r

func _sync_ride() -> void:
	var want := riding() if not in_boat() else ""
	if want == ride_mode: return
	ride_mode = want
	if ride_node: ride_node.queue_free(); ride_node = null
	angler.ride = want; angler.grips = []
	ride_v = 0.0
	if want == "": return
	ride_node = Rides.bicycle() if want == "bike" else Rides.skateboard()
	angler.add_child(ride_node)
	if want == "bike": angler.grips = [ride_node.get_node("Grip0"), ride_node.get_node("Grip1")]

## Rolling: speed builds up and runs down instead of starting and stopping like your feet, the bike
## turns wider than you walk, and you go slower off the pavement (Rides.speed).
func _ride_physics(dt: float, input: Vector2) -> void:
	var p := tile_pos()
	var top := Rides.speed(ride_mode, Town.t_at(floori(p.x), floori(p.y)), Input.is_action_pressed("run"))
	var push := minf(1.0, input.length()) if not locked else 0.0
	if push > 0.05:
		var dir := cam_right() * input.x + cam_fwd() * -input.y
		face = lerp_angle(face, dir.angle(), minf(1.0, dt * (5.0 if ride_mode == "bike" else 7.0)))
		ride_v = move_toward(ride_v, top * push, dt * (5.0 if ride_mode == "bike" else 4.0))
		# a kick with the back foot every so often to keep the board going
		if ride_mode == "skate" and angler.push <= 0.0 and ride_v < top * push * 0.9: angler.push = 1.0
	else:
		ride_v = move_toward(ride_v, 0.0, dt * (4.0 if ride_mode == "bike" else 2.5))
	if ride_v > top: ride_v = move_toward(ride_v, top, dt * 8.0)   # onto grass or sand
	angler.push = maxf(0.0, angler.push - dt * 1.6)
	var v := Vector2.from_angle(face) * ride_v
	velocity.x = v.x; velocity.z = v.y
	velocity.y = 0.0 if is_on_floor() else velocity.y - 20.0 * dt
	move_and_slide()
	# bumped into something: you stop
	var real := Vector2(get_real_velocity().x, get_real_velocity().z).length()
	if ride_v > 1.0 and real < ride_v * 0.3: ride_v = real
	# the wheels roll and the pedals go round
	if ride_mode == "bike":
		angler.pedal += dt * ride_v * (1.0 if push > 0.05 else 0.0) * 1.4
		ride_node.get_node("Crank").rotation.x = -angler.pedal
		for i in 2: ride_node.get_node("Wheel%d" % i).rotation.x -= dt * ride_v / 0.34
	else:
		for w in get_tree().get_nodes_in_group("ride_wheel"): (w as Node3D).rotate_x(-dt * ride_v / 0.028)
	_animate(dt, 0.0)

# ---------- the boats ----------
func in_boat() -> bool: return Game.S.get("boat", false)
func boat_kind() -> String: return String(Game.S.get("boat_kind", "kayak"))

## Sets up the model, the collision and the camera for walking, or for the boat you're in.
func _sync_boat() -> void:
	var want := boat_kind() if in_boat() else ""
	if want == boat_mode: return
	boat_mode = want
	if boat_node: boat_node.queue_free(); boat_node = null
	if paddle: paddle.queue_free(); paddle = null
	if wake: wake.queue_free(); wake = null
	boat_v = Vector2.ZERO
	Sound.set_motor(0.0)
	if want == "":
		body_shape.disabled = false; boat_shape.disabled = true
		collision_mask = 3 | 32
		model.position = Vector3.ZERO; model.rotation = Vector3.ZERO
		for l in legs: l.rotation = Vector3.ZERO
		return
	boat_node = Boats.kayak() if want == "kayak" else Boats.skiff()
	boat_node.position.y = Town3D.WL
	add_child(boat_node)
	# a capsule along the boat, turned with it, so the bow and stern bump the banks
	var cap := CapsuleShape3D.new()
	cap.radius = 0.45 if want == "kayak" else 0.85
	cap.height = 3.5 if want == "kayak" else 4.9
	boat_shape.shape = cap
	boat_shape.position = Vector3(0, cap.radius + 0.02, 0)   # resting on the ground under the water, like your feet
	boat_shape.rotation_order = EULER_ORDER_YXZ
	body_shape.disabled = true; boat_shape.disabled = false
	collision_mask = 8 if want == "kayak" else 16
	if want == "kayak":
		paddle = Boats.paddle(); model.add_child(paddle)
		paddle.position = Vector3(0, 1.12, -0.42)
	else:
		wake = CPUParticles3D.new(); add_child(wake)
		wake.amount = 60; wake.lifetime = 1.8; wake.emitting = false
		var q := QuadMesh.new(); q.size = Vector2(0.6, 0.6)
		var wm := StandardMaterial3D.new(); wm.albedo_color = Color(1, 1, 1, 0.55); wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; wm.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
		q.material = wm; wake.mesh = q
		wake.local_coords = false
		wake.direction = Vector3(0, 0, 1); wake.spread = 25.0
		wake.initial_velocity_min = 0.5; wake.initial_velocity_max = 1.2
		wake.gravity = Vector3.ZERO
		wake.scale_amount_min = 0.6; wake.scale_amount_max = 1.4
		var curve := Curve.new(); curve.add_point(Vector2(0, 0.4)); curve.add_point(Vector2(1, 2.2))
		wake.scale_amount_curve = curve
		var g := Gradient.new(); g.set_color(0, Color(1, 1, 1, 0.8)); g.set_color(1, Color(1, 1, 1, 0))
		wake.color_ramp = g
		wake.particle_flag_align_y = false
		wake.rotation.x = 0.0
	for l in legs: l.rotation = Vector3(PI / 2 - 0.15, 0, 0)

## Paddling or motoring: the boat turns toward where you push, picks up speed and drifts to a stop.
func _boat_physics(dt: float, input: Vector2) -> void:
	var skiff := boat_mode == "skiff"
	var top := (SKIFF_SPEED if skiff else KAYAK_SPEED) * (1.4 if Input.is_action_pressed("run") else 1.0)
	var fwd := Vector2.from_angle(face)
	var push := 0.0
	if not locked and input.length() > 0.05:
		var dir := (cam_right() * input.x + cam_fwd() * -input.y).normalized()
		var diff := wrapf(dir.angle() - face, -PI, PI)
		var turn := (1.5 if skiff else 2.3) * dt
		face += clampf(diff, -turn, turn)
		fwd = Vector2.from_angle(face)
		# full ahead once you're pointing roughly the right way; turn on the spot when it's behind you
		push = minf(1.0, input.length()) * clampf(cos(diff) * 1.2, 0.15, 1.0)
	var want := fwd * top * push
	# the boat carries on the way it's pointing, and slides sideways only a little
	var along := fwd * boat_v.dot(fwd)
	var side := boat_v - along
	side = side.move_toward(Vector2.ZERO, dt * 4.0)
	along = along.move_toward(want, dt * (2.2 if push > 0 else 1.0) * (1.6 if skiff else 1.0))
	boat_v = along + side
	velocity = Vector3(boat_v.x, 0.0 if is_on_floor() else velocity.y - 20.0 * dt, boat_v.y)
	move_and_slide()
	var real := Vector2(get_real_velocity().x, get_real_velocity().z)
	if real.length() < boat_v.length() * 0.5: boat_v = real   # hit the bank
	_animate_boat(dt, boat_v.length(), push)

func _animate_boat(dt: float, speed: float, push: float) -> void:
	var d := Vector2.from_angle(face)
	var yaw_m := atan2(-d.x, -d.y)
	var skiff := boat_mode == "skiff"
	var now := Time.get_ticks_msec() / 1000.0
	# duck right down to get under a bridge
	var low := Boats.under_bridge(tile_pos()) or Boats.under_bridge(tile_pos() + d * 0.9) or Boats.under_bridge(tile_pos() - d * 0.9)
	duck = move_toward(duck, 1.0 if low else 0.0, dt * 3.0)
	boat_node.rotation = Vector3(sin(now * 1.4) * 0.015 - (0.04 if skiff and speed > 3.0 else 0.0), yaw_m, sin(now * 1.1) * 0.02)
	boat_node.position.y = Town3D.WL + sin(now * 1.7) * 0.025
	boat_shape.rotation = Vector3(PI / 2, yaw_m, 0)
	# sit in the boat: the hips on the seat, the legs out in front, leaning back to duck
	var seat := Vector3(0, Town3D.WL + (0.22 if not skiff else 0.5), 0)
	var back := Vector3(0, 0, 0.35 if not skiff else 1.75).rotated(Vector3.UP, yaw_m)
	model.rotation = Vector3(duck * 1.25, yaw_m, 0)
	model.position = seat + back - model.basis * Vector3(0, Angler.HIP_Y, 0)
	# the legs stay flat along the boat however far back you lean
	for l in legs: l.rotation = Vector3(PI / 2 - 0.15 - duck * 1.25, 0, 0)
	if fishing_pose or cast_t >= 0:
		if paddle: paddle.visible = false
		_animate(dt, 0.0, true)
		Sound.set_motor(0.15 if skiff else 0.0)
		if wake: wake.emitting = false
		return
	if paddle: paddle.visible = true
	if skiff:
		# one hand on the tiller, the other on your knee
		_animate(dt, 0.0, true)
		Sound.set_motor(0.15 + 0.85 * clampf(speed / (SKIFF_SPEED * 1.4), 0.0, 1.0))
		wake.emitting = speed > 1.5
		wake.global_position = global_position + Vector3(0, Town3D.WL + 0.05, 0) - Vector3(d.x, 0, d.y) * 2.6
		return
	# the kayak: both hands on the paddle, dipping one blade then the other
	if push > 0.05: paddle_t += dt * 5.0
	var s := sin(paddle_t)
	paddle.rotation = Vector3(0, s * 0.55, -s * 0.45)
	paddle.position = Vector3(0, 1.12, -0.42)
	if duck > 0.3:
		# flat on your back under the bridge, the paddle held on your chest
		paddle.position = Vector3(0, 1.08, -0.3)
	stroke_t -= dt
	if push > 0.05 and stroke_t <= 0.0: stroke_t = PI / 5.0; Sound.play("paddle", -14.0, 0.1)
	if duck > 0.3: paddle.rotation = Vector3.ZERO
	_animate(dt, 0.0, true)

## Where each boat can go in from here, from the 2D game's launch rules: [water spot, kind], or null.
## A boat you left close by, or one you're carrying (the kayak) at the edge of a canal, the river or the bay.
func launch_spot() -> Variant:
	if in_boat() or not Boats.has_boat(): return null
	var pk := Boats.parked()
	var here := tile_pos()
	var best = null
	var bd := 2.6
	for kind in pk:
		if not Game.S.gear.has(kind): continue
		var v: Array = pk[kind]
		var dd := Vector2(float(v[0]), float(v[1])).distance_to(here)
		if dd < bd: bd = dd; best = [Vector2(float(v[3]), float(v[4])), kind]
	if best != null: return best
	return _edge_spot(Game.S.gear.has("kayak") and not pk.has("kayak"), Game.S.gear.has("skiff") and not pk.has("skiff"))

func _edge_spot(free_k: bool, free_s: bool) -> Variant:
	if not (free_k or free_s): return null
	var here := tile_pos()
	var best = null
	var bd := 1.9
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var x := floori(here.x) + dx
			var y := floori(here.y) + dy
			if not Town.inb(x, y) or Town.tile[Town.idx(x, y)] != Town.T.WATER: continue
			var reg: int = Town.region[Town.idx(x, y)]
			var kind := "skiff" if free_s and reg in Town.launch_s else "kayak" if free_k and reg in Town.launch_k else ""
			if kind == "": continue
			var dd := Vector2(x + 0.5, y + 0.5).distance_to(here)
			if dd < bd: bd = dd; best = [Vector2(x + 0.5, y + 0.5), kind]
	return best

## The bank or dock you could step out onto, or null.
func beach_spot() -> Variant:
	if not in_boat() or Boats.under_bridge(tile_pos()): return null
	var here := tile_pos()
	var best = null
	var bd := 2.1 if boat_kind() == "skiff" else 1.8
	for dy in range(-3, 4):
		for dx in range(-3, 4):
			var x := floori(here.x) + dx
			var y := floori(here.y) + dy
			if not Town.inb(x, y): continue
			var t := Town.t_at(x, y)
			if Town.is_water_t(t) or t in Town.BLOCK or Town.in_bridge(x, y) or t in [Town.T.GRATE, Town.T.PGATE, Town.T.HGATE]: continue
			var dd := Vector2(x + 0.5, y + 0.5).distance_to(here)
			if dd < bd: bd = dd; best = Vector2(x + 0.5, y + 0.5)
	return best

## K: get in, or get out. Returns what to tell you, or "" if there's nowhere to do it here.
func toggle_boat() -> String:
	if in_boat():
		var b = beach_spot()
		if b == null: return ""
		var w := tile_pos()
		if boat_kind() == "skiff": Boats.parked()["skiff"] = [w.x, w.y, face, w.x, w.y]
		else:
			# drag the kayak up onto the bank and leave it lying along the edge beside you
			var dir: Vector2 = (b - w).normalized()
			var k: Vector2 = b + dir.orthogonal() * 1.0
			var kx := floori(k.x)
			var ky := floori(k.y)
			if not Town.inb(kx, ky) or Town.is_water_t(Town.t_at(kx, ky)) or Town.t_at(kx, ky) in Town.BLOCK: k = b - dir.orthogonal() * 1.0
			Boats.parked()["kayak"] = [k.x, k.y, dir.orthogonal().angle(), w.x, w.y]
		var kind := boat_kind()
		Game.S.boat = false
		set_tile_pos(b)
		face = (b - w).angle()
		return "You tie up the skiff and hop off." if kind == "skiff" else "You drag the kayak up the bank."
	var l = launch_spot()
	if l == null: return ""
	var pk := Boats.parked()
	var spot: Vector2 = l[0]
	if pk.has(l[1]):
		var v: Array = pk[l[1]]
		# the skiff points the way you tied it up; the kayak goes in off the bank
		face = float(v[2]) if l[1] == "skiff" else (spot - tile_pos()).angle()
		pk.erase(l[1])
	else: face = (spot - tile_pos()).angle()
	Game.S.boat = true; Game.S.boat_kind = l[1]
	set_tile_pos(spot)
	_sync_boat()
	return "The outboard coughs twice and catches. Steer with WASD, Shift for full throttle. K at a dock or bank to get off." if l[1] == "skiff" else "You push off. Paddle with WASD, Shift to dig in. Duck under the bridges. K at the bank to get out."

## Leaves the boat where it is and puts you on land at p (getting busted, a new game).
func force_land(p: Vector2) -> void:
	if in_boat():
		var w := tile_pos()
		Boats.parked()[boat_kind()] = [w.x, w.y, face, w.x, w.y]
		Game.S.boat = false
	set_tile_pos(p)
	_sync_boat()

## How far away a parked boat has to be before you can pay to have it brought to you, in tiles, and what it costs.
const FETCH_MIN := 12.0
const FETCH_FEE := { "kayak": 10, "skiff": 25 }

## The water you could have a far-off parked boat brought to, and which boat: [water spot, kind, fee].
func fetch_spot() -> Variant:
	if in_boat() or launch_spot() != null: return null
	var pk := Boats.parked()
	var far := {}
	for kind in ["kayak", "skiff"]:
		if Game.S.gear.has(kind) and pk.has(kind):
			var v: Array = pk[kind]
			if Vector2(float(v[0]), float(v[1])).distance_to(tile_pos()) > FETCH_MIN: far[kind] = true
	if far.is_empty(): return null
	var s = _edge_spot(far.has("kayak"), far.has("skiff"))
	if s == null: return null
	return [s[0], s[1], int(FETCH_FEE[s[1]])]

## Pay to have that boat brought here and get in it. Returns what to tell you.
func fetch_boat() -> String:
	var f = fetch_spot()
	if f == null: return ""
	var bn := "skiff" if f[1] == "skiff" else "kayak"
	if int(Game.S.cash) < int(f[2]): return "Having the %s brought here costs %s. You don't have enough cash." % [bn, Game.money(f[2])]
	Game.S.cash -= int(f[2])
	Boats.parked().erase(f[1])
	Game.S.min += 20.0
	face = (Vector2(f[0]) - tile_pos()).angle()
	Game.S.boat = true; Game.S.boat_kind = f[1]
	set_tile_pos(f[0])
	_sync_boat()
	if f[1] == "skiff": return "Paid %s. A marina hand runs the skiff around and leaves it running for you." % Game.money(f[2])
	return "Paid %s. Somebody from Lou's drives the kayak over on a truck roof and slides it in for you." % Game.money(f[2])

func _animate(dt: float, speed: float, seated := false) -> void:
	var d := Vector2.from_angle(face)
	if not seated: model.rotation.y = atan2(-d.x, -d.y)
	if not seated and speed > 0.1:
		step_t -= dt * speed
		if step_t <= 0: step_t = 1.25; _step_sound()
	if cast_t >= 0:
		cast_t += dt * 2.0
		if cast_t >= 1: cast_t = -1.0
	angler.speed = 0.0 if seated else speed
	angler.running = speed > WALK + 0.5
	angler.seated = seated
	angler.state = rod_state if fishing_pose else "idle"
	angler.cast_t = cast_t
	angler.power = cast_power
	angler.rod_pull = rod_pull
	angler.rod_bend = rod_bend
	angler.reeling = reeling
	angler.paddle = paddle if paddle and paddle.visible else null
	angler.paddle_s = sin(paddle_t)
	angler.tiller = seated and boat_mode == "skiff" and not (fishing_pose or cast_t >= 0)
	angler.animate(dt)

func _step_sound() -> void:
	var p := tile_pos()
	var t := Town.t_at(floori(p.x), floori(p.y))
	var s := "step_sand" if t == Town.T.SAND else "step_wood" if t == Town.T.DOCK else "step_grass" if t in [Town.T.GRASS, Town.T.FAIR, Town.T.BUSH] else "step_hard"
	Sound.play(s, -16.0, 0.12)
