class_name Rides
## The skateboard and the bicycle from Lou's (and Dot's): R hops on and off. They get you round town
## faster on the streets and sidewalks; the board is slow on grass and sand, the bike just slower.
## The models face -Z like the angler, built at the angler's scale (the rider's hips are at Angler.HIP_Y).

const SKATE := 8.0        # m/s on pavement, Shift for more
const BIKE := 10.5
const BOOST := 1.3
const SADDLE := 0.97      # where the rider's hips sit on the bike

static func names() -> Dictionary: return { "skate": "skateboard", "bike": "bicycle" }

## The rides you own, in the order R goes through them.
static func owned() -> Array:
	var a := []
	if Game.S.gear.has("bike"): a.append("bike")
	if Game.S.gear.has("skate"): a.append("skate")
	return a

## How fast you go on this tile, riding r.
static func speed(r: String, t: int, fast: bool) -> float:
	var hard := not (t in [Town.T.GRASS, Town.T.FAIR, Town.T.BUSH, Town.T.SAND, Town.T.TREE, Town.T.HIDE])   # bridges are water tiles under a deck
	var top := SKATE if r == "skate" else BIKE
	if not hard:
		# the board's wheels dig into grass and sand; the bike just goes slower, and slower still on sand
		if r == "skate": top = 2.6
		else: top = 3.6 if t == Town.T.SAND else 6.5
	return top * (BOOST if fast else 1.0)

static func _m(parent: Node3D, mesh: Mesh, col: Color, pos: Vector3, rot := Vector3.ZERO, metal := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.mesh = mesh
	var m := StandardMaterial3D.new(); m.albedo_color = col; m.roughness = 0.45 if metal > 0.0 else 0.8; m.metallic = metal
	mi.material_override = m; mi.position = pos; mi.rotation = rot
	parent.add_child(mi)
	return mi

static func _box(parent: Node3D, size: Vector3, col: Color, pos: Vector3, rot := Vector3.ZERO, metal := 0.0) -> MeshInstance3D:
	var b := BoxMesh.new(); b.size = size
	return _m(parent, b, col, pos, rot, metal)

## A tube from a to b (both in the parent's space).
static func _tube(parent: Node3D, a: Vector3, b: Vector3, r: float, col: Color, metal := 0.6) -> MeshInstance3D:
	var c := CylinderMesh.new(); c.top_radius = r; c.bottom_radius = r; c.height = a.distance_to(b); c.radial_segments = 8; c.rings = 1
	var mi := _m(parent, c, col, (a + b) * 0.5, Vector3.ZERO, metal)
	var up := (b - a).normalized()
	var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.FORWARD).normalized()
	mi.basis = Basis(side, up, side.cross(up)).orthonormalized()
	return mi

## A skateboard: a maple deck with kicked-up ends and grip tape, two trucks and four urethane wheels.
static func skateboard() -> Node3D:
	var n := Node3D.new()
	var deck := Color("#c8483a")
	_box(n, Vector3(0.21, 0.018, 0.56), deck, Vector3(0, 0.1, 0))
	_box(n, Vector3(0.212, 0.004, 0.56), Color("#1e1e20"), Vector3(0, 0.111, 0))      # grip tape
	for s in [-1, 1]:
		_box(n, Vector3(0.21, 0.018, 0.14), deck, Vector3(0, 0.122, s * 0.335), Vector3(s * 0.32, 0, 0))   # the kicks
		_box(n, Vector3(0.17, 0.03, 0.05), Color("#b9bcc0"), Vector3(0, 0.075, s * 0.2), Vector3.ZERO, 0.8)   # truck
		for x in [-1, 1]:
			var w := CylinderMesh.new(); w.top_radius = 0.028; w.bottom_radius = 0.028; w.height = 0.035; w.radial_segments = 10
			var wm := _m(n, w, Color("#f1e7c9"), Vector3(x * 0.095, 0.03, s * 0.2), Vector3(0, 0, PI / 2))
			wm.add_to_group("ride_wheel")
	return n

## A city bike: a steel frame, a saddle, flat handlebars, two spoked wheels and the cranks and pedals.
## Its "Crank" turns with the rider's legs, its "Wheel0/1" roll, and "Grip0/1" are where the hands go.
static func bicycle() -> Node3D:
	var n := Node3D.new()
	var frame := Color("#2f7f6f")
	const R := 0.34                    # the wheels
	var rear := Vector3(0, R, 0.52)
	var front := Vector3(0, R, -0.55)
	var bb := Vector3(0, 0.3, 0.06)    # the bottom bracket, where the cranks turn
	var seat := Vector3(0, 0.86, 0.2)  # the top of the seat tube
	var head_t := Vector3(0, 0.82, -0.42)
	var head_b := Vector3(0, 0.62, -0.46)
	for i in 2:
		var w := Node3D.new(); w.name = "Wheel%d" % i; w.position = rear if i == 0 else front; n.add_child(w)
		var tire := TorusMesh.new(); tire.inner_radius = R - 0.035; tire.outer_radius = R; tire.rings = 28; tire.ring_segments = 8
		_m(w, tire, Color("#1b1b1d"), Vector3.ZERO, Vector3(0, 0, PI / 2))
		var rim := TorusMesh.new(); rim.inner_radius = R - 0.05; rim.outer_radius = R - 0.033; rim.rings = 28; rim.ring_segments = 4
		_m(w, rim, Color("#c9ccd0"), Vector3.ZERO, Vector3(0, 0, PI / 2), 0.8)
		for k in 8:   # spokes
			var a := k * PI / 8.0
			_tube(w, Vector3(0, cos(a), sin(a)) * (R - 0.045), Vector3(0, -cos(a), -sin(a)) * (R - 0.045), 0.003, Color("#d8dadd"), 0.8)
		_box(w, Vector3(0.05, 0.03, 0.03), Color("#8a8d91"), Vector3.ZERO, Vector3.ZERO, 0.8)   # the hub
	# the frame: seat tube, down tube, top tube, the stays back to the rear wheel and the fork
	_tube(n, bb, seat, 0.017, frame)
	_tube(n, bb, head_b, 0.02, frame)
	_tube(n, seat + Vector3(0, -0.04, 0), head_t + Vector3(0, -0.03, 0), 0.016, frame)
	_tube(n, head_b, head_t, 0.022, frame)
	for s in [-1, 1]:
		_tube(n, bb + Vector3(s * 0.03, 0, 0), rear + Vector3(s * 0.05, 0, 0), 0.01, frame)
		_tube(n, seat + Vector3(s * 0.02, -0.05, 0), rear + Vector3(s * 0.05, 0, 0), 0.01, frame)
		_tube(n, head_b + Vector3(s * 0.02, 0, 0), front + Vector3(s * 0.05, 0, 0), 0.011, Color("#c9ccd0"))
	# the saddle on its post
	_tube(n, seat, seat + Vector3(0, 0.05, 0.015), 0.012, Color("#c9ccd0"))
	_box(n, Vector3(0.15, 0.05, 0.25), Color("#2a2522"), Vector3(0, SADDLE - 0.08, 0.2))
	# the bars: up from the head tube, then across, with grips
	var stem := head_t + Vector3(0, 0.14, 0.03)
	_tube(n, head_t, stem, 0.014, Color("#c9ccd0"))
	_tube(n, stem + Vector3(-0.28, 0, 0.06), stem + Vector3(0.28, 0, 0.06), 0.012, Color("#c9ccd0"))
	for s in [-1, 1]:
		_tube(n, stem + Vector3(s * 0.2, 0, 0.06), stem + Vector3(s * 0.29, 0, 0.06), 0.02, Color("#1b1b1d"), 0.0)
		var g := Node3D.new(); g.name = "Grip%d" % (0 if s < 0 else 1); g.position = stem + Vector3(s * 0.24, 0, 0.06); n.add_child(g)
	# the chainring, cranks and pedals, turning together
	var crank := Node3D.new(); crank.name = "Crank"; crank.position = bb; n.add_child(crank)
	var ring := TorusMesh.new(); ring.inner_radius = 0.085; ring.outer_radius = 0.1; ring.rings = 20; ring.ring_segments = 4
	_m(crank, ring, Color("#8a8d91"), Vector3(0.06, 0, 0), Vector3(0, 0, PI / 2), 0.8)
	for s in [-1, 1]:
		var arm := Node3D.new(); arm.rotation.x = 0.0 if s < 0 else PI; crank.add_child(arm)
		_box(arm, Vector3(0.015, 0.17, 0.03), Color("#8a8d91"), Vector3(s * 0.08, 0.085, 0), Vector3.ZERO, 0.8)
		_box(arm, Vector3(0.1, 0.02, 0.07), Color("#2a2a2c"), Vector3(s * 0.13, 0.17, 0))
	# a mudguard over the back wheel and a little basket on the front, for the bait
	_tube(n, rear + Vector3(0, R + 0.04, -0.2), rear + Vector3(0, R + 0.04, 0.2), 0.03, frame, 0.3)
	_box(n, Vector3(0.3, 0.16, 0.22), Color("#b08a55"), stem + Vector3(0, -0.05, -0.2))
	return n
