class_name Boats
extends Node3D
## The kayak and the skiff from the 2D game: their 3D models, where you can take them, the boats you've
## left tied up or pulled onto a bank, the marina's own boats in their slips and the channel markers.
## Positions are 2D tile units, like the rest of the game logic.

const T := Town.T
const WL := Town3D.WL
## Where the skiff waits when you buy it: the first slip at the marina docks.
const SKIFF_SLIP := Vector2(89.0, 161.6)
## The marina's own boats in their slips: [x, y, colour, kind].
const MOORED := [[94.0, 161.6, "#f4f1ea", "center"], [99.0, 161.5, "#dfe9f0", "cabin"], [104.0, 161.7, "#f4f1ea", "center"], [109.0, 161.5, "#f2e6c9", "cabin"]]
## Where the marina's counter is: you walk up to the door.
const MARINA_DOOR := Vector2(88.5, 145.3)

var parked_k: Node3D
var parked_s: Node3D

# ---------- where boats go (from the 2D game's player.gd) ----------
## Can this boat be on tile (x, y)? Any water, and under the street-level bridges, but the kayak can't
## take the open ocean past the channel markers and the skiff can't fit up the warm outflow channel.
static func boatable(x: int, y: int, kind: String) -> bool:
	if not Town.inb(x, y): return false
	if Town.in_bridge(x, y): return true
	var t: int = Town.tile[Town.idx(x, y)]
	if not Town.is_water_t(t): return false
	if t == T.DEEP and kind != "skiff": return false
	if t == T.WARM and kind == "skiff": return false
	return true

## Is this point under a bridge deck? You duck in the boat to get under it.
static func under_bridge(p: Vector2) -> bool:
	var x := floori(p.x)
	var y := floori(p.y)
	return Town.inb(x, y) and Town3D.is_deck(x, y) and Town.in_bridge(x, y)

static func parked() -> Dictionary:
	if not (Game.S.get("parked") is Dictionary): Game.S.parked = {}
	return Game.S.parked

static func has_boat() -> bool: return Game.S.gear.has("kayak") or Game.S.gear.has("skiff")

# ---------- the world: parked boats, the marina's boats and the markers ----------
func build() -> void:
	parked_k = Boats.kayak(); add_child(parked_k)
	parked_s = Boats.skiff(); add_child(parked_s)
	for m in MOORED:
		var b := _moored(m[2], m[3]); add_child(b)
		b.position = Town3D.w3(m[0], m[1], WL); b.rotation.y = 0.0   # bows to the dock, pointing north
		# you bump into them in your own boat
		var sb := StaticBody3D.new(); sb.collision_layer = 8 | 16; sb.collision_mask = 0; add_child(sb)
		var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(2.4, 3.0, 6.4)
		cs.shape = bx; sb.add_child(cs); sb.position = Town3D.w3(m[0], m[1], 0.5)
	_markers()
	update()

## Shows the boats you've left where you left them. One you haven't left anywhere goes with you.
func update() -> void:
	var pk := parked()
	for k in ["kayak", "skiff"]:
		var n := parked_k if k == "kayak" else parked_s
		var show: bool = Game.S.gear.has(k) and pk.has(k) and not (Game.S.boat and Game.S.boat_kind == k)
		n.visible = show
		if not show: continue
		var v: Array = pk[k]
		var p := Vector2(float(v[0]), float(v[1]))
		var on_land := not Town.is_water_t(Town.t_at(floori(p.x), floori(p.y))) and not Town3D.is_deck(floori(p.x), floori(p.y))
		n.position = Town3D.w3(p.x, p.y, 0.12 if on_land else WL)
		var d := Vector2.from_angle(float(v[2]))
		n.rotation = Vector3(0.08 if on_land else 0.0, atan2(-d.x, -d.y), 0.06 if on_land else 0.0)

func _process(_dt: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	if parked_s.visible: parked_s.position.y = WL + sin(t * 1.3) * 0.03
	for i in get_child_count():
		var c := get_child(i)
		if c.has_meta("moored"): c.position.y = WL + sin(t * 1.1 + i) * 0.035

## The red and green channel markers where the bay turns into open ocean.
func _markers() -> void:
	var y := 0
	for yy in range(150, Town.MH):
		if Town.t_at(40, yy) == T.DEEP: y = yy; break
	if y == 0: return
	var i := 0
	for x in range(6, Town.MW - 2, 13):
		if Town.t_at(x, y) != T.DEEP and Town.t_at(x, y) != T.WATER: continue
		var m := Node3D.new(); add_child(m)
		m.position = Town3D.w3(x + 0.5, y + 0.1, WL)
		var red := i % 2 == 0
		var post := CylinderMesh.new(); post.top_radius = 0.07; post.bottom_radius = 0.09; post.height = 3.2
		_part(m, post, "#6b6b66", Vector3(0, 1.0, 0))
		var sign: PrimitiveMesh
		if red:
			var bm := BoxMesh.new(); bm.size = Vector3(0.7, 0.7, 0.08); sign = bm
		else:
			var cm := CylinderMesh.new(); cm.top_radius = 0.0; cm.bottom_radius = 0.42; cm.height = 0.7; sign = cm
		var s := _part(m, sign, "#d33a2c" if red else "#2f9a52", Vector3(0, 2.7, 0))
		if red: s.rotation.z = PI / 4
		var lamp := SphereMesh.new(); lamp.radius = 0.09; lamp.height = 0.18
		var lm := _part(m, lamp, "#ff6655" if red else "#66ff88", Vector3(0, 3.15, 0))
		(lm.material_override as StandardMaterial3D).emission_enabled = true
		(lm.material_override as StandardMaterial3D).emission = Color("#ff4433") if red else Color("#44ff77")
		var base := CylinderMesh.new(); base.top_radius = 0.35; base.bottom_radius = 0.45; base.height = 0.5
		_part(m, base, "#3e4447", Vector3(0, 0.05, 0))
		i += 1

func _moored(col: String, kind: String) -> Node3D:
	var b := Node3D.new(); b.set_meta("moored", true)
	_hull(b, 2.4, 6.4, 0.9, col, "#2b4f6e")
	if kind == "cabin":
		var cab := BoxMesh.new(); cab.size = Vector3(1.8, 1.1, 2.2)
		_part(b, cab, "#f7f5ef", Vector3(0, 1.0, 0.3))
		var win := BoxMesh.new(); win.size = Vector3(1.84, 0.35, 1.6)
		_part(b, win, "#2c3e4c", Vector3(0, 1.2, 0.3))
	else:
		var con := BoxMesh.new(); con.size = Vector3(0.9, 0.9, 0.7)
		_part(b, con, "#f7f5ef", Vector3(0, 0.85, 0.2))
		var ws := BoxMesh.new(); ws.size = Vector3(0.95, 0.4, 0.05)
		var w := _part(b, ws, "#9fc6d8", Vector3(0, 1.45, -0.1)); w.rotation.x = -0.4
		var top := BoxMesh.new(); top.size = Vector3(1.6, 0.06, 1.8)
		_part(b, top, "#2b4f6e", Vector3(0, 2.1, 0.4))
		for sx in [-0.7, 0.7]:
			for sz in [-0.4, 1.2]:
				var pole := CylinderMesh.new(); pole.top_radius = 0.025; pole.bottom_radius = 0.025; pole.height = 1.6
				_part(b, pole, "#d8dde0", Vector3(sx, 1.3, sz))
	var mot := BoxMesh.new(); mot.size = Vector3(0.5, 0.8, 0.5)
	_part(b, mot, "#2a2d31", Vector3(0, 0.75, 3.35))
	return b

# ---------- the models ----------
static func _mat(c: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = Color(c); m.roughness = 0.6
	return m

static func _part(parent: Node3D, mesh: Mesh, col: String, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.material_override = _mat(col); mi.position = pos
	parent.add_child(mi)
	return mi

## A boat hull, bow pointing -z: a box for the back and a wedge for the bow, a dark inside and a stripe.
static func _hull(b: Node3D, w: float, l: float, h: float, col: String, stripe: String) -> void:
	var back := l * 0.7
	var bow := l - back
	var body := BoxMesh.new(); body.size = Vector3(w, h, back)
	_part(b, body, col, Vector3(0, h * 0.25, l / 2 - back / 2))
	var pr := PrismMesh.new(); pr.size = Vector3(w, bow, h)
	var p := _part(b, pr, col, Vector3(0, h * 0.25, l / 2 - back - bow / 2)); p.rotation.x = -PI / 2
	var inside := BoxMesh.new(); inside.size = Vector3(w - 0.24, 0.05, back - 0.25)
	_part(b, inside, "#6f6a60", Vector3(0, h * 0.72, l / 2 - back / 2))
	var st := BoxMesh.new(); st.size = Vector3(w + 0.02, 0.12, back - 0.1)
	_part(b, st, stripe, Vector3(0, h * 0.55, l / 2 - back / 2))
	var rail := BoxMesh.new(); rail.size = Vector3(w + 0.04, 0.06, back)
	_part(b, rail, "#3a3d41", Vector3(0, h * 0.75, l / 2 - back / 2))

## Your kayak: a sit-on-top in safety yellow, 3.6 m long, with the cockpit near the middle.
static func kayak() -> Node3D:
	var b := Node3D.new()
	var hull := SphereMesh.new(); hull.radius = 0.5; hull.height = 1.0; hull.radial_segments = 24; hull.rings = 12
	var h := _part(b, hull, "#f2b22b", Vector3(0, 0.04, 0)); h.scale = Vector3(0.78, 0.34, 3.6)
	var deck := SphereMesh.new(); deck.radius = 0.5; deck.height = 1.0
	var d := _part(b, deck, "#d9541e", Vector3(0, 0.1, 0)); d.scale = Vector3(0.6, 0.14, 3.2)
	var pit := SphereMesh.new(); pit.radius = 0.5; pit.height = 1.0
	var c := _part(b, pit, "#2a2d31", Vector3(0, 0.15, 0.15)); c.scale = Vector3(0.5, 0.1, 1.2)
	var seat := BoxMesh.new(); seat.size = Vector3(0.42, 0.32, 0.08)
	var s := _part(b, seat, "#2a2d31", Vector3(0, 0.3, 0.55)); s.rotation.x = -0.3
	var hatch := CylinderMesh.new(); hatch.top_radius = 0.17; hatch.bottom_radius = 0.17; hatch.height = 0.05
	_part(b, hatch, "#2a2d31", Vector3(0, 0.17, -1.05))
	return b

## The COFFEE CAN: a 16-foot skiff with an outboard on the back and its name on the side.
static func skiff() -> Node3D:
	var b := Node3D.new()
	_hull(b, 1.75, 4.9, 0.75, "#e9e4d8", "#c8402a")
	var bench := BoxMesh.new(); bench.size = Vector3(1.5, 0.08, 0.4)
	_part(b, bench, "#a47b52", Vector3(0, 0.45, 0.2))
	var bench2 := BoxMesh.new(); bench2.size = Vector3(1.5, 0.08, 0.4)
	_part(b, bench2, "#a47b52", Vector3(0, 0.45, 1.55))
	var cowl := BoxMesh.new(); cowl.size = Vector3(0.42, 0.5, 0.55)
	_part(b, cowl, "#2a2d31", Vector3(0, 0.75, 2.6))
	var shaft := BoxMesh.new(); shaft.size = Vector3(0.12, 0.9, 0.16)
	_part(b, shaft, "#3a3d41", Vector3(0, 0.15, 2.72))
	var tiller := CylinderMesh.new(); tiller.top_radius = 0.03; tiller.bottom_radius = 0.03; tiller.height = 0.7
	var t := _part(b, tiller, "#3a3d41", Vector3(0.0, 0.72, 2.1)); t.rotation.x = PI / 2 - 0.15
	for sx in [-1, 1]:
		var name := Label3D.new(); name.text = "COFFEE CAN"; name.font_size = 40; name.pixel_size = 0.006
		name.modulate = Color("#1d3b4f"); name.outline_size = 0
		name.position = Vector3(0.885 * sx, 0.3, 0.6); name.rotation.y = PI / 2 * sx
		b.add_child(name)
	var can := CylinderMesh.new(); can.top_radius = 0.1; can.bottom_radius = 0.1; can.height = 0.22
	_part(b, can, "#b5462a", Vector3(0.55, 0.6, 1.95))
	return b

## The kayak paddle, held across the body, blades at both ends.
static func paddle() -> Node3D:
	var p := Node3D.new()
	var shaft := CylinderMesh.new(); shaft.top_radius = 0.018; shaft.bottom_radius = 0.018; shaft.height = 2.2
	var s := _part(p, shaft, "#2a2d31", Vector3.ZERO); s.rotation.z = PI / 2
	for sx in [-1, 1]:
		var bl := BoxMesh.new(); bl.size = Vector3(0.45, 0.02, 0.17)
		_part(p, bl, "#e2583e", Vector3(1.05 * sx, 0, 0))
	return p
