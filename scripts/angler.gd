class_name Angler
extends Node3D
## You, the angler: a jointed low-poly figure (hips, spine, chest, head, shoulders, elbows, wrists, hips,
## knees and ankles) holding a spinning rod with a working reel, and the poses that move it: walking and
## running, carrying the rod, the wind-up and the cast, holding the rod out in front, cranking the reel,
## the hookset, leaning back into a fight and lifting the fish out. The left hand finds the reel handle
## or the rod butt (or the paddle) by two-bone IK, so it stays on whatever it's holding.
##
## Forward is -Z. A positive x turn swings a limb forward (and tips the rod up); the hips are 0.85 m up.

const HIP_Y := 0.85
const UPPER := 0.29    # shoulder to elbow
const FORE := 0.27     # elbow to the middle of the hand
const THIGH := 0.41
const SHIN := 0.34

const SKIN := "#e0ac85"
const SHIRT := "#2a9d8f"
const SHORTS := "#3b6ea5"
const WADERS := "#4a5a3a"

# the joints
var pelvis: Node3D
var spine: Node3D
var chest: Node3D
var head: Node3D
var shoulders: Array[Node3D] = []   # [left, right]
var elbows: Array[Node3D] = []
var hands: Array[Node3D] = []
var hips: Array[Node3D] = []
var knees: Array[Node3D] = []
var ankles: Array[Node3D] = []
# the rod and reel
var rod_root: Node3D
var rod_segs: Array[Node3D] = []
var tip: Node3D
var butt: Node3D
var crank: Node3D
var knob: Node3D
var bail: Node3D
var flashlight: SpotLight3D
# waders: the legs and boots change colour and a bib with braces goes on
var leg_mats: Array[StandardMaterial3D] = []
var shoe_mats: Array[StandardMaterial3D] = []
var seat_mat: StandardMaterial3D
var bib: Node3D

# what the player is doing, set every frame
var speed := 0.0
var running := false
var seated := false
var state := "idle"       # the fishing state, as in fishing.gd
var cast_t := -1.0        # 0..1 through the cast after you let go
var power := 0.0          # how far the cast is wound up
var windup_t := 0.0       # how long you've been winding up, for the slow rock back and forth
var rod_pull := 0
var rod_bend := 0.0
var reeling := false
var paddle: Node3D        # the kayak paddle, when the hands should be on it
var paddle_s := 0.0
var tiller := false       # the skiff: right hand back on the tiller

var walk_t := 0.0
var crank_a := 0.0
var hook_t := 0.0
var breath := 0.0
var left_ik := 0.0        # how much the left hand is following its IK target
var _last_state := "idle"

func _mat(c: String, rough := 0.8) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = Color(c); m.roughness = rough
	return m

func _mesh(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.material_override = mat
	mi.position = pos; mi.rotation = rot; mi.scale = scl
	parent.add_child(mi)
	return mi

func _cap(r: float, h: float) -> CapsuleMesh:
	var c := CapsuleMesh.new(); c.radius = r; c.height = maxf(h, r * 2.0 + 0.001); c.radial_segments = 14; c.rings = 4
	return c

func _sph(r: float, hemi := false) -> SphereMesh:
	var s := SphereMesh.new(); s.radius = r; s.height = r * (1.0 if hemi else 2.0); s.is_hemisphere = hemi
	s.radial_segments = 16; s.rings = 8
	return s

func _cyl(r0: float, r1: float, h: float, seg := 12) -> CylinderMesh:
	var c := CylinderMesh.new(); c.top_radius = r0; c.bottom_radius = r1; c.height = h; c.radial_segments = seg; c.rings = 1
	return c

func _box(s: Vector3) -> BoxMesh:
	var b := BoxMesh.new(); b.size = s
	return b

func _joint(parent: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new(); n.position = pos; parent.add_child(n)
	return n

func _ready() -> void:
	var skin := _mat(SKIN, 0.7)
	var shirt := _mat(SHIRT)
	var shirt_lt := _mat("#4fb8aa")
	var dark := _mat("#2b2b2b", 0.5)
	pelvis = _joint(self, Vector3(0, HIP_Y, 0))
	# shorts: a rounded seat, and a belt
	seat_mat = _mat(SHORTS)
	_mesh(pelvis, _cap(0.17, 0.42), seat_mat, Vector3(0, -0.02, 0), Vector3(0, 0, PI / 2), Vector3(0.9, 1, 0.78))
	_mesh(pelvis, _cyl(0.175, 0.18, 0.05, 16), _mat("#5a3f2a"), Vector3(0, 0.1, 0), Vector3.ZERO, Vector3(1.08, 1, 0.82))
	_mesh(pelvis, _box(Vector3(0.07, 0.05, 0.02)), _mat("#c9b27a", 0.3), Vector3(0, 0.1, -0.15))
	for sx in [-1, 1]:
		var hip := _joint(pelvis, Vector3(0.105 * sx, -0.02, 0))
		var short := _mat(SHORTS)
		_mesh(hip, _cap(0.085, 0.34), short, Vector3(0, -0.14, 0))                 # the shorts leg
		var knee := _joint(hip, Vector3(0, -THIGH, 0))
		var shin := _mat(SKIN, 0.7)
		_mesh(hip, _cap(0.058, 0.2), shin, Vector3(0, -0.33, 0))                   # the bit of thigh below the shorts
		_mesh(knee, _cap(0.054, SHIN + 0.06), shin, Vector3(0, -SHIN / 2, 0))
		_mesh(knee, _cyl(0.05, 0.05, 0.05), _mat("#f2f2f2"), Vector3(0, -SHIN + 0.04, 0))   # a sock
		var ankle := _joint(knee, Vector3(0, -SHIN, 0))
		var shoe := _mat("#f2f2f2", 0.6)
		_mesh(ankle, _cap(0.06, 0.27), shoe, Vector3(0, -0.035, -0.05), Vector3(PI / 2, 0, 0), Vector3(1.05, 1, 0.75))
		_mesh(ankle, _box(Vector3(0.12, 0.022, 0.27)), _mat("#3a3d41"), Vector3(0, -0.075, -0.05))   # the sole
		_mesh(ankle, _box(Vector3(0.122, 0.02, 0.05)), _mat("#e2583e"), Vector3(0, -0.03, 0.02))       # a stripe
		hips.append(hip); knees.append(knee); ankles.append(ankle)
		leg_mats.append(short); leg_mats.append(shin); shoe_mats.append(shoe)
	spine = _joint(pelvis, Vector3(0, 0.1, 0))
	# the shirt: a barrel of a chest over a softer belly, untucked, with a collar, buttons and a pocket
	_mesh(spine, _cap(0.2, 0.5), shirt, Vector3(0, 0.2, 0), Vector3.ZERO, Vector3(1.12, 1, 0.74))
	_mesh(spine, _cyl(0.205, 0.215, 0.12, 16), shirt, Vector3(0, 0.0, 0), Vector3.ZERO, Vector3(1.1, 1, 0.8))
	chest = _joint(spine, Vector3(0, 0.42, 0))
	_mesh(chest, _cap(0.13, 0.5), shirt, Vector3(0, -0.06, 0), Vector3(0, 0, PI / 2), Vector3(0.85, 1, 0.75))   # the shoulders
	for sx in [-1, 1]:
		_mesh(chest, _box(Vector3(0.08, 0.018, 0.06)), shirt_lt, Vector3(0.05 * sx, 0.045, -0.095), Vector3(0.35, 0, -0.3 * sx))   # collar
	for i in 4: _mesh(chest, _sph(0.011), _mat("#f2efe6"), Vector3(0, -0.05 - i * 0.09, -0.152 + i * 0.004))     # buttons
	_mesh(chest, _box(Vector3(0.09, 0.09, 0.01)), shirt_lt, Vector3(-0.1, -0.1, -0.142))                        # pocket
	_mesh(chest, _box(Vector3(0.02, 0.06, 0.008)), _mat("#e2583e"), Vector3(-0.08, -0.07, -0.15))              # a pencil in it
	# chest waders: a bib and braces, only in the storm drain
	bib = Node3D.new(); spine.add_child(bib); bib.visible = false
	var wm := _mat(WADERS, 0.5)
	_mesh(bib, _box(Vector3(0.3, 0.3, 0.02)), wm, Vector3(0, 0.14, -0.155))
	_mesh(bib, _cyl(0.212, 0.222, 0.3, 16), wm, Vector3(0, 0.08, 0), Vector3.ZERO, Vector3(1.12, 1, 0.82))
	for sx in [-1, 1]:
		_mesh(bib, _box(Vector3(0.035, 0.36, 0.015)), wm, Vector3(0.11 * sx, 0.34, -0.15), Vector3(0, 0, 0.12 * sx))
		_mesh(bib, _box(Vector3(0.035, 0.42, 0.015)), wm, Vector3(0.11 * sx, 0.32, 0.13), Vector3(0, 0, -0.12 * sx))
	# the head: neck, face, ears, a moustache, sunburnt nose, and Lou's cap over shaggy hair
	_mesh(chest, _cyl(0.055, 0.06, 0.12), skin, Vector3(0, 0.08, 0))
	head = _joint(chest, Vector3(0, 0.13, 0))
	_mesh(head, _sph(0.145), skin, Vector3(0, 0.12, 0), Vector3.ZERO, Vector3(0.95, 1.08, 1.0))
	_mesh(head, _sph(0.1), skin, Vector3(0, 0.04, -0.04), Vector3.ZERO, Vector3(1.05, 0.8, 1.0))                 # jaw
	for sx in [-1, 1]:
		_mesh(head, _sph(0.04), skin, Vector3(0.138 * sx, 0.11, 0.0), Vector3.ZERO, Vector3(0.45, 1, 0.8))       # ear
		_mesh(head, _sph(0.019), _mat("#f7f3ea", 0.4), Vector3(0.05 * sx, 0.13, -0.132), Vector3.ZERO, Vector3(1, 0.85, 0.5))
		_mesh(head, _sph(0.011), _mat("#1f2326", 0.3), Vector3(0.05 * sx, 0.13, -0.141))                         # eyes
		_mesh(head, _box(Vector3(0.05, 0.012, 0.012)), _mat("#4a3426"), Vector3(0.05 * sx, 0.162, -0.137), Vector3(0, 0, -0.12 * sx))
		_mesh(head, _sph(0.025), _mat("#6b4a33"), Vector3(0.022 * sx, 0.055, -0.13), Vector3(0, 0, 0.5 * sx), Vector3(1.4, 0.55, 0.6))   # moustache
	_mesh(head, _sph(0.026), _mat("#e89a7a", 0.6), Vector3(0, 0.1, -0.15), Vector3.ZERO, Vector3(0.8, 1.0, 1.0))  # nose
	_mesh(head, _box(Vector3(0.045, 0.008, 0.01)), _mat("#8a4d3e"), Vector3(0, 0.03, -0.141))                    # mouth
	var hair := _mat("#5a3f2a", 0.9)
	_mesh(head, _sph(0.152, true), hair, Vector3(0, 0.1, 0.02), Vector3(1.75, 0, 0), Vector3(1.0, 1.0, 0.85))    # the back of the head
	var red := _mat("#e2583e", 0.7)
	_mesh(head, _sph(0.16, true), red, Vector3(0, 0.19, 0.005), Vector3.ZERO, Vector3(1.0, 0.75, 1.04))       # the crown of the cap
	_mesh(head, _cyl(0.155, 0.157, 0.035, 18), red, Vector3(0, 0.2, 0.005), Vector3.ZERO, Vector3(1.0, 1, 1.04))
	_mesh(head, _cyl(0.12, 0.12, 0.014, 18), red, Vector3(0, 0.188, -0.15), Vector3(0.06, 0, 0), Vector3(0.95, 1, 0.75))   # the brim
	_mesh(head, _sph(0.018), red, Vector3(0, 0.31, 0.005))
	flashlight = SpotLight3D.new(); flashlight.position = Vector3(0.0, 0.225, -0.19); flashlight.rotation.x = -0.3
	flashlight.spot_range = 18.0; flashlight.spot_angle = 28.0; flashlight.spot_attenuation = 0.8
	flashlight.light_color = Color(1.0, 0.95, 0.82); flashlight.light_energy = 0.0; flashlight.shadow_enabled = true
	head.add_child(flashlight)
	_mesh(head, _cyl(0.02, 0.024, 0.06), dark, Vector3(0.0, 0.225, -0.16), Vector3(PI / 2, 0, 0))               # the lamp on the cap
	# the arms: short sleeves, bare forearms, hands with a thumb
	for sx in [-1, 1]:
		var sh := _joint(chest, Vector3(0.235 * sx, -0.04, 0))
		_mesh(sh, _cap(0.082, 0.22), shirt, Vector3(0, -0.06, 0))                                               # sleeve
		_mesh(sh, _cap(0.055, UPPER + 0.05), skin, Vector3(0, -UPPER / 2 - 0.01, 0))
		var el := _joint(sh, Vector3(0, -UPPER, 0))
		_mesh(el, _cap(0.05, FORE + 0.04), skin, Vector3(0, -FORE / 2 + 0.01, 0), Vector3.ZERO, Vector3(1, 1, 0.92))
		if sx < 0: _mesh(el, _cyl(0.05, 0.05, 0.03), _mat("#2b2b2b", 0.4), Vector3(0, -FORE + 0.06, 0))         # a watch
		var hd := _joint(el, Vector3(0, -FORE, 0))
		_mesh(hd, _sph(0.052), skin, Vector3(0, -0.01, 0), Vector3.ZERO, Vector3(0.75, 1.05, 1.0))                  # fist
		_mesh(hd, _cap(0.018, 0.07), skin, Vector3(-0.03 * sx, 0.0, -0.035), Vector3(0.6, 0, 0))                     # thumb
		shoulders.append(sh); elbows.append(el); hands.append(hd)
	_build_rod()

## A spinning rod: cork grip and butt, a reel hanging under it with a spool, bail and a handle that
## turns, a graphite blank in three bending sections with line guides, and a tip-top.
func _build_rod() -> void:
	rod_root = _joint(hands[1], Vector3(0, -0.01, 0))
	var cork := _mat("#b8875a", 0.9)
	var blank := _mat("#1d3b53", 0.35)
	var metal := _mat("#9aa0a6", 0.3); metal.metallic = 0.6
	_mesh(rod_root, _cyl(0.019, 0.021, 0.3), cork, Vector3(0, 0, 0.12), Vector3(PI / 2, 0, 0))     # rear grip
	_mesh(rod_root, _cyl(0.024, 0.024, 0.03), _mat("#2b2b2b", 0.5), Vector3(0, 0, 0.28), Vector3(PI / 2, 0, 0))   # butt cap
	_mesh(rod_root, _cyl(0.016, 0.018, 0.12), cork, Vector3(0, 0, -0.14), Vector3(PI / 2, 0, 0))     # fore grip
	_mesh(rod_root, _cyl(0.017, 0.017, 0.1), metal, Vector3(0, 0, -0.04), Vector3(PI / 2, 0, 0))     # reel seat
	butt = _joint(rod_root, Vector3(0, 0, 0.24))
	# the reel, hanging under the seat on its stem
	var reel := _joint(rod_root, Vector3(0, -0.02, -0.04))
	var rbody := _mat("#2e3338", 0.35); rbody.metallic = 0.4
	_mesh(reel, _box(Vector3(0.014, 0.07, 0.02)), rbody, Vector3(0, -0.035, 0))                            # stem
	_mesh(reel, _cyl(0.03, 0.034, 0.06, 14), rbody, Vector3(0, -0.085, 0.01), Vector3(PI / 2, 0, 0))        # gearbox
	_mesh(reel, _cyl(0.034, 0.034, 0.04, 16), _mat("#c9a227", 0.3), Vector3(0, -0.085, -0.035), Vector3(PI / 2, 0, 0))   # spool
	_mesh(reel, _cyl(0.031, 0.031, 0.042, 16), _mat("#e8e8e0", 0.6), Vector3(0, -0.085, -0.036), Vector3(PI / 2, 0, 0))  # line on it
	bail = _joint(reel, Vector3(0, -0.085, -0.04))
	var tor := TorusMesh.new(); tor.inner_radius = 0.036; tor.outer_radius = 0.041; tor.rings = 16; tor.ring_segments = 4
	_mesh(bail, tor, metal, Vector3.ZERO, Vector3(PI / 2, 0, 0))
	crank = _joint(reel, Vector3(-0.034, -0.085, 0.01))
	_mesh(crank, _box(Vector3(0.008, 0.008, 0.07)), metal, Vector3(-0.004, 0, -0.03))
	knob = _joint(crank, Vector3(-0.025, 0, -0.065))
	_mesh(knob, _cyl(0.011, 0.011, 0.03), _mat("#2b2b2b", 0.5), Vector3(0.0, 0, 0), Vector3(0, 0, PI / 2))
	# the blank
	var parent: Node3D = rod_root
	var lens := [0.75, 0.7, 0.6]
	var z := -0.2
	var tor2 := TorusMesh.new(); tor2.inner_radius = 0.007; tor2.outer_radius = 0.01; tor2.rings = 10; tor2.ring_segments = 3
	for i in 3:
		var seg := Node3D.new(); seg.position = Vector3(0, 0, z); parent.add_child(seg)
		var r0: float = 0.011 - i * 0.003
		var r1: float = 0.014 - i * 0.003
		_mesh(seg, _cyl(r0, r1, lens[i], 8), blank, Vector3(0, 0, -lens[i] / 2), Vector3(PI / 2, 0, 0))
		_mesh(seg, _cyl(r1 + 0.002, r1 + 0.002, 0.02, 8), _mat("#c9a227", 0.3), Vector3(0, 0, -0.01), Vector3(PI / 2, 0, 0))   # wraps
		var gs := 2 if i < 2 else 3
		for g in gs:
			var gz: float = -lens[i] * (g + 0.7) / gs
			var gr := 0.03 - i * 0.008
			_mesh(seg, _box(Vector3(0.004, gr, 0.004)), metal, Vector3(0, -gr / 2, gz))
			_mesh(seg, tor2, metal, Vector3(0, -gr, gz), Vector3(PI / 2, 0, 0), Vector3.ONE * (1.0 - i * 0.25))
		rod_segs.append(seg)
		parent = seg; z = -lens[i]
	tip = Node3D.new(); tip.position = Vector3(0, 0, -lens[2]); parent.add_child(tip)

## Waders on: olive legs and boots, and the bib and braces over your shirt.
func set_waders(on: bool) -> void:
	var leg := Color(WADERS) if on else Color(SHORTS)
	var shin := Color(WADERS) if on else Color(SKIN)
	leg_mats[0].albedo_color = leg; leg_mats[2].albedo_color = leg; seat_mat.albedo_color = leg
	leg_mats[1].albedo_color = shin; leg_mats[3].albedo_color = shin
	for m in shoe_mats: m.albedo_color = Color("#3d4a30") if on else Color("#f2f2f2")
	bib.visible = on

# ---------- posing ----------

func _ease(x: float) -> float: return x * x * (3.0 - 2.0 * x)

## Turns a joint toward an Euler pose, quickly or gently.
## Keeps its own copy of each joint's angles: Godot hands `rotation` back in its own form (an arm raised
## past straight up comes back flipped round), and easing from that sends the joint spinning the long way.
func _to(n: Node3D, r: Vector3, k: float) -> void:
	var now: Vector3 = n.get_meta("pose", n.rotation)
	# something else (sitting down in a boat, say) set the joint directly: start from there
	if not Basis.from_euler(now).is_equal_approx(n.basis): now = n.rotation
	now = now.lerp(r, k)
	n.set_meta("pose", now)
	n.rotation = now

## Two-bone IK for an arm: aims the shoulder and bends the elbow so the hand reaches `target` (global),
## with the elbow pointing toward `pole` (a direction in the chest's space). Blends with the arm's FK pose by w.
func _arm_ik(i: int, target: Vector3, pole: Vector3, w: float) -> void:
	if w <= 0.001: return
	var sh := shoulders[i]
	var inv := chest.global_transform.affine_inverse()
	var t: Vector3 = inv * target
	var d := t - sh.position
	var dist := clampf(d.length(), 0.08, UPPER + FORE - 0.005)
	var dir := d.normalized()
	var cos_a := clampf((UPPER * UPPER + dist * dist - FORE * FORE) / (2.0 * UPPER * dist), -1.0, 1.0)
	var a1 := acos(cos_a)
	var cos_b := clampf((UPPER * UPPER + FORE * FORE - dist * dist) / (2.0 * UPPER * FORE), -1.0, 1.0)
	var bend := PI - acos(cos_b)
	var pp := (pole - dir * pole.dot(dir))
	if pp.length() < 0.001: pp = Vector3(0, 0, 1) - dir * dir.z
	pp = pp.normalized()
	var u := (dir * cos(a1) + pp * sin(a1)).normalized()          # the upper arm, the elbow out toward the pole
	var f := (dir - u * dir.dot(u)).normalized()                   # the way the forearm folds, toward the target
	var h := u.cross(f).normalized()
	var ik := Basis(h, -u, -f).orthonormalized()
	var fk := Basis.from_euler(sh.rotation).orthonormalized()
	sh.basis = fk.slerp(ik, w)
	elbows[i].rotation = elbows[i].rotation.lerp(Vector3(bend, 0, 0), w)

## The rod's pitch above level, in the model's frame (forward is -Z), all the way round: past straight
## up (over your shoulder in the wind-up) it keeps counting, so the rod can be aimed back there.
func _rod_pitch_now() -> float:
	var b: Basis = global_transform.basis.inverse() * rod_root.global_transform.basis
	var fwd: Vector3 = -b.z
	return atan2(fwd.y, -fwd.z)

## Everything for one frame: works out a target pose from what you're doing and eases the joints to it.
func animate(dt: float) -> void:
	if state != _last_state:
		if state == "reel" and _last_state in ["bite", "nibble", "tap", "fake", "wait"]: hook_t = 0.32
		_last_state = state
	hook_t = maxf(0.0, hook_t - dt)
	breath += dt * 1.7
	var k := 1.0 - exp(-dt * (26.0 if cast_t >= 0 or hook_t > 0 else 6.0 if state == "power" else 12.0))
	windup_t = windup_t + dt if state == "power" else 0.0
	var amt := clampf(speed / 4.2, 0.0, 1.6)
	var moving := speed > 0.1 and not seated
	if moving: walk_t += dt * speed * (2.0 if not running else 1.75)
	else: walk_t = lerpf(walk_t, roundf(walk_t / PI) * PI, minf(1.0, dt * 8.0))
	var p := walk_t
	var swing := sin(p) * minf(amt, 1.0) * (0.55 if not running else 0.8)
	var fishing := state != "idle" or cast_t >= 0
	# --- legs and hips ---
	var pel_y := HIP_Y
	var lean := 0.0
	var twist := 0.0
	var stance := 0.0     # how far you sink into a fighting stance
	if fishing and not moving: stance = 0.25 if state in ["reel", "lift"] else 0.08
	if not seated:
		for s in 2:
			var ph := p + (0.0 if s == 0 else PI)
			var th := swing if s == 0 else -swing
			var lift := maxf(0.0, cos(ph)) * minf(amt, 1.0) * (0.9 if not running else 1.3)
			var kn := -(lift + 0.06 + stance * 1.6)
			var thigh := th + stance * 0.8 + (0.12 if running else 0.0)
			_to(hips[s], Vector3(thigh, 0, (0.04 if s == 1 else -0.04) * (1.0 + stance)), k)
			_to(knees[s], Vector3(kn, 0, 0), k)
			_to(ankles[s], Vector3(-(thigh + kn) * 0.85, 0, 0), k)
		pel_y = HIP_Y - absf(sin(p)) * minf(amt, 1.0) * 0.035 - stance * 0.09 + (sin(p * 2.0) * 0.012 * minf(amt, 1.0) if moving else 0.0)
		lean = -0.05 * amt - (0.12 if running else 0.0)
		twist = sin(p) * 0.08 * minf(amt, 1.0)
	else:
		for s in 2:
			_to(knees[s], Vector3(-0.12, 0, 0), k); _to(ankles[s], Vector3(-0.3, 0, 0), k)
	pelvis.position.y = lerpf(pelvis.position.y, pel_y, k)
	_to(pelvis, Vector3(0, -twist * 0.6, 0), k)
	# --- the upper body and arms: start from the walk, then the rod work on top ---
	var sp := Vector3(lean + sin(breath) * 0.008, twist, 0)
	var ch := Vector3(0, 0, 0)
	var hd := Vector3(-lean * 0.6, -twist * 0.9, 0)
	var l_sh := Vector3(-swing * 0.9, 0, -0.08)
	var l_el := Vector3(0.25 + maxf(0.0, -swing) * 0.6 + (0.9 if running else 0.0), 0, 0)
	var r_sh := Vector3(0.12 + swing * 0.25, 0.1, 0.08)
	var r_el := Vector3(0.75, 0, 0)
	var r_wr := Vector3(0, 0, 0)
	var pitch := 1.0                 # where the rod should point, above level
	var rod_yaw := -0.1
	var ik_w := 0.0
	var ik_target := Vector3.ZERO
	var ik_pole := Vector3(-0.6, -0.5, 0.6)
	var crank_v := 0.0
	var bail_open := false
	if paddle != null:
		# both hands on the paddle shaft, the elbows out
		r_sh = Vector3(1.1 + paddle_s * 0.35, 0.2, 0.1); r_el = Vector3(0.5, 0, 0)
		l_sh = Vector3(1.1 - paddle_s * 0.35, -0.2, -0.1); l_el = Vector3(0.5, 0, 0)
		pitch = 2.85; rod_yaw = 0.0
	elif tiller:
		r_sh = Vector3(-0.35, 0.2, 0.25); r_el = Vector3(0.5, 0, 0)
		l_sh = Vector3(0.4, 0, -0.1); l_el = Vector3(0.6, 0, 0)
		pitch = 1.3
	elif fishing:
		# both hands on the rod, held out in front at the belt; the left hand on the reel handle
		r_sh = Vector3(0.62, 0.3, 0.12); r_el = Vector3(0.95, 0, 0); r_wr = Vector3(0, 0, 0)
		pitch = 0.42; rod_yaw = -0.18
		sp.x = -0.06; hd.x = 0.1
		ik_w = 1.0
		match state:
			"power":
				# the wind-up: the rod back over your right shoulder, both hands up by your ear, rocking slowly
				# back and forth like you're about to let it go (on its own slow beat, not the power meter's)
				var w := (1.0 - cos(windup_t * 1.7)) / 2.0
				r_sh = Vector3(1.95 + w * 0.2, -0.05, 0.3); r_el = Vector3(1.25, 0, 0)
				pitch = 1.8 + w * 0.35; rod_yaw = -0.25
				ch = Vector3(0, -0.3 - w * 0.12, 0); sp.x = 0.06 + w * 0.05; hd = Vector3(0.05, 0.3 + w * 0.1, 0)
				ik_pole = Vector3(-0.8, -0.6, -0.2)
				bail_open = true
			"bite", "nibble", "tap", "fake":
				# leaning in, watching the line, ready to strike
				sp.x = -0.12; hd.x = 0.22; pitch = 0.3
			"reel":
				# leaning back into it, rod up, in a low stance; pull swings you round
				sp.x = 0.14; pitch = 0.95; r_sh = Vector3(0.95, 0.3, 0.12); r_el = Vector3(1.15, 0, 0)
				ch = Vector3(0, -rod_pull * 0.3, 0); hd = Vector3(0.05, -rod_pull * 0.2, 0)
				rod_yaw = -0.18 - rod_pull * 0.25
			"lift":
				sp.x = 0.24; pitch = 1.3; r_sh = Vector3(1.3, 0.25, 0.1); r_el = Vector3(1.3, 0, 0); hd.x = -0.1
		if reeling and state in ["wait", "reel"]: crank_v = 13.0 if state == "reel" else 9.0
		if hook_t > 0.0:
			var hk := sin(hook_t / 0.32 * PI)
			pitch += hk * 0.75; sp.x += hk * 0.22; r_sh.x += hk * 0.35
		if cast_t >= 0.0:
			# the cast: snap forward from the wind-up, then settle back into the hold
			var c := clampf(cast_t, 0.0, 1.0)
			if c < 0.3:
				var e := _ease(c / 0.3)
				r_sh = Vector3(lerpf(2.2, 1.35, e), lerpf(-0.05, 0.25, e), lerpf(0.3, 0.12, e)); r_el = Vector3(lerpf(1.25, 0.45, e), 0, 0)
				pitch = lerpf(2.2, 0.2, e); ch = Vector3(0, lerpf(-0.4, 0.22, e), 0); sp.x = lerpf(0.1, -0.16, e)
				hd = Vector3(0.12, lerpf(0.35, 0.0, e), 0)
				bail_open = true
			else:
				var e := _ease((c - 0.3) / 0.7)
				r_sh = r_sh.lerp(Vector3(1.35, 0.25, 0.12), 1.0 - e); r_el = r_el.lerp(Vector3(0.45, 0, 0), 1.0 - e)
				pitch = lerpf(0.2, pitch, e); ch = ch.lerp(Vector3(0, 0.22, 0), 1.0 - e); sp.x = lerpf(-0.16, sp.x, e)
	_to(spine, sp, k); _to(chest, ch, k); _to(head, hd, k)
	_to(shoulders[1], r_sh, k); _to(elbows[1], r_el, k); _to(hands[1], r_wr, k)
	_to(shoulders[0], l_sh, k); _to(elbows[0], l_el, k)
	# the rod: turn it in the hand so it points where it should, whatever the arm is doing
	var now_p := _rod_pitch_now()
	rod_root.rotation.x = lerpf(rod_root.rotation.x, rod_root.rotation.x + angle_difference(now_p, pitch), k)
	rod_root.rotation.y = lerpf(rod_root.rotation.y, rod_yaw, k)
	var bend := clampf(rod_bend, 0.0, 1.3)
	for i in rod_segs.size():
		if i > 0: rod_segs[i].rotation.x = lerpf(rod_segs[i].rotation.x, -bend * (0.25 + 0.15 * i), minf(1.0, k * 1.5))
	# the reel: the handle goes round when you reel, the bail flips open for the cast
	crank_a += crank_v * dt
	crank.rotation.x = crank_a
	bail.rotation.x = lerpf(bail.rotation.x, -1.2 if bail_open else 0.0, k)
	# the left hand: on the reel handle while fishing (or the rod butt for the cast), on the paddle shaft in the kayak
	var want_ik := ik_w
	if paddle != null:
		want_ik = 1.0
		ik_target = paddle.global_transform * Vector3(-0.32, 0, 0)
		_arm_ik(1, paddle.global_transform * Vector3(0.32, 0, 0), Vector3(1, -0.6, 0.6), 1.0)
	elif state == "power" or (cast_t >= 0.0 and cast_t < 0.45):
		ik_target = butt.global_position
	else:
		ik_target = knob.global_position
	left_ik = move_toward(left_ik, want_ik, dt * 5.0)
	_arm_ik(0, ik_target, ik_pole if paddle == null else Vector3(-1, -0.6, 0.6), left_ik)
