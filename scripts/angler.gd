class_name Angler
extends Node3D
## You, the angler: a jointed figure of smooth, shaped body parts in a person's proportions (about seven
## and a half heads tall) on hips, spine, chest, head, shoulders, elbows, wrists, knees and ankles; each
## limb ends in a rounded joint the next one turns in. He holds a spinning rod with a working reel, and the poses that move it: walking and
## running, carrying the rod, the wind-up and the cast, holding the rod out in front, cranking the reel,
## the hookset, leaning back into a fight and lifting the fish out. The left hand finds the reel handle
## or the rod butt (or the paddle) by two-bone IK, so it stays on whatever it's holding.
##
## Forward is -Z. A positive x turn swings a limb forward (and tips the rod up); the hips are 0.92 m up.

const HIP_Y := 0.92
const UPPER := 0.29    # shoulder to elbow
const FORE := 0.27     # elbow to the middle of the hand
const THIGH := 0.44
const SHIN := 0.4

const SKIN := "#d9a27c"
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
var pool: SpotLight3D      # the flashlight's wide spill on the ground and water right in front of you
# waders: the legs and boots change colour and a bib with braces goes on
var leg_mats: Array[StandardMaterial3D] = []
var shoe_mats: Array[StandardMaterial3D] = []
var seat_mat: StandardMaterial3D
var bib: Node3D

# what the player is doing, set every frame
var speed := 0.0
var running := false
var seated := false
var ride := ""          # "skate" or "bike" while you ride one of them
var pedal := 0.0        # the bike's crank angle
var grips: Array = []   # the bike's handlebar grips [left, right], where the hands go
var push := 0.0         # the board: a kick along with the back foot, 1 down to 0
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
# the rod comes apart in two: broken down while you walk about, put back together to fish
var fold := 0.0           # 0 put together, 1 in two pieces carried side by side
var want_join := false    # set to put it together (you pressed cast); you walk off, it comes apart again
var walk_for := 0.0       # how long you've been on the move, with the rod idle
const FERRULE := -0.75    # where the top half plugs in, along the bottom half
const BESIDE := 0.48      # the top half carried alongside: its end back by the butt
const ROD_BLANK := "#1d3b53"
const ROD_GRIP := "#b8875a"
const ROD_SPOOL := "#c9a227"
var rod_blank_mat: StandardMaterial3D
var rod_grip_mat: StandardMaterial3D
var rod_spool_mat: StandardMaterial3D
var _rod_key := "shop"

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

## A smooth body part: a skin stretched over a stack of cross-sections, top to bottom. Each one is
## [y, half width, depth in front, depth behind, x centre, z centre]; n above 2 squares the section off
## (a ribcage, a fist, a shoe), 2 is an ellipse. The ends close to a point, so give them small sections.
func _loft(rings: Array, seg := 20, n := 2.0) -> ArrayMesh:
	return Figure.loft(rings, seg, n)

func _dome(y: float, w: float, f: float, b: float, up: bool, x0 := 0.0, z0 := 0.0) -> Array:
	return Figure.dome(y, w, f, b, up, x0, z0)

func _ready() -> void:
	var skin := _mat(SKIN, 0.62)
	var shirt := _mat(SHIRT, 0.85)
	var shirt_lt := _mat("#3fae9f", 0.85)
	var dark := _mat("#2b2b2b", 0.5)
	pelvis = _joint(self, Vector3(0, HIP_Y, 0))
	# shorts: the seat, and a leg on each thigh
	seat_mat = _mat(SHORTS, 0.9)
	_mesh(pelvis, _loft([[0.12, 0.15, 0.105, 0.1], [0.05, 0.16, 0.11, 0.115], [-0.04, 0.166, 0.112, 0.125], [-0.11, 0.15, 0.095, 0.105]] + _dome(-0.11, 0.15, 0.095, 0.105, false).slice(0, 2), 22, 2.3), seat_mat, Vector3.ZERO)
	for sx in [-1, 1]:
		var hip := _joint(pelvis, Vector3(0.09 * sx, -0.02, 0))
		var short := _mat(SHORTS, 0.9)
		_mesh(hip, _loft(_dome(0.0, 0.088, 0.09, 0.095, true) + [[0.0, 0.088, 0.09, 0.095], [-0.15, 0.083, 0.086, 0.088], [-0.3, 0.081, 0.082, 0.082], [-0.302, 0.062, 0.064, 0.064]], 18), short, Vector3.ZERO)
		var knee := _joint(hip, Vector3(0, -THIGH, 0))
		var shin := _mat(SKIN, 0.62)
		# the thigh below the shorts, into a rounded knee
		_mesh(hip, _loft([[-0.22, 0.068, 0.07, 0.07], [-0.34, 0.058, 0.06, 0.06], [-THIGH, 0.05, 0.052, 0.05]] + _dome(-THIGH, 0.05, 0.052, 0.05, false), 16), shin, Vector3.ZERO)
		# the lower leg: a knee, the calf swelling behind, down to a narrow ankle
		_mesh(knee, _loft(_dome(0.0, 0.05, 0.052, 0.05, true) + [[0.0, 0.05, 0.052, 0.05], [-0.05, 0.049, 0.046, 0.053], [-0.13, 0.049, 0.043, 0.062], [-0.25, 0.039, 0.036, 0.044], [-0.34, 0.031, 0.032, 0.034], [-SHIN - 0.02, 0.03, 0.032, 0.033]], 16), shin, Vector3.ZERO)
		var ankle := _joint(knee, Vector3(0, -SHIN, 0))
		_mesh(ankle, _cyl(0.036, 0.035, 0.05, 14), _mat("#f2f2f2"), Vector3(0, 0.015, 0.0))   # a sock
		# a sneaker: built heel to toe along the foot, then laid flat
		var shoe := _mat("#f2f2f2", 0.6)
		var up := [[0.088, 0.02, 0.03, 0.03, 0.0, 0.045], [0.07, 0.04, 0.052, 0.035, 0.0, 0.045], [0.02, 0.046, 0.078, 0.035, 0.0, 0.045], [-0.04, 0.048, 0.06, 0.035, 0.0, 0.045],
			[-0.1, 0.052, 0.037, 0.035, 0.0, 0.045], [-0.16, 0.046, 0.024, 0.033, 0.0, 0.045], [-0.188, 0.026, 0.013, 0.028, 0.0, 0.045]]
		_mesh(ankle, _loft(up, 16, 2.5), shoe, Vector3.ZERO, Vector3(PI / 2, 0, 0))
		var sole := []
		for r in up: sole.append([r[0], float(r[1]) + 0.004, 0.006, 0.012, 0.0, 0.072])
		_mesh(ankle, _loft(sole, 16, 2.6), _mat("#3a3d41"), Vector3.ZERO, Vector3(PI / 2, 0, 0))
		_mesh(ankle, _box(Vector3(0.1, 0.014, 0.05)), _mat("#e2583e"), Vector3(0, -0.03, -0.07), Vector3(0.5, 0, 0))   # a stripe over the laces
		hips.append(hip); knees.append(knee); ankles.append(ankle)
		leg_mats.append(short); leg_mats.append(shin); shoe_mats.append(shoe)
	spine = _joint(pelvis, Vector3(0, 0.1, 0))
	# the shirt: a loose fishing shirt hanging untucked over the shorts, fuller at the chest
	var torso := [[-0.1, 0.166, 0.112, 0.112], [0.0, 0.156, 0.108, 0.1], [0.12, 0.153, 0.11, 0.098], [0.25, 0.16, 0.12, 0.105], [0.36, 0.165, 0.125, 0.11], [0.43, 0.164, 0.12, 0.108]]
	_mesh(spine, _loft(torso, 24, 2.35), shirt, Vector3.ZERO)
	chest = _joint(spine, Vector3(0, 0.42, 0))
	# the shoulders, sloping up into the collar
	_mesh(chest, _loft([[-0.11, 0.168, 0.123, 0.11], [-0.05, 0.185, 0.118, 0.108], [-0.01, 0.18, 0.105, 0.1], [0.02, 0.14, 0.085, 0.088], [0.045, 0.095, 0.068, 0.074], [0.06, 0.068, 0.06, 0.066]], 24, 2.3), shirt, Vector3.ZERO)
	for sx in [-1, 1]:
		_mesh(chest, _box(Vector3(0.075, 0.012, 0.05)), shirt_lt, Vector3(0.045 * sx, 0.055, -0.07), Vector3(0.75, 0, -0.35 * sx))   # collar
	_mesh(chest, _box(Vector3(0.028, 0.5, 0.006)), shirt_lt, Vector3(0, -0.2, -0.1225), Vector3(-0.02, 0, 0))                    # the button placket
	for i in 5: _mesh(chest, _sph(0.007), _mat("#f2efe6"), Vector3(0, -0.02 - i * 0.095, -0.126 + i * 0.0018))                     # buttons
	for sx in [-1, 1]:
		_mesh(chest, _box(Vector3(0.085, 0.085, 0.006)), shirt_lt, Vector3(0.085 * sx, -0.09, -0.118), Vector3(0, -0.2 * sx, 0))     # chest pockets
		_mesh(chest, _box(Vector3(0.089, 0.028, 0.008)), shirt, Vector3(0.085 * sx, -0.052, -0.12), Vector3(0, -0.2 * sx, 0))        # and their flaps
	# chest waders: up to the chest all round, with braces, only in the storm drain
	bib = Node3D.new(); spine.add_child(bib); bib.visible = false
	var wm := _mat(WADERS, 0.5)
	var wr := []
	for r in torso.slice(0, 4): wr.append([r[0], float(r[1]) + 0.008, float(r[2]) + 0.008, float(r[3]) + 0.008])
	wr.append([0.3, 0.17, 0.131, 0.115])
	_mesh(bib, _loft(wr, 24, 2.35), wm, Vector3.ZERO)
	for sx in [-1, 1]:
		_mesh(bib, _box(Vector3(0.035, 0.24, 0.012)), wm, Vector3(0.09 * sx, 0.4, -0.118), Vector3(0.12, 0, 0.1 * sx))
		_mesh(bib, _box(Vector3(0.035, 0.26, 0.012)), wm, Vector3(0.09 * sx, 0.4, 0.105), Vector3(-0.08, 0, -0.1 * sx))
	# the neck and head: a skull with a jaw and chin, nose, ears, brows and eyes, short hair under a ball cap
	_mesh(chest, _loft([[0.02, 0.058, 0.054, 0.06], [0.08, 0.05, 0.05, 0.054, 0.0, -0.008], [0.17, 0.05, 0.05, 0.05, 0.0, -0.014]], 14), skin, Vector3.ZERO)
	head = _joint(chest, Vector3(0, 0.11, -0.012))
	head.scale = Vector3.ONE * 1.08
	var skull := [[0.012, 0.036, 0.03, 0.03, 0.0, -0.055], [0.026, 0.054, 0.046, 0.045, 0.0, -0.045], [0.048, 0.068, 0.078, 0.062, 0.0, -0.02], [0.075, 0.077, 0.097, 0.086],
		[0.105, 0.081, 0.1, 0.095], [0.135, 0.082, 0.096, 0.1], [0.165, 0.083, 0.098, 0.102], [0.195, 0.079, 0.089, 0.098], [0.22, 0.064, 0.069, 0.08], [0.238, 0.035, 0.037, 0.045]]
	_mesh(head, _loft(skull, 24, 2.15), skin, Vector3.ZERO)
	_mesh(head, _loft([[0.142, 0.009, 0.007, 0.01, 0.0, -0.092], [0.115, 0.012, 0.017, 0.01, 0.0, -0.094], [0.097, 0.017, 0.027, 0.012, 0.0, -0.094], [0.086, 0.015, 0.014, 0.012, 0.0, -0.094]], 10), skin, Vector3.ZERO)   # nose
	var brow := _mat("#4a3426", 0.9)
	for sx in [-1, 1]:
		_mesh(head, _sph(0.028), skin, Vector3(0.084 * sx, 0.118, 0.012), Vector3(0, 0.35 * sx, 0), Vector3(0.32, 1.0, 0.62))       # ear
		_mesh(head, _sph(0.0115), _mat("#f4f0e8", 0.35), Vector3(0.033 * sx, 0.136, -0.082), Vector3.ZERO, Vector3(1.45, 0.85, 0.6))   # eye
		_mesh(head, _sph(0.0066), _mat("#3a2a1e", 0.25), Vector3(0.033 * sx, 0.1355, -0.0885), Vector3.ZERO, Vector3(1, 1, 0.5))        # iris
		_mesh(head, _sph(0.014), skin, Vector3(0.033 * sx, 0.1475, -0.083), Vector3.ZERO, Vector3(1.5, 0.5, 0.7))                   # upper lid
		_mesh(head, _sph(0.013), brow, Vector3(0.035 * sx, 0.16, -0.087), Vector3(0, 0.25 * sx, -0.12 * sx), Vector3(1.55, 0.3, 0.55))   # eyebrow
	_mesh(head, _sph(0.02), _mat("#b0705f", 0.6), Vector3(0, 0.058, -0.0905), Vector3.ZERO, Vector3(1.05, 0.2, 0.4))             # mouth
	_mesh(head, _sph(0.02), _mat("#d39a7a", 0.6), Vector3(0, 0.049, -0.089), Vector3.ZERO, Vector3(0.8, 0.22, 0.4))              # lower lip
	# short hair round the back and sides, showing under the cap
	var hair := _mat("#5d4331", 0.95)
	_mesh(head, _loft([[0.055, 0.066, 0.001, 0.05, 0.0, 0.03], [0.09, 0.0825, 0.001, 0.063, 0.0, 0.03], [0.14, 0.0845, 0.001, 0.0725, 0.0, 0.03], [0.16, 0.084, 0.001, 0.072, 0.0, 0.03]], 20, 2.15), hair, Vector3.ZERO)
	for sx in [-1, 1]: _mesh(head, _box(Vector3(0.004, 0.04, 0.016)), hair, Vector3(0.081 * sx, 0.135, -0.014))                   # sideburns
	# Lou's cap: a ball cap with a curved bill and a button on top
	var red := _mat("#e2583e", 0.8)
	_mesh(head, _loft([[0.166, 0.089, 0.103, 0.109], [0.2, 0.088, 0.099, 0.106], [0.232, 0.071, 0.076, 0.087], [0.252, 0.04, 0.042, 0.05], [0.26, 0.012, 0.014, 0.016]], 22, 2.15), red, Vector3.ZERO)
	# the cap covers the hair: its band runs back from the temples above the ears, and dips at the back of the head
	_mesh(head, _loft([[0.17, 0.0895, 0.035, 0.129, 0.0, -0.02], [0.15, 0.089, 0.035, 0.128, 0.0, -0.02], [0.146, 0.086, 0.032, 0.124, 0.0, -0.018]], 22, 2.15), red, Vector3.ZERO)
	_mesh(head, _loft([[0.152, 0.074, 0.001, 0.06, 0.0, 0.049], [0.134, 0.062, 0.001, 0.058, 0.0, 0.05], [0.126, 0.046, 0.001, 0.052, 0.0, 0.052]], 22, 2.15), red, Vector3.ZERO)
	_mesh(head, _loft([[0.0, 0.08, 0.01, 0.012, 0.0, 0.0], [-0.05, 0.076, 0.012, 0.009, 0.0, 0.003], [-0.085, 0.056, 0.012, 0.006, 0.0, 0.006], [-0.1, 0.028, 0.01, 0.004, 0.0, 0.008]], 14, 2.2), _mat("#c8472f", 0.8), Vector3(0, 0.176, -0.085), Vector3(PI / 2 + 0.12, 0, 0))   # the bill
	_mesh(head, _sph(0.01), red, Vector3(0, 0.262, 0.0))
	flashlight = SpotLight3D.new(); flashlight.position = Vector3(0.0, 0.215, -0.13); flashlight.rotation.x = -0.42
	flashlight.spot_range = 18.0; flashlight.spot_angle = 28.0; flashlight.spot_attenuation = 0.8
	flashlight.light_color = Color(1.0, 0.95, 0.82); flashlight.light_energy = 0.0; flashlight.shadow_enabled = true
	head.add_child(flashlight)
	pool = SpotLight3D.new(); pool.position = Vector3(0.0, 1.75, -0.15); pool.rotation.x = -0.82
	pool.spot_range = 9.0; pool.spot_angle = 38.0; pool.spot_attenuation = 0.7; pool.spot_angle_attenuation = 1.6
	pool.light_color = flashlight.light_color; pool.light_energy = 0.0; pool.shadow_enabled = false
	add_child(pool)
	_mesh(head, _cyl(0.008, 0.01, 0.03), dark, Vector3(0.0, 0.2, -0.108), Vector3(PI / 2, 0, 0))               # the lamp on the cap
	# the arms: a short sleeve over the shoulder, the upper arm, a forearm narrowing to the wrist, and a hand
	for sx in [-1, 1]:
		var sh := _joint(chest, Vector3(0.19 * sx, -0.05, 0))
		_mesh(sh, _loft([[0.046, 0.02, 0.03, 0.03, -0.014 * sx], [0.036, 0.04, 0.046, 0.046, -0.008 * sx], [0.015, 0.052, 0.055, 0.055], [-0.02, 0.055, 0.057, 0.057], [-0.09, 0.054, 0.055, 0.055], [-0.165, 0.053, 0.053, 0.053], [-0.167, 0.043, 0.043, 0.043]], 16), shirt, Vector3.ZERO)   # sleeve
		_mesh(sh, _loft([[-0.1, 0.044, 0.046, 0.044], [-0.19, 0.041, 0.043, 0.041], [-UPPER, 0.036, 0.036, 0.036]] + _dome(-UPPER, 0.036, 0.036, 0.036, false), 14), skin, Vector3.ZERO)
		var el := _joint(sh, Vector3(0, -UPPER, 0))
		_mesh(el, _loft(_dome(0.0, 0.036, 0.036, 0.036, true) + [[0.0, 0.036, 0.036, 0.036], [-0.06, 0.04, 0.04, 0.04], [-0.15, 0.035, 0.034, 0.034], [-0.235, 0.028, 0.023, 0.023], [-FORE - 0.005, 0.026, 0.02, 0.02]], 14), skin, Vector3.ZERO)
		if sx < 0: _mesh(el, _cyl(0.03, 0.03, 0.022, 14), _mat("#2b2b2b", 0.4), Vector3(0, -FORE + 0.04, 0), Vector3.ZERO, Vector3(1, 1, 0.82))         # a watch
		var hd := _joint(el, Vector3(0, -FORE, 0))
		# a hand closed round the grip: the knuckles run along the rod
		_mesh(hd, _loft([[0.03, 0.021, 0.026, 0.026], [0.005, 0.027, 0.043, 0.043], [-0.03, 0.029, 0.046, 0.046], [-0.052, 0.024, 0.04, 0.04], [-0.062, 0.014, 0.028, 0.028]], 14, 2.7), skin, Vector3.ZERO)
		_mesh(hd, _cap(0.012, 0.06), skin, Vector3(-0.026 * sx, -0.008, -0.03), Vector3(0.9, 0, 0))                     # thumb
		shoulders.append(sh); elbows.append(el); hands.append(hd)
	_build_rod()

## A spinning rod: cork grip and butt, a reel hanging under it with a spool, bail and a handle that
## turns, a graphite blank in three bending sections with line guides, and a tip-top.
func _build_rod() -> void:
	rod_root = _joint(hands[1], Vector3(0, -0.01, 0))
	var cork := _mat(ROD_GRIP, 0.9)
	var blank := _mat(ROD_BLANK, 0.35)
	rod_grip_mat = cork; rod_blank_mat = blank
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
	rod_spool_mat = _mat(ROD_SPOOL, 0.3)
	_mesh(reel, _cyl(0.034, 0.034, 0.04, 16), rod_spool_mat, Vector3(0, -0.085, -0.035), Vector3(PI / 2, 0, 0))   # spool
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

## Where the top half is: plugged into the ferrule (fold 0), or alongside the bottom half with its
## end by the butt (fold 1). In between it slides along beside the bottom half, then lines up and pushes in.
func _set_fold() -> void:
	var seg := rod_segs[1]
	var f := fold
	var p := Vector3(0, 0, FERRULE)
	if f > 0.3:
		var u := _ease((f - 0.3) / 0.7)
		p = Vector3(0.034, -0.004, lerpf(FERRULE - 0.06, BESIDE, u))
	elif f > 0.0:
		var v := f / 0.3
		p = Vector3(0.034 * _ease(v), -0.004 * v, FERRULE - 0.06 * sin(v * PI * 0.5))
	seg.position = p
	if f > 0.0: seg.rotation.x = 0.0

## The rod in your hands looks like what it is: a shop rod is navy with cork grips; one you built shows its
## blank (honey fiberglass or black graphite), its grip (duct tape, cork or pool noodle) and its reel.
func _rod_look() -> void:
	var key := "shop"
	var blank := Color(ROD_BLANK); var grip := Color(ROD_GRIP); var spool := Color(ROD_SPOOL)
	if Game.using_home_rod():
		var h: Dictionary = Game.S.homerod
		key = "%s/%s/%s" % [h.get("blank", ""), h.get("reel", ""), h.get("grip", "")]
		blank = Color("#d1b04a") if h.get("blank", "") == "p_glass" else Color("#26292e")
		grip = Color("#9aa3a8") if h.get("grip", "") == "" else Color("#3f9fd6") if h.get("grip", "") == "p_foam" else Color(ROD_GRIP)
		spool = Color("#b03a2e") if h.get("reel", "") == "p_bigreel" else Color("#7d8a92")
	if key == _rod_key: return
	_rod_key = key
	rod_blank_mat.albedo_color = blank; rod_grip_mat.albedo_color = grip; rod_spool_mat.albedo_color = spool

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
## Two-bone leg: the thigh and knee angles that put the ankle at foot (forward, up from the hip).
func _leg_ik(foot: Vector2) -> Vector2:
	var d := clampf(foot.length(), absf(THIGH - SHIN) + 0.01, THIGH + SHIN - 0.005)
	var phi := atan2(foot.x, -foot.y)
	var alpha := acos(clampf((THIGH * THIGH + d * d - SHIN * SHIN) / (2.0 * THIGH * d), -1.0, 1.0))
	var knee := acos(clampf((THIGH * THIGH + SHIN * SHIN - d * d) / (2.0 * THIGH * SHIN), -1.0, 1.0))
	return Vector2(phi + alpha, -(PI - knee))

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
	_rod_look()
	if state != _last_state:
		if state == "reel" and _last_state in ["bite", "nibble", "tap", "fake", "wait"]: hook_t = 0.32
		_last_state = state
	hook_t = maxf(0.0, hook_t - dt)
	breath += dt * 1.7
	var k := 1.0 - exp(-dt * (26.0 if cast_t >= 0 or hook_t > 0 else 6.0 if state == "power" else 12.0))
	windup_t = windup_t + dt if state == "power" else 0.0
	var amt := clampf(speed / 4.2, 0.0, 1.6)
	var moving := speed > 0.1 and not seated and ride == ""
	if moving: walk_t += dt * speed * (2.0 if not running else 1.75)
	else: walk_t = lerpf(walk_t, roundf(walk_t / PI) * PI, minf(1.0, dt * 8.0))
	# the rod: together for fishing; take it apart after a little walking about
	var busy := state != "idle" or cast_t >= 0.0
	walk_for = walk_for + dt if moving and not busy else 0.0
	if walk_for > 1.2: want_join = false
	var join := busy or want_join
	var was_fold := fold
	fold = move_toward(fold, 0.0 if join else 1.0 if walk_for > 1.2 else fold, dt / 0.75)
	_set_fold()
	rod_root.visible = ride == ""    # strapped on your back while you ride
	var folding := fold > 0.0 and fold < 1.0 and was_fold != fold
	var p := walk_t
	var swing := sin(p) * minf(amt, 1.0) * (0.55 if not running else 0.8)
	var fishing := state != "idle" or cast_t >= 0
	# --- legs and hips ---
	var pel_y := HIP_Y
	var lean := 0.0
	var twist := 0.0
	var stance := 0.0     # how far you sink into a fighting stance
	if fishing and not moving: stance = 0.25 if state in ["reel", "lift"] else 0.08
	if ride == "bike":
		# sat on the saddle, the feet going round on the pedals
		for s in 2:
			var a := pedal + (0.0 if s == 0 else PI)
			var foot := Vector2(0.14 + sin(a) * 0.17, -(Rides.SADDLE - 0.3) + cos(a) * 0.17 + 0.07)   # forward, up from the hip
			var lg := _leg_ik(foot)
			_to(hips[s], Vector3(lg.x, 0, (0.05 if s == 1 else -0.05)), 1.0); _to(knees[s], Vector3(lg.y, 0, 0), 1.0)
			_to(ankles[s], Vector3(-(lg.x + lg.y) * 0.7, 0, 0), 1.0)
		pel_y = Rides.SADDLE
		lean = -0.42
	elif ride == "skate":
		# side-on on the board, knees bent; the back foot kicks along now and then
		var kick := sin(push * PI)
		_to(hips[0], Vector3(0.18, 0, -0.2), k); _to(knees[0], Vector3(-0.45, 0, 0), k); _to(ankles[0], Vector3(0.2, 0, 0), k)
		_to(hips[1], Vector3(0.18 - kick * 0.5, 0, 0.2 - kick * 0.15), k); _to(knees[1], Vector3(-0.45 - kick * 0.3, 0, 0), k); _to(ankles[1], Vector3(0.2, 0, 0), k)
		pel_y = HIP_Y + 0.05 - kick * 0.06
		lean = -0.1
	elif not seated:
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
	# the hips roll and sway over the standing leg as you walk, and shift your weight slowly when you stand
	var roll := 0.0
	var sway := 0.0
	if not seated and ride == "":
		if moving:
			roll = cos(p) * 0.045 * minf(amt, 1.0); sway = -cos(p) * 0.014 * minf(amt, 1.0)
		else:
			roll = sin(breath * 0.23) * 0.022; sway = -sin(breath * 0.23) * 0.012
	pelvis.position.y = lerpf(pelvis.position.y, pel_y, k)
	pelvis.position.x = lerpf(pelvis.position.x, sway, k)
	_to(pelvis, Vector3(0, (-1.25 if ride == "skate" else -twist * 0.6), roll), k)
	# --- the upper body and arms: start from the walk, then the rod work on top ---
	# the spine leans back against the hips so the shoulders stay level, and the chest rises as you breathe
	var br := sin(breath)
	var sp := Vector3(lean + br * 0.012, twist, -roll * 0.7)
	var ch := Vector3(-br * 0.014, 0, -roll * 0.25)
	var hd := Vector3(-lean * 0.6 + br * 0.006, -twist * 0.9, -roll * 0.05)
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
	if ride == "skate":
		sp.y = 0.3; hd.y = 0.8     # the body side-on, the head turned to look where you're going
		l_sh = Vector3(0.15, 0, -0.45); l_el = Vector3(0.35, 0, 0); r_sh = Vector3(0.15, 0, 0.45); r_el = Vector3(0.35, 0, 0)
		hd.x = 0.1
	elif ride == "bike":
		sp.x = lean; hd.x = 0.45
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
		if i == 1 and fold > 0.0: continue
		if i > 0: rod_segs[i].rotation.x = lerpf(rod_segs[i].rotation.x, -bend * (0.25 + 0.15 * i), minf(1.0, k * 1.5))
	# the reel: the handle goes round when you reel, the bail flips open for the cast
	crank_a += crank_v * dt
	crank.rotation.x = crank_a
	bail.rotation.x = lerpf(bail.rotation.x, -1.2 if bail_open else 0.0, k)
	# the left hand: on the reel handle while fishing (or the rod butt for the cast), on the paddle shaft in the kayak
	var want_ik := ik_w
	if ride == "bike" and grips.size() == 2:
		want_ik = 1.0
		ik_target = (grips[0] as Node3D).global_position
		_arm_ik(1, (grips[1] as Node3D).global_position, Vector3(1, -0.6, -0.4), 1.0)
	elif ride == "skate":
		want_ik = 0.0
	elif paddle != null:
		want_ik = 1.0
		ik_target = paddle.global_transform * Vector3(-0.32, 0, 0)
		_arm_ik(1, paddle.global_transform * Vector3(0.32, 0, 0), Vector3(1, -0.6, 0.6), 1.0)
	elif folding:
		# the left hand on the top half, sliding it out of or into the ferrule
		want_ik = 1.0
		ik_target = rod_segs[1].global_position + rod_segs[1].global_basis * Vector3(0, 0, -0.25)
	elif state == "power" or (cast_t >= 0.0 and cast_t < 0.45):
		ik_target = butt.global_position
	else:
		ik_target = knob.global_position
	left_ik = move_toward(left_ik, want_ik, dt * 5.0)
	_arm_ik(0, ik_target, Vector3(-1, -0.6, -0.4) if ride == "bike" else ik_pole if paddle == null else Vector3(-1, -0.6, 0.6), left_ik)
