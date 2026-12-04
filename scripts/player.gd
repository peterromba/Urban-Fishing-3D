class_name Player
extends CharacterBody3D
## You: an angler built from simple shapes, walking round town with a third-person camera.
## The fishing code works in 2D tile units like the 2D game, so tile_pos() and face give it the
## same position and facing the 2D player has (face is an angle in the tile plane: x east, y south).

const WALK := 4.2
const RUN := 7.0

var face := PI / 2               # facing, as in the 2D game (PI/2 is south)
var locked := false              # true while fishing: the arrows work the line instead
var fishing_pose := false
var rod_pull := 0                # -1 / 0 / 1 while pulling against a fish
var rod_bend := 0.0
var cast_t := -1.0               # the casting swing, 0..1, or < 0

var model: Node3D
var legs: Array[Node3D] = []
var arms: Array[Node3D] = []
var rod_root: Node3D
var rod_segs: Array[Node3D] = []
var tip: Node3D
var walk_t := 0.0
var step_t := 0.0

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
	floor_snap_length = 0.3
	collision_mask = 3    # buildings and walls (1) and water (2)
	_build_model()
	arm = SpringArm3D.new()
	arm.spring_length = dist
	arm.position = Vector3(0, 1.6, 0)
	arm.collision_mask = 5   # buildings (1) and porch roofs (4), not water
	arm.margin = 0.3
	add_child(arm)
	arm.add_excluded_object(get_rid())
	cam = Camera3D.new(); cam.fov = 60.0; cam.far = 600.0
	arm.add_child(cam)
	cam.current = true
	yaw = -face + PI / 2 + PI   # start behind you
	_apply_cam()

func _mat(c: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = Color(c); m.roughness = 0.8
	return m

func _part(parent: Node3D, mesh: Mesh, col: String, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.material_override = _mat(col); mi.position = pos
	parent.add_child(mi)
	return mi

func _build_model() -> void:
	model = Node3D.new(); add_child(model)
	var skin := "#e0ac85"
	for sx in [-1, 1]:
		var hip := Node3D.new(); hip.position = Vector3(0.13 * sx, 0.85, 0); model.add_child(hip)
		var leg := BoxMesh.new(); leg.size = Vector3(0.17, 0.5, 0.2)
		_part(hip, leg, "#3b6ea5", Vector3(0, -0.22, 0))           # shorts
		var shin := BoxMesh.new(); shin.size = Vector3(0.13, 0.38, 0.14)
		_part(hip, shin, skin, Vector3(0, -0.62, 0))
		var shoe := BoxMesh.new(); shoe.size = Vector3(0.15, 0.08, 0.28)
		_part(hip, shoe, "#f2f2f2", Vector3(0, -0.82, -0.04))
		legs.append(hip)
	var torso := BoxMesh.new(); torso.size = Vector3(0.48, 0.58, 0.28)
	_part(model, torso, "#2a9d8f", Vector3(0, 1.15, 0))            # a teal fishing shirt
	var head := SphereMesh.new(); head.radius = 0.17; head.height = 0.36
	_part(model, head, skin, Vector3(0, 1.62, 0))
	var cap := CylinderMesh.new(); cap.top_radius = 0.16; cap.bottom_radius = 0.18; cap.height = 0.12
	_part(model, cap, "#e2583e", Vector3(0, 1.76, 0))
	var brim := BoxMesh.new(); brim.size = Vector3(0.26, 0.03, 0.18)
	_part(model, brim, "#e2583e", Vector3(0, 1.72, -0.2))
	for sx in [-1, 1]:
		var sh := Node3D.new(); sh.position = Vector3(0.31 * sx, 1.4, 0); model.add_child(sh)
		var a := BoxMesh.new(); a.size = Vector3(0.12, 0.55, 0.13)
		_part(sh, a, skin, Vector3(0, -0.27, 0))
		var sleeve := BoxMesh.new(); sleeve.size = Vector3(0.15, 0.2, 0.16)
		_part(sh, sleeve, "#2a9d8f", Vector3(0, -0.05, 0))
		arms.append(sh)
	# the rod, in the right hand: three segments that bend under load
	rod_root = Node3D.new(); rod_root.position = Vector3(0, -0.52, -0.04); arms[1].add_child(rod_root)
	var handle := CylinderMesh.new(); handle.top_radius = 0.025; handle.bottom_radius = 0.03; handle.height = 0.4
	var h := _part(rod_root, handle, "#2b2b2b", Vector3(0, 0, 0.1)); h.rotation.x = PI / 2
	var parent: Node3D = rod_root
	var lens := [0.8, 0.7, 0.6]
	var z := -0.1
	for i in 3:
		var seg := Node3D.new(); seg.position = Vector3(0, 0, z); parent.add_child(seg)
		var m := CylinderMesh.new(); m.top_radius = 0.012 - i * 0.003; m.bottom_radius = 0.016 - i * 0.003; m.height = lens[i]
		var mi := _part(seg, m, "#c9a227" if i == 0 else "#d8d2c4", Vector3(0, 0, -lens[i] / 2)); mi.rotation.x = PI / 2
		rod_segs.append(seg)
		parent = seg; z = -lens[i]
	tip = Node3D.new(); tip.position = Vector3(0, 0, -lens[2]); parent.add_child(tip)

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

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= e.relative.x * 0.004
		pitch = clampf(pitch - e.relative.y * 0.003, -1.25, 0.15)
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP: dist = maxf(3.0, dist - 0.8)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN: dist = minf(22.0, dist + 0.8)

func _apply_cam() -> void:
	arm.rotation = Vector3(pitch, yaw, 0)
	arm.spring_length = lerpf(arm.spring_length, minf(dist, max_dist), 0.2)

func _physics_process(dt: float) -> void:
	# the right stick turns the camera
	var rs := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if rs.length() > 0.2:
		yaw -= rs.x * dt * 2.6; pitch = clampf(pitch - rs.y * dt * 1.8, -1.25, 0.15)
	_apply_cam()
	var input := Input.get_vector("left", "right", "up", "down")
	var v := Vector2.ZERO
	if not locked and input.length() > 0.05:
		var dir := cam_right() * input.x + cam_fwd() * -input.y
		v = dir.normalized() * minf(1.0, input.length()) * (RUN if Input.is_action_pressed("run") else WALK)
		face = lerp_angle(face, dir.angle(), minf(1.0, dt * 12.0))
	velocity.x = v.x; velocity.z = v.y
	velocity.y = 0.0 if is_on_floor() else velocity.y - 20.0 * dt
	move_and_slide()
	_animate(dt, v.length())

func _animate(dt: float, speed: float) -> void:
	var d := Vector2.from_angle(face)
	model.rotation.y = atan2(-d.x, -d.y)
	if speed > 0.1:
		walk_t += dt * speed * 2.2
		step_t -= dt * speed
		if step_t <= 0: step_t = 1.25; _step_sound()
	else: walk_t = lerpf(walk_t, roundf(walk_t / PI) * PI, minf(1.0, dt * 8.0))
	var sw := sin(walk_t) * minf(1.0, speed / WALK) * 0.6
	legs[0].rotation.x = sw; legs[1].rotation.x = -sw
	if fishing_pose or cast_t >= 0:
		# both hands on the rod, held out in front; the rod tips up, bends with the fish and swings with a pull
		var swing := 0.0
		if cast_t >= 0:
			cast_t += dt * 2.2
			swing = sin(clampf(cast_t, 0, 1) * TAU) * 0.9   # back over the shoulder, then forward
			if cast_t >= 1: cast_t = -1.0
		# (a positive x turn swings an arm forward; the rod's angle is set relative to the arm)
		arms[1].rotation = Vector3(1.0 + swing * 0.5, -rod_pull * 0.35, 0)
		arms[0].rotation = Vector3(0.95, -0.55, 0)
		rod_root.rotation = Vector3(-0.45 + swing, 0, 0)
		var bend := clampf(rod_bend, 0.0, 1.3)
		for i in rod_segs.size():
			if i > 0: rod_segs[i].rotation.x = -bend * (0.25 + 0.15 * i)
	else:
		arms[0].rotation = Vector3(-sw * 0.8, 0, 0)
		arms[1].rotation = Vector3(0.35, 0, 0)
		rod_root.rotation = Vector3(0.8, 0, 0)    # carried tip-up, a little forward
		for i in rod_segs.size():
			if i > 0: rod_segs[i].rotation.x = 0.0

func _step_sound() -> void:
	var p := tile_pos()
	var t := Town.t_at(floori(p.x), floori(p.y))
	var s := "step_sand" if t == Town.T.SAND else "step_wood" if t == Town.T.DOCK else "step_grass" if t in [Town.T.GRASS, Town.T.FAIR, Town.T.BUSH] else "step_hard"
	Sound.play(s, -16.0, 0.12)
