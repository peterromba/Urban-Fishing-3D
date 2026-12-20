class_name Town3D
extends Node3D
## Turns the 2D tile map (town.gd) into a 3D town: ground, curbs and banks, water, bridges and docks,
## buildings, palms, bushes, fences, street lamps, and the collision you walk against.
## One 2D tile is Game.TS (2 m) across; tile (x, y) covers world x in [x, x+1]*TS and z in [y, y+1]*TS.

const T := Town.T
const WL := -0.85            # the water's surface, low enough to paddle under the bridges
const DECK_THICK := 0.2
const FLOOD_Y := 0.2         # how deep the king tide gets over Low Street (the curbs are 0.07)
const TS := Game.TS

## Tile colors, close to the 2D game's palette.
const COL := {
	T.GRASS: "#86b85a", T.ROAD: "#55595e", T.WALK: "#c9c4b8", T.FAIR: "#8fcf6e", T.SAND: "#e8d6a4",
	T.CONC: "#b9b5ab", T.SFLOOR: "#6f7268", T.WALL: "#9a978d", T.TREE: "#7fb069", T.BUSH: "#7fb069",
	T.GATE: "#c9c4b8", T.GRATE: "#4a4d50", T.PATH: "#d8c79a", T.DOOR: "#b9b5ab", T.GAP: "#7fb069",
	T.DOCK: "#a47b52", T.HWALL: "#efe3c8", T.PGATE: "#d8c79a", T.HGATE: "#55595e", T.HIDE: "#b9b5ab",
	T.RUNWAY: "#3f4246", T.PLAZA: "#d9cfbd", T.BLD: "#b9b5ab", T.FENCE: "#7fb069",
}
const WALL_COLS := ["#f7e3c6", "#d9efe4", "#fbf0c9", "#d8e8f3", "#ece0f0", "#f6f3ec", "#f9dcd2"]

var lamp_lights: Array[OmniLight3D] = []
var porches: Array[AABB] = []   # porch roofs, so the camera can't slip under them
var lamp_mat: StandardMaterial3D
var bld_mat: ShaderMaterial
var water_mat: ShaderMaterial
var ground_mats: Array[ShaderMaterial] = []   # the streets and the docks, which get wet in the rain
var flood: MeshInstance3D       # the king tide over Low Street; main.gd raises it with Game.flood_level()

func build() -> void:
	Town.ensure(int(Game.S.get("level", 0)))
	if Drains.on():
		# the storm drains: just the floors and the water here; drains.gd adds the walls, roof and lights
		_ground(); _water(); _collision(); _lamp_stub()
		return
	_ground()
	_water()
	_outskirts()
	_buildings()
	_props()
	if Town.level == 1: _ironwater()
	_coach_stops()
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
	# a b c d go round the quad clockwise as seen from the front; the normal points out of the front
	var n := (d - a).cross(b - a).normalized()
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
	_find_natural()
	for y in Town.MH:
		for x in Town.MW:
			if natural[Town.idx(x, y)]: _natural_tile(st, x, y); continue
			var t := Town.t_at(x, y)
			if t == T.BLD and Drains.on() and not Drains.pillar(x, y): continue     # solid rock down in the drains
			var h := top_h(x, y)
			var wet := is_water(t) or is_deck(x, y)
			var c: Color = Color("#6b6544").darkened(minf(0.45, Town.depth[Town.idx(x, y)] * 0.05)) if wet else Color(COL.get(t, "#7fb069"))
			if Drains.on() and not wet: c = _jit(Color("#6e6f68"), x, y, 0.03)     # old wet concrete down in the drains
			var k := 10 if wet else ground_kind(t)
			_quad(st, w3(x, y, h), w3(x + 1, y, h), w3(x + 1, y + 1, h), w3(x, y + 1, h), c, Rect2(0, 0, 1, 1), Vector2(k, 0))
			# step faces down to lower neighbours: curbs, banks, storm drain walls
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nx: int = x + d.x
				var ny: int = y + d.y
				if not Town.inb(nx, ny): continue
				var nh := top_h(nx, ny)
				if nh >= h - 0.001: continue
				var wc := c.darkened(0.12)
				var wk := k
				if (is_water(Town.t_at(nx, ny)) or is_deck(nx, ny)) and not wet: wc = bank; wk = 8
				if t == T.WALL: wc = c.darkened(0.08); wk = 4
				if t == T.WALK: wc = Color("#b8b2a4"); wk = 4      # the curb
				_side(st, x, y, d, h, nh, wc, wk)
	# driveways, a little above the grass
	for dw in Town.driveways:
		var r: Rect2 = dw.r
		_quad(st, w3(r.position.x, r.position.y, 0.035), w3(r.end.x, r.position.y, 0.035), w3(r.end.x, r.end.y, 0.035), w3(r.position.x, r.end.y, 0.035), Color("#c9c4b8"), Rect2(0, 0, 1, 1), Vector2(4, 0))
	var mat := ShaderMaterial.new()
	mat.shader = load("res://scripts/ground.gdshader")
	_mesh_node(st, mat, false)
	ground_mats.append(mat)
	_lane_lines()
	# bridge decks and docks: a slab over the water
	var ds := SurfaceTool.new(); ds.begin(Mesh.PRIMITIVE_TRIANGLES)
	for y in Town.MH:
		for x in Town.MW:
			if not is_deck(x, y): continue
			var t := Town.t_at(x, y)
			var c := Color(COL[t])
			var top := 0.05 if t == T.DOCK else 0.0 if t == T.ROAD else 0.07
			_quad(ds, w3(x, y, top), w3(x + 1, y, top), w3(x + 1, y + 1, top), w3(x, y + 1, top), c, Rect2(0, 0, 1, 1), Vector2(11 if t == T.DOCK else ground_kind(t), 0))
			# the slab's underside, and its edges where it meets open water
			_quad(ds, w3(x, y + 1, -DECK_THICK), w3(x + 1, y + 1, -DECK_THICK), w3(x + 1, y, -DECK_THICK), w3(x, y, -DECK_THICK), c.darkened(0.4), Rect2(0, 0, 1, 1), Vector2(4, 0))
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if is_water(Town.t_at(x + d.x, y + d.y)): _side(ds, x, y, d, top, -DECK_THICK, c.darkened(0.25), 4)
			if t == T.DOCK and (x + y) % 3 == 0:
				# pilings
				var p := w3(x + 0.15, y + 0.15)
				_box(ds, AABB(p + Vector3(0, -3, 0), Vector3(0.22, 3.3, 0.22)), Color("#6b5038"), Vector2(8, 0))
	var dmat := ShaderMaterial.new(); dmat.shader = load("res://scripts/ground.gdshader")
	_mesh_node(ds, dmat)
	ground_mats.append(dmat)

## A vertical face on tile (x, y)'s edge toward d, from height top down to bot.
func _side(st: SurfaceTool, x: int, y: int, d: Vector2i, top: float, bot: float, c: Color, k := 8) -> void:
	var a: Vector2
	var b: Vector2
	match d:
		Vector2i(1, 0): a = Vector2(x + 1, y + 1); b = Vector2(x + 1, y)
		Vector2i(-1, 0): a = Vector2(x, y); b = Vector2(x, y + 1)
		Vector2i(0, 1): a = Vector2(x, y + 1); b = Vector2(x + 1, y + 1)
		_: a = Vector2(x + 1, y); b = Vector2(x, y)
	_quad(st, w3(a.x, a.y, top), w3(b.x, b.y, top), w3(b.x, b.y, bot), w3(a.x, a.y, bot), c, Rect2(0, 0, 1, 1), Vector2(k, 0))

# ---------- natural ponds and lakes: round, sloping dirt banks ----------
## Ponds and lakes with grass, sand or bushes round them (not the concrete canals) get a smooth bed that
## slopes up into a rounded shoreline, instead of square tiles and straight dirt walls. Only the look
## changes: where you can stand and cast still goes by the tiles.
const SOFT := [T.GRASS, T.SAND, T.BUSH, T.TREE, T.FAIR, T.PATH, T.HIDE]
const SUB := 4                       # each tile split 4 x 4 near a natural shore
var natural := PackedByteArray()     # tiles drawn as a smooth natural shore
var wmask := PackedFloat32Array()    # water (1) or not (0), blurred over the 3 x 3 tiles round each tile
var nbot := PackedFloat32Array()     # the bed's depth under each tile, carried a tile out onto the bank

func _find_natural() -> void:
	var n := Town.MW * Town.MH
	natural.resize(n); natural.fill(0)
	# which water regions have soft banks: most of the land touching them is grass, sand and the like
	var soft := {}
	var hard := {}
	for y in Town.MH:
		for x in Town.MW:
			if not is_water(Town.t_at(x, y)) or is_deck(x, y): continue
			var r := Town.region[Town.idx(x, y)]
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nx: int = x + d.x
				var ny: int = y + d.y
				if not Town.inb(nx, ny): continue
				var nt := Town.t_at(nx, ny)
				if is_water(nt) or is_deck(nx, ny): continue
				if nt in SOFT: soft[r] = int(soft.get(r, 0)) + 1
				else: hard[r] = int(hard.get(r, 0)) + 1
	var nat := {}
	for r in soft:
		if r != 0 and float(soft[r]) >= 0.7 * float(soft[r] + int(hard.get(r, 0))): nat[r] = true
	# the water of those regions, and the soft land right round it
	var mask := PackedFloat32Array(); mask.resize(n)
	for y in Town.MH:
		for x in Town.MW:
			var i := Town.idx(x, y)
			var t := Town.tile[i]
			if is_water(t) and not is_deck(x, y) and nat.has(Town.region[i]):
				natural[i] = 1; mask[i] = 1.0
	var ring := PackedByteArray(); ring.resize(n)
	for y in Town.MH:
		for x in Town.MW:
			var i := Town.idx(x, y)
			if natural[i] or not (Town.tile[i] in SOFT): continue
			for oy in range(-1, 2):
				for ox in range(-1, 2):
					if Town.inb(x + ox, y + oy) and natural[Town.idx(x + ox, y + oy)] and mask[Town.idx(x + ox, y + oy)] > 0.0: ring[i] = 1
	for i in n: if ring[i]: natural[i] = 1
	# next to other water (a canal, a dock) the tile stays square, so the two beds meet
	for y in Town.MH:
		for x in Town.MW:
			var i := Town.idx(x, y)
			if not natural[i]: continue
			for oy in range(-1, 2):
				for ox in range(-1, 2):
					var nx := x + ox; var ny := y + oy
					if not Town.inb(nx, ny): continue
					var j := Town.idx(nx, ny)
					var nt := Town.tile[j]
					if not natural[j] and (is_water(nt) or is_deck(nx, ny)): natural[i] = 2
	for i in n: if natural[i] == 2: natural[i] = 0
	# the blurred water mask and the bed depth
	wmask.resize(n); nbot.resize(n)
	for y in Town.MH:
		for x in Town.MW:
			var i := Town.idx(x, y)
			var sum := 0.0
			var deep := 0.0
			var cnt := 0
			for oy in range(-1, 2):
				for ox in range(-1, 2):
					var nx := clampi(x + ox, 0, Town.MW - 1); var ny := clampi(y + oy, 0, Town.MH - 1)
					var j := Town.idx(nx, ny)
					var wv := 1.0 if is_water(Town.tile[j]) and not is_deck(nx, ny) else 0.0
					sum += wv
					if wv > 0.0: deep += bottom_h(nx, ny); cnt += 1
			wmask[i] = sum / 9.0
			nbot[i] = deep / cnt if cnt > 0 else -1.28

## The field at a point in tile units, bilinear between tile centres.
func _field(arr: PackedFloat32Array, p: Vector2) -> float:
	var q := p - Vector2(0.5, 0.5)
	var x0 := floori(q.x); var y0 := floori(q.y)
	var fx := q.x - x0; var fy := q.y - y0
	var a := arr[Town.idx(clampi(x0, 0, Town.MW - 1), clampi(y0, 0, Town.MH - 1))]
	var b := arr[Town.idx(clampi(x0 + 1, 0, Town.MW - 1), clampi(y0, 0, Town.MH - 1))]
	var c := arr[Town.idx(clampi(x0, 0, Town.MW - 1), clampi(y0 + 1, 0, Town.MH - 1))]
	var d := arr[Town.idx(clampi(x0 + 1, 0, Town.MW - 1), clampi(y0 + 1, 0, Town.MH - 1))]
	return lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fy)

## The height of a natural shore at a point: the bank stays level on land and slopes down into the water.
func _soft_h(p: Vector2) -> float:
	var w := _field(wmask, p)
	var s := smoothstep(0.42, 0.9, w)
	return lerpf(0.02, _field(nbot, p), s)

## The colour of a natural bank by height: grass down to the edge, a band of damp dirt, then the bed.
func _soft_col(h: float, land: Color, bank: Color, bed: Color) -> Color:
	if h > -0.03: return land
	if h > -0.35: return land.lerp(bank, (-0.03 - h) / 0.32)
	if h > WL: return bank.lerp(bank.darkened(0.15), (-0.35 - h) / (-0.35 - WL))
	return bank.darkened(0.15).lerp(bed.darkened(0.3), clampf((WL - h) / 1.4, 0.0, 1.0))

func _natural_tile(st: SurfaceTool, x: int, y: int) -> void:
	var t := Town.t_at(x, y)
	var land := Color(COL.get(t if not is_water(t) else T.GRASS, "#7fb069"))
	var lk := ground_kind(t if not is_water(t) else T.GRASS)
	var bank := Color("#8a7a5c")
	var bed := Color("#6b6544")
	var hs := []
	for j in SUB + 1:
		var row := []
		for i in SUB + 1: row.append(_soft_h(Vector2(x + float(i) / SUB, y + float(j) / SUB)))
		hs.append(row)
	for j in SUB:
		for i in SUB:
			var x0 := x + float(i) / SUB; var x1 := x + float(i + 1) / SUB
			var y0 := y + float(j) / SUB; var y1 := y + float(j + 1) / SUB
			var h00: float = hs[j][i]; var h10: float = hs[j][i + 1]; var h11: float = hs[j + 1][i + 1]; var h01: float = hs[j + 1][i]
			var avg := (h00 + h10 + h11 + h01) / 4.0
			var k := lk if avg > -0.25 else 8 if avg > WL - 0.15 else 10
			var vs := [Vector3(x0 * TS, h00, y0 * TS), Vector3(x1 * TS, h10, y0 * TS), Vector3(x1 * TS, h11, y1 * TS), Vector3(x0 * TS, h01, y1 * TS)]
			var n: Vector3 = ((vs[3] as Vector3) - vs[0]).cross((vs[1] as Vector3) - vs[0]).normalized()
			st.set_normal(n); st.set_uv2(Vector2(k, 0))
			for q in [0, 1, 2, 0, 2, 3]:
				st.set_color(_soft_col((vs[q] as Vector3).y, land, bank, bed)); st.set_uv(Vector2(q % 2, q / 2)); st.add_vertex(vs[q])
	# a skirt down the edges that meet square tiles, so there's never a crack between the two
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var nx: int = x + d.x; var ny: int = y + d.y
		if not Town.inb(nx, ny) or natural[Town.idx(nx, ny)]: continue
		for i in SUB:
			var a: Vector2; var b: Vector2
			match d:
				Vector2i(1, 0): a = Vector2(x + 1, y + float(i + 1) / SUB); b = Vector2(x + 1, y + float(i) / SUB)
				Vector2i(-1, 0): a = Vector2(x, y + float(i) / SUB); b = Vector2(x, y + float(i + 1) / SUB)
				Vector2i(0, 1): a = Vector2(x + float(i) / SUB, y + 1); b = Vector2(x + float(i + 1) / SUB, y + 1)
				_: a = Vector2(x + float(i + 1) / SUB, y); b = Vector2(x + float(i) / SUB, y)
			var ha := _soft_h(a); var hb := _soft_h(b)
			_quad(st, Vector3(a.x * TS, ha, a.y * TS), Vector3(b.x * TS, hb, b.y * TS), Vector3(b.x * TS, -3.0, b.y * TS), Vector3(a.x * TS, -3.0, a.y * TS), bank.darkened(0.1), Rect2(0, 0, 1, 1), Vector2(8, 0))

## Which surface pattern the ground shader draws on a tile.
static func ground_kind(t: int) -> int:
	match t:
		T.FAIR: return 1
		T.ROAD, T.HGATE, T.GRATE: return 2
		T.WALK, T.GATE: return 3
		T.CONC, T.BLD, T.DOOR, T.HIDE, T.SFLOOR, T.WALL, T.DOCK: return 4
		T.PLAZA: return 5
		T.SAND: return 6
		T.PATH, T.PGATE: return 7
		T.RUNWAY: return 9
	return 0

## Painted lines: dashed centre lines down the streets (double yellow on the wide ones) and the
## runway's centre line, worked out from how wide each run of road tiles is.
func _lane_lines() -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var white := Color(0.92, 0.92, 0.88)
	var yellow := Color(0.95, 0.78, 0.25)
	var road := func(x: int, y: int) -> bool: return Town.t_at(x, y) == T.ROAD
	for y in Town.MH:
		for x in Town.MW:
			if not road.call(x, y): continue
			# how far the road runs up and down, and left and right, from here
			var y0 := y
			while road.call(x, y0 - 1): y0 -= 1
			var y1 := y
			while road.call(x, y1 + 1): y1 += 1
			var x0 := x
			while road.call(x0 - 1, y): x0 -= 1
			var x1 := x
			while road.call(x1 + 1, y): x1 += 1
			var hh := y1 - y0 + 1      # the road's width, if it runs east-west
			var ww := x1 - x0 + 1      # and if it runs north-south
			var lift := 0.012 + (0.0 if not is_deck(x, y) else 0.0)
			if hh <= 3 and ww > 4 and y == y0:
				# an east-west street: one line down the middle, dashed
				var cz := (y0 + y1 + 1) / 2.0
				if hh == 3:
					for o in [-0.06, 0.06]: _flat(st, Rect2(x, cz + o - 0.025, 1, 0.05), lift, yellow)
				elif x % 2 == 0: _flat(st, Rect2(x + 0.1, cz - 0.03, 0.8, 0.06), lift, white)
			elif ww <= 3 and hh > 4 and x == x0:
				var cx := (x0 + x1 + 1) / 2.0
				if ww == 3:
					for o in [-0.06, 0.06]: _flat(st, Rect2(cx + o - 0.025, y, 0.05, 1), lift, yellow)
				elif y % 2 == 0: _flat(st, Rect2(cx - 0.03, y + 0.1, 0.06, 0.8), lift, white)
	# the runway: a dashed centre line and the edge lines
	for x in range(84, 111):
		if x % 2 == 0: _flat(st, Rect2(x + 0.1, 99.45, 0.8, 0.1), 0.012, white)
		_flat(st, Rect2(x, 97.1, 1, 0.06), 0.012, white); _flat(st, Rect2(x, 101.84, 1, 0.06), 0.012, white)
	var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.vertex_color_is_srgb = true; m.roughness = 0.8
	_mesh_node(st, m, false)

func _flat(st: SurfaceTool, r: Rect2, h: float, c: Color) -> void:
	_quad(st, w3(r.position.x, r.position.y, h), w3(r.end.x, r.position.y, h), w3(r.end.x, r.end.y, h), w3(r.position.x, r.end.y, h), c)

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
	# the top: a gravel roof on a building, plain on anything else
	if top: _quad(st, v.call(0, 1, 0), v.call(1, 1, 0), v.call(1, 1, 1), v.call(0, 1, 1), c.darkened(0.06) if uv2.x == 0 else Color("#a7a39a"), Rect2(0, 0, s.x, s.z), Vector2(5, uv2.y) if uv2.x > 0 else Vector2.ZERO)

# ---------- water ----------
func _water() -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for y in Town.MH:
		for x in Town.MW:
			var t := Town.t_at(x, y)
			if not (is_water(t) or is_deck(x, y)): continue
			# COLOR.r: how deep (0 at the bank), COLOR.g: which water (0 plain, 0.33 warm outflow, 0.66 storm drain, 1 offshore)
			var kind := 0.33 if t == T.WARM else 0.66 if t == T.SWATER else 1.0 if t == T.DEEP else 0.0
			# COLOR.b: the storm drains' Glow Pool lights up from below, and the King's Cistern a little
			var reg := Town.region[Town.idx(x, y)]
			var glow := 1.0 if Drains.on() and reg == Drains.GLOW else 0.3 if Drains.on() and reg == Drains.CISTERN else 0.0
			var vs := []
			for c in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				# depth at the corner: the shallowest of the tiles touching it, so it fades at every bank
				var dmin := 9
				for o in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 0)]:
					var tx: int = x + c.x + o.x
					var ty: int = y + c.y + o.y
					var dd := 0
					# past the edge of the map the water carries on (see _outskirts), so no shallow rim there
					tx = clampi(tx, 0, Town.MW - 1); ty = clampi(ty, 0, Town.MH - 1)
					if is_water(Town.t_at(tx, ty)) or is_deck(tx, ty): dd = maxi(1, Town.depth[Town.idx(tx, ty)])
					dmin = mini(dmin, dd)
				vs.append([w3(x + c.x, y + c.y, WL), Color(dmin / 9.0, kind, glow)])
			st.set_normal(Vector3.UP)
			for k in [0, 1, 2, 0, 2, 3]:
				st.set_color(vs[k][1]); st.add_vertex(vs[k][0])
	water_mat = ShaderMaterial.new()
	water_mat.shader = load("res://scripts/water.gdshader")
	var mi := _mesh_node(st, water_mat, false)
	mi.name = "Water"
	# the king tide: bay water a few inches deep over the floodable tiles, the same shader, kept shallow
	var fs := SurfaceTool.new(); fs.begin(Mesh.PRIMITIVE_TRIANGLES)
	for y in Town.MH:
		for x in Town.MW:
			if not Town.floodable[Town.idx(x, y)]: continue
			var q := [w3(x, y), w3(x + 1, y), w3(x + 1, y + 1), w3(x, y + 1)]
			fs.set_normal(Vector3.UP); fs.set_color(Color(0.3, 0, 0))
			for k in [0, 1, 2, 0, 2, 3]: fs.add_vertex(q[k])
	flood = _mesh_node(fs, water_mat, false)
	flood.name = "Flood"; flood.visible = false

# ---------- past the edge of the map ----------
const OUT := 160          # tiles of country drawn past each edge, with the canals and the bay carrying on
const FAR := 1500         # and then plain grass, and the sea to the south, out to the horizon
const SEA_Y := 161        # from here down the map's edges are bay and then open sea

## Water out here if the edge tile it lines up with is water (so canals run on out of town and the bay
## opens out); grass everywhere else.
static func _out_wet(x: int, y: int) -> bool:
	if Town.level == 0 and y >= SEA_Y and (x < 0 or x >= Town.MW or y >= Town.MH): return true
	var cx := clampi(x, 0, Town.MW - 1)
	var cy := clampi(y, 0, Town.MH - 1)
	return is_water(Town.t_at(cx, cy)) or is_deck(cx, cy)

## So the town doesn't stop at a cliff into nothing: grass on past the edges, the canals running on out of
## town, the bay opening into the sea to the south. You can't walk out there (the map's edge walls stay),
## it's only something to look at. Rows of the same thing are drawn as one long quad to keep it cheap.
func _outskirts() -> void:
	var gs := SurfaceTool.new(); gs.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ws := SurfaceTool.new(); ws.begin(Mesh.PRIMITIVE_TRIANGLES)
	var grass := Color(COL[T.GRASS])
	var bank := Color("#8a7a5c")
	var gh := 0.02
	for y in range(-OUT, Town.MH + OUT):
		var x := -OUT
		while x < Town.MW + OUT:
			if Town.inb(x, y): x = Town.MW; continue
			# a run of cells along the row that are all grass or all the same water
			var wet := _out_wet(x, y)
			var cx := clampi(x, 0, Town.MW - 1); var cy := clampi(y, 0, Town.MH - 1)
			var bed := top_h(cx, cy) if wet else gh
			var x2 := x + 1
			while x2 < Town.MW + OUT and not Town.inb(x2, y) and _out_wet(x2, y) == wet \
					and (not wet or top_h(clampi(x2, 0, Town.MW - 1), cy) == bed): x2 += 1
			if wet:
				var deep := Town.t_at(cx, cy) == T.DEEP or y >= Town.MH
				if y >= Town.MH: bed = bottom_h(cx, Town.MH - 1)
				_quad(gs, w3(x, y, bed), w3(x2, y, bed), w3(x2, y + 1, bed), w3(x, y + 1, bed), Color("#6b6544").darkened(0.4), Rect2(0, 0, 1, 1), Vector2(10, 0))
				var wc := Color(1.0, 1.0 if deep else 0.0, 0)
				ws.set_normal(Vector3.UP)
				for v in [w3(x, y, WL), w3(x2, y, WL), w3(x2, y + 1, WL), w3(x, y, WL), w3(x2, y + 1, WL), w3(x, y + 1, WL)]:
					ws.set_color(wc); ws.add_vertex(v)
			else:
				_quad(gs, w3(x, y, gh), w3(x2, y, gh), w3(x2, y + 1, gh), w3(x, y + 1, gh), grass, Rect2(0, 0, 1, 1), Vector2(0, 0))
				# banks down to the water beside this run, and a step down to anything lower at the map's edge
				for xx in range(x, x2):
					for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
						var nx: int = xx + d.x
						var ny: int = y + d.y
						var nh: float
						if Town.inb(nx, ny): nh = top_h(nx, ny)
						elif _out_wet(nx, ny): nh = top_h(clampi(nx, 0, Town.MW - 1), clampi(ny, 0, Town.MH - 1))
						else: continue
						if nh >= gh - 0.001: continue
						_side(gs, xx, y, d, gh, nh, bank if nh < -0.5 else grass.darkened(0.12), 8 if nh < -0.5 else 0)
			x = x2
	# and on to the horizon: grass to the north, east and west, the open sea to the south
	var o := float(OUT)
	var f := float(FAR)
	var w := float(Town.MW)
	var h := float(Town.MH)
	for r in [Rect2(-f, -f, w + 2 * f, f - o), Rect2(-f, -o, f - o, SEA_Y + o), Rect2(w + o, -o, f - o, SEA_Y + o)]:
		_quad(gs, w3(r.position.x, r.position.y, gh), w3(r.end.x, r.position.y, gh), w3(r.end.x, r.end.y, gh), w3(r.position.x, r.end.y, gh), grass, Rect2(0, 0, 1, 1), Vector2(0, 0))
	var sea_bed := bottom_h(0, Town.MH - 1)
	for r in [Rect2(-f, SEA_Y, f - o, h + f - SEA_Y), Rect2(w + o, SEA_Y, f - o, h + f - SEA_Y), Rect2(-o, h + o, w + 2 * o, f - o)]:
		_quad(gs, w3(r.position.x, r.position.y, sea_bed), w3(r.end.x, r.position.y, sea_bed), w3(r.end.x, r.end.y, sea_bed), w3(r.position.x, r.end.y, sea_bed), Color("#6b6544").darkened(0.4), Rect2(0, 0, 1, 1), Vector2(10, 0))
		ws.set_normal(Vector3.UP)
		for v in [w3(r.position.x, r.position.y, WL), w3(r.end.x, r.position.y, WL), w3(r.end.x, r.end.y, WL), w3(r.position.x, r.position.y, WL), w3(r.end.x, r.end.y, WL), w3(r.position.x, r.end.y, WL)]:
			ws.set_color(Color(1, 1, 0)); ws.add_vertex(v)
	# the far grass stops at the sea with a bank on the west and east sides
	for side in [[-f, -o], [w + o, w + f]]:
		var a := w3(side[1], SEA_Y, gh); var b := w3(side[0], SEA_Y, gh)
		_quad(gs, a, b, Vector3(b.x, sea_bed, b.z), Vector3(a.x, sea_bed, a.z), bank, Rect2(0, 0, 1, 1), Vector2(8, 0))
	var gmat := ShaderMaterial.new(); gmat.shader = load("res://scripts/ground.gdshader")
	var gmi := _mesh_node(gs, gmat, false); gmi.name = "Outskirts"
	var wmi := _mesh_node(ws, water_mat, false); wmi.name = "OutskirtsWater"
	for mi in [gmi, wmi]: mi.extra_cull_margin = 0.0

# ---------- buildings ----------
func _buildings() -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b in Town.buildings:
		_building(st, b)
	# bridge railings
	for br in Town.bridges:
		if br.get("high", false): continue   # the viaduct is built in _ironwater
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
	if b.kind == "shop" and Town.level == 0: return   # Lou's is built by scripts/lous.gd, so you can walk in
	var col := Color(b.color)
	var x: float = b.x
	var y: float = b.y
	var w: float = b.w
	var d: float = b.h
	var pos := w3(x, y)
	var size := Vector3(w * TS, 0, d * TS)
	var seed := float(int(Town.hash2(int(x) * 13, int(y) * 7) * 97.0))   # a whole number, for the shader
	match b.kind:
		"house":
			_house(st, b, pos, size, seed)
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

## A house: pastel stucco walls with framed windows (drawn by the shader), a shingled gable roof
## with white fascia and soffits, a front door with a little porch roof, and sometimes a chimney
## and an air-conditioner box round the side.
func _house(st: SurfaceTool, b: Dictionary, pos: Vector3, size: Vector3, seed: float) -> void:
	var h1 := Town.hash2(int(b.x) * 31, int(b.y) * 17)
	var h2 := Town.hash2(int(b.x) * 7, int(b.y) * 41)
	var wall := Color(WALL_COLS[int(h1 * WALL_COLS.size()) % WALL_COLS.size()])
	if b.get("home", false): wall = Color("#fbefc9")
	var roof := Color(b.color)
	var inset := 0.35
	var bx := AABB(pos + Vector3(inset, 0, inset), Vector3(size.x - inset * 2, 3.2, size.z - inset * 2))
	_box(st, bx, wall, Vector2(1, seed), false)
	_gable(st, bx, roof, wall)
	var trim := Color("#f8f6f0")
	# the front door, toward the street side (south), in a white frame, with a step and a porch roof
	var dx := bx.size.x * (0.22 + 0.15 * h2)
	var f := bx.position + Vector3(dx, 0, bx.size.z)
	_box(st, AABB(f + Vector3(-0.12, 0, 0), Vector3(1.24, 2.32, 0.06)), trim)
	_box(st, AABB(f + Vector3(0, 0.05, 0.03), Vector3(1.0, 2.15, 0.06)), roof.darkened(0.25).lerp(Color("#7a4e32"), 0.4))
	_box(st, AABB(f + Vector3(0.82, 1.0, 0.09), Vector3(0.06, 0.06, 0.04)), Color("#d4b04a"))           # the handle
	_box(st, AABB(f + Vector3(-0.5, 0, 0), Vector3(2.0, 0.14, 1.0)), Color("#c9c4b8"))                   # the step
	var pr := f + Vector3(-0.6, 2.55, 0)
	_quad(st, pr, pr + Vector3(2.2, 0, 0), pr + Vector3(2.2, -0.25, 1.3), pr + Vector3(0, -0.25, 1.3), roof.darkened(0.05), Rect2(0, 0, 2.2, 1.3), Vector2(4, seed))
	_quad(st, pr + Vector3(0, -0.25, 1.3), pr + Vector3(2.2, -0.25, 1.3), pr + Vector3(2.2, 0, 0), pr + Vector3(0, 0, 0), trim)
	porches.append(AABB(pr + Vector3(0, -2.55, 0), Vector3(2.2, 2.7, 1.3)))   # roof and posts, for the camera only
	for px in [0.08, 2.04]: _box(st, AABB(pr + Vector3(px, -2.55, 1.15), Vector3(0.09, 2.32, 0.09)), trim)
	# a chimney on about half of them
	if h1 > 0.5:
		var cx := bx.size.x * (0.2 if h2 < 0.5 else 0.72)
		_box(st, AABB(bx.position + Vector3(cx, 3.2, bx.size.z * 0.35), Vector3(0.7, 2.6, 0.7)), Color("#a8604a").lerp(wall, 0.2), Vector2.ZERO)
	# an AC unit at the side
	if h2 > 0.3:
		_box(st, AABB(bx.position + Vector3(bx.size.x + 0.05, 0, bx.size.z * 0.55), Vector3(0.6, 0.7, 0.8)), Color("#d8dadb"))

## A gable roof over box bx, its ridge along the longer side: shingles, white fascia boards along the
## eaves, soffits underneath, and gable ends in the wall colour.
func _gable(st: SurfaceTool, bx: AABB, roof: Color, wall: Color) -> void:
	var p := bx.position + Vector3(0, bx.size.y, 0)
	var ov := 0.4
	var rh := 1.8
	var sx := bx.size.x
	var sz := bx.size.z
	var trim := Color("#f8f6f0")
	var seed := 0.0
	var long_x := sx >= sz
	# work in the roof's own frame: L along the ridge, W across it
	var L := sx if long_x else sz
	var W := sz if long_x else sx
	var P := func(l: float, w: float, h: float) -> Vector3: return p + (Vector3(l, h, w) if long_x else Vector3(w, h, l))
	var slope := sqrt((W / 2 + ov) * (W / 2 + ov) + (rh + 0.2) * (rh + 0.2))
	var e0a: Vector3 = P.call(-ov, -ov, -0.2)
	var e0b: Vector3 = P.call(L + ov, -ov, -0.2)
	var e1a: Vector3 = P.call(-ov, W + ov, -0.2)
	var e1b: Vector3 = P.call(L + ov, W + ov, -0.2)
	var ra: Vector3 = P.call(-ov, W / 2, rh)
	var rb: Vector3 = P.call(L + ov, W / 2, rh)
	var flip := not long_x
	# the two slopes (shingle rows run along the ridge), winding chosen so they face outwards
	if not flip:
		_quad(st, e0a, e0b, rb, ra, roof, Rect2(0, 0, L + ov * 2, slope), Vector2(4, seed))
		_quad(st, ra, rb, e1b, e1a, roof.darkened(0.08), Rect2(0, slope, L + ov * 2, -slope), Vector2(4, seed))
	else:
		_quad(st, ra, rb, e0b, e0a, roof, Rect2(0, slope, L + ov * 2, -slope), Vector2(4, seed))
		_quad(st, e1a, e1b, rb, ra, roof.darkened(0.08), Rect2(0, 0, L + ov * 2, slope), Vector2(4, seed))
	# soffits under the eaves, facing down
	var s0a: Vector3 = P.call(-ov, 0, -0.2)
	var s0b: Vector3 = P.call(L + ov, 0, -0.2)
	var s1a: Vector3 = P.call(-ov, W, -0.2)
	var s1b: Vector3 = P.call(L + ov, W, -0.2)
	if not flip:
		_quad(st, e0a, s0a, s0b, e0b, trim.darkened(0.1)); _quad(st, s1a, e1a, e1b, s1b, trim.darkened(0.1))
	else:
		_quad(st, e0b, s0b, s0a, e0a, trim.darkened(0.1)); _quad(st, s1b, e1b, e1a, s1a, trim.darkened(0.1))
	# fascia boards along the eaves
	for w in [-ov, W + ov]:
		var a: Vector3 = P.call(-ov, w, -0.2)
		var bb: Vector3 = P.call(L + ov, w, -0.2)
		var lo := Vector3(minf(a.x, bb.x), a.y - 0.2, minf(a.z, bb.z)) - Vector3(0.04, 0, 0.04)
		var hi := Vector3(maxf(a.x, bb.x), a.y, maxf(a.z, bb.z)) + Vector3(0.04, 0, 0.04)
		_box(st, AABB(lo, hi - lo), trim)
	# a ridge cap
	var rlo := Vector3(minf(ra.x, rb.x), ra.y - 0.05, minf(ra.z, rb.z)) - Vector3(0.1, 0, 0.1)
	var rhi := Vector3(maxf(ra.x, rb.x), ra.y + 0.08, maxf(ra.z, rb.z)) + Vector3(0.1, 0, 0.1)
	_box(st, AABB(rlo, rhi - rlo), roof.darkened(0.2))
	# gable ends
	for l in [0.0, L]:
		var a: Vector3 = P.call(l, 0, 0)
		var bb: Vector3 = P.call(l, W, 0)
		var top: Vector3 = P.call(l, W / 2, rh)
		var out: Vector3 = (P.call(l, 0, 0) - P.call(L / 2, 0, 0)).normalized()
		if (top - a).cross(bb - a).dot(out) > 0: _tri(st, a, bb, top, wall)
		else: _tri(st, bb, a, top, wall)

func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	var n := (c - a).cross(b - a).normalized()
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
	_multi(_palm_mesh() if Town.level == 0 else _oak_mesh(), palms)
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
	for i in 16:
		var o := OmniLight3D.new(); o.omni_range = 13.0; o.omni_attenuation = 1.4; o.light_color = Color("#ffc677"); o.light_energy = 0.0; o.shadow_enabled = false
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

## A bus-stop sign and a bench at each coach stop.
func _coach_stops() -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s in Places.stops():
		var p: Vector2 = s[1]
		var b := w3(p.x + 0.55, p.y - 0.1, 0.0)
		_box(st, AABB(b + Vector3(-0.05, 0, -0.05), Vector3(0.1, 2.6, 0.1)), Color("#3a3d41"))
		_box(st, AABB(b + Vector3(-0.4, 2.1, -0.04), Vector3(0.8, 0.55, 0.08)), Color("#2b7ea6"))
		_box(st, AABB(b + Vector3(-0.3, 2.22, -0.06), Vector3(0.6, 0.12, 0.12)), Color("#f2b134"))
		var bb := w3(p.x - 0.6, p.y - 0.25, 0.0)
		_box(st, AABB(bb + Vector3(0, 0.42, 0), Vector3(1.6, 0.08, 0.45)), Color("#8a6f4e"))
		_box(st, AABB(bb + Vector3(0, 0.5, 0), Vector3(1.6, 0.4, 0.06)), Color("#8a6f4e"))
		for lx in [0.1, 1.4]: _box(st, AABB(bb + Vector3(lx, 0, 0.05), Vector3(0.08, 0.42, 0.35)), Color("#3a3d41"))
	var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.vertex_color_is_srgb = true; m.roughness = 0.8
	_mesh_node(st, m)

# ---------- Ironwater's big pieces: the I-90 viaduct, the dam and the mill wheel ----------
const VIA_H := 9.0
var wheel: Node3D
var foam: Array = []

func _ironwater() -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var conc := Color("#b4b0a6")
	for br in Town.bridges:
		if not br.get("high", false): continue
		# the deck, high over the streets and the river, with jersey barriers along both edges
		var a := w3(br.x0 - 2, br.y0, VIA_H)
		var len: float = (br.x1 - br.x0 + 5) * TS
		var dep: float = (br.y1 - br.y0 + 1) * TS
		_box(st, AABB(a, Vector3(len, 1.1, dep)), conc)
		_box(st, AABB(a + Vector3(0, -0.5, 0.6), Vector3(len, 0.5, dep - 1.2)), conc.darkened(0.25))   # girders underneath
		for z in [0.0, dep - 0.35]: _box(st, AABB(a + Vector3(0, 1.1, z), Vector3(len, 0.85, 0.35)), conc.lightened(0.08))
		# the piers: square columns on the pier tiles, flaring into a cap under the deck
		for y in range(br.y0, br.y1 + 1):
			for x in range(br.x0, br.x1 + 1):
				if Town.t_at(x, y) != T.BLD or Town.t_at(x - 1, y) == T.BLD or Town.t_at(x, y - 1) == T.BLD: continue
				var w := 1
				while Town.t_at(x + w, y) == T.BLD: w += 1
				var h := 1
				while Town.t_at(x, y + h) == T.BLD: h += 1
				var wet := is_water(Town.t_at(x - 1, y)) or is_water(Town.t_at(x + w, y))
				var base := -2.5 if wet else 0.0
				_box(st, AABB(w3(x + 0.1, y + 0.1, base), Vector3((w - 0.2) * TS, VIA_H - 1.2 - base, (h - 0.2) * TS)), conc.darkened(0.08))
				_box(st, AABB(w3(x - 0.3, br.y0 + 0.2, VIA_H - 1.4), Vector3((w + 0.6) * TS, 0.9, (br.y1 - br.y0 + 0.6) * TS)), conc.darkened(0.04))
		# lights under the deck, for the walleye
		for x in range(br.gx0, br.gx1, 3):
			var l := OmniLight3D.new(); l.position = w3(x + 0.5, (br.y0 + br.y1 + 1) / 2.0, VIA_H - 0.9)
			l.light_color = Color("#ffd27a"); l.omni_range = 10.0; l.light_energy = 0.0; l.shadow_enabled = false
			add_child(l); via_lights.append(l)
	for d in Town.decor:
		match d.k:
			"dam": _dam(st, d)
			"wheel": _mill_wheel(d)
	var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.vertex_color_is_srgb = true; m.roughness = 0.95
	_mesh_node(st, m)

var via_lights: Array = []

## The dam: a concrete face across the river, taller in the middle, where five gates under a hoist
## bridge let the Calder pour down a white spillway into the boil.
func _dam(st: SurfaceTool, d: Dictionary) -> void:
	var conc := Color("#c2beb2")
	var y: float = d.y
	var top := 1.6
	# the face from the tailwater up to the crest walk
	_box(st, AABB(w3(d.x0, y, -2.4), Vector3((d.x1 - d.x0 + 1) * TS, top + 2.4, 2 * TS)), conc)
	# a railing along the crest walk, on the reservoir side
	_box(st, AABB(w3(d.x0, y - 2.05, 0.0), Vector3((d.x1 - d.x0 + 1) * TS, 1.0, 0.12)), conc.darkened(0.1))
	var gx0: int = d.gx0
	var gx1: int = d.gx1
	var n := 5
	var span := float(gx1 - gx0 + 1) / n
	# gate piers, and the hoist bridge over them
	for i in n + 1:
		var px := gx0 + span * i
		_box(st, AABB(w3(px - 0.45, y - 1.6, -2.4), Vector3(0.9 * TS, top + 5.5, 4.2 * TS)), conc.darkened(0.06))
	_box(st, AABB(w3(gx0 - 0.5, y - 1.2, top + 4.4), Vector3((gx1 - gx0 + 2) * TS, 1.0, 2.2 * TS)), Color("#7c8a92"))
	for i in n:
		var g0 := gx0 + span * i + 0.45
		var g1 := gx0 + span * (i + 1) - 0.45
		# the gate, raised a little, and the water spilling out under it down the apron
		_box(st, AABB(w3(g0, y - 0.3, top + 0.4), Vector3((g1 - g0) * TS, 2.6, 0.25 * TS)), Color("#5d6b73"))
		var wa := Color("#dfeef2")
		var p0 := w3(g0, y + 0.3, top + 0.2)
		var p1 := w3(g1, y + 0.3, top + 0.2)
		var q0 := w3(g0, y + 3.2, WL + 0.08)
		var q1 := w3(g1, y + 3.2, WL + 0.08)
		_quad(st, p0, p1, q1, q0, wa)
	# a white boil at the foot of the spillway, and spray
	var f := GPUParticles3D.new()
	f.amount = 220; f.lifetime = 1.6; f.position = w3((gx0 + gx1 + 1) / 2.0, y + 3.6, WL + 0.1)
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; pm.emission_box_extents = Vector3((gx1 - gx0) * TS * 0.5, 0.1, 1.2)
	pm.direction = Vector3(0, 1, 0.6); pm.spread = 35.0; pm.initial_velocity_min = 1.0; pm.initial_velocity_max = 2.6
	pm.gravity = Vector3(0, -3.0, 0); pm.scale_min = 1.2; pm.scale_max = 2.6
	var g := Gradient.new(); g.colors = PackedColorArray([Color(1, 1, 1, 0.7), Color(1, 1, 1, 0)])
	var gt := GradientTexture1D.new(); gt.gradient = g; pm.color_ramp = gt
	f.process_material = pm
	var q := QuadMesh.new(); q.size = Vector2(0.9, 0.9)
	var qm := StandardMaterial3D.new(); qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; qm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; qm.vertex_color_use_as_albedo = true
	q.material = qm; f.draw_pass_1 = q
	f.visibility_aabb = AABB(Vector3(-30, -2, -6), Vector3(60, 8, 14))
	add_child(f); foam.append(f)
	# a pale foam patch on the water below
	var fp := MeshInstance3D.new(); var pl := PlaneMesh.new(); pl.size = Vector2((gx1 - gx0 + 1) * TS, 7.0 * TS)
	var fm := StandardMaterial3D.new(); fm.albedo_color = Color(0.95, 0.98, 1.0, 0.45); fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pl.material = fm; fp.mesh = pl; fp.position = w3((gx0 + gx1 + 1) / 2.0, y + 6.0, WL + 0.03); add_child(fp)

## The old woolen mill's waterwheel, turning slowly in the race.
func _mill_wheel(d: Dictionary) -> void:
	wheel = Node3D.new(); wheel.position = w3(d.x, d.y, 1.2); add_child(wheel)
	var wood := StandardMaterial3D.new(); wood.albedo_color = Color("#6b4a32"); wood.roughness = 1.0
	var rim := MeshInstance3D.new(); var tm := TorusMesh.new(); tm.inner_radius = 2.6; tm.outer_radius = 3.0; tm.rings = 24; tm.ring_segments = 6
	tm.material = wood; rim.mesh = tm; rim.rotation.z = PI / 2; wheel.add_child(rim)
	for i in 10:
		var pad := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(1.0, 0.12, 5.8); bm.material = wood
		pad.mesh = bm; pad.rotation.x = i * PI / 10; wheel.add_child(pad)

func update_iw(dt: float, night: float) -> void:
	if wheel: wheel.rotation.x += dt * 0.35
	for l in via_lights: l.light_energy = night * 1.6

## A leafy shade tree for Ironwater (no palms up north): a short trunk and a lumpy crown of blobs.
func _oak_mesh() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var trunk := Color("#6b5440")
	for k in 7:
		var a0 := k * TAU / 7
		var a1 := (k + 1) * TAU / 7
		_quad(st, Vector3(cos(a1) * 0.16, 3.2, sin(a1) * 0.16), Vector3(cos(a0) * 0.16, 3.2, sin(a0) * 0.16), Vector3(cos(a0) * 0.26, 0, sin(a0) * 0.26), Vector3(cos(a1) * 0.26, 0, sin(a1) * 0.26), trunk.darkened(0.1 * (k % 2)))
	var leaf := Color("#4a7f36")
	var sm := SphereMesh.new(); sm.radial_segments = 9; sm.rings = 5
	var arr := sm.get_mesh_arrays()
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	for b in [[Vector3(0, 4.3, 0), 1.9], [Vector3(0.9, 3.8, 0.4), 1.3], [Vector3(-0.8, 3.9, -0.5), 1.35], [Vector3(0.2, 5.2, -0.3), 1.2], [Vector3(-0.3, 3.7, 0.9), 1.15]]:
		var c: Vector3 = b[0]
		var r: float = b[1]
		for i in range(0, ix.size(), 3):
			var pa := c + v[ix[i]] * r * 2.0
			var pb := c + v[ix[i + 1]] * r * 2.0
			var pc := c + v[ix[i + 2]] * r * 2.0
			var n := ((pa + pb + pc) / 3.0 - c).normalized()
			# a little darker underneath
			st.set_color(leaf.darkened(0.18 if (pa.y + pb.y + pc.y) / 3.0 < c.y - r * 0.3 else 0.0).lightened(0.06 if n.y > 0.6 else 0.0))
			st.set_normal(n); st.add_vertex(pa); st.set_normal(n); st.add_vertex(pb); st.set_normal(n); st.add_vertex(pc)
	var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.vertex_color_is_srgb = true; m.roughness = 0.95
	st.set_material(m)
	return st.commit()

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
	var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.vertex_color_is_srgb = true; m.roughness = 0.9
	st.set_material(m)
	return st.commit()

# ---------- collision ----------
## Blocked tiles merged into as few boxes as possible, plus the ground and the edges of the map.
func _collision() -> void:
	var body := StaticBody3D.new(); add_child(body)
	# the ground under everything, on the walking layer (1) and both boat layers (8 kayak, 16 skiff)
	var fbody := StaticBody3D.new(); fbody.collision_layer = 1 | 8 | 16; add_child(fbody)
	var floor_shape := CollisionShape3D.new()
	var fb := BoxShape3D.new(); fb.size = Vector3(Town.MW * TS, 1.0, Town.MH * TS)
	floor_shape.shape = fb; floor_shape.position = Vector3(Town.MW * TS / 2, -0.5, Town.MH * TS / 2)
	fbody.add_child(floor_shape)
	var blocked := PackedByteArray(); blocked.resize(Town.MW * Town.MH)
	for y in Town.MH:
		for x in Town.MW:
			var t := Town.t_at(x, y)
			if Town.level == 0 and Lous.RECT.has_point(Vector2i(x, y)): continue   # Lou's has its own walls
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
			# buildings are tall enough to cover the house roofs, so the camera can't swing into them
			_add_box(wbody if is_water(Town.t_at(x, y)) else body, Rect2(x, y, w, h), 4.0 if kind == 2 or Town.t_at(x, y) in [T.FENCE, T.HWALL, T.WALL] else 7.5)
	# palm trunks
	for y in Town.MH:
		for x in Town.MW:
			if Town.t_at(x, y) == T.TREE:
				var cs := CollisionShape3D.new(); var c := CylinderShape3D.new(); c.radius = 0.3; c.height = 4.0
				cs.shape = c; cs.position = w3(x + 0.5, y + 0.5, 2.0); body.add_child(cs)
	# porch roofs: the camera bumps into them, you walk under them
	var pbody := StaticBody3D.new(); pbody.collision_layer = 4; add_child(pbody)
	for a in porches:
		var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = a.size
		cs.shape = bs; cs.position = a.get_center(); pbody.add_child(cs)
	# the edges of the map
	for r in [Rect2(-1, -1, Town.MW + 2, 1), Rect2(-1, Town.MH, Town.MW + 2, 1), Rect2(-1, 0, 1, Town.MH), Rect2(Town.MW, 0, 1, Town.MH)]:
		_add_box(body, r, 10.0)
		_add_box(fbody, r, 10.0)
	# in a boat, everything you can't float on is a wall: one layer for the kayak (8), one for the skiff (16)
	for k in [["kayak", 8], ["skiff", 16]]:
		var kind: String = k[0]
		var bb := StaticBody3D.new(); bb.collision_layer = k[1]; add_child(bb)
		_merge_boxes(bb, func(x, y): return not Boats.boatable(x, y, kind), 4.0)

## Greedy-merges the tiles where solid(x, y) is true into boxes on body.
func _merge_boxes(body: StaticBody3D, solid: Callable, h: float) -> void:
	var used := PackedByteArray(); used.resize(Town.MW * Town.MH)
	var on := PackedByteArray(); on.resize(Town.MW * Town.MH)
	for y in Town.MH:
		for x in Town.MW: on[Town.idx(x, y)] = 1 if solid.call(x, y) else 0
	for y in Town.MH:
		for x in Town.MW:
			var i := Town.idx(x, y)
			if not on[i] or used[i]: continue
			var w := 1
			while x + w < Town.MW and on[Town.idx(x + w, y)] and not used[Town.idx(x + w, y)]: w += 1
			var hh := 1
			var ok := true
			while ok and y + hh < Town.MH:
				for k in w:
					if not on[Town.idx(x + k, y + hh)] or used[Town.idx(x + k, y + hh)]: ok = false; break
				if ok: hh += 1
			for yy in hh:
				for xx in w: used[Town.idx(x + xx, y + yy)] = 1
			_add_box(body, Rect2(x, y, w, hh), h)

func _add_box(body: StaticBody3D, r: Rect2, h: float) -> void:
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new(); b.size = Vector3(r.size.x * TS, h, r.size.y * TS)
	cs.shape = b; cs.position = Vector3((r.position.x + r.size.x / 2) * TS, h / 2 - 1.0, (r.position.y + r.size.y / 2) * TS)
	body.add_child(cs)

# ---------- night ----------
## Lamps glow at night; the sixteen nearest you cast real pools of light.
func update_night(dk: float, near: Vector3) -> void:
	var on := clampf(dk / 0.4, 0.0, 1.0)
	lamp_mat.emission_energy_multiplier = on * 2.5
	bld_mat.set_shader_parameter("night", on)
	var lst: Array = Town.lamps.duplicate()
	var p2 := Vector2(near.x, near.z) / TS
	lst.sort_custom(func(a, b): return a.distance_squared_to(p2) < b.distance_squared_to(p2))
	for i in lamp_lights.size():
		var o := lamp_lights[i]
		if i < lst.size():
			o.position = w3(lst[i].x, lst[i].y, 4.3)
			o.light_energy = on * 3.0

## Down in the storm drains there are no street lamps or buildings, but update_night still sets them.
func _lamp_stub() -> void:
	lamp_mat = StandardMaterial3D.new()
	bld_mat = ShaderMaterial.new()
