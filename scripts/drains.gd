class_name Drains
extends Node3D
## The bonus level: Midnight in the Storm Drains. A big storm sewer under Port Mullet, reached through
## the drain-access hatch on the concrete apron in front of the storm drain culvert (pry bar, flashlight
## and waders from Lou's), and only at night: the city flushes the tunnels at 6 AM.
##
## It's a map of its own (Town.level 2, built by build_map() below like Ironwater's), all tunnels: the entry
## shaft and its ladder, the Main Interceptor (a long channel with ledges both sides), the Junction (a
## round chamber with a sump), the Glow Pool (where the mutants breed, lit green from below) and, down
## the dry service tunnel, the King's Cistern: a pillared hall with a deep round pool. Catch three mutant
## fish in one night and the Drain King comes up to feed in the cistern.
##
## Water regions (fishing spots): 30 the Main Interceptor, 31 the Glow Pool, 32 the King's Cistern.

const T := Town.T
const TS := Game.TS
const LEVEL := 2
const MAIN := 30
const GLOW := 31
const CISTERN := 32
## In Port Mullet: the hatch on the apron in front of the storm drain (tile units).
const HATCH := Vector2(52.5, 56.5)
## Down here: the foot of the ladder, and where you start.
const LADDER := Vector2(7.5, 3.0)
const START := Vector2(7.5, 4.8)
const OPEN_FROM := 21.0     # 9 PM
const OPEN_TO := 5.0        # last one down at 5 AM
const FLUSH := 6.0          # the city flushes the tunnels at 6 AM
const KING := "The Drain King"
const KING_AFTER := 3       # mutants to catch in one night before the King comes up
const CLOCK := 1.0 / 3.0    # time drags down here: a night lasts about 13 minutes instead of 4 and a half
## The cistern's middle, its pool, and the hall round it.
const CIS := Vector2(91.0, 47.0)

const WALL_H := 2.6          # where the vault starts
const RISE := 0.9            # how fast it rises away from the walls, per tile
const CEIL_TUNNEL := 4.6
const CEIL_ROOM := 6.6
const CEIL_CISTERN := 9.5

static func on() -> bool: return Town.level == LEVEL
static func night_open() -> bool:
	var h := Game.hour()
	return h >= OPEN_FROM or h < OPEN_TO
## Which night it is: a night runs from the evening of one day into the morning of the next.
static func night_id() -> int: return int(Game.S.day) - (1 if Game.hour() < 12.0 else 0)
static func near_hatch(p: Vector2) -> bool: return Town.level == 0 and p.distance_to(HATCH) < 1.2
static func near_ladder(p: Vector2) -> bool: return on() and p.distance_to(LADDER + Vector2(0, 1.0)) < 1.5

## Tonight's tally down here: { night, mutants, king (awake), caught (the King, tonight) }.
static func tonight() -> Dictionary:
	var d: Variant = Game.S.get("drain_night", {})
	if not (d is Dictionary) or int(d.get("night", -1)) != night_id():
		d = { "night": night_id(), "mutants": 0, "king": false, "caught": false }
		Game.S.drain_night = d
	return d
static func king_awake() -> bool: return on() and bool(tonight().king) and not bool(tonight().caught)

## Why you can't climb down the hatch right now, or "".
static func hatch_block() -> String:
	var miss := []
	for g in [["prybar", "a pry bar"], ["flashlight", "a flashlight"], ["waders", "waders"]]:
		if not Game.S.gear.has(g[0]): miss.append(g[1])
	if not miss.is_empty():
		return "DRAIN ACCESS, CITY OF PORT MULLET. To get down there you need %s. Lou sells %s." % [", ".join(miss.slice(0, -1)) + (" and " if miss.size() > 1 else "") + miss[-1], "them" if miss.size() > 1 else "it"]
	if not night_open(): return "City sewer crews work down there by day, and they flush the tunnels at 6 AM. Come back after 9 PM."
	return ""

# =====================================================================
# the map (Town.build() calls build_map() for level 2)
# =====================================================================
static func build_map() -> void:
	Town.rect(0, 0, Town.MW - 1, Town.MH - 1, T.BLD)        # solid ground; only the tunnels are open
	# the entry shaft, under the hatch, with the ladder on its north wall
	Town.rect(4, 3, 11, 12, T.CONC)
	# the Main Interceptor: a ledge each side of a three-tile channel, two catwalks across
	Town.rect(4, 13, 58, 14, T.CONC); Town.rect(4, 18, 58, 19, T.CONC)
	# the Junction: a round chamber
	Town.ell(66, 16, 9.5, 9.5, T.CONC)
	# the branch south to the Glow Pool, ledges each side
	Town.rect(62, 22, 63, 48, T.CONC); Town.rect(67, 22, 68, 48, T.CONC)
	# the Glow Pool's chamber
	Town.ell(62, 58, 13.5, 11, T.CONC)
	# the dry service tunnel east from the Junction, then south to the cistern
	Town.rect(74, 14, 92, 18, T.CONC); Town.rect(88, 18, 92, 34, T.CONC)
	# the King's Cistern, and the overflow pipe through to the Glow Pool
	Town.ell(CIS.x, CIS.y, 16, 14, T.CONC)
	Town.rect(74, 56, 81, 57, T.CONC)
	# ---- the water ----
	Town.rect(4, 15, 63, 17, T.SWATER, MAIN)
	Town.ell(66, 16, 4.6, 4.6, T.SWATER, MAIN)
	Town.rect(64, 20, 66, 53, T.SWATER, MAIN)
	Town.blob(62, 59, 8.5, 6, T.SWATER, 1.7, GLOW)
	Town.ell(CIS.x, CIS.y + 1, 10, 8, T.SWATER, CISTERN)
	# catwalks: decks over the water (region set, so the boats and the fish see water under them)
	for bx in [20, 40, 58]: Town.rect(bx, 15, bx + 1, 17, T.WALK, MAIN)
	Town.rect(64, 22, 66, 23, T.WALK, MAIN)
	Town.rect(64, 49, 66, 50, T.WALK, MAIN)
	# the cistern's pillars, in a ring round the pool (clear of the way in and the overflow pipe)
	for i in 14:
		var a := i * TAU / 14.0 + 0.11
		if absf(wrapf(a + PI / 2, -PI, PI)) < 0.42 or absf(wrapf(a - 2.43, -PI, PI)) < 0.4: continue
		var p := CIS + Vector2(cos(a) * 13.0, sin(a) * 11.2)
		Town.set_t(int(p.x), int(p.y), T.BLD)
	Town.labels.append({ "t": "THE MAIN INTERCEPTOR", "x": 30.0, "y": 12.0 })
	Town.labels.append({ "t": "THE JUNCTION", "x": 66.0, "y": 5.0 })
	Town.labels.append({ "t": "THE GLOW POOL", "x": 62.0, "y": 70.5 })
	Town.labels.append({ "t": "THE KING'S CISTERN", "x": CIS.x, "y": 63.0 })
	Town.labels.append({ "t": "SERVICE TUNNEL", "x": 83.0, "y": 12.8 })
	Town.launch_k = []; Town.launch_s = []

static func open_t(x: int, y: int) -> bool: return Town.inb(x, y) and Town.tile[Town.idx(x, y)] != T.BLD
## One of the cistern's pillars: solid to walk into, but drawn as a round column, and the roof vaults
## over it as if it weren't there.
static func pillar(x: int, y: int) -> bool:
	if open_t(x, y) or not Town.inb(x, y): return false
	if ((Vector2(x + 0.5, y + 0.5) - CIS) / Vector2(16.5, 14.5)).length() >= 1.0: return false
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]: if not open_t(x + d.x, y + d.y): return false
	return true
## Open for drawing the tunnels: everything but solid ground (the pillars count as open; they're drawn apart).
static func air(x: int, y: int) -> bool: return open_t(x, y) or pillar(x, y)

## How high the roof is allowed to get over a tile: tunnels, the round chambers, the cistern hall.
static func ceil_cap(x: int, y: int) -> float:
	if ((Vector2(x + 0.5, y + 0.5) - CIS) / Vector2(16.5, 14.5)).length() < 1.0: return CEIL_CISTERN
	if Vector2(x + 0.5, y + 0.5).distance_to(Vector2(66, 16)) < 10.0: return CEIL_ROOM
	if ((Vector2(x + 0.5, y + 0.5) - Vector2(62, 58)) / Vector2(14, 11.5)).length() < 1.0: return CEIL_ROOM
	return CEIL_TUNNEL

# =====================================================================
# the 3D tunnels (main.gd builds these when you're down here)
# =====================================================================
var town: Town3D
var dist := PackedFloat32Array()     # tiles from the nearest wall, for the vaulted roof
var lights: Array = []               # { l: OmniLight3D, e: energy, flick: bool }
var glow_lights: Array[OmniLight3D] = []
var light_t := 0.0
var t := 0.0
var drip: AudioStreamPlayer
var hum: AudioStreamPlayer

func build(town_3d: Town3D) -> void:
	town = town_3d
	_distances()
	_shell()
	_roof_collision()
	_lights()
	_props()
	_sounds()

func _distances() -> void:
	dist.resize(Town.MW * Town.MH); dist.fill(0.0)
	var q: Array[int] = []
	for y in Town.MH:
		for x in Town.MW:
			if not air(x, y): continue
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if not air(x + d.x, y + d.y): dist[Town.idx(x, y)] = 1.0; q.append(Town.idx(x, y)); break
	var k := 0
	while k < q.size():
		var i: int = q[k]; k += 1
		var x := i % Town.MW
		var y := i / Town.MW
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nx: int = x + d.x
			var ny: int = y + d.y
			if air(nx, ny) and dist[Town.idx(nx, ny)] == 0.0:
				dist[Town.idx(nx, ny)] = dist[i] + 1.0; q.append(Town.idx(nx, ny))

## The roof's height at a tile corner: low at the walls, rising into a vault, up to the room's cap.
func corner_h(cx: int, cy: int) -> float:
	var dmin := 99.0
	var cap := 0.0
	for o in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 0)]:
		var x: int = cx + o.x
		var y: int = cy + o.y
		if not air(x, y): dmin = 0.0; continue
		dmin = minf(dmin, dist[Town.idx(x, y)])
		cap = maxf(cap, ceil_cap(x, y))
	if dmin <= 0.0: return WALL_H
	return minf(cap, WALL_H + RISE * dmin * (1.0 + 0.12 * dmin))

## The walls and the vaulted roof, cut into 16 x 16 tile pieces so each piece only gets the lights near it.
func _shell() -> void:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true; mat.vertex_color_is_srgb = true; mat.roughness = 0.78
	var nz := FastNoiseLite.new(); nz.frequency = 0.06; nz.fractal_octaves = 4
	var tex := NoiseTexture2D.new(); tex.noise = nz; tex.seamless = true; tex.width = 256; tex.height = 256
	var grad := Gradient.new(); grad.set_color(0, Color(0.62, 0.62, 0.6)); grad.set_color(1, Color(1.0, 1.0, 0.98)); tex.color_ramp = grad
	mat.albedo_texture = tex
	var ntex := NoiseTexture2D.new(); ntex.noise = nz; ntex.seamless = true; ntex.as_normal_map = true; ntex.bump_strength = 6.0; ntex.width = 256; ntex.height = 256
	mat.normal_enabled = true; mat.normal_texture = ntex; mat.normal_scale = 0.6
	mat.uv1_triplanar = true; mat.uv1_scale = Vector3(0.35, 0.35, 0.35)
	const CH := 16
	var conc := Color("#7d7f76")
	var slime := Color("#3e4a34")
	var roofc := Color("#5f625b")
	for cy in range(0, Town.MH, CH):
		for cx in range(0, Town.MW, CH):
			var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var any := false
			for y in range(cy, mini(cy + CH, Town.MH)):
				for x in range(cx, mini(cx + CH, Town.MW)):
					if not air(x, y): continue
					any = true
					var hc := [corner_h(x, y), corner_h(x + 1, y), corner_h(x + 1, y + 1), corner_h(x, y + 1)]
					# the roof, seen from below
					town._quad(st, Town3D.w3(x, y + 1, hc[3]), Town3D.w3(x + 1, y + 1, hc[2]), Town3D.w3(x + 1, y, hc[1]), Town3D.w3(x, y, hc[0]),
						Town3D._jit(roofc, x, y, 0.03))
					var wet := Town.is_water_t(Town.t_at(x, y)) or Town3D.is_deck(x, y)
					var bot := Town3D.bottom_h(x, y) - 0.05 if wet else 0.0
					var line := Town3D.WL + 0.35 if wet else 0.45
					for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
						if air(x + d.x, y + d.y): continue
						# the edge, a -> b, the way round that makes the wall face into this tile
						var a: Vector2i
						var b: Vector2i
						var ha: float
						var hb: float
						match d:
							Vector2i(1, 0): b = Vector2i(x + 1, y + 1); a = Vector2i(x + 1, y); hb = hc[2]; ha = hc[1]
							Vector2i(-1, 0): b = Vector2i(x, y); a = Vector2i(x, y + 1); hb = hc[0]; ha = hc[3]
							Vector2i(0, 1): b = Vector2i(x, y + 1); a = Vector2i(x + 1, y + 1); hb = hc[3]; ha = hc[2]
							_: b = Vector2i(x + 1, y); a = Vector2i(x, y); hb = hc[1]; ha = hc[0]
						var c := Town3D._jit(conc, x * 3 + d.x, y * 5 + d.y, 0.035)
						# the clean upper wall, a band of slime where the water's been, and dark below the waterline
						town._quad(st, Town3D.w3(a.x, a.y, ha), Town3D.w3(b.x, b.y, hb), Town3D.w3(b.x, b.y, line), Town3D.w3(a.x, a.y, line), c)
						town._quad(st, Town3D.w3(a.x, a.y, line), Town3D.w3(b.x, b.y, line), Town3D.w3(b.x, b.y, bot), Town3D.w3(a.x, a.y, bot), slime)
			if any:
				var mi := town._mesh_node(st, mat)
				mi.name = "Tunnel"

## The roof stops the camera, so it stays down here with you: a slab over every open tile at its roof height.
func _roof_collision() -> void:
	var body := StaticBody3D.new(); body.collision_layer = 1; add_child(body)
	for y in Town.MH:
		var x := 0
		while x < Town.MW:
			if not air(x, y): x += 1; continue
			var h := snappedf(minf(minf(corner_h(x, y), corner_h(x + 1, y)), minf(corner_h(x, y + 1), corner_h(x + 1, y + 1))), 0.5)
			var w := 1
			while x + w < Town.MW and air(x + w, y) and snappedf(minf(minf(corner_h(x + w, y), corner_h(x + w + 1, y)), minf(corner_h(x + w, y + 1), corner_h(x + w + 1, y + 1))), 0.5) == h: w += 1
			var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(w * TS, 1.0, TS)
			cs.shape = bs; cs.position = Vector3((x + w / 2.0) * TS, h + 0.5, (y + 0.5) * TS); body.add_child(cs)
			x += w

# ---------- lights ----------
## Caged work lamps along the tunnels (some flicker), green light up from the Glow Pool, and moonlight
## through the grates in the cistern's roof. Only the ones near you are switched on, as with the street lamps.
func _lights() -> void:
	var lamp := func(p: Vector2, h: float, col: Color, e: float, rng: float, flick := false) -> void:
		var l := OmniLight3D.new(); l.position = Town3D.w3(p.x, p.y, h); l.light_color = col; l.light_energy = e
		l.omni_range = rng; l.omni_attenuation = 1.4; l.shadow_enabled = false
		add_child(l); lights.append({ "l": l, "e": e, "flick": flick, "p": p })
	var cage := func(p: Vector2, h: float) -> void:
		var bulb := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = 0.09; sm.height = 0.18; bulb.mesh = sm
		var bm := StandardMaterial3D.new(); bm.emission_enabled = true; bm.emission = Color("#ffb45a"); bm.emission_energy_multiplier = 4.0; bm.albedo_color = Color("#ffd9a0")
		bulb.material_override = bm; bulb.position = Town3D.w3(p.x, p.y, h); add_child(bulb)
		var cg := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.13; cm.bottom_radius = 0.13; cm.height = 0.24; cm.radial_segments = 8
		var gm := StandardMaterial3D.new(); gm.albedo_color = Color("#2a2d2f"); gm.metallic = 0.6; gm.roughness = 0.5; gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; gm.albedo_color.a = 0.55
		cg.mesh = cm; cg.material_override = gm; cg.position = bulb.position; add_child(cg)
	# the work lamps: on the tunnel walls, at the top of the wall
	var lamps := [Vector2(7.5, 3.3), Vector2(16.0, 13.2), Vector2(30.0, 19.8), Vector2(46.0, 13.2), Vector2(62.2, 34.0), Vector2(67.8, 42.0),
		Vector2(80.0, 14.2), Vector2(88.2, 26.0), Vector2(77.0, 56.2), Vector2(66.0, 7.0)]
	# and round the cistern's wall
	for k in 6:
		var a := k * TAU / 6.0 + 0.3
		lamps.append(CIS + Vector2(cos(a) * 15.3, sin(a) * 13.3))
	for i in lamps.size():
		var p: Vector2 = lamps[i]
		cage.call(p, WALL_H - 0.3)
		lamp.call(p, WALL_H - 0.45, Color("#ffb066"), 3.2, 13.0, i % 3 == 1)
	# the Glow Pool: green from under the water
	for k in 7:
		var a := k * TAU / 7.0
		var p := Vector2(62, 59) + Vector2(cos(a) * 5.0, sin(a) * 3.2) * (0.3 if k == 0 else 1.0)
		var l := OmniLight3D.new(); l.position = Town3D.w3(p.x, p.y, Town3D.WL + 0.4); l.light_color = Color("#6dff7a")
		l.light_energy = 1.6; l.omni_range = 9.0; l.omni_attenuation = 1.2; add_child(l); glow_lights.append(l)
		lights.append({ "l": l, "e": 1.6, "flick": false, "p": p, "glow": true })
	# the cistern: moonlight through three street grates in the roof, and a green haze off the pool
	for g in [CIS + Vector2(-4, -2), CIS + Vector2(3, 3), CIS + Vector2(5, -5)]:
		var sp := SpotLight3D.new(); sp.position = Town3D.w3(g.x, g.y, CEIL_CISTERN - 0.2); sp.rotation.x = -PI / 2
		sp.light_color = Color("#9fb8ff"); sp.light_energy = 3.0; sp.spot_range = 14.0; sp.spot_angle = 14.0; sp.shadow_enabled = false
		add_child(sp); lights.append({ "l": sp, "e": 3.0, "flick": false, "p": g })
		# the grate itself, bright against the dark roof
		var gr := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(1.1, 1.1); pm.flip_faces = true; gr.mesh = pm
		var gmat := StandardMaterial3D.new(); gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; gmat.albedo_color = Color("#c9d6ff")
		gmat.albedo_texture = _grate_tex(); gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		gr.material_override = gmat; gr.position = Town3D.w3(g.x, g.y, CEIL_CISTERN - 0.05); add_child(gr)
		# a faint shaft of moonlight down through the damp air
		var beam := MeshInstance3D.new(); var bc := CylinderMesh.new(); bc.top_radius = 0.6; bc.bottom_radius = 2.0; bc.height = CEIL_CISTERN - 0.2
		bc.cap_top = false; bc.cap_bottom = false; beam.mesh = bc
		var bmat := StandardMaterial3D.new(); bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; bmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		bmat.albedo_color = Color(0.35, 0.42, 0.6, 0.09); bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		bmat.disable_receive_shadows = true; beam.material_override = bmat; beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		beam.position = Town3D.w3(g.x, g.y, (CEIL_CISTERN - 0.2) / 2); add_child(beam)
	var haze := OmniLight3D.new(); haze.position = Town3D.w3(CIS.x, CIS.y + 1, Town3D.WL + 0.6); haze.light_color = Color("#7cffb0")
	haze.light_energy = 0.7; haze.omni_range = 16.0; add_child(haze); lights.append({ "l": haze, "e": 0.7, "flick": false, "p": CIS })
	# moonlight down the entry shaft
	var shaft := SpotLight3D.new(); shaft.position = Town3D.w3(LADDER.x, LADDER.y + 0.6, WALL_H + 1.2); shaft.rotation.x = -PI / 2
	shaft.light_color = Color("#a9bcff"); shaft.light_energy = 2.0; shaft.spot_range = 8.0; shaft.spot_angle = 22.0
	add_child(shaft); lights.append({ "l": shaft, "e": 2.0, "flick": false, "p": LADDER })

static func _grate_tex() -> ImageTexture:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var bar := x % 6 < 2 or y < 2 or y > 29 or x > 29
			img.set_pixel(x, y, Color(0.1, 0.1, 0.12, 1.0) if bar else Color(1, 1, 1, 1))
	return ImageTexture.create_from_image(img)

# ---------- props ----------
func _props() -> void:
	var iron := StandardMaterial3D.new(); iron.albedo_color = Color("#4b4036"); iron.metallic = 0.6; iron.roughness = 0.6
	# the ladder up the shaft, on the north wall
	var lx := LADDER.x * TS
	var lz := LADDER.y * TS + 0.12
	for sx in [-0.28, 0.28]:
		var rail := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.06, WALL_H + 1.5, 0.06); rail.mesh = bm
		rail.material_override = iron; rail.position = Vector3(lx + sx, (WALL_H + 1.5) / 2, lz); add_child(rail)
	for i in 10:
		var rung := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.025; cm.bottom_radius = 0.025; cm.height = 0.56
		rung.mesh = cm; rung.material_override = iron; rung.rotation.z = PI / 2; rung.position = Vector3(lx, 0.3 + i * 0.36, lz); add_child(rung)
	# a hole in the roof over the ladder, with the moon behind the hatch
	var hole := MeshInstance3D.new(); var hm := CylinderMesh.new(); hm.top_radius = 0.6; hm.bottom_radius = 0.6; hm.height = 1.2
	var hmat := StandardMaterial3D.new(); hmat.albedo_color = Color("#11151d"); hmat.cull_mode = BaseMaterial3D.CULL_FRONT
	hole.mesh = hm; hole.material_override = hmat; hole.position = Vector3(lx, WALL_H + 0.6, lz + 0.5); add_child(hole)
	# stencilled signs on the walls
	var sign := func(text: String, p: Vector3, rot: float, size := 44, col := Color("#e8dcb0")) -> void:
		var l := Label3D.new(); l.text = text; l.font_size = size; l.pixel_size = 0.008; l.modulate = col
		l.outline_size = 0; l.position = p; l.rotation.y = rot; l.double_sided = false; add_child(l)
	sign.call("EXIT ↑\nLADDER TO 4TH ST", Town3D.w3(9.6, 3.04, 1.9), 0.0, 36, Color("#f2c230"))
	sign.call("MAIN INTERCEPTOR\nPMSD-1931", Town3D.w3(26.0, 12.98 + 0.06, 1.8), 0.0)
	sign.call("JUNCTION 4", Town3D.w3(66.0, 6.6 + 0.06, 2.0), 0.0)
	sign.call("TO OVERFLOW\nCISTERN NO. 3 →", Town3D.w3(73.9 + 0.06, 16.0, 1.8), PI / 2, 36)
	sign.call("DANGER\nDO NOT ENTER", Town3D.w3(81.0, 13.96 + 0.06, 1.8), 0.0, 40, Color("#e2583e"))
	sign.call("CISTERN NO. 3\nBUILT 1931", Town3D.w3(90.0, 33.0 + 0.06, 2.0), 0.0)
	sign.call("WHO TURNED\nOFF THE SUN?", Town3D.w3(52.0, 19.94 + 0.06, 1.4), 0.0, 32, Color("#7cff9a"))
	sign.call("GLOW POOL\nGEIGER COUNTERS ONLY", Town3D.w3(62.9 + 0.06, 40.0, 1.8), PI / 2, 32, Color("#9dffb0"))
	sign.call("THE KING\nIS HUNGRY", Town3D.w3(73.0, 57.94 + 0.06, 1.5), 0.0, 32, Color("#e2583e"))
	# pipes pouring in from the walls: a dark mouth and a sheet of water into the channel
	var pour := StandardMaterial3D.new(); pour.albedo_color = Color(0.7, 0.8, 0.75, 0.55); pour.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pour.emission_enabled = true; pour.emission = Color("#40504a"); pour.roughness = 0.2
	for pp in [[Vector2(4.0, 16.0), Vector2(1, 0)], [Vector2(36.0, 13.0), Vector2(0, 1)], [Vector2(50.0, 20.0), Vector2(0, -1)], [Vector2(70.5, 8.6), Vector2(-0.5, 0.8)]]:
		var at: Vector2 = pp[0]
		var dir: Vector2 = (pp[1] as Vector2).normalized()
		var pipe := MeshInstance3D.new(); var pm := CylinderMesh.new(); pm.top_radius = 0.45; pm.bottom_radius = 0.45; pm.height = 0.5
		pipe.mesh = pm; pipe.material_override = iron
		pipe.position = Town3D.w3(at.x, at.y, 1.2); pipe.look_at_from_position(pipe.position, pipe.position + Vector3(dir.x, 0, dir.y)); pipe.rotate_object_local(Vector3.RIGHT, PI / 2)
		add_child(pipe)
		var sheet := MeshInstance3D.new(); var sm := BoxMesh.new(); sm.size = Vector3(0.5, 2.1, 0.06); sheet.mesh = sm; sheet.material_override = pour
		sheet.position = Town3D.w3(at.x + dir.x * 0.35, at.y + dir.y * 0.35, 0.15); sheet.rotation.y = atan2(dir.x, dir.y); add_child(sheet)
	# junk washed up on the ledges
	var junk := [["Single Sneaker", Vector2(12.3, 18.6)], ["Rubber Duck", Vector2(34.7, 13.4)], ["Tri-County Hard Hat", Vector2(70.2, 12.0)], ["Toy Alligator", Vector2(57.0, 63.6)], ["Single Sneaker", Vector2(96.0, 39.0)]]
	for j in junk:
		var m := FishModels.make(j[0], 0.45)
		var p: Vector2 = j[1]
		m.position = Town3D.w3(p.x, p.y, 0.15); m.rotation.y = Town.hash2(int(p.x * 10), int(p.y * 10)) * TAU; add_child(m)
	# the cistern's pillars: tall, with a flared cap where they meet the roof
	var pmat := StandardMaterial3D.new(); pmat.albedo_color = Color("#8a8b82"); pmat.roughness = 0.85
	for y in range(30, 64):
		for x in range(72, 110):
			if not pillar(x, y): continue
			var col := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.85; cm.bottom_radius = 0.95; cm.height = CEIL_CISTERN + 1.0
			cm.material = pmat; col.mesh = cm; col.position = Town3D.w3(x + 0.5, y + 0.5, (CEIL_CISTERN + 1.0) / 2 - 0.5); add_child(col)
			var cap := MeshInstance3D.new(); var km := CylinderMesh.new(); km.top_radius = 1.5; km.bottom_radius = 0.85; km.height = 1.0
			km.material = pmat; cap.mesh = km; cap.position = Town3D.w3(x + 0.5, y + 0.5, CEIL_CISTERN - 0.9); add_child(cap)

## The drips and the hum (made in code, like the 2D game's tools/make_audio.py: no extra files).
func _sounds() -> void:
	drip = AudioStreamPlayer.new(); drip.bus = &"Ambience"; drip.stream = _drips(); drip.volume_db = -10.0; add_child(drip); drip.play()
	hum = AudioStreamPlayer.new(); hum.bus = &"Ambience"; hum.stream = _rumble(); hum.volume_db = -18.0; add_child(hum); hum.play()

static func _wav(data: PackedFloat32Array, rate: int) -> AudioStreamWAV:
	var bytes := PackedByteArray(); bytes.resize(data.size() * 2)
	for i in data.size(): bytes.encode_s16(i * 2, int(clampf(data[i], -1.0, 1.0) * 32000.0))
	var s := AudioStreamWAV.new(); s.format = AudioStreamWAV.FORMAT_16_BITS; s.mix_rate = rate; s.stereo = false; s.data = bytes
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD; s.loop_begin = 0; s.loop_end = data.size()
	return s

## Water dripping into water, at random, with a long echo.
static func _drips() -> AudioStreamWAV:
	var rate := 22050
	var n := rate * 9
	var out := PackedFloat32Array(); out.resize(n)
	var rng := RandomNumberGenerator.new(); rng.seed = 931
	var at := 0.3
	while at < 8.6:
		var f0 := rng.randf_range(900.0, 2200.0)
		var amp := rng.randf_range(0.15, 0.45)
		var s0 := int(at * rate)
		for i in int(rate * 0.12):
			var tt := float(i) / rate
			var f := f0 * (1.0 + tt * 6.0)       # the plink rises as the bubble closes
			var v := sin(TAU * f * tt) * exp(-tt * 38.0) * amp
			for e in [[0, 1.0], [int(rate * 0.19), 0.35], [int(rate * 0.41), 0.16], [int(rate * 0.7), 0.07]]:
				var j: int = (s0 + i + int(e[0])) % n
				out[j] += v * float(e[1])
		at += rng.randf_range(0.25, 1.3)
	return _wav(out, rate)

## A low rumble of water in the big pipes, with a slow swell.
static func _rumble() -> AudioStreamWAV:
	var rate := 11025
	var n := rate * 8
	var out := PackedFloat32Array(); out.resize(n)
	var rng := RandomNumberGenerator.new(); rng.seed = 77
	var lp := 0.0
	var lp2 := 0.0
	for i in n:
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.02
		lp2 += (lp - lp2) * 0.05
		var tt := float(i) / rate
		out[i] = lp2 * 9.0 * (0.75 + 0.25 * sin(TAU * tt / 8.0)) + sin(TAU * 55.0 * tt) * 0.04
	# fade the ends together so the loop doesn't click
	for i in 400:
		var k := i / 400.0
		out[i] *= k; out[n - 1 - i] *= k
	return _wav(out, rate)

# =====================================================================
# every frame down here
# =====================================================================
## The nearest lights on (fourteen, and the tunnels are cut in pieces so a phone sees few on each), the bad lamps flickering, the Glow Pool pulsing.
func update(dt: float, near: Vector2) -> void:
	t += dt
	light_t -= dt
	if light_t <= 0.0:
		light_t = 0.4
		var lst := lights.duplicate()
		lst.sort_custom(func(a, b): return (a.p as Vector2).distance_squared_to(near) < (b.p as Vector2).distance_squared_to(near))
		for i in lst.size(): lst[i].l.visible = i < 14 and (lst[i].p as Vector2).distance_to(near) < 32.0
	for L in lights:
		if not L.l.visible: continue
		if L.flick: L.l.light_energy = L.e * (0.15 if fmod(t * 7.3 + sin(t * 1.7) * 3.0, 5.0) < 0.35 else 1.0)
		elif L.get("glow", false): L.l.light_energy = L.e * (0.75 + 0.25 * sin(t * 1.6 + (L.p as Vector2).x))
	town.water_mat.set_shader_parameter("pulse", 0.75 + 0.25 * sin(t * 1.6))

## The Geiger counter down here: it reads the mutants in the water, so it leads you to them. Returns
## [counts per minute, the direction of the strongest source in the tile plane (or NAN), how close].
static func geiger(p: Vector2, f: Fishing) -> Array:
	var cpm := 22.0
	var best := 0.0
	var dir := NAN
	for s in f.shadows:
		if not s.fish.get("mutant", false) or s.leaving: continue
		var d: float = (s.pos as Vector2).distance_to(p)
		var c := (5000.0 if s.fish.get("boss", false) else 1500.0) / (1.0 + d * d * 0.18)
		cpm += c
		if c > best: best = c; dir = ((s.pos as Vector2) - p).angle()
	return [cpm, dir, best]
