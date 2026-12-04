class_name Town3D
extends Node3D
## Turns the 2D tile map (town.gd) into a 3D town: ground, curbs and banks, water, bridges and docks,
## buildings, palms, bushes, fences, street lamps, and the collision you walk against.
## One 2D tile is Game.TS (2 m) across; tile (x, y) covers world x in [x, x+1]*TS and z in [y, y+1]*TS.

const T := Town.T
const WL := -0.45            # the water's surface
const DECK_THICK := 0.35
const TS := Game.TS

## Tile colors, close to the 2D game's palette.
const COL := {
	T.GRASS: "#86b85a", T.ROAD: "#55595e", T.WALK: "#c9c4b8", T.FAIR: "#8fcf6e", T.SAND: "#e8d6a4",
	T.CONC: "#b9b5ab", T.SFLOOR: "#6f7268", T.WALL: "#9a978d", T.TREE: "#7fb069", T.BUSH: "#7fb069",
	T.GATE: "#c9c4b8", T.GRATE: "#4a4d50", T.PATH: "#d8c79a", T.DOOR: "#b9b5ab", T.GAP: "#7fb069",
	T.DOCK: "#a47b52", T.HWALL: "#efe3c8", T.PGATE: "#d8c79a", T.HGATE: "#55595e", T.HIDE: "#b9b5ab",
	T.RUNWAY: "#3f4246", T.PLAZA: "#d9cfbd", T.BLD: "#b9b5ab", T.FENCE: "#7fb069",
}
const WALL_COLS := ["#f4ede0", "#f6e7d0", "#eef0ea", "#f3e3dc", "#e9eef2"]

var lamp_lights: Array[OmniLight3D] = []
var lamp_mat: StandardMaterial3D
var bld_mat: ShaderMaterial
var water_mat: ShaderMaterial

func build() -> void:
	Town.build()
	_ground()
	_water()
	_buildings()
	_props()
	_collision()

# ---------- helpers ----------
static func w3(x: float, y: float, h := 0.0) -> Vector3: return Vector3(x * TS, h, y * TS)
static func is_water(t: int) -> bool: return Town.is_water_t(t)
## A walkable tile laid over water: a bridge deck or a dock.
static func is_deck(x: int, y: int) -> bool:
	if not Town.inb(x, y): return false
	var i := Town.idx(x, y)
	return Town.region[i] > 0 and not is_water(Town.tile[i]) and Town.tile[i] in [T.ROAD, T.WALK, T.DOCK]
static func bottom_h(x: int, y: int) -> float:
	var d := 1 if is_deck(x, y) else int(Town.depth[Town.idx(x, y)]) if Town.inb(x, y) else 1
	return -1.0 - minf(d, 9) * 0.28

## How high a tile's top is. Water tiles return their bottom.
static func top_h(x: int, y: int) -> float:
	if not Town.inb(x, y): return 0.0
	var t := Town.t_at(x, y)
	if is_water(t) or is_deck(x, y): return bottom_h(x, y)
	match t:
		T.WALK: return 0.07
		T.CONC, T.BLD, T.DOOR, T.HIDE: return 0.04
		T.PLAZA: return 0.06
		T.WALL: return 1.3
		T.ROAD, T.RUNWAY: return 0.0
	return 0.02

static func _jit(c: Color, x: int, y: int, amt := 0.018) -> Color:
	var k := (Town.hash2(x, y) - 0.5) * 2.0 * amt
	return Color(clampf(c.r + k, 0, 1), clampf(c.g + k, 0, 1), clampf(c.b + k * 0.8, 0, 1))

func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, uv := Rect2(0, 0, 1, 1), uv2 := Vector2.ZERO) -> void:
	# a b c d go round the quad; the normal is worked out from them
	var n := (b - a).cross(d - a).normalized()
	if n == Vector3.ZERO: n = Vector3.UP
	st.set_normal(n); st.set_color(col); st.set_uv2(uv2)
	var uvs := [uv.position, Vector2(uv.end.x, uv.position.y), uv.end, Vector2(uv.position.x, uv.end.y)]
	var vs := [a, b, c, d]
	for k in [0, 1, 2, 0, 2, 3]:
		st.set_uv(uvs[k]); st.add_vertex(vs[k])

func _mesh_node(st: SurfaceTool, mat: Material, shadows := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi

# ---------- ground ----------
func _ground() -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bank := Color("#8a7a5c")
	for y in Town.MH:
		for x in Town.MW:
			var t := Town.t_at(x, y)
			var h := top_h(x, y)
			var c: Color
			if is_water(t) or is_deck(x, y): c = Color("#5d5a3e").darkened(minf(0.5, Town.depth[Town.idx(x, y)] * 0.05))
			else: c = _jit(Color(COL.get(t, "#7fb069")), x, y)
			if t == T.ROAD and Town.hash2(x * 5, y * 3) < 0.04: c = c.darkened(0.12)   # patches
			# lane dashes on long roads (left to the shader would be nicer; a darker tile is enough for now)
			_quad(st, w3(x, y, h), w3(x + 1, y, h), w3(x + 1, y + 1, h), w3(x, y + 1, h), c)
			# step faces down to lower neighbours: curbs, banks, storm drain walls
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nx: int = x + d.x
				var ny: int = y + d.y
				if not Town.inb(nx, ny): continue
				var nh := top_h(nx, ny)
				if nh >= h - 0.001: continue
				var wc := c.darkened(0.15)
				if (is_water(Town.t_at(nx, ny)) or is_deck(nx, ny)) and not (is_water(t) or is_deck(x, y)): wc = _jit(bank, x, y)
				if t == T.WALL: wc = c.darkened(0.08)
				_side(st, x, y, d, h, nh, wc)
	# driveways, a little above the grass
	for dw in Town.driveways:
		var r: Rect2 = dw.r
		var c := Color("#c4c0b6")
		_quad(st, w3(r.position.x, r.position.y, 0.035), w3(r.end.x, r.position.y, 0.035), w3(r.end.x, r.end.y, 0.035), w3(r.position.x, r.end.y, 0.035), c)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.92
	_mesh_node(st, mat, false)
	# bridge decks and docks: a slab over the water
	var ds := SurfaceTool.new(); ds.begin(Mesh.PRIMITIVE_TRIANGLES)
	for y in Town.MH:
		for x in Town.MW:
			if not is_deck(x, y): continue
			var t := Town.t_at(x, y)
			var c := _jit(Color(COL[t]), x, y)
			var top := 0.05 if t == T.DOCK else 0.0 if t == T.ROAD else 0.07
			_quad(ds, w3(x, y, top), w3(x + 1, y, top), w3(x + 1, y + 1, top), w3(x, y + 1, top), c)
			# the slab's underside, and its edges where it meets open water
			_quad(ds, w3(x, y + 1, -DECK_THICK), w3(x + 1, y + 1, -DECK_THICK), w3(x + 1, y, -DECK_THICK), w3(x, y, -DECK_THICK), c.darkened(0.4))
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if is_water(Town.t_at(x + d.x, y + d.y)): _side(ds, x, y, d, top, -DECK_THICK, c.darkened(0.25))
			if t == T.DOCK and (x + y) % 3 == 0:
				# pilings
				var p := w3(x + 0.15, y + 0.15)
				_box(ds, AABB(p + Vector3(0, -3, 0), Vector3(0.22, 3.3, 0.22)), Color("#6b5038"))
	var dmat := StandardMaterial3D.new(); dmat.vertex_color_use_as_albedo = true; dmat.roughness = 0.9
	_mesh_node(ds, dmat)

## A vertical face on tile (x, y)'s edge toward d, from height top down to bot.
func _side(st: SurfaceTool, x: int, y: int, d: Vector2i, top: float, bot: float, c: Color) -> void:
	var a: Vector2
	var b: Vector2
	match d:
		Vector2i(1, 0): a = Vector2(x + 1, y + 1); b = Vector2(x + 1, y)
		Vector2i(-1, 0): a = Vector2(x, y); b = Vector2(x, y + 1)
		Vector2i(0, 1): a = Vector2(x, y + 1); b = Vector2(x + 1, y + 1)
		_: a = Vector2(x + 1, y); b = Vector2(x, y)
	_quad(st, w3(a.x, a.y, top), w3(b.x, b.y, top), w3(b.x, b.y, bot), w3(a.x, a.y, bot), c)

func _box(st: SurfaceTool, bx: AABB, c: Color, uv2 := Vector2.ZERO, top := true) -> void:
	var p := bx.position
	var s := bx.size
	var v := func(i: float, j: float, k: float) -> Vector3: return p + Vector3(s.x * i, s.y * j, s.z * k)
	# sides with UVs in metres (u along the wall, v up), for the window shader
	var faces := [
		[v.call(0, 1, 1), v.call(1, 1, 1), v.call(1, 0, 1), v.call(0, 0, 1), s.x],   # south (+z)
		[v.call(1, 1, 0), v.call(0, 1, 0), v.call(0, 0, 0), v.call(1, 0, 0), s.x],   # north
		[v.call(1, 1, 1), v.call(1, 1, 0), v.call(1, 0, 0), v.call(1, 0, 1), s.z],   # east
		[v.call(0, 1, 0), v.call(0, 1, 1), v.call(0, 0, 1), v.call(0, 0, 0), s.z],   # west
	]
	for f in faces:
		_quad(st, f[0], f[1], f[2], f[3], c, Rect2(0, s.y, f[4], -s.y), uv2)
	if top: _quad(st, v.call(0, 1, 0), v.call(1, 1, 0), v.call(1, 1, 1), v.call(0, 1, 1), c.darkened(0.06), Rect2(0, 0, 1, 1), Vector2.ZERO)

# ---------- water ----------
func _water() -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for y in Town.MH:
		for x in Town.MW:
			var t := Town.t_at(x, y)
			if not (is_water(t) or is_deck(x, y)): continue
			# COLOR.r: how deep (0 at the bank), COLOR.g: which water (0 plain, 0.33 warm outflow, 0.66 storm drain, 1 offshore)
			var kind := 0.33 if t == T.WARM else 0.66 if t == T.SWATER else 1.0 if t == T.DEEP else 0.0
			var vs := []
			for c in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				# depth at the corner: the shallowest of the tiles touching it, so it fades at every bank
				var dmin := 9
				for o in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 0)]:
					var tx: int = x + c.x + o.x
					var ty: int = y + c.y + o.y
					var dd := 0
					if Town.inb(tx, ty) and (is_water(Town.t_at(tx, ty)) or is_deck(tx, ty)): dd = maxi(1, Town.depth[Town.idx(tx, ty)])
					dmin = mini(dmin, dd)
				vs.append([w3(x + c.x, y + c.y, WL), Color(dmin / 9.0, kind, 0)])
			st.set_normal(Vector3.UP)
			for k in [0, 1, 2, 0, 2, 3]:
				st.set_color(vs[k][1]); st.add_vertex(vs[k][0])
	water_mat = ShaderMaterial.new()
	water_mat.shader = load("res://scripts/water.gdshader")
	var mi := _mesh_node(st, water_mat, false)
	mi.name = "Water"

# ---------- buildings ----------
func _buildings() -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b in Town.buildings:
		_building(st, b)
	# bridge railings
	for br in Town.bridges:
		if br.get("foot", false) or br.get("road", false): pass
		var rc := Color("#e8e4da")
		if br.get("h", false):
			for yy in [br.y0, br.y1 + 1]:
				_box(st, AABB(w3(br.x0 - 0.1, yy - 0.05, 0.0), Vector3((br.x1 - br.x0 + 1.2) * TS, 0.9, 0.1 * TS)), rc)
		else:
			for xx in [br.x0, br.x1 + 1]:
				_box(st, AABB(w3(xx - 0.05, br.y0 - 0.1, 0.0), Vector3(0.1 * TS, 0.9, (br.y1 - br.y0 + 1.2) * TS)), rc)
	bld_mat = ShaderMaterial.new()
	bld_mat.shader = load("res://scripts/building.gdshader")
	_mesh_node(st, bld_mat)

## Wall height in metres, by kind.
static func wall_h(b: Dictionary) -> float:
	match b.kind:
		"house": return 3.2
		"sky": return float(b.ht) * 3.4
		"office": return 8.0
		"plant": return 10.0 if b.w > 6 else 6.0
		"club": return 5.0
		"shop", "fishmkt": return 4.5
		"shack", "bath", "booth": return 3.0
		"mega": return 9.0
		"flat": return 7.0
		"marina": return 5.0
		"atc": return 15.0
	return 4.0

func _building(st: SurfaceTool, b: Dictionary) -> void:
	var col := Color(b.color)
	var x: float = b.x
	var y: float = b.y
	var w: float = b.w
	var d: float = b.h
	var pos := w3(x, y)
	var size := Vector3(w * TS, 0, d * TS)
	var seed := Town.hash2(int(x) * 13, int(y) * 7)
	match b.kind:
		"house":
			var wall := Color(WALL_COLS[int(seed * 5) % 5])
			if b.get("home", false): wall = Color("#fbefc9")
			var inset := 0.35
			var bx := AABB(pos + Vector3(inset, 0, inset), Vector3(size.x - inset * 2, 3.2, size.z - inset * 2))
			_box(st, bx, wall, Vector2(1, seed), false)
			_gable(st, bx, col, wall)
			# the door, facing the street side (south)
			_quad(st, bx.position + Vector3(bx.size.x * 0.3, 2.1, bx.size.z + 0.01), bx.position + Vector3(bx.size.x * 0.3 + 0.9, 2.1, bx.size.z + 0.01),
				bx.position + Vector3(bx.size.x * 0.3 + 0.9, 0.0, bx.size.z + 0.01), bx.position + Vector3(bx.size.x * 0.3, 0.0, bx.size.z + 0.01), col.darkened(0.35))
		"tower":
			# the power station's cooling tower
			_cyl(st, pos + Vector3(size.x / 2, 0, size.z / 2), minf(size.x, size.z) * 0.42, minf(size.x, size.z) * 0.3, 18.0, col, 18)
		"volcano":
			_cyl(st, pos + Vector3(size.x / 2, -0.5, size.z / 2), minf(size.x, size.z) * 0.5, 0.6, 8.0, col, 14)
		"atc":
			var c := pos + Vector3(size.x / 2, 0, size.z / 2)
			_box(st, AABB(c - Vector3(1.0, 0, 1.0), Vector3(2.0, 13.0, 2.0)), col, Vector2.ZERO)
			_box(st, AABB(c + Vector3(-2.2, 13.0, -2.2), Vector3(4.4, 2.6, 4.4)), Color("#6fa8c8"), Vector2(3, seed))
			_box(st, AABB(c + Vector3(-2.5, 15.6, -2.5), Vector3(5.0, 0.4, 5.0)), col.darkened(0.2))
		_:
			var h := wall_h(b)
			var win := 2 if b.kind in ["sky", "office", "flat", "mega", "plant", "marina"] else 1
			if b.get("glass", false): win = 3
			var inset := 0.15
			var bx := AABB(pos + Vector3(inset, 0, inset), Vector3(size.x - inset * 2, h, size.z - inset * 2))
			_box(st, bx, col, Vector2(win, seed))
			# a parapet round the roof
			var pc := col.darkened(0.12)
			var p := bx.position + Vector3(0, h, 0)
			_box(st, AABB(p, Vector3(bx.size.x, 0.5, 0.25)), pc)
			_box(st, AABB(p + Vector3(0, 0, bx.size.z - 0.25), Vector3(bx.size.x, 0.5, 0.25)), pc)
			_box(st, AABB(p, Vector3(0.25, 0.5, bx.size.z)), pc)
			_box(st, AABB(p + Vector3(bx.size.x - 0.25, 0, 0), Vector3(0.25, 0.5, bx.size.z)), pc)
			if b.kind == "sky" and b.get("ant", false):
				_box(st, AABB(p + Vector3(bx.size.x / 2 - 0.15, 0, bx.size.z / 2 - 0.15), Vector3(0.3, 9.0, 0.3)), Color("#d0d0d0"))
			if b.kind == "sky" and b.get("heli", false):
				_cyl(st, p + Vector3(bx.size.x / 2, 0.05, bx.size.z / 2), minf(bx.size.x, bx.size.z) * 0.4, minf(bx.size.x, bx.size.z) * 0.4, 0.1, Color("#3a3d41"), 16)
			if b.kind in ["shop", "shack", "fishmkt", "marina", "mega"]:
				# an awning over the front
				var a0 := bx.position + Vector3(0, 2.8, bx.size.z)
				_quad(st, a0, a0 + Vector3(bx.size.x, 0, 0), a0 + Vector3(bx.size.x, -0.6, 1.4), a0 + Vector3(0, -0.6, 1.4), Color("#f4efe4") if b.kind != "shop" else Color("#f6c86d"))
			if b.get("pool", false):
				_box(st, AABB(p + Vector3(bx.size.x * 0.2, 0.02, bx.size.z * 0.25), Vector3(bx.size.x * 0.6, 0.1, bx.size.z * 0.5)), Color("#5ec8e0"))
			if b.label != "":
				var lb := Label3D.new()
				lb.text = b.label
				lb.font_size = 72 if h > 6 else 48
				lb.pixel_size = 0.01
				lb.outline_size = 12
				lb.modulate = Color.WHITE
				lb.outline_modulate = Color(0, 0, 0, 0.6)
				lb.position = bx.position + Vector3(bx.size.x / 2, minf(h - 0.8, 4.2 if h < 10 else h - 1.5), bx.size.z + 0.08)
				lb.width = bx.size.x * 90
				lb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				add_child(lb)
	if b.kind == "house" and b.label != "":
		var lb := Label3D.new()
		lb.text = b.label; lb.font_size = 40; lb.pixel_size = 0.01; lb.outline_size = 10
		lb.position = pos + Vector3(size.x / 2, 2.6, size.z - 0.3); add_child(lb)

## A gable roof over box bx, its ridge along the longer side.
func _gable(st: SurfaceTool, bx: AABB, roof: Color, wall: Color) -> void:
	var p := bx.position + Vector3(0, bx.size.y, 0)
	var ov := 0.35
	var rh := 1.7
	var sx := bx.size.x
	var sz := bx.size.z
	if sx >= sz:
		var r0 := p + Vector3(-ov, rh, sz / 2)
		var r1 := p + Vector3(sx + ov, rh, sz / 2)
		_quad(st, p + Vector3(-ov, -0.2, -ov), p + Vector3(sx + ov, -0.2, -ov), r1, r0, roof)
		_quad(st, r0, r1, p + Vector3(sx + ov, -0.2, sz + ov), p + Vector3(-ov, -0.2, sz + ov), roof.darkened(0.1))
		for e in [0.0, sx]:
			var a := p + Vector3(e, 0, 0)
			var bb := p + Vector3(e, 0, sz)
			var top := p + Vector3(e, rh, sz / 2)
			if e == sx: _tri(st, a, top, bb, wall)
			else: _tri(st, bb, top, a, wall)
	else:
		var r0 := p + Vector3(sx / 2, rh, -ov)
		var r1 := p + Vector3(sx / 2, rh, sz + ov)
		_quad(st, r0, r1, p + Vector3(-ov, -0.2, sz + ov), p + Vector3(-ov, -0.2, -ov), roof)
		_quad(st, p + Vector3(sx + ov, -0.2, -ov), p + Vector3(sx + ov, -0.2, sz + ov), r1, r0, roof.darkened(0.1))
		for e in [0.0, sz]:
			var a := p + Vector3(0, 0, e)
			var bb := p + Vector3(sx, 0, e)
			var top := p + Vector3(sx / 2, rh, e)
			if e == 0.0: _tri(st, a, top, bb, wall)
			else: _tri(st, bb, top, a, wall)

func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	var n := (b - a).cross(c - a).normalized()
	st.set_normal(n); st.set_color(col); st.set_uv2(Vector2.ZERO); st.set_uv(Vector2.ZERO)
	st.add_vertex(a); st.add_vertex(b); st.add_vertex(c)

## A tapered cylinder (or a cone, with r1 small) standing on base.
func _cyl(st: SurfaceTool, base: Vector3, r0: float, r1: float, h: float, col: Color, n: int) -> void:
	for i in n:
		var a0 := i * TAU / n
		var a1 := (i + 1) * TAU / n
		var p0 := base + Vector3(cos(a0) * r0, 0, sin(a0) * r0)
		var p1 := base + Vector3(cos(a1) * r0, 0, sin(a1) * r0)
		var q0 := base + Vector3(cos(a0) * r1, h, sin(a0) * r1)
		var q1 := base + Vector3(cos(a1) * r1, h, sin(a1) * r1)
		_quad(st, q1, q0, p0, p1, _jit(col, i, 3, 0.02))
		_tri(st, base + Vector3(0, h, 0), q0, q1, col.darkened(0.2))

# ---------- palms, bushes, fences, lamps ----------
func _props() -> void:
	var palms: Array[Transform3D] = []
	var bushes: Array[Transform3D] = []
	var fences: Array[Transform3D] = []
	var hedges: Array[Transform3D] = []
	for y in Town.MH:
		for x in Town.MW:
			var t := Town.t_at(x, y)
			var hs := Town.hash2(x * 11, y * 17)
			match t:
				T.TREE:
					var s := 0.85 + hs * 0.4
					palms.append(Transform3D(Basis(Vector3.UP, hs * TAU).scaled(Vector3(s, s, s)), w3(x + 0.5, y + 0.5)))
				T.BUSH:
					var s := 0.8 + hs * 0.4
					bushes.append(Transform3D(Basis(Vector3.UP, hs * TAU).scaled(Vector3(s * 1.1, s * 0.8, s)), w3(x + 0.5, y + 0.5, 0.1)))
				T.FENCE:
					var along_x := Town.t_at(x - 1, y) in [T.FENCE, T.GATE, T.GAP] or Town.t_at(x + 1, y) in [T.FENCE, T.GATE, T.GAP]
					fences.append(Transform3D(Basis(Vector3.UP, 0.0 if along_x else PI / 2), w3(x + 0.5, y + 0.5)))
				T.HWALL:
					hedges.append(Transform3D(Basis(), w3(x + 0.5, y + 0.5)))
	_multi(_palm_mesh(), palms)
	var bm := SphereMesh.new(); bm.radius = 0.85; bm.height = 1.4; bm.radial_segments = 10; bm.rings = 6
	var bmat := StandardMaterial3D.new(); bmat.albedo_color = Color("#3f7d3a"); bmat.roughness = 1.0
	bm.material = bmat
	_multi(bm, bushes)
	var fm := BoxMesh.new(); fm.size = Vector3(TS, 1.6, 0.08)
	var fmat := StandardMaterial3D.new(); fmat.albedo_color = Color(0.55, 0.58, 0.6, 0.75); fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fmat.albedo_texture = _chain_link(); fmat.uv1_scale = Vector3(6, 3, 1); fmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	fm.material = fmat
	var fmi := _multi(fm, fences); for t in fmi.multimesh.instance_count: fmi.multimesh.set_instance_transform(t, fmi.multimesh.get_instance_transform(t).translated(Vector3(0, 0.8, 0)))
	var hm := BoxMesh.new(); hm.size = Vector3(TS, 2.2, TS)
	var hmat := StandardMaterial3D.new(); hmat.albedo_color = Color("#efe3c8"); hm.material = hmat
	var hmi := _multi(hm, hedges); for t in hmi.multimesh.instance_count: hmi.multimesh.set_instance_transform(t, hmi.multimesh.get_instance_transform(t).translated(Vector3(0, 1.1, 0)))
	# street lamps: a pole and a head that glows at night
	var lamps: Array[Transform3D] = []
	for l in Town.lamps: lamps.append(Transform3D(Basis(), w3(l.x, l.y)))
	var pole := CylinderMesh.new(); pole.top_radius = 0.06; pole.bottom_radius = 0.09; pole.height = 4.6
	var pmat := StandardMaterial3D.new(); pmat.albedo_color = Color("#3a3d41"); pole.material = pmat
	var pmi := _multi(pole, lamps); for t in pmi.multimesh.instance_count: pmi.multimesh.set_instance_transform(t, pmi.multimesh.get_instance_transform(t).translated(Vector3(0, 2.3, 0)))
	var head := SphereMesh.new(); head.radius = 0.25; head.height = 0.4
	lamp_mat = StandardMaterial3D.new(); lamp_mat.albedo_color = Color("#fff3d6"); lamp_mat.emission_enabled = true; lamp_mat.emission = Color("#ffd98a")
	head.material = lamp_mat
	var lmi := _multi(head, lamps); for t in lmi.multimesh.instance_count: lmi.multimesh.set_instance_transform(t, lmi.multimesh.get_instance_transform(t).translated(Vector3(0, 4.6, 0)))
	lmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# a few real lights that follow you round at night, on the lamps nearest you
	for i in 10:
		var o := OmniLight3D.new(); o.omni_range = 11.0; o.light_color = Color("#ffcf87"); o.light_energy = 0.0; o.shadow_enabled = false
		add_child(o); lamp_lights.append(o)

func _multi(mesh: Mesh, xf: Array[Transform3D]) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xf.size()
	for i in xf.size(): mm.set_instance_transform(i, xf[i])
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm
	add_child(mi)
	return mi

func _chain_link() -> ImageTexture:
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	for y in 16:
		for x in 16:
			var on := (x + y) % 8 == 0 or (x - y + 16) % 8 == 0
			img.set_pixel(x, y, Color(0.75, 0.78, 0.8, 0.95) if on else Color(0, 0, 0, 0))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

## A palm: a leaning, tapering trunk and a crown of drooping fronds.
func _palm_mesh() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var trunk := Color("#8a6f4e")
	var segs := 6
	var top := Vector3.ZERO
	for i in segs:
		var u0 := float(i) / segs
		var u1 := float(i + 1) / segs
		var c0 := Vector3(u0 * u0 * 0.9, u0 * 6.0, 0)
		var c1 := Vector3(u1 * u1 * 0.9, u1 * 6.0, 0)
		var r0 := lerpf(0.22, 0.14, u0)
		var r1 := lerpf(0.22, 0.14, u1)
		for k in 7:
			var a0 := k * TAU / 7
			var a1 := (k + 1) * TAU / 7
			_quad(st, c1 + Vector3(cos(a1) * r1, 0, sin(a1) * r1), c1 + Vector3(cos(a0) * r1, 0, sin(a0) * r1), c0 + Vector3(cos(a0) * r0, 0, sin(a0) * r0), c0 + Vector3(cos(a1) * r0, 0, sin(a1) * r0), trunk.darkened(0.12 if i % 2 else 0.0))
		top = c1
	var leaf := Color("#4f9a3c")
	for k in 8:
		var a := k * TAU / 8 + 0.2
		var dir := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-dir.z, 0, dir.x)
		var pts := []
		for j in 6:
			var u := j / 5.0
			pts.append(top + dir * u * 2.6 + Vector3(0, sin(u * PI * 0.8) * 0.7 - u * u * 1.2, 0))
		for j in 5:
			var w0 := sin((j / 5.0) * PI) * 0.45 + 0.05
			var w1 := sin(((j + 1) / 5.0) * PI) * 0.45 + 0.05
			var p0: Vector3 = pts[j]
			var p1: Vector3 = pts[j + 1]
			var lc := leaf.darkened(0.1 * (k % 2))
			_quad(st, p0 - side * w0, p0 + side * w0, p1 + side * w1, p1 - side * w1, lc)
			_quad(st, p1 - side * w1, p1 + side * w1, p0 + side * w0, p0 - side * w0, lc.darkened(0.15))
	var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.roughness = 0.9
	st.set_material(m)
	return st.commit()

# ---------- collision ----------
## Blocked tiles merged into as few boxes as possible, plus the ground and the edges of the map.
func _collision() -> void:
	var body := StaticBody3D.new(); add_child(body)
	var floor_shape := CollisionShape3D.new()
	var fb := BoxShape3D.new(); fb.size = Vector3(Town.MW * TS, 1.0, Town.MH * TS)
	floor_shape.shape = fb; floor_shape.position = Vector3(Town.MW * TS / 2, -0.5, Town.MH * TS / 2)
	body.add_child(floor_shape)
	var blocked := PackedByteArray(); blocked.resize(Town.MW * Town.MH)
	for y in Town.MH:
		for x in Town.MW:
			var t := Town.t_at(x, y)
			if t in [T.BLD, T.FENCE, T.HWALL, T.WALL, T.DOOR]: blocked[Town.idx(x, y)] = 1
			elif is_water(t): blocked[Town.idx(x, y)] = 2
	# water is on its own layer (2), so it stops you walking in but not the camera
	var wbody := StaticBody3D.new(); wbody.collision_layer = 2; add_child(wbody)
	var used := PackedByteArray(); used.resize(blocked.size())
	for y in Town.MH:
		for x in Town.MW:
			var i := Town.idx(x, y)
			if not blocked[i] or used[i]: continue
			var w := 1
			var kind := blocked[i]
			while x + w < Town.MW and blocked[Town.idx(x + w, y)] == kind and not used[Town.idx(x + w, y)]: w += 1
			var h := 1
			var ok := true
			while ok and y + h < Town.MH:
				for k in w:
					if blocked[Town.idx(x + k, y + h)] != kind or used[Town.idx(x + k, y + h)]: ok = false; break
				if ok: h += 1
			for yy in h:
				for xx in w: used[Town.idx(x + xx, y + yy)] = 1
			_add_box(wbody if is_water(Town.t_at(x, y)) else body, Rect2(x, y, w, h), 4.0)
	# palm trunks
	for y in Town.MH:
		for x in Town.MW:
			if Town.t_at(x, y) == T.TREE:
				var cs := CollisionShape3D.new(); var c := CylinderShape3D.new(); c.radius = 0.3; c.height = 4.0
				cs.shape = c; cs.position = w3(x + 0.5, y + 0.5, 2.0); body.add_child(cs)
	# the edges of the map
	for r in [Rect2(-1, -1, Town.MW + 2, 1), Rect2(-1, Town.MH, Town.MW + 2, 1), Rect2(-1, 0, 1, Town.MH), Rect2(Town.MW, 0, 1, Town.MH)]:
		_add_box(body, r, 10.0)

func _add_box(body: StaticBody3D, r: Rect2, h: float) -> void:
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new(); b.size = Vector3(r.size.x * TS, h, r.size.y * TS)
	cs.shape = b; cs.position = Vector3((r.position.x + r.size.x / 2) * TS, h / 2 - 1.0, (r.position.y + r.size.y / 2) * TS)
	body.add_child(cs)

# ---------- night ----------
## Lamps glow at night; the ten nearest you cast real light.
func update_night(dk: float, near: Vector3) -> void:
	var on := clampf(dk / 0.4, 0.0, 1.0)
	lamp_mat.emission_energy_multiplier = on * 4.0
	bld_mat.set_shader_parameter("night", on)
	var lst: Array = Town.lamps.duplicate()
	var p2 := Vector2(near.x, near.z) / TS
	lst.sort_custom(func(a, b): return a.distance_squared_to(p2) < b.distance_squared_to(p2))
	for i in lamp_lights.size():
		var o := lamp_lights[i]
		if i < lst.size():
			o.position = w3(lst[i].x, lst[i].y, 4.3)
			o.light_energy = on * 2.2
