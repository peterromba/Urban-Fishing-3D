class_name Fishing
extends Node3D
## Fish shadows swimming in every body of water, and the whole fishing minigame: aim and cast, wait and
## twitch, nibble, bite, and the reel fight. The rules are the 2D game's fishing.gd, ported as closely
## as possible and still worked out in 2D tile units on the water's surface; only the drawing is new.
## Manholes are in too: pry a cover up with Lou's pry bar and fish the sewer from the street.
## Home-made lures (Crafting) each want working their own way: see lure_pull.
## Left out for now: bridge shade.

signal landed(c: Dictionary)
signal message(text: String)

const SHCOUNT := { 1: 5, 7: 7, 2: 16, 3: 6, 4: 4, 5: 5, 6: 6, 9: 12, 10: 6, 11: 6, 12: 7, 13: 10, 14: 24, 15: 18, 16: 6, 17: 5,
	20: 24, 21: 14, 22: 34, 23: 5, 24: 6, 25: 4, 26: 5,   # 20 to 26 are Ironwater's
	30: 16, 31: 9, 32: 6 }   # and 30 to 32 the storm drains' (drains.gd)
const BAND := [0.22, 0.82]
const MINR := 1.2
const MAXR := 5.6        # how far the garage-sale rod casts, in tiles
const MARK_SPEED := 4.5
const SWEET := 0.075
const WL := Town3D.WL
const TS := Game.TS

var player: Player
var shadows: Array = []
var regtiles := {}

# minigame state (the same names as the 2D game's fishing.gd)
var state := "idle"
var t := 0.0
var power := 0.0
var aim := 0.0
var green := 0.55
var tgt = null
var over = null
var steer := Vector2.ZERO
var bob = null
var bob0 := Vector2.ZERO
var shore := Vector2.ZERO
var perp := Vector2.ZERO
var fish = null
var fw := 0.0
var spot := 0
var tension := 0.3
var progress := 0.3
var ang := 0.0
var run := 0.0
var run_t := 0.0
var thrash_t := 0.0
var style := ""
var move := ""
var move_t := 0.0
var move_len := 1.0
var next_t := 0.0
var runs_left := 0
var circled := false
var strain := 0.0
var splash := 0.0
var splash_big := false
var twitch := 0.0
var target = null
var nib := 0.0
var wait_t := 0.0
var quiet := true
var blind := false
var holding := false
var pull := 0
var slide := Vector2.ZERO
var twitch_tilt := 0.0
var hold_t := 0.0
var hook_q := ""
var rip := 0.0
var surged := false
var lift_t := 0.0
const SURGE_AT := 0.86
const LIFT_WIN := 1.15
var since_tw := 99.0
var flutter := 0.0
var hops := 0
var tap_tips := 0
const FLUTTER := 1.3

# 3D bits
var line_mesh: ImmediateMesh
var fx_mesh: ImmediateMesh
var bobber: Node3D
var lures := {}           # the home-made lures' little models, shown on the water instead of the bobber
var hooked_model: Node3D
var hooked_name := ""
var bang: Label3D
var particles: CPUParticles3D
var ripples: Array = []          # { p: Vector2, r, life, max }
var shadow_mesh: ArrayMesh
var shadow_mat: StandardMaterial3D
var legend_mat: StandardMaterial3D
var wake_t := 0.0
var shade_labels := {}           # polarized sunglasses: shadow -> its name tag

# manholes: every cover in the street can be pried up and fished with Lou's pry bar
var manholes: Array = []         # tile centres
var manhole := -1                # the manhole being fished, or -1
const MANHOLE_TRIES := 3
var hole: Node3D                 # the open hole and its cover slid aside

func _ready() -> void:
	for y in Town.MH:
		for x in Town.MW:
			var i := Town.idx(x, y)
			if Town.region[i] and Town.is_water_t(Town.tile[i]):
				var r: int = Town.region[i]
				if not regtiles.has(r): regtiles[r] = []
				regtiles[r].append(Vector2i(x, y))
			if Town.floodable[i]:
				if not regtiles.has(7): regtiles[7] = []
				regtiles[7].append(Vector2i(x, y))
			if is_manhole_tile(x, y): manholes.append(Vector2(x + 0.5, y + 0.5))
	_build_fx()
	_build_manholes()

func ppos() -> Vector2: return player.tile_pos()

# ---------- manholes (from the 2D game) ----------
## The same test the 2D street art uses to draw a manhole cover.
static func is_manhole_tile(x: int, y: int) -> bool:
	if Town.level != 0: return false   # the pry-bar manholes are Port Mullet's
	if Town.tile[Town.idx(x, y)] != Town.T.ROAD or Town.in_bridge(x, y): return false
	var h := Town.hash2(x, y)
	return h > 0.4 and h < 0.406

## The manhole you're standing at, or -1.
func manhole_near() -> int:
	if player.in_boat(): return -1
	for i in manholes.size():
		var m: Vector2 = manholes[i]
		if m.distance_to(ppos()) < 1.25: return i
	return -1

func start_manhole(i: int) -> void:
	if not Game.S.gear.has("prybar"): emit_signal("message", "The cover's too heavy to lift by hand. Lou sells a pry bar for $15."); return
	if Game.cooler_full(): emit_signal("message", "Cooler's full. Sell at Lou's first."); return
	if not (Game.S.get("mh") is Dictionary): Game.S.mh = {}
	var r: Dictionary = Game.S.mh.get(str(i), {})
	if not r.is_empty() and int(r.day) == int(Game.S.day) and int(r.n) >= MANHOLE_TRIES:
		emit_signal("message", "Nothing else down this one today. Try another manhole."); return
	manhole = i; bob = manholes[i]; spot = 8; state = "wait"; t = 0.0; wait_t = 0.0; quiet = true; target = null; blind = false; twitch = 0.0; hold_t = 0.0
	since_tw = 99.0; hops = 0; flutter = 0.0
	bite_at = randf_range(2.5, 7.0); splash = 0.35; splash_big = false
	player.face = (bob - ppos()).angle()
	Sound.play("clunk", -4.0); Sound.play("cast", -4.0)
	emit_signal("message", "You pry up the cover and drop a line into the dark.")

var bite_at := 0.0
func _manhole_wait(dt: float) -> void:
	t += dt; twitch -= dt
	if holding:
		hold_t += dt
		if hold_t > 0.5: state = "idle"; holding = false; emit_signal("message", "You pull your line back up."); return
	else: hold_t = 0.0
	if t >= bite_at - (1.5 if twitch > 0 else 0.0):
		var f = pick_fish(8, func(_x): return true)
		if f == null: return
		fish = f; fw = fish_weight(f); blind = true; state = "nibble"; t = 0.0; nib = randf_range(0.3, 1.0); Sound.play("nibble")
		var r: Dictionary = Game.S.mh.get(str(manhole), {})
		Game.S.mh[str(manhole)] = { "day": Game.S.day, "n": (int(r.n) if not r.is_empty() and int(r.day) == int(Game.S.day) else 0) + 1 }

## Iron covers in the street, and the open hole with its cover slid aside when you're fishing one.
func _build_manholes() -> void:
	var cm := CylinderMesh.new(); cm.top_radius = 0.38; cm.bottom_radius = 0.38; cm.height = 0.03; cm.radial_segments = 20
	var mat := StandardMaterial3D.new(); mat.albedo_color = Color("#3e3f41"); mat.metallic = 0.4; mat.roughness = 0.55
	cm.material = mat
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = cm; mm.instance_count = manholes.size()
	for i in manholes.size(): mm.set_instance_transform(i, Transform3D(Basis(), w3(manholes[i], 0.015)))
	var mmi := MultiMeshInstance3D.new(); mmi.multimesh = mm; mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	hole = Node3D.new(); hole.visible = false; add_child(hole)
	var hm := CylinderMesh.new(); hm.top_radius = 0.36; hm.bottom_radius = 0.36; hm.height = 0.02
	var hmat := StandardMaterial3D.new(); hmat.albedo_color = Color("#050505"); hmat.roughness = 1.0
	hm.material = hmat
	var h := MeshInstance3D.new(); h.mesh = hm; h.position.y = 0.035; hole.add_child(h)
	var cv := MeshInstance3D.new(); cv.mesh = cm; cv.position = Vector3(0.7, 0.04, 0.2); hole.add_child(cv)
## Low Street on the king tide: a few inches of bay water over the road, with fish in it.
func flooded_at(x: int, y: int) -> bool: return Town.inb(x, y) and Town.floodable[Town.idx(x, y)] and Game.flooded()
func is_water(p: Vector2) -> bool:
	var x := floori(p.x)
	var y := floori(p.y)
	return Town.is_water_t(Town.t_at(x, y)) or flooded_at(x, y)
func region_at(p: Vector2) -> int:
	var x := floori(p.x)
	var y := floori(p.y)
	if not Town.inb(x, y): return 0
	return 7 if flooded_at(x, y) else Town.region[Town.idx(x, y)]
## The height of the water's surface at p: the flood over Low Street, or the town's water level.
func surf(p: Vector2) -> float:
	return Town3D.FLOOD_Y * Game.flood_level() if flooded_at(floori(p.x), floori(p.y)) else WL

func near_water() -> bool:
	var pp := ppos()
	var px := floori(pp.x)
	var py := floori(pp.y)
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			if is_water(Vector2(px + dx, py + dy)) and Vector2(px + dx + 0.5, py + dy + 0.5).distance_to(pp) < 1.75: return true
	return false

# ---------- which fish ----------
func near_ok(f: Dictionary, x: int, y: int) -> bool:
	match f.get("near", ""):
		"runway": return x >= 93 and x <= 100
		"island": return Vector2(x - 62, (y - 165) * 1.8).length() < 10
		"marina": return x >= 83 and y <= 165
		"far": return y >= 177
	if f.get("bridge", false): return (x >= 36 and x <= 46) or (x >= 54 and x <= 64)
	return true

func fish_weight(f: Dictionary) -> float:
	var w0: float = f.w[0]
	var w1: float = f.w[1]
	var v := w0 + (w1 - w0) * pow(randf(), 0.8 if f.get("legend", false) else 1.7)
	return snappedf(v, 0.01 if w1 < 3 else 0.1)

func pick_fish(reg: int, ok: Callable) -> Variant:
	if not Game.spots.has(reg): return null
	var band := Game.time_band()
	var lst := []
	for f in Game.spots[reg].fish:
		if f.has("t") and not (band in f.t): continue
		if f.get("alien", false): continue
		if f.get("boss", false) and not Drains.king_awake(): continue   # the Drain King comes up only when he's woken
		if ok.call(f): lst.append(f)
	if lst.is_empty(): return null
	var ws := []
	var total := 0.0
	for f in lst:
		var w: float = f.r * Game.bait_mul(f) * (0.5 if f.get("legend", false) and Game.rod_level() == 0 else 1.0)
		ws.append(w); total += w
	var s := randf() * total
	for i in lst.size():
		s -= ws[i]
		if s <= 0: return lst[i]
	return lst[-1]

# ---------- shadows ----------
func spawn_shadow(reg: int, forced = null) -> void:
	var tiles: Array = regtiles.get(reg, [])
	if tiles.is_empty(): return
	var has_legend := false
	for s in shadows:
		if s.reg == reg and s.fish.get("legend", false) and not s.leaving: has_legend = true
	var f = forced if forced != null else pick_fish(reg, func(x): return not x.get("junk", false) and not (has_legend and x.get("legend", false)))
	if f == null: return
	var cand: Array = tiles
	if f.has("near") or f.get("bridge", false):
		cand = cand.filter(func(v): return near_ok(f, v.x, v.y))
	if cand.is_empty(): return
	var tp: Vector2i = cand.pick_random()
	var w := fish_weight(f)
	var s := { "reg": reg, "pos": Vector2(tp) + Vector2(0.5, 0.5), "goal": Vector2(tp) + Vector2(0.5, 0.5), "fish": f, "w": w, "dir": randf() * TAU,
		"speed": randf_range(0.35, 0.7) * (0.55 if f.get("legend", false) else 1.0), "spook": 0.0, "wary": 0.0, "go": false, "fade": 0.0, "leaving": false,
		"wob": randf() * TAU, "len": FishModels.show_len(f, w) / TS, "hooked": false, "gone": false, "bounce": 0.0, "bumps": 0,
		"hover": 0.0, "taps": 0, "faked": false }
	_make_shadow_node(s)
	shadows.append(s)

## Brings one particular fish into a water right now (the Drain King, woken up): one of the others swims off
## to make room for it.
func summon(reg: int, name: String) -> void:
	if shadows.any(func(s): return s.reg == reg and s.fish.n == name and not s.leaving): return
	for f in Game.spots.get(reg, {}).get("fish", []):
		if f.n != name: continue
		for s in shadows:
			if s.reg == reg and not s.leaving and not s.hooked and not is_same(s, target): s.leaving = true; break
		spawn_shadow(reg, f)
		return

func shadow_goal(s: Dictionary) -> void:
	var tiles: Array = regtiles[s.reg]
	for k in 14:
		var v: Vector2i = tiles.pick_random()
		var p := Vector2(v) + Vector2(0.5, 0.5)
		if p.distance_to(s.pos) < 5 and near_ok(s.fish, v.x, v.y) and clear_swim(s.pos, p, s.reg): s.goal = p; return
	s.goal = s.pos

## Can a fish be here? Its own water region, not right up against the bank.
func swimmable(p: Vector2, reg: int, _margin := 0.42) -> bool:
	return region_at(p) == reg and is_water(p)

func clear_swim(a: Vector2, b: Vector2, reg: int) -> bool:
	var n := ceili(a.distance_to(b) / 0.25)
	for i in range(1, n + 1):
		if not swimmable(a.lerp(b, float(i) / n), reg): return false
	return true

func bounce(s: Dictionary, heading: Vector2) -> void:
	var open := Vector2.ZERO
	for k in 16:
		var d := Vector2.from_angle(k * TAU / 16)
		for r in [0.4, 0.8]:
			if swimmable(s.pos + d * r, s.reg): open += d / r
	var nd: Vector2
	if open.length() < 0.01: nd = -heading
	else:
		var n := open.normalized()
		nd = heading.bounce(n) if heading.dot(n) < 0 else heading
		nd = (nd + n * 0.35).normalized()
	nd = nd.rotated(randf_range(-0.35, 0.35))
	if not clear_swim(s.pos, s.pos + nd * 0.6, s.reg):
		var found := false
		for k in range(1, 12):
			for sgn in [1, -1]:
				var tr := nd.rotated(sgn * k * PI / 12)
				if not found and clear_swim(s.pos, s.pos + tr * 0.6, s.reg): nd = tr; found = true
			if found: break
	s.dir = nd.angle(); s.bounce = randf_range(0.7, 1.3); s.bumps += 1
	s.goal = s.pos + nd * 2.0
	if s.go and s.bumps >= 2:
		s.go = false
		if is_same(s, target): drop_target(0)

func update_shadows(dt: float) -> void:
	var band := Game.time_band()
	var flood := Game.flooded()
	for reg in SHCOUNT:
		if reg == 7 and not flood: continue
		var n := 0
		for s in shadows:
			if s.reg == reg and not s.leaving: n += 1
		if n < SHCOUNT[reg] and randf() < dt * (3.0 if n < SHCOUNT[reg] / 2 else 0.5): spawn_shadow(reg)
	for s in shadows:
		if (s.fish.has("t") and not (band in s.fish.t)) or (s.reg == 7 and not flood): s.leaving = true
		s.fade = s.fade - dt * 0.6 if s.leaving else minf(1.0, s.fade + dt * 0.5)
		s.spook -= dt; s.wary -= dt
		s.wob += dt * (14.0 if s.spook > 0 or s.hooked else 5.0)
		if s.hooked or (is_same(s, target) and state != "wait"): continue
		var goal: Vector2 = s.goal
		var sp: float = s.speed
		var fwd := Vector2(cos(s.dir), sin(s.dir))
		if s.bounce > 0:
			s.bounce -= dt; goal = s.pos + fwd * 2.0
			if s.spook > 0: sp *= 2.4
			if s.bounce <= 0: shadow_goal(s)
		elif s.spook > 0 and bob != null:
			goal = s.pos + flee_dir(s) * 3.0; sp *= 2.8
		elif s.go and bob != null and state == "wait":
			if s.hover > 0:
				s.hover -= dt
				var off: Vector2 = s.pos - bob
				goal = bob + (off.normalized() if off.length() > 0.01 else -Vector2.from_angle(s.dir)) * 0.9; sp *= 0.7
			else: goal = bob; sp *= 1.25
		else:
			s.bumps = 0
			if s.pos.distance_to(s.goal) < 0.3 or randf() < dt * 0.08: shadow_goal(s)
			goal = s.goal
		var d: float = s.pos.distance_to(goal)
		if d > 0.04:
			if s.bounce <= 0:
				var want = (goal - s.pos).angle()
				s.dir += wrapf(want - s.dir, -PI, PI) * minf(1.0, dt * 4)
			fwd = Vector2(cos(s.dir), sin(s.dir))
			var np: Vector2 = s.pos + fwd * minf(d, sp * dt)
			var nose: Vector2 = np + fwd * minf(0.45, s.len * 0.4)
			var near_bait: bool = s.go and bob != null and np.distance_to(bob) < 1.0
			if near_bait and is_water(np) and region_at(np) == s.reg: s.pos = np
			elif swimmable(np, s.reg) and swimmable(nose, s.reg): s.pos = np
			elif not swimmable(s.pos, s.reg): s.pos = s.pos.move_toward(open_water_near(s.pos, s.reg), sp * dt)
			else: bounce(s, fwd)
	for s in shadows:
		if s.gone or (s.leaving and s.fade <= 0): s.node.queue_free()
	shadows = shadows.filter(func(s): return not (s.gone or (s.leaving and s.fade <= 0)))

func open_water_near(p: Vector2, reg: int) -> Vector2:
	for r in [0.3, 0.6, 1.0, 1.5, 2.0, 3.0]:
		for k in 12:
			var c: Vector2 = p + Vector2.from_angle(k * TAU / 12) * r
			if swimmable(c, reg): return c
	return p

func flee_dir(s: Dictionary) -> Vector2:
	var away: Vector2 = (s.pos - bob).normalized()
	if away == Vector2.ZERO: away = Vector2.from_angle(s.dir)
	for k in 7:
		for sgn in [1, -1]:
			var tr := away.rotated(sgn * k * PI / 8)
			if clear_swim(s.pos, s.pos + tr * 1.5, s.reg): return tr
	return away

func visible_shadow(s: Dictionary) -> bool: return not s.leaving and not s.hooked and s.fade > 0.5

# ---------- the minigame ----------
func start_cast(pt = null) -> void:
	if not near_water(): return
	if Game.cooler_full(): emit_signal("message", "Cooler's full. Sell at Lou's first."); return
	state = "power"; t = 0.0
	var p: Vector2 = _open_water_ahead()
	if pt != null: p = pt
	else:
		var bd := 99.0
		for s in shadows:
			if not visible_shadow(s): continue
			var d: float = s.pos.distance_to(ppos())
			# only fish roughly the way you're facing, so you don't spin round to a fish behind you
			if absf(wrapf((s.pos - ppos()).angle() - player.face, -PI, PI)) > 1.3: continue
			if d >= MINR and d <= reach() and d < bd: bd = d; p = s.pos
	set_mark(p)

func _open_water_ahead() -> Vector2:
	var pos := ppos()
	var fallback := pos + Vector2.from_angle(player.face) * (MINR + reach()) / 2
	for k in [0, 1, -1, 2, -2, 3, -3, 4, -4, 5, -5, 6, -6, 7, -7, 8]:
		var dir := Vector2.from_angle(player.face + k * PI / 8)
		var first := -1.0
		var last := -1.0
		var d := MINR
		while d <= reach():
			if is_water(pos + dir * d):
				if first < 0: first = d
				last = d
			elif first >= 0: break
			d += 0.25
		if first >= 0: return pos + dir * (first + last) / 2
	return fallback
func reach() -> float: return MAXR + Game.rod_level() * 0.4

func set_mark(p: Vector2) -> void:
	var off := p - ppos()
	if off.length() < 0.01: off = Vector2.from_angle(aim)
	off = off.normalized() * clampf(off.length(), MINR, reach())
	tgt = { "pos": ppos() + off, "point": true }
	aim = off.angle(); player.face = aim
	over = null
	var sd := 0.9
	for s in shadows:
		if visible_shadow(s) and s.pos.distance_to(tgt.pos) < sd: sd = s.pos.distance_to(tgt.pos); over = s

func release_cast() -> void:
	var err := absf(power - green)
	quiet = err < SWEET
	var d := MINR + power * (reach() - MINR)
	var p := ppos() + Vector2(cos(aim), sin(aim)) * d
	if not quiet: p += Vector2.from_angle(randf() * TAU) * minf(1.4, err * 3)
	player.cast_t = 0.0
	if not is_water(p):
		state = "idle"
		var tt := Town.t_at(floori(p.x), floori(p.y))
		Sound.play("cast"); Sound.play_later("lure_snag" if tt == Town.T.BUSH or tt == Town.T.TREE else "lure_dirt", 0.24)
		emit_signal("message", "Snagged a bush. Reel it back and try again." if tt == Town.T.BUSH or tt == Town.T.TREE else "That landed on dry land. Try again.")
		return
	bob = p; spot = region_at(p); state = "wait"; t = 0.0; wait_t = 0.0; target = null; blind = false; twitch = 0.0
	since_tw = 99.0; hops = 0; flutter = FLUTTER if Game.S.bait == "spoon" else 0.0   # a spoon flutters down as it lands
	Sound.play("cast"); Sound.play_later(_entry(), 0.22, 0.0 if quiet else 2.0)
	if not quiet: Sound.play_later("cast_bad", 0.23, -2.0)
	splash = 0.35 if quiet else 0.7; splash_big = not quiet
	ripple(p, 0.6 if quiet else 1.1); _burst(p, 0.5 if quiet else 1.0)
	if not quiet:
		for s in shadows:
			if s.reg == spot and s.pos.distance_to(p) < 2.4 + err * 4: s.spook = 2.2; s.wary = 7.0; s.go = false
	var on_it: bool = over != null and over.pos.distance_to(p) < 1.3
	emit_signal("message", ("Right on it. Now wait…" if on_it else "Quiet cast.") if quiet else "Splash! That spooked anything nearby.")

func _entry() -> String:
	match String(Game.S.bait):
		"worms", "rubberworm", "bread": return "lure_tiny"
		"shrimp", "lure": return "lure_small"
	return "lure_med"

static func fish_splash(w: float) -> String:
	return "fish_s" if w < 3.0 else "fish_m" if w < 12.0 else "fish_l"

func _at_lure() -> void:
	var f: Dictionary = target.fish
	var legend: bool = f.get("legend", false)
	# a fish following a popper that's still popping hangs back until it stops
	if Game.S.bait == "popper" and since_tw < 0.5: target.hover = 0.45; return
	blind = false; t = 0.0
	if legend and not target.faked:
		state = "fake"; nib = randf_range(0.4, 0.55); splash = 0.6; splash_big = true; Sound.play("bite")
		return
	var wary := 0.0 if legend or f.get("junk", false) else (0.05 + 0.55 * float(f.pull)) * (0.4 if target.taps == 1 else 0.0 if target.taps >= 2 else 1.0)
	if randf() < wary:
		state = "tap"; nib = randf_range(0.25, 0.4); Sound.play("nibble", -6.0, 0.15)
		if target.taps == 0 and tap_tips < 3: tap_tips += 1; emit_signal("message", "A tap… it's testing it. Don't strike yet.")
		return
	# a popper gets hit on top, hard and fast
	state = "nibble"; nib = randf_range(0.4, 1.3) * (1.5 if legend else 1.0) * (0.5 if Game.S.bait == "popper" else 1.0); Sound.play("nibble")

func drop_target(wary: float) -> void:
	if target != null:
		target.go = false; target.hooked = false
		if wary > 0: target.spook = 2.5; target.wary = wary
	target = null

func cancel() -> void:
	drop_target(0); state = "idle"; holding = false; fish = null; manhole = -1

func action_down() -> void:
	match state:
		"power": release_cast()
		"wait":
			twitch = 1.4; holding = true; _worked()
			var a: float = (ppos() - bob).angle()
			var n: Vector2 = bob + Vector2.from_angle(a) * 0.3
			if is_water(n): slide += bob - n; bob = n
			splash = 0.25; splash_big = false
		"nibble", "tap":
			emit_signal("message", "Too early! It spat the hook." if state == "nibble" else "Too early! It was only tapping it. Wait for the real bite.")
			Sound.play("splash", -4)
			drop_target(6); state = "wait"; wait_t = 0.0; t = 0.0; blind = false
		"fake":
			emit_signal("message", "It faked you out! Legends do that once. It's backed off to think about it.")
			Sound.play("splash", -2); splash = 0.6; splash_big = true
			if target != null: target.faked = true
			drop_target(5); state = "wait"; wait_t = 0.0; t = 0.0; blind = false
		"lift":
			Sound.play("hookset", -3.0)
			_land()
		"bite":
			Sound.play("hookset")
			var win := bite_window()
			hook_q = "solid" if t <= 0.35 + float(Game.rod().hook) * 0.5 else "barely" if t > win * 0.62 else ""
			state = "reel"; tension = 0.3 if hook_q == "solid" else 0.35; ang = 0.0; run = 0.0; strain = 0.0; rip = 0.0; surged = false
			progress = 0.42 if hook_q == "solid" else 0.2 if hook_q == "barely" else 0.3
			run_t = randf_range(0.6, 1.4); thrash_t = randf_range(1.0, 2.2); holding = true
			_start_fight()
			bob0 = bob
			var a: float = (bob - ppos()).angle()
			shore = ppos() + Vector2.from_angle(a) * 0.9
			# the fish swings across your view: +perp is right on screen, so the arrows pull the way they say
			perp = Vector2(-sin(a), cos(a))
			if perp.dot(player.cam_right()) < 0: perp = -perp
			if manhole >= 0: shore = bob0; perp = Vector2.ZERO
			if target != null: target.hooked = true
		"reel": holding = true

func action_up() -> void:
	# let go after pulling a spoon in and it flutters back down
	if state == "wait" and holding and manhole < 0 and Game.S.bait == "spoon": flutter = FLUTTER
	holding = false

func bite_window() -> float: return 0.95 + float(Game.rod().hook)

func _worked() -> void:
	match Game.S.bait:
		"spoon": flutter = FLUTTER
		"jig": hops = hops + 1 if since_tw >= 0.35 and since_tw <= 1.6 else 1   # short hops about a second apart
	since_tw = 0.0

## How the bait on the line draws fish: [how much likelier they come, how much farther they notice it].
## Each home-made lure wants working its own way (the 2D game's rules):
##   popper  pop it, then pause: they come for the noise and hit it when it sits still
##   spoon   twitch or pull it and let it go: they hit it as it flutters down
##   jig     short hops about a second apart; the longer the rhythm goes the better
## Anything else just likes being twitched.
func lure_pull() -> Array:
	match Game.S.bait:
		"popper":
			if since_tw < 0.5: return [0.9, 1.8]         # still popping: they hear it, but hold off
			if since_tw < 2.8: return [3.0, 2.0]         # the pause
			return [0.8, 0.0]
		"spoon":
			if flutter > 0 and since_tw >= 0.35 and not holding: return [3.0, 1.8]   # on the way down (not while it's being pulled up)
			if since_tw < 0.35: return [0.9, 1.2]
			return [0.9 if holding else 0.7, 0.8 if holding else 0.0]
		"jig":
			if hops >= 2 and since_tw < 1.7: return [2.0 + 0.15 * mini(hops - 2, 4), 2.0]
			if twitch > 0: return [1.4, 1.4]
			return [0.8, 0.0]
	return [2.0, 1.6] if twitch > 0 else [1.0, 0.0]

## Left or right while waiting: twitch the lure across the water (left and right as you see it) and pull it
## in a little toward you each time, like a twitch retrieve.
const TWITCH_PULL := 0.45
func twitch_side(dir: int) -> void:
	if state != "wait" or bob == null: return
	twitch = 1.4; splash = 0.25; splash_big = false
	twitch_tilt = -dir
	_worked()
	Sound.play("pop" if Game.S.bait == "popper" else "twitch", -2.0, 0.12)
	if manhole >= 0: return
	# the jig only hops a little way, so it can be hopped many times
	var jig: bool = Game.S.bait == "jig"
	var r: float = bob.distance_to(ppos()) - TWITCH_PULL * (0.55 if jig else 1.0)
	var straight: Vector2 = ppos() + (bob - ppos()).normalized() * r
	var side: Vector2 = bob + player.cam_right() * dir * (0.22 if jig else 0.42)
	side = ppos() + (side - ppos()).normalized() * r
	if r >= 1.0:
		for n: Vector2 in [side, straight]:
			if is_water(n) and region_at(n) == spot:
				slide += bob - n; bob = n
				ripple(n, 0.35)
				return
	if r < 1.0 or not is_water(straight):
		drop_target(0); state = "idle"; holding = false; emit_signal("message", "Reeled all the way in. Cast again.")

func update(dt: float) -> void:
	update_shadows(dt)
	var rl: Dictionary = Game.rod()
	var rt: float = rl.t
	var rr: float = rl.r
	if splash > 0: splash -= dt
	slide *= pow(0.0005, dt)
	twitch_tilt = move_toward(twitch_tilt, 0.0, dt * 3.0)
	player.fishing_pose = state != "idle"
	player.rod_state = state
	player.reeling = holding and state in ["wait", "reel"]
	player.cast_power = power if state == "power" else 0.0
	player.rod_pull = pull if state == "reel" else 0
	player.rod_bend = clampf(tension, 0.0, 1.2) if state == "reel" else 0.9 + sin(t * 18.0) * 0.12 if state == "lift" else (0.25 if state == "bite" or state == "fake" else 0.0)
	match state:
		"power":
			t += dt; power = (sin(t * 2.6 - PI / 2) + 1) / 2
			set_mark(tgt.pos + steer.normalized() * MARK_SPEED * dt if steer != Vector2.ZERO else tgt.pos)
			green = clampf((tgt.pos.distance_to(ppos()) - MINR) / (reach() - MINR), 0, 1)
		"wait" when manhole >= 0: _manhole_wait(dt)
		"wait":
			t += dt; wait_t += dt; twitch -= dt; since_tw += dt; flutter -= dt
			if since_tw > 2.2: hops = 0
			hold_t = hold_t + dt if holding else 0.0
			if holding:
				var a: float = (ppos() - bob).angle()
				var n: Vector2 = bob + Vector2.from_angle(a) * dt
				if not is_water(n) or n.distance_to(ppos()) < 1.0:
					drop_target(0); state = "idle"; holding = false; emit_signal("message", "Reeled all the way in. Cast again."); return
				bob = n; twitch = maxf(twitch, 0.3)
			if target == null:
				var lp := lure_pull()
				for s in shadows:
					if s.reg != spot or s.wary > 0 or s.spook > 0 or s.fade < 0.6 or s.leaving: continue
					var R := 2.3 + (0.8 if Game.bait_mul(s.fish) > 1 else 0.0) + float(lp[1])
					if s.pos.distance_to(bob) > R: continue
					var lk: float = float(lp[0])
					# legends aren't fooled by being twitched, but a home-made lure worked right still helps a little
					if s.fish.get("legend", false): lk = 1.0 + (lk - 1.0) * 0.5 if lk > 1.0 and Crafting.is_lure(Game.S.bait) else minf(lk, 1.0)
					var rate: float = (0.22 if s.fish.get("legend", false) else 0.45 if s.fish.pull > 0.6 else 0.85) * lk * Game.bait_mul(s.fish) * (1.0 if quiet else 0.6) * (1.0 + 0.7 * Game.wx.rain)
					if randf() < rate * dt: s.go = true; target = s; break
				if target == null and wait_t > 14 and randf() < dt * 0.25:
					# something you can't see down there: junk, or a small fish
					var f = pick_fish(spot, func(x): return x.get("junk", false) or (not x.get("legend", false) and x.pull <= 0.55))
					if f != null: fish = f; fw = fish_weight(f); blind = true; state = "nibble"; t = 0.0; nib = randf_range(0.3, 0.9); Sound.play("nibble")
			elif target.leaving or target.gone or target.spook > 0: drop_target(0)
			elif target.pos.distance_to(bob) < 0.32 and target.hover <= 0:
				_at_lure()
		"tap":
			t += dt
			if target != null: target.pos = bob - Vector2.from_angle(target.dir) * target.len * 0.45
			if t >= nib:
				state = "wait"; t = 0.0
				if target != null:
					target.taps += 1
					if randf() < 0.25: drop_target(0)
					else: target.hover = randf_range(0.8, 1.8)
		"fake":
			t += dt
			if target != null: target.pos = bob - Vector2.from_angle(target.dir) * target.len * 0.45
			if t >= nib:
				state = "wait"; t = 0.0; splash = 0.3; splash_big = false
				emit_signal("message", "It was faking! Legends do that once. Wait for the real bite.")
				if target != null: target.faked = true; target.hover = randf_range(1.5, 2.5); target.dir += PI
		"nibble":
			t += dt
			if target != null: target.pos = bob - Vector2.from_angle(target.dir) * target.len * 0.45
			if t >= nib:
				if target != null: fish = target.fish; fw = target.w
				state = "bite"; t = 0.0; splash = 0.6; splash_big = true; Sound.play("bite"); _burst(bob, 0.6)
		"bite":
			t += dt
			if target != null: target.pos = bob - Vector2.from_angle(target.dir) * target.len * 0.45
			if t > bite_window():
				emit_signal("message", "Missed it! Hook it the moment it dips.")
				drop_target(8); state = "wait"; wait_t = 0.0; t = 0.0; blind = false
		"reel":
			var fp: float = fish.pull
			var gain := 1.0
			var extra := 0.0
			_fight_moves(dt, fp)
			match move:
				"air":
					gain = 0.0
					if holding: extra = 1.5
					if tension > (JUMP_THROW_BARELY if hook_q == "barely" else JUMP_THROW):
						state = "idle"; holding = false; drop_target(20); Sound.play(fish_splash(fw))
						emit_signal("message", "It shook its head in the air and threw the hook! Ease off when it jumps.")
						return
				"run":
					gain = 0.5; progress -= 0.02 * dt
					if holding: extra = 0.5
				"dive":
					gain = 0.25; progress -= (0.008 if holding else 0.03) * dt
					if holding: extra = 0.4
				"surge":
					gain = 0.0
					if holding: extra = 0.85
			run_t -= dt
			if run_t <= 0 and move == "surge": run_t = 0.2
			elif run_t <= 0:
				match style:
					"deadweight": run = 0.0; run_t = 9.0
					"runner" when progress > 0.6:
						run = -0.5 if run > 0 else 0.5; run_t = randf_range(0.9, 1.3)
						if not circled: circled = true; emit_signal("message", "It's circling. Pull against each swing.")
					_:
						run = 0.0 if randf() < 0.25 else (-1.0 if randf() < 0.5 else 1.0); run_t = randf_range(0.8, 2.2) / (0.6 + fp)
						if style == "thrasher": run_t *= 0.5
			var sway := 0.5 if style == "bulldog" else 1.0
			ang += (run * (0.45 + fp * 0.9) * sway + pull * (1.35 + STEER_PER_ROD * Game.rod_level())) * dt * 0.85
			ang -= ang * dt * 0.25; ang = clampf(ang, -1.05, 1.05)
			var side := absf(ang)
			if surged and move == "": gain *= 1.6
			if holding:
				tension += ((0.45 + 0.6 * fp) * (1.2 if style == "deadweight" else 1.0) + extra) * rt * dt
				progress += (0.26 * rr * (1.2 - fp * 0.55) * gain if tension >= BAND[0] and tension <= BAND[1] else 0.05 * gain) * (1 - minf(0.7, side * 0.75)) * dt
			else:
				tension -= 0.75 * dt; progress -= (0.025 + 0.05 * fp) * dt
			if side > 0.55: tension += (side - 0.55) * 1.1 * rt * dt
			if side >= 1: tension += 0.3; ang *= 0.4; emit_signal("message", "It ran the line sideways! Pull the other way.")
			if style != "deadweight" and move != "up" and move != "air": thrash_t -= dt
			if thrash_t <= 0:
				var hit := 0.5 if style == "thrasher" else 1.0
				tension += fp * 0.32 * rt * hit; splash = 0.45; splash_big = true; Sound.play(fish_splash(fw), -2.0 - (3.0 if style == "thrasher" else 0.0), 0.08)
				_burst(bob, 0.7)
				thrash_t = randf_range(1.1, 3.0) / (0.55 + fp) * (0.4 if style == "thrasher" else 2.0 if style == "bulldog" else 1.0)
			tension = maxf(0.0, tension)
			var k := clampf(progress, 0, 1) * 0.85
			bob = bob0 + (shore - bob0) * k + perp * ang * 1.6
			if manhole < 0 and not is_water(bob):
				# in 3D the bank is a hard edge: keep the fish in the water, just short of it
				bob = _nearest_water(bob)
			if target != null:
				target.pos = bob; target.dir = (bob - ppos()).angle() + ang * 0.8 + sin(target.wob) * 0.4
			if tension >= 1:
				if strain <= 0: emit_signal("message", "The drag's slipping! Ease off before the line goes.")
				tension = 1.0; strain += dt; progress -= 0.05 * dt
			else: strain = maxf(0.0, strain - dt * 0.5)
			if hook_q == "barely":
				rip = rip + dt if tension > 0.88 else maxf(0.0, rip - dt * 0.5)
			if hook_q == "barely" and rip >= 0.9:
				state = "idle"; holding = false; drop_target(20); Sound.play(fish_splash(fw))
				emit_signal("message", "The hook pulled free. It was barely hooked: strike faster next time.")
			elif strain >= drag_grace():
				state = "idle"; holding = false; drop_target(20); Sound.play("snap")
				emit_signal("message", "Snap! The line broke." + (" That felt like something legendary." if fish.get("legend", false) else ""))
			elif progress <= 0:
				state = "idle"; holding = false; drop_target(20); emit_signal("message", "It got away."); Sound.play(fish_splash(fw))
			elif progress >= SURGE_AT and not surged and style != "deadweight" and move == "": _surge(fp)
			elif progress >= 1:
				state = "lift"; lift_t = LIFT_WIN + 0.1 * Game.rod_level(); t = 0.0; move = ""
				splash = 0.5; splash_big = true; Sound.play(fish_splash(fw), -3.0, 0.1); _burst(bob, 0.8)
		"lift":
			t += dt; lift_t -= dt
			tension = move_toward(tension, 0.45, dt)
			ang = move_toward(ang, 0.0, dt)
			if lift_t <= 0:
				if hook_q == "barely" or randf() < 0.15:
					state = "idle"; holding = false; drop_target(20); Sound.play(fish_splash(fw))
					emit_signal("message", "It flopped off the hook at your feet! Lift it the moment it's in.")
				else:
					state = "reel"; progress = 0.82; tension = minf(1.0, tension + 0.15); run_t = 0.0; Sound.play(fish_splash(fw), -2.0, 0.1)
					emit_signal("message", "It slipped back in! Reel it close and lift it.")
	Sound.set_reeling(state == "reel" and holding)
	if state == "idle": bob = null; slide = Vector2.ZERO; manhole = -1
	_draw_3d(dt)

func _nearest_water(p: Vector2) -> Vector2:
	var best := p
	var bd := 99.0
	for r in [0.25, 0.5, 0.75, 1.0, 1.5]:
		for k in 16:
			var c: Vector2 = p + Vector2.from_angle(k * TAU / 16) * r
			if is_water(c) and c.distance_to(p) < bd: bd = c.distance_to(p); best = c
		if bd < 99: break
	return best

# ---------- how each fish fights (the 2D game's fight styles) ----------
const STYLES := {
	"jumper": ["bass", "peacock", "smallmouth", "whitebass", "snook", "tarpon", "ladyfish", "rainbow", "brown", "brook", "seatrout", "mahi", "sailfish", "arowana", "skipjack", "mullet"],
	"runner": ["tuna", "bluefin", "albacore", "bonito", "jack", "kingfish", "mackerel", "bluefish", "barracuda", "shark", "bonnet", "striper", "pollock"],
	"bulldog": ["catfish", "flathead", "walking", "carp", "mirror", "drum", "grouper", "sturgeon", "paddle", "cod", "haddock", "sheepshead", "tautog", "redfish", "seabass", "pacu", "monkfish", "dogfish", "flounder", "searobin"],
	"thrasher": ["eel", "conger", "gar", "bowfin", "snakehead", "muskie"],
}
const STYLE_NAMES := { "Stingray": "bulldog", "Baby Gator": "bulldog", "Burmese Python": "thrasher", "Sewer Rat": "thrasher" }
## The 2D game's fish kinds for the named fish whose model is a one-off (so they fight like their kind).
const KIND_OF := { "glowing_bass": "bass", "isotope": "bass", "snook_xl": "snook", "gray_ghost": "snook", "old_glory": "tarpon", "key_to_the_city": "tarpon",
	"golden_arowana": "arowana", "two_headed_catfish": "catfish", "reactor_goliath": "grouper", "volcano_pacu": "pacu", "mr_chairman": "koi",
	"escaped_koi": "koi", "mayors_pet": "goldfish", "giant_tilapia": "tilapia", "three_eyed_tilapia": "tilapia", "another_dimension": "tilapia" }
const JUMP_THROW := 0.8
const JUMP_THROW_BARELY := 0.65
const HOOK_TEXT := { "jumper": "Fish on! It's a jumper: ease off when it leaps.", "runner": "Fish on! It's running: let the drag work.",
	"bulldog": "Fish on! Heavy… it's heading for the bottom.", "thrasher": "Fish on! It's twisting like crazy.", "deadweight": "It's not fighting back. Just heavy…" }

static func fight_style(f: Dictionary) -> String:
	if f.get("junk", false): return "deadweight"
	var n := String(f.get("n", ""))
	if STYLE_NAMES.has(n): return STYLE_NAMES[n]
	var kind := String(Game.fish_models.get(n, "fish/other")).trim_prefix("fish/")
	kind = KIND_OF.get(kind, kind)
	for st in STYLES:
		if kind in STYLES[st]: return st
	return ""

func _start_fight() -> void:
	style = fight_style(fish) if fish != null else ""
	move = ""; move_t = 0.0; circled = false
	next_t = randf_range(1.6, 3.0) + (1.2 if hook_q == "solid" else 0.0)
	runs_left = 0
	if style == "runner":
		move = "run"; move_t = (1.0 + 1.4 * fish.pull) * (0.6 if hook_q == "solid" else 1.0); runs_left = 1 if randf() < 0.6 else 0
		Sound.play(fish_splash(fw), -4.0, 0.05)
	var txt: String = HOOK_TEXT.get(style, "Fish on!")
	if hook_q == "solid": txt = "Solid hookset! " + txt.trim_prefix("Fish on!").strip_edges()
	elif hook_q == "barely": txt = "Barely hooked! Go easy or it'll pull free. " + txt.trim_prefix("Fish on!").strip_edges()
	emit_signal("message", txt.strip_edges())

func _surge(fp: float) -> void:
	surged = true
	move = "surge"; move_t = (0.5 + 0.6 * fp) * (0.7 if hook_q == "solid" else 1.0); move_len = move_t
	run = -1.0 if randf() < 0.5 else 1.0; run_t = move_t
	splash = 0.7; splash_big = true; Sound.play(fish_splash(fw), 0.0, 0.08); _burst(bob, 1.0)
	emit_signal("message", "One last surge at your feet! Ease off and let it run.")

func _fight_moves(dt: float, fp: float) -> void:
	if move != "":
		move_t -= dt
		if move_t > 0: return
		match move:
			"up":
				move = "air"; move_t = randf_range(0.7, 1.0); move_len = move_t; splash = 0.6; splash_big = true; Sound.play("bite", -2.0, 0.1)
				_burst(bob, 1.0)
				return
			"air":
				splash = 0.7; splash_big = true; Sound.play(fish_splash(fw), 0.0, 0.08)
				ripple(bob, 1.0); _burst(bob, 1.2)
			"run": emit_signal("message", "It's tiring. Gain some line now!")
			"surge": emit_signal("message", "It's spent. Bring it in and lift it out!")
		move = ""
		next_t = randf_range(3.5, 6.5) / (0.5 + fp) if style == "jumper" else randf_range(4.5, 8.0)
		return
	next_t -= dt
	match style:
		"jumper":
			if next_t <= 0 and progress < 0.97:
				move = "up"; move_t = 0.6
				emit_signal("message", "It's coming up!")
		"bulldog":
			if next_t <= 0:
				move = "dive"; move_t = randf_range(1.2, 2.0) * (0.6 + fp * 0.6)
				emit_signal("message", "It's diving! Hold steady, don't horse it.")
		"runner":
			if runs_left > 0 and progress > 0.72:
				runs_left = 0; move = "run"; move_t = 0.8 + 1.2 * fp
				emit_signal("message", "One more run!"); Sound.play(fish_splash(fw), -4.0, 0.05)

## What the fish is doing, for the meter's title: [text, urgent]
func fight_note() -> Array:
	match move:
		"up": return ["It's coming up! Ease off!", true]
		"air": return ["IT'S JUMPING! Ease off!", true]
		"run": return ["It's running! Let the drag work.", true]
		"dive": return ["It's diving! Hold steady.", false]
		"surge": return ["LAST SURGE! Ease off!", true]
	if state == "lift": return ["LIFT IT OUT! Press F", true]
	if hook_q == "barely": return ["Barely hooked! Go easy.", false]
	return []

const DRAG_GRACE := 0.5
const STEER_PER_ROD := 0.25
func drag_grace() -> float: return DRAG_GRACE + 0.15 * Game.rod_level()

func _land() -> void:
	var f: Dictionary = fish
	var w := fw if fw > 0 else fish_weight(f)
	state = "idle"; holding = false
	Sound.play("legend" if f.get("legend", false) else "catch", 0.0, 0.0)
	Sound.play("clunk" if f.get("junk", false) else "flop", -3.0, 0.1)
	if target != null: target.gone = true; target = null
	var value: int = int(f.flat) if f.has("flat") else maxi(1, int(round(w * f.pp)))
	var rec: Dictionary = Game.S.journal.get(f.n, {})
	var is_record: bool = rec.is_empty() or w > rec.w
	Game.S.journal[f.n] = { "w": maxf(w, rec.get("w", 0.0)), "spot": spot, "n": rec.get("n", 0) + 1, "legend": f.get("legend", false) }
	Game.S.caught += 1; Game.S.worth += value
	emit_signal("landed", { "n": f.n, "w": w, "value": value, "spot": spot, "legend": f.get("legend", false), "junk": f.get("junk", false),
		"release": f.get("release", false), "note": f.get("note", ""), "mutant": f.get("mutant", false), "record": is_record, "pull": f.pull, "fish": f })

# =====================================================================
# 3D drawing
# =====================================================================
static func w3(p: Vector2, h: float) -> Vector3: return Vector3(p.x * TS, h, p.y * TS)

func _build_fx() -> void:
	var lm := MeshInstance3D.new(); line_mesh = ImmediateMesh.new(); lm.mesh = line_mesh
	var mat := StandardMaterial3D.new(); mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mat.vertex_color_use_as_albedo = true; mat.vertex_color_is_srgb = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	lm.material_override = mat; lm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lm)
	var fm := MeshInstance3D.new(); fx_mesh = ImmediateMesh.new(); fm.mesh = fx_mesh
	fm.material_override = mat; fm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fm)
	# the bobber: red on top, white underneath
	bobber = Node3D.new(); add_child(bobber)
	var top := MeshInstance3D.new(); var tm := SphereMesh.new(); tm.radius = 0.09; tm.height = 0.18; top.mesh = tm
	var tmat := StandardMaterial3D.new(); tmat.albedo_color = Color("#e2583e"); top.material_override = tmat; top.position.y = 0.05
	bobber.add_child(top)
	var bot := MeshInstance3D.new(); var bm := SphereMesh.new(); bm.radius = 0.085; bm.height = 0.12; bot.mesh = bm
	var bmat := StandardMaterial3D.new(); bmat.albedo_color = Color("#f4f4f0"); bot.material_override = bmat; bot.position.y = -0.01
	bobber.add_child(bot)
	var stick := MeshInstance3D.new(); var sm := CylinderMesh.new(); sm.top_radius = 0.012; sm.bottom_radius = 0.012; sm.height = 0.14; stick.mesh = sm
	stick.material_override = tmat; stick.position.y = 0.17; bobber.add_child(stick)
	bobber.visible = false
	for l in Crafting.LURES:
		var n := _lure_model(l.id); n.visible = false; n.scale = Vector3.ONE * 1.6; add_child(n); lures[l.id] = n
	bang = Label3D.new(); bang.billboard = BaseMaterial3D.BILLBOARD_ENABLED; bang.font_size = 96; bang.outline_size = 18
	bang.modulate = Color("#e2583e"); bang.outline_modulate = Color.WHITE; bang.no_depth_test = true; bang.pixel_size = 0.006
	bang.visible = false; add_child(bang)
	particles = CPUParticles3D.new()
	particles.emitting = false; particles.one_shot = true; particles.amount = 40; particles.lifetime = 0.8; particles.explosiveness = 0.95
	particles.direction = Vector3.UP; particles.spread = 50.0; particles.initial_velocity_min = 1.5; particles.initial_velocity_max = 3.5
	particles.gravity = Vector3(0, -9.8, 0); particles.scale_amount_min = 0.5; particles.scale_amount_max = 1.2
	var pm := SphereMesh.new(); pm.radius = 0.04; pm.height = 0.08; pm.radial_segments = 6; pm.rings = 3
	var pmat := StandardMaterial3D.new(); pmat.albedo_color = Color(0.92, 0.97, 1.0, 0.85); pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; pm.material = pmat
	particles.mesh = pm
	add_child(particles)
	# fish shadows: a dark fish shape just under the surface
	shadow_mesh = _fish_shape()
	shadow_mat = StandardMaterial3D.new(); shadow_mat.albedo_color = Color(0.04, 0.08, 0.1); shadow_mat.roughness = 1.0
	shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	legend_mat = shadow_mat.duplicate(); legend_mat.albedo_color = Color(0.02, 0.04, 0.05)

## A plain fish silhouette one metre long, facing +X.
func _fish_shape() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 12
	var prof := func(u: float) -> float: return sin(clampf(u, 0, 1) * PI) * (0.17 if u < 0.6 else 0.17 * (1.0 - (u - 0.6) / 0.4 * 0.75))
	for i in n:
		var u0 := float(i) / n
		var u1 := float(i + 1) / n
		var x0 := 0.5 - u0 * 0.8
		var x1 := 0.5 - u1 * 0.8
		var r0: float = prof.call(u0)
		var r1: float = prof.call(u1)
		for k in 8:
			var a0 := k * TAU / 8
			var a1 := (k + 1) * TAU / 8
			var p := [Vector3(x0, sin(a0) * r0 * 0.6, cos(a0) * r0), Vector3(x1, sin(a0) * r1 * 0.6, cos(a0) * r1), Vector3(x1, sin(a1) * r1 * 0.6, cos(a1) * r1), Vector3(x0, sin(a1) * r0 * 0.6, cos(a1) * r0)]
			for j in [0, 1, 2, 0, 2, 3]: st.add_vertex(p[j])
	# the tail
	for tri in [[Vector3(-0.28, 0, 0), Vector3(-0.5, 0, 0.17), Vector3(-0.5, 0, -0.17)], [Vector3(-0.28, 0, 0), Vector3(-0.5, 0, -0.17), Vector3(-0.5, 0, 0.17)]]:
		for v in tri: st.add_vertex(v)
	st.generate_normals()
	return st.commit()

func _make_shadow_node(s: Dictionary) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = shadow_mesh
	var m: StandardMaterial3D = (legend_mat if s.fish.get("legend", false) else shadow_mat).duplicate()
	if s.fish.get("glow", false):
		# the mutants that glow show up as a green shape in the water, even in the dark
		m.albedo_color = Color(0.75, 1.0, 0.35); m.emission_enabled = true; m.emission = Color(0.8, 1.0, 0.35)
		m.emission_energy_multiplier = 4.0 if s.fish.get("boss", false) else 2.6
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	s.node = mi

func ripple(p: Vector2, size: float) -> void:
	ripples.append({ "p": p, "life": 0.0, "max": 1.2 + size * 0.6, "size": size })

func _burst(p: Vector2, size: float) -> void:
	particles.global_position = w3(p, surf(p) + 0.02)
	particles.amount = int(14 + size * 30)
	particles.initial_velocity_max = 2.0 + size * 2.5
	particles.restart(); particles.emitting = true

## A home-made lure, small, pointing along -Z (up the line toward you).
func _lure_model(id: String) -> Node3D:
	var n := Node3D.new()
	var mi := func(mesh: Mesh, col: Color, pos: Vector3, scl := Vector3.ONE, metal := 0.0, glow := 0.0) -> MeshInstance3D:
		var m := MeshInstance3D.new(); m.mesh = mesh; m.position = pos; m.scale = scl
		var mt := StandardMaterial3D.new(); mt.albedo_color = col; mt.metallic = metal; mt.roughness = 0.25 if metal > 0 else 0.6
		if glow > 0: mt.emission_enabled = true; mt.emission = col; mt.emission_energy_multiplier = glow
		m.material_override = mt; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(m); return m
	var sph := func(r: float) -> SphereMesh: var q := SphereMesh.new(); q.radius = r; q.height = r * 2; return q
	match id:
		"spoon":   # a spoon bowl, flashing silver, with a twist of copper wire at the front
			mi.call(sph.call(0.08), Color("#d9dde0"), Vector3.ZERO, Vector3(1.0, 0.25, 1.7), 1.0)
			mi.call(sph.call(0.018), Color("#c8743a"), Vector3(0, 0.01, -0.15), Vector3.ONE, 0.8)
		"popper":  # two bottle caps face to face, and a bead
			var cap := CylinderMesh.new(); cap.top_radius = 0.065; cap.bottom_radius = 0.07; cap.height = 0.035
			mi.call(cap, Color("#d8372c"), Vector3(0, 0, -0.03), Vector3.ONE, 0.6).rotation.x = PI / 2
			mi.call(cap, Color("#2b6fb3"), Vector3(0, 0, 0.01), Vector3.ONE, 0.6).rotation.x = PI / 2
			mi.call(sph.call(0.03), Color("#f2b134"), Vector3(0, 0, 0.06))
		"jig":     # a bead head and a gull feather trailing behind
			mi.call(sph.call(0.04), Color("#f08a2c"), Vector3(0, 0, -0.06), Vector3.ONE, 0.3)
			mi.call(sph.call(0.05), Color("#eef0ee"), Vector3(0, 0.0, 0.07), Vector3(0.6, 0.25, 2.2))
			mi.call(sph.call(0.03), Color("#9aa3a8"), Vector3(0, 0.005, 0.17), Vector3(0.5, 0.2, 1.6))
		"glowlure":   # glow-stick goo in a bead body
			var cp := CapsuleMesh.new(); cp.radius = 0.035; cp.height = 0.17
			mi.call(cp, Color("#8cff6a"), Vector3.ZERO, Vector3.ONE, 0.0, 2.5).rotation.x = PI / 2
			mi.call(sph.call(0.025), Color("#f4f4f0"), Vector3(0, 0, -0.1))
	return n

## Where the bobber sits in 3D, with its dips and the waves.
func _bob3(now: float) -> Vector3:
	var b: Vector2 = bob + slide
	var dip := 0.0
	if state == "wait": dip = sin(now * 3) * 0.02
	elif state == "nibble": dip = -maxf(0, sin(now * 24)) * 0.06
	elif state == "tap": dip = -sin(clampf(t / maxf(nib, 0.01), 0.0, 1.0) * PI) * 0.08
	elif state == "bite" or state == "fake": dip = -0.16 + sin(now * 30) * 0.03
	return w3(b, surf(b) + dip + sin(now * 1.7 + b.x) * 0.015)

func _draw_3d(dt: float) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	var dk := Game.darkness()
	# shadows
	for s in shadows:
		var n: MeshInstance3D = s.node
		var hidden: bool = s.hooked and state in ["reel", "lift"]
		n.visible = not hidden and s.fade > 0.02
		if not n.visible: continue
		var l: float = s.len * TS
		n.position = w3(s.pos, surf(s.pos) - 0.06 if s.reg == 7 else WL - 0.1 - minf(0.15, l * 0.08))
		n.rotation = Vector3(0, -s.dir + sin(s.wob) * 0.12, 0)
		n.scale = Vector3(l, l, l)
		var al: float = 0.9 * s.fade * (0.65 if dk > 0.3 else 1.0)
		if s.fish.get("legend", false): al = minf(0.95, al * 1.1)
		(n.material_override as StandardMaterial3D).albedo_color.a = al
	_shade_tags(dk)
	# the wake of a fish coming for the bait
	wake_t -= dt
	if wake_t <= 0 and target != null and state == "wait" and bob != null:
		wake_t = 0.22
		ripple(target.pos - Vector2.from_angle(target.dir) * target.len * 0.4, 0.25)
	# ripples and the line
	fx_mesh.clear_surfaces()
	line_mesh.clear_surfaces()
	var rs := ripples.filter(func(r): return r.life < r.max)
	ripples = rs
	var have := false
	for r in ripples:
		r.life += dt
		var u: float = r.life / r.max
		if not have: fx_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES); have = true
		_ring(fx_mesh, w3(r.p, surf(r.p) + 0.03), (0.15 + u * 1.3) * (0.6 + r.size), 0.035, Color(1, 1, 1, 0.55 * (1.0 - u)))
	# a faint shimmer round a legend's shadow
	for s in shadows:
		if s.fish.get("legend", false) and s.fade > 0.5 and not s.hooked and s.pos.distance_to(ppos()) < 30:
			if not have: fx_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES); have = true
			_ring(fx_mesh, w3(s.pos, surf(s.pos) + 0.03), s.len * TS * 0.7, 0.04, Color(1, 1, 1, 0.12 + 0.08 * sin(now * 2.2)))
	if state == "power":
		if not have: fx_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES); have = true
		_draw_aim(now)
	if have: fx_mesh.surface_end()
	bobber.visible = state != "idle" and state != "power" and bob != null and not (state in ["reel", "lift"])
	hole.visible = manhole >= 0 and state != "idle"
	if hole.visible: hole.position = w3(manholes[manhole], 0.0)
	bang.visible = false
	if state == "idle" or state == "power" or bob == null:
		_set_hooked(null); return
	var b3 := _bob3(now)
	bobber.position = b3
	bobber.rotation = Vector3(sin(now * 1.3) * 0.15, 0, cos(now * 1.1) * 0.15 + twitch_tilt * 0.4)
	# a home-made lure shows instead of the bobber: the jig hops, the spoon rocks and sinks as it flutters down
	var lid := String(Game.S.bait) if Crafting.is_lure(Game.S.bait) else ""
	var on_water := bobber.visible
	bobber.visible = on_water and lid == ""
	for k in lures: lures[k].visible = on_water and k == lid
	if lid != "":
		var ln: Node3D = lures[lid]
		var lp := b3 + Vector3(0, -0.02, 0)
		var rock := sin(now * 1.3) * 0.12
		if state == "wait" and lid == "jig" and since_tw < 0.3: lp.y += sin(since_tw / 0.3 * PI) * 0.12
		if state == "wait" and lid == "spoon" and flutter > 0 and since_tw >= 0.35 and not holding:
			var fk := 1.0 - flutter / FLUTTER
			lp.y -= 0.05 + fk * 0.25; rock = sin(now * 13) * 0.5
		ln.position = lp
		var to: Vector2 = ppos() - (bob + slide)
		ln.rotation = Vector3(0, atan2(-to.x, -to.y), rock + twitch_tilt * 0.4)
	if state == "wait" or state == "nibble" or state == "tap":
		if fmod(now, 1.6) < dt: ripple(bob + slide, 0.15)
	var fighting := state == "reel" or state == "lift"
	var end := b3 + (Vector3(0, 0.22, 0) if lid == "" else Vector3(0, 0.0, 0))
	if fighting:
		_set_hooked(fish)
		var flen := FishModels.show_len(fish, fw)
		var dir2: float = (bob - ppos()).angle() + ang * 0.8
		var tw := sin(now * (14.0 if style != "thrasher" else 24.0)) * 0.35 * clampf(tension, 0.2, 1.0)
		var pos := w3(bob, surf(bob) - 0.04)   # its back just breaking the surface
		var tilt := 0.0
		if move == "air":
			# the fish clears the water in an arc, curling as it shakes its head, then falls back in
			var u := clampf(1.0 - move_t / move_len, 0.0, 1.0)
			pos += Vector3(0, sin(u * PI) * (1.0 + flen * 0.8), 0)
			tilt = (u - 0.5) * -1.8
			tw = sin(now * 26) * 0.5
		elif state == "lift":
			pos += Vector3(0, 0.15 + sin(now * 14) * 0.05, 0)
		# head toward you, the line in its mouth
		hooked_model.position = pos
		hooked_model.rotation = Vector3(0, -(dir2 + PI) + tw, tilt)
		end = pos + Vector3(cos(dir2 + PI), 0, sin(dir2 + PI)) * flen * 0.45
		if move != "air" and fmod(now, 0.3) < dt: ripple(bob, 0.4 + clampf(tension, 0, 1) * 0.5)
		if state == "lift":
			bang.text = "LIFT!"; bang.visible = true; bang.position = pos + Vector3(0, 1.2 + sin(now * 7) * 0.05, 0)
	else:
		_set_hooked(null)
		if state == "bite" or state == "fake":
			bang.text = "!"; bang.visible = true; bang.position = b3 + Vector3(0, 0.8, 0)
	# the line: from the rod tip, sagging when slack, pulled straight under load
	var r := player.rod_tip()
	var sag := 0.0 if fighting else 0.5
	var ctrl := (r + end) / 2 + Vector3(0, -sag, 0)
	if fighting: ctrl += w3(-perp * ang * 0.4, 0)
	var lc := Color(1, 0.6, 0.5, 0.95) if state == "reel" and tension > BAND[1] else Color(1, 1, 1, 0.85)
	line_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var cam := get_viewport().get_camera_3d()
	var pts := []
	for i in 17:
		var u := i / 16.0
		pts.append(r.lerp(ctrl, u).lerp(ctrl.lerp(end, u), u))
	_ribbon(line_mesh, pts, 0.012, lc, cam)
	line_mesh.surface_end()

## Polarized sunglasses (from the marina): in daylight the shadows near you have their names over them.
func _shade_tags(dk: float) -> void:
	var on: bool = Game.S.gear.has("shades") and dk < 0.2
	var pp := ppos()
	var keep := {}
	if on:
		for s in shadows:
			if not visible_shadow(s) or s.pos.distance_to(pp) > 9.0: continue
			var l: Label3D = shade_labels.get(s.node)
			if l == null:
				l = Label3D.new(); l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.font_size = 48; l.pixel_size = 0.012; l.fixed_size = false
				l.outline_size = 12; l.modulate = Color("#ffe3a3") if s.fish.get("legend", false) else Color.WHITE
				l.text = String(s.fish.n) + ("  ★" if s.fish.get("legend", false) else "")
				add_child(l); shade_labels[s.node] = l
			l.position = w3(s.pos, surf(s.pos) + 0.55)
			keep[s.node] = true
	for k in shade_labels.keys():
		if not keep.has(k):
			shade_labels[k].queue_free(); shade_labels.erase(k)

func _set_hooked(f) -> void:
	var n: String = "" if f == null else String(f.n)
	if n == hooked_name: return
	if hooked_model: hooked_model.queue_free(); hooked_model = null
	hooked_name = n
	if n != "":
		hooked_model = FishModels.make(n, FishModels.show_len(f, fw))
		add_child(hooked_model)

## The aim: how far the rod casts (an arc at its reach), the cast marker you steer, the arc the
## cast will fly, and where it lands at this power. Green when the power matches the marker.
func _draw_aim(now: float) -> void:
	var pp := ppos()
	var d := MINR + power * (reach() - MINR)
	var l := pp + Vector2.from_angle(aim) * d
	var y := surf(l) + 0.04
	# the reach arc
	var arc := []
	for i in 21:
		var a := aim - 0.6 + 1.2 * i / 20.0
		arc.append(w3(pp + Vector2.from_angle(a) * reach(), y))
	_ribbon_flat(fx_mesh, arc, 0.05, Color(1, 1, 1, 0.5))
	var ok := absf(power - green) < SWEET
	if tgt != null:
		var tp: Vector2 = tgt.pos
		var gc := Color(0.56, 0.82, 0.62, 0.95) if over != null else Color(1, 1, 1, 0.85) if is_water(tp) else Color(1, 0.55, 0.45, 0.9)
		_ring(fx_mesh, w3(tp, y), 0.55 * TS * 0.6, 0.07, gc)
		for dv in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			_ribbon_flat(fx_mesh, [w3(tp + dv * 0.3, y), w3(tp + dv * 0.7, y)], 0.07, gc)
	_ring(fx_mesh, w3(l, y), (0.28 if ok else 0.38) * TS * 0.6, 0.09, Color("#8fd19e") if ok else Color(1, 1, 1, 0.95))
	# the flight: a dashed arc from the rod up and out to the landing spot
	var r := player.rod_tip()
	var e := w3(l, surf(l))
	var mid := (r + e) / 2 + Vector3(0, 2.2, 0)
	var cam := get_viewport().get_camera_3d()
	for i in 12:
		if i % 2: continue
		var u0 := i / 12.0
		var u1 := (i + 1) / 12.0
		_ribbon(fx_mesh, [_q(r, mid, e, u0), _q(r, mid, e, u1)], 0.03, Color(1, 1, 1, 0.6), cam)

static func _q(a: Vector3, b: Vector3, c: Vector3, u: float) -> Vector3: return a.lerp(b, u).lerp(b.lerp(c, u), u)

## A flat ring lying on the water.
func _ring(im: ImmediateMesh, c: Vector3, r: float, w: float, col: Color) -> void:
	var n := 32
	for i in n:
		var a0 := i * TAU / n
		var a1 := (i + 1) * TAU / n
		var i0 := c + Vector3(cos(a0), 0, sin(a0)) * (r - w)
		var o0 := c + Vector3(cos(a0), 0, sin(a0)) * (r + w)
		var i1 := c + Vector3(cos(a1), 0, sin(a1)) * (r - w)
		var o1 := c + Vector3(cos(a1), 0, sin(a1)) * (r + w)
		for v in [i0, o0, o1, i0, o1, i1]:
			im.surface_set_color(col); im.surface_add_vertex(v)

## A flat strip along points lying on the water.
func _ribbon_flat(im: ImmediateMesh, pts: Array, w: float, col: Color) -> void:
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var s := (b - a).cross(Vector3.UP).normalized() * w
		for v in [a - s, a + s, b + s, a - s, b + s, b - s]:
			im.surface_set_color(col); im.surface_add_vertex(v)

## A thin strip along points that always faces the camera: how the fishing line is drawn.
func _ribbon(im: ImmediateMesh, pts: Array, w: float, col: Color, cam: Camera3D) -> void:
	var cp := cam.global_position if cam else Vector3(0, 100, 0)
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var s := (b - a).cross(cp - a).normalized() * w
		for v in [a - s, a + s, b + s, a - s, b + s, b - s]:
			im.surface_set_color(col); im.surface_add_vertex(v)
