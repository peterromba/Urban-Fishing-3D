class_name Figure
## The townspeople: Lou, the guards, the groundskeepers and the HOA. They share the angler's build: smooth
## body parts lofted over cross-sections, in a person's proportions, on hips, knees, shoulders and elbows.

const HIP_Y := 0.92
const THIGH := 0.44
const SHIN := 0.4
const UPPER := 0.29
const FORE := 0.27

static func mat(c: Color, rough := 0.85) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = rough
	return m

static func _m(parent: Node3D, mesh: Mesh, material: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.material_override = material
	mi.position = pos; mi.rotation = rot; mi.scale = scl
	parent.add_child(mi)
	return mi

static func _j(parent: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new(); n.position = pos; parent.add_child(n)
	return n

static func _sph(r: float) -> SphereMesh:
	var s := SphereMesh.new(); s.radius = r; s.height = r * 2.0; s.radial_segments = 16; s.rings = 8
	return s

static func _box(s: Vector3) -> BoxMesh:
	var b := BoxMesh.new(); b.size = s
	return b

## A smooth body part: a skin stretched over a stack of cross-sections, top to bottom. Each one is
## [y, half width, depth in front, depth behind, x centre, z centre]; n above 2 squares the section off
## (a ribcage, a fist, a shoe), 2 is an ellipse. The ends close to a point, so give them small sections.
static var _cache := {}      # the same shape is only built once, however many people wear it

static func loft(rings: Array, seg := 20, n := 2.0) -> ArrayMesh:
	var key := "%s|%d|%.2f" % [rings, seg, n]
	if _cache.has(key): return _cache[key]
	var m := _loft(rings, seg, n)
	_cache[key] = m
	return m

static func _loft(rings: Array, seg: int, n: float) -> ArrayMesh:
	var rs := rings.duplicate()
	rs.sort_custom(func(a, b): return a[0] > b[0])
	# close both ends
	var top: Array = rs[0].duplicate(); top[0] += 0.001; top[1] = 0.0005; top[2] = 0.0005; top[3] = 0.0005
	var bot: Array = rs[-1].duplicate(); bot[0] -= 0.001; bot[1] = 0.0005; bot[2] = 0.0005; bot[3] = 0.0005
	rs.push_front(top); rs.push_back(bot)
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var e := 2.0 / n
	for r in rs:
		var x0: float = r[4] if r.size() > 4 else 0.0
		var z0: float = r[5] if r.size() > 5 else 0.0
		for k in seg:
			var a := TAU * k / seg
			var c := cos(a); var sn := sin(a)
			var cx := signf(sn) * pow(absf(sn), e)
			var cz := signf(c) * pow(absf(c), e)
			st.add_vertex(Vector3(x0 + float(r[1]) * cx, r[0], z0 - (float(r[2]) if c > 0.0 else float(r[3])) * cz))
	for i in rs.size() - 1:
		for k in seg:
			var a := i * seg + k
			var b := i * seg + (k + 1) % seg
			var c2 := (i + 1) * seg + k
			var d := (i + 1) * seg + (k + 1) % seg
			st.add_index(a); st.add_index(c2); st.add_index(b)
			st.add_index(b); st.add_index(c2); st.add_index(d)
	st.generate_normals()
	return st.commit()

## The rounded end of a limb: three sections closing a section of half width w (f in front, b behind)
## into a dome, upward or downward from y.
static func dome(y: float, w: float, f: float, b: float, up: bool, x0 := 0.0, z0 := 0.0) -> Array:
	var out := []
	for deg in [32.0, 60.0, 82.0]:
		var t := deg_to_rad(deg)
		out.append([y + (1.0 if up else -1.0) * w * sin(t), w * cos(t), f * cos(t), b * cos(t), x0, z0])
	return out

## A person standing at the origin, facing -Z, feet on the ground. o can hold: shirt, pants, shoes, skin,
## hair (Colors); hat (a Color for a ball cap, or leave it out); beard (a Color for a full beard and
## moustache); apron (a Color); girth (1 is slim, more is stouter); badge (true for a uniform's badge);
## shorts (true for bare knees); long_hair (true for hair to the shoulders). The joints come back as metas: legs, knees, arms, elbows, head.
static func person(o: Dictionary = {}) -> Node3D:
	var skin_c: Color = o.get("skin", Color("#d9a27c"))
	var shirt_c: Color = o.get("shirt", Color("#24365a"))
	var pants_c: Color = o.get("pants", Color("#24365a"))
	var hair_c: Color = o.get("hair", Color("#5d4331"))
	var g: float = o.get("girth", 1.0)
	var gw := 1.0 + (g - 1.0) * 0.45      # a heavier figure is wider too, and deeper in the chest
	var gc := 1.0 + (g - 1.0) * 0.4
	var skin := mat(skin_c, 0.62)
	var shirt := mat(shirt_c)
	var trim := mat(shirt_c.lightened(0.12))
	var pants := mat(pants_c, 0.9)
	var shoe := mat(o.get("shoes", Color("#2b2b2b")), 0.6)
	var p := Node3D.new()
	var pelvis := _j(p, Vector3(0, HIP_Y, 0))
	_m(pelvis, loft([[0.12, 0.15 * gw, 0.105 * g, 0.1 * gc], [0.05, 0.16 * gw, 0.11 * g, 0.115 * gc], [-0.04, 0.166 * gw, 0.112 * gc, 0.125 * gc], [-0.11, 0.15 * gw, 0.095, 0.105]] + dome(-0.11, 0.15 * gw, 0.095, 0.105, false).slice(0, 2), 22, 2.3), pants)
	_m(pelvis, loft([[0.085, 0.16 * gw, 0.114 * g, 0.117 * gc], [0.055, 0.164 * gw, 0.117 * g, 0.121 * gc]], 22, 2.3), mat(Color("#2b2b2b"), 0.5))   # a belt
	var legs := []; var knees := []; var arms := []; var elbows := []
	var bare: bool = o.get("shorts", false)
	for sx in [-1, 1]:
		var hip := _j(pelvis, Vector3(0.09 * sx * gw, -0.02, 0))
		var knee := _j(hip, Vector3(0, -THIGH, 0))
		if bare:
			_m(hip, loft(dome(0.0, 0.088, 0.09, 0.095, true) + [[0.0, 0.088, 0.09, 0.095], [-0.15, 0.083, 0.086, 0.088], [-0.3, 0.081, 0.082, 0.082], [-0.302, 0.062, 0.064, 0.064]], 18), pants)
			_m(hip, loft([[-0.22, 0.068, 0.07, 0.07], [-0.34, 0.058, 0.06, 0.06], [-THIGH, 0.05, 0.052, 0.05]] + dome(-THIGH, 0.05, 0.052, 0.05, false), 16), skin)
			_m(knee, loft(dome(0.0, 0.05, 0.052, 0.05, true) + [[0.0, 0.05, 0.052, 0.05], [-0.05, 0.049, 0.046, 0.053], [-0.13, 0.049, 0.043, 0.062], [-0.25, 0.039, 0.036, 0.044], [-0.34, 0.031, 0.032, 0.034], [-SHIN - 0.02, 0.03, 0.032, 0.033]], 16), skin)
		else:
			# trousers: a straight leg with a rounded knee, breaking over the shoe
			_m(hip, loft(dome(0.0, 0.088, 0.09, 0.095, true) + [[0.0, 0.088, 0.09, 0.095], [-0.15, 0.082, 0.085, 0.087], [-0.32, 0.068, 0.07, 0.07], [-THIGH, 0.062, 0.064, 0.062]] + dome(-THIGH, 0.062, 0.064, 0.062, false), 18), pants)
			_m(knee, loft(dome(0.0, 0.062, 0.064, 0.062, true) + [[0.0, 0.062, 0.064, 0.062], [-0.14, 0.058, 0.056, 0.064], [-0.3, 0.054, 0.054, 0.056], [-SHIN + 0.012, 0.054, 0.06, 0.054], [-SHIN + 0.01, 0.035, 0.035, 0.035]], 16), pants)
		var ankle := _j(knee, Vector3(0, -SHIN, 0))
		var up := [[0.088, 0.02, 0.03, 0.03, 0.0, 0.045], [0.07, 0.04, 0.052, 0.035, 0.0, 0.045], [0.02, 0.046, 0.078, 0.035, 0.0, 0.045], [-0.04, 0.048, 0.06, 0.035, 0.0, 0.045],
			[-0.1, 0.052, 0.037, 0.035, 0.0, 0.045], [-0.16, 0.046, 0.024, 0.033, 0.0, 0.045], [-0.188, 0.026, 0.013, 0.028, 0.0, 0.045]]
		_m(ankle, loft(up, 16, 2.5), shoe, Vector3.ZERO, Vector3(PI / 2, 0, 0))
		var sole := []
		for r in up: sole.append([r[0], float(r[1]) + 0.004, 0.006, 0.012, 0.0, 0.072])
		_m(ankle, loft(sole, 16, 2.6), mat(Color("#1c1c1c")), Vector3.ZERO, Vector3(PI / 2, 0, 0))
		hip.scale = Vector3(gw, 1, gw)
		legs.append(hip); knees.append(knee)
	var spine := _j(pelvis, Vector3(0, 0.1, 0))
	# the shirt, tucked in; a stouter figure carries it in front
	var torso := [[-0.03, 0.158 * gw, 0.112 * g, 0.108 * gc], [0.03, 0.156 * gw, 0.108 * g * g, 0.1 * gc], [0.12, 0.153 * gw, 0.11 * g * g, 0.098 * gc], [0.25, 0.16 * gw, 0.12 * g * gc, 0.105 * gc], [0.36, 0.165 * gc, 0.125 * gc, 0.11 * gc], [0.43, 0.164 * gc, 0.12 * gc, 0.108 * gc]]
	_m(spine, loft(torso, 24, 2.35), shirt)
	var chest := _j(spine, Vector3(0, 0.42, 0))
	_m(chest, loft([[-0.11, 0.168 * gc, 0.123 * gc, 0.11 * gc], [-0.05, 0.185 * gc, 0.118 * gc, 0.108 * gc], [-0.01, 0.18 * gc, 0.105 * gc, 0.1 * gc], [0.02, 0.14, 0.085, 0.088], [0.045, 0.095, 0.068, 0.074], [0.06, 0.068, 0.06, 0.066]], 24, 2.3), shirt)
	for sx in [-1, 1]:
		_m(chest, _box(Vector3(0.075, 0.012, 0.05)), trim, Vector3(0.045 * sx, 0.055, -0.07), Vector3(0.75, 0, -0.35 * sx))   # collar
	if g > 1.2: _m(chest, _sph(0.06), skin, Vector3(0, 0.1, -0.035), Vector3.ZERO, Vector3(1.05, 0.55, 0.9))   # a heavier neck under the chin
	if o.has("apron"):
		# a bib apron: over the chest and down past the belt, with a strap round the neck
		var am := mat(o.apron, 0.9)
		var ar := []
		for r in [[-0.3, 0.14 * gw, 0.118 * g, 0.0], [-0.1, 0.15 * gw, 0.12 * g, 0.0], [0.03, 0.15 * gw, 0.108 * g * g, 0.0], [0.12, 0.148 * gw, 0.11 * g * g, 0.0], [0.25, 0.13 * gw, 0.12 * g * gc, 0.0], [0.34, 0.1, 0.124 * gc, 0.0]]:
			ar.append([r[0], r[1], float(r[2]) + 0.012, 0.004, 0.0, -0.004])
		_m(spine, loft(ar, 20, 2.6), am)
		for sx in [-1, 1]: _m(chest, _box(Vector3(0.022, 0.2, 0.008)), am, Vector3(0.06 * sx, -0.005, -0.103 * gc), Vector3(-0.55, 0, 0.2 * sx))
	else:
		_m(chest, _box(Vector3(0.028, 0.4, 0.006)), trim, Vector3(0, -0.2, -0.123 - (g - 1.0) * 0.05), Vector3(-0.02, 0, 0))   # the button placket
	if o.get("badge", false):
		_m(chest, _sph(0.022), mat(Color("#e8c45a"), 0.3), Vector3(0.085, -0.08, -0.12), Vector3.ZERO, Vector3(1, 1.15, 0.25))
		for sx in [-1, 1]: _m(chest, _box(Vector3(0.07, 0.01, 0.05)), mat(shirt_c.darkened(0.25)), Vector3(0.15 * sx, 0.005, 0), Vector3(0, 0, -0.22 * sx))   # epaulettes
	# the neck and head
	_m(chest, loft([[0.02, 0.058, 0.054, 0.06], [0.08, 0.05, 0.05, 0.054, 0.0, -0.008], [0.17, 0.05, 0.05, 0.05, 0.0, -0.014]], 14), skin)
	var head := _j(chest, Vector3(0, 0.11, -0.012))
	head.scale = Vector3(1.08 * (1.0 + (g - 1.0) * 0.22), 1.08, 1.08 * (1.0 + (g - 1.0) * 0.08))      # a fuller face on a heavier figure
	var skull := [[0.012, 0.036, 0.03, 0.03, 0.0, -0.055], [0.026, 0.054, 0.046, 0.045, 0.0, -0.045], [0.048, 0.068, 0.078, 0.062, 0.0, -0.02], [0.075, 0.077, 0.097, 0.086],
		[0.105, 0.081, 0.1, 0.095], [0.135, 0.082, 0.096, 0.1], [0.165, 0.083, 0.098, 0.102], [0.195, 0.079, 0.089, 0.098], [0.22, 0.064, 0.069, 0.08], [0.238, 0.035, 0.037, 0.045]]
	_m(head, loft(skull, 24, 2.15), skin)
	_m(head, loft([[0.142, 0.009, 0.007, 0.01, 0.0, -0.092], [0.115, 0.012, 0.017, 0.01, 0.0, -0.094], [0.097, 0.017, 0.027, 0.012, 0.0, -0.094], [0.086, 0.015, 0.014, 0.012, 0.0, -0.094]], 10), skin)   # nose
	var hair := mat(hair_c, 0.95)
	var brow := mat(o.get("brow", hair_c), 0.9)
	for sx in [-1, 1]:
		_m(head, _sph(0.028), skin, Vector3(0.084 * sx, 0.118, 0.012), Vector3(0, 0.35 * sx, 0), Vector3(0.32, 1.0, 0.62))            # ear
		_m(head, _sph(0.0115), mat(Color("#f4f0e8"), 0.35), Vector3(0.033 * sx, 0.136, -0.082), Vector3.ZERO, Vector3(1.45, 0.85, 0.6))  # eye
		_m(head, _sph(0.0066), mat(Color("#3a2a1e"), 0.25), Vector3(0.033 * sx, 0.1355, -0.0885), Vector3.ZERO, Vector3(1, 1, 0.5))      # iris
		_m(head, _sph(0.014), skin, Vector3(0.033 * sx, 0.1475, -0.083), Vector3.ZERO, Vector3(1.5, 0.5, 0.7))                       # upper lid
		_m(head, _sph(0.013), brow, Vector3(0.035 * sx, 0.16, -0.087), Vector3(0, 0.25 * sx, -0.12 * sx), Vector3(1.55, 0.3, 0.55))   # eyebrow
		_m(head, _box(Vector3(0.004, 0.04, 0.016)), hair, Vector3(0.081 * sx, 0.135, -0.014))                                       # sideburns
	_m(head, _sph(0.02), mat(Color("#b0705f"), 0.6), Vector3(0, 0.058, -0.0905), Vector3.ZERO, Vector3(1.05, 0.2, 0.4))             # mouth
	_m(head, _sph(0.02), mat(skin_c.darkened(0.04), 0.6), Vector3(0, 0.049, -0.089), Vector3.ZERO, Vector3(0.8, 0.22, 0.4))         # lower lip
	var hr := [[0.055, 0.066, 0.001, 0.05, 0.0, 0.03], [0.09, 0.0825, 0.001, 0.063, 0.0, 0.03], [0.14, 0.0845, 0.001, 0.0725, 0.0, 0.03], [0.16, 0.084, 0.001, 0.072, 0.0, 0.03]]
	if not o.has("hat"): hr += [[0.2, 0.081, 0.001, 0.07, 0.0, 0.03], [0.23, 0.055, 0.001, 0.05, 0.0, 0.03]]
	if o.get("long_hair", false):
		# longer hair: down over the ears and the back of the neck to the shoulders
		_m(head, loft([[0.15, 0.087, 0.012, 0.076, 0.0, 0.03], [0.09, 0.09, 0.02, 0.07, 0.0, 0.03], [0.03, 0.088, 0.012, 0.06, 0.0, 0.035], [-0.03, 0.08, 0.004, 0.05, 0.0, 0.04], [-0.06, 0.06, 0.002, 0.035, 0.0, 0.045]], 20, 2.15), hair)
	_m(head, loft(hr, 20, 2.15), hair)
	if not o.has("hat"):
		_m(head, loft([[0.17, 0.084, 0.092, 0.104], [0.2, 0.082, 0.092, 0.101], [0.228, 0.067, 0.073, 0.083], [0.244, 0.038, 0.04, 0.048]], 22, 2.15), hair)   # the top of the hair
	else:
		var hat := mat(o.hat, 0.8)
		_m(head, loft([[0.166, 0.089, 0.103, 0.109], [0.2, 0.088, 0.099, 0.106], [0.232, 0.071, 0.076, 0.087], [0.252, 0.04, 0.042, 0.05], [0.26, 0.012, 0.014, 0.016]], 22, 2.15), hat)
		# the cap covers the hair: its band runs back from the temples above the ears, and dips at the back of the head
		_m(head, loft([[0.17, 0.0895, 0.035, 0.129, 0.0, -0.02], [0.15, 0.089, 0.035, 0.128, 0.0, -0.02], [0.146, 0.086, 0.032, 0.124, 0.0, -0.018]], 22, 2.15), hat)
		_m(head, loft([[0.152, 0.074, 0.001, 0.06, 0.0, 0.049], [0.134, 0.062, 0.001, 0.058, 0.0, 0.05], [0.126, 0.046, 0.001, 0.052, 0.0, 0.052]], 22, 2.15), hat)
		_m(head, loft([[0.0, 0.08, 0.01, 0.012, 0.0, 0.0], [-0.05, 0.076, 0.012, 0.009, 0.0, 0.003], [-0.085, 0.056, 0.012, 0.006, 0.0, 0.006], [-0.1, 0.028, 0.01, 0.004, 0.0, 0.008]], 14, 2.2), mat((o.hat as Color).darkened(0.12), 0.8), Vector3(0, 0.176, -0.085), Vector3(PI / 2 + 0.12, 0, 0))
	if o.has("beard"):
		# a full beard: it follows the jaw from ear to ear and hangs a little below the chin, with a moustache over it
		var bm := mat(o.beard, 1.0)
		_m(head, loft([[0.052, 0.076, 0.088, 0.03, 0.0, -0.012], [0.04, 0.073, 0.083, 0.03, 0.0, -0.022], [0.022, 0.06, 0.056, 0.03, 0.0, -0.048], [0.004, 0.046, 0.042, 0.03, 0.0, -0.056], [-0.014, 0.028, 0.026, 0.022, 0.0, -0.058]], 20, 2.2), bm)
		for sx in [-1, 1]:
			_m(head, _sph(0.036), bm, Vector3(0.066 * sx, 0.078, -0.03), Vector3(0.5, 0, 0), Vector3(0.36, 1.25, 0.95))          # up the cheek to the sideburn
			_m(head, _sph(0.017), bm, Vector3(0.015 * sx, 0.07, -0.096), Vector3(0, 0, -0.3 * sx), Vector3(1.3, 0.5, 0.55))     # the moustache
	# the arms: a short sleeve, the upper arm, a forearm and a hand
	for sx in [-1, 1]:
		var sh := _j(chest, Vector3(0.19 * sx * gc, -0.05, 0))
		_m(sh, loft([[0.046, 0.02, 0.03, 0.03, -0.014 * sx], [0.036, 0.04, 0.046, 0.046, -0.008 * sx], [0.015, 0.052, 0.055, 0.055], [-0.02, 0.055, 0.057, 0.057], [-0.09, 0.054, 0.055, 0.055], [-0.165, 0.053, 0.053, 0.053], [-0.167, 0.043, 0.043, 0.043]], 16), shirt)
		_m(sh, loft([[-0.1, 0.044, 0.046, 0.044], [-0.19, 0.041, 0.043, 0.041], [-UPPER, 0.036, 0.036, 0.036]] + dome(-UPPER, 0.036, 0.036, 0.036, false), 14), skin)
		var el := _j(sh, Vector3(0, -UPPER, 0))
		_m(el, loft(dome(0.0, 0.036, 0.036, 0.036, true) + [[0.0, 0.036, 0.036, 0.036], [-0.06, 0.04, 0.04, 0.04], [-0.15, 0.035, 0.034, 0.034], [-0.235, 0.028, 0.023, 0.023], [-FORE - 0.005, 0.026, 0.02, 0.02]], 14), skin)
		# an open hand, the fingers together
		_m(el, loft([[-FORE + 0.01, 0.024, 0.014, 0.014], [-FORE - 0.03, 0.034, 0.014, 0.014], [-FORE - 0.075, 0.032, 0.012, 0.012], [-FORE - 0.11, 0.024, 0.009, 0.009], [-FORE - 0.125, 0.012, 0.006, 0.006]], 12, 2.6), skin, Vector3.ZERO, Vector3(0, PI / 2, 0))
		sh.rotation = Vector3(0.05, 0, 0.07 * sx); el.rotation.x = 0.18
		sh.scale = Vector3(gc, 1, gc)
		arms.append(sh); elbows.append(el)
	p.set_meta("legs", legs); p.set_meta("knees", knees); p.set_meta("arms", arms); p.set_meta("elbows", elbows); p.set_meta("head", head)
	return p
