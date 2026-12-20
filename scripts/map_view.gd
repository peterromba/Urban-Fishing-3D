class_name MapView
extends Control
## The town map (M), like the 2D game's: Port Mullet from above, drawn from the tile map, with the
## place names, every fishing spot (and how many of its fish you've caught), Lou's, the marina, home,
## the boats you've left somewhere, and you. Scroll or + and - to zoom, drag to move around, M or Esc to close.

const ZMIN := 1.0
const ZMAX := 6.0
const INK := Color("#22313a")
const SPOT_BLUE := Color("#2b7ea6")
const SHOP_RED := Color("#e2583e")
## Where a spot's marker goes when its water is big or oddly shaped (the 2D game's picks).
const SPOT_AT := { 2: Vector2(70.5, 52.5), 7: Vector2(18.5, 63.5), 9: Vector2(70.5, 79.5), 13: Vector2(79.5, 128), 14: Vector2(44, 163.5), 15: Vector2(30, 177.5) }
const PLACES := [["Lou's Bait & Tackle", Vector2(49, 29.5)], ["Mullet Bay Marina", Vector2(88.5, 142.5)]]
const WATER_COL := { Town.T.WATER: "#5aa9c9", Town.T.DEEP: "#2f6f9e", Town.T.WARM: "#7fb7a0", Town.T.SWATER: "#5d6e60" }

static var tex: ImageTexture
static var _spots: Array = []
var player: Player
var zoom := 2.2
var center := Vector2.ZERO
var dragging := false
var font: Font

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_STOP
	font = get_theme_default_font()
	if tex == null: tex = ImageTexture.create_from_image(_picture())
	visible = false

## One pixel per tile, in the 3D town's colours: water, streets, grass, sand, and the roofs.
static func _picture() -> Image:
	var img := Image.create(Town.MW, Town.MH, false, Image.FORMAT_RGBA8)
	for y in Town.MH:
		for x in Town.MW:
			var t := Town.t_at(x, y)
			var c: Color
			if WATER_COL.has(t): c = Color(WATER_COL[t])
			elif Town3D.COL.has(t): c = Color(Town3D.COL[t])
			else: c = Color("#86b85a")
			if t == Town.T.TREE or t == Town.T.BUSH: c = Color("#5f9a48")
			if t == Town.T.FENCE or t == Town.T.HWALL or t == Town.T.WALL: c = c.darkened(0.25)
			if Drains.on() and t == Town.T.BLD: c = Color("#2e302c")      # solid ground round the storm drains' tunnels
			img.set_pixel(x, y, c)
	for b in Town.buildings:
		var c := Color(b.color).darkened(0.08)
		for y in range(b.y, b.y + b.h):
			for x in range(b.x, b.x + b.w):
				if Town.inb(x, y): img.set_pixel(x, y, c)
	return img

static func spots() -> Array:
	if not _spots.is_empty(): return _spots
	for id in Game.spots:
		if Town.spot_town(int(id)) != Town.level: continue
		var p: Vector2
		if Town.level == 0 and SPOT_AT.has(int(id)): p = SPOT_AT[int(id)]
		else:
			var sum := Vector2.ZERO
			var n := 0
			for i in Town.region.size():
				if Town.region[i] == int(id): sum += Vector2(i % Town.MW + 0.5, i / Town.MW + 0.5); n += 1
			if n == 0: continue
			var c := sum / n
			p = c
			var best := INF
			for i in Town.region.size():
				if Town.region[i] != int(id): continue
				var q := Vector2(i % Town.MW + 0.5, i / Town.MW + 0.5)
				if q.distance_squared_to(c) < best: best = q.distance_squared_to(c); p = q
		_spots.append([int(id), p, Game.spots[id].name])
	return _spots

static func spot_progress(id: int) -> Vector2i:
	var fish: Array = Game.spots[id].fish
	var got := 0
	for f in fish:
		if Game.S.journal.has(f.n): got += 1
	return Vector2i(got, fish.size())

func open() -> void:
	visible = true
	zoom = 2.2
	center = player.tile_pos()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	queue_redraw()

func close() -> void:
	visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func base_k() -> float: return minf((size.x - 40) / Town.MW, (size.y - 90) / Town.MH)
func k() -> float: return base_k() * zoom
func to_screen(p: Vector2) -> Vector2: return size / 2 + Vector2(0, 10) + (p - center) * k()

func _clamp() -> void:
	var half := (size / 2) / k()
	center.x = clampf(center.x, minf(half.x, Town.MW / 2.0), maxf(Town.MW - half.x, Town.MW / 2.0))
	center.y = clampf(center.y, minf(half.y, Town.MH / 2.0), maxf(Town.MH - half.y, Town.MH / 2.0))

func zoom_by(f: float, at := Vector2(-1, -1)) -> void:
	if at.x < 0: at = size / 2
	var before := center + (at - size / 2) / k()
	zoom = clampf(zoom * f, ZMIN, ZMAX)
	center = before - (at - size / 2) / k()
	queue_redraw()

func _process(dt: float) -> void:
	if not visible: return
	queue_redraw()   # you, pulsing, and the clock
	var v := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if v.length() > 0.2: center += v * dt * 700.0 / k(); queue_redraw()
	var keys := Input.get_vector("left", "right", "up", "down")
	if keys.length() > 0.1: center += keys * dt * 600.0 / k(); queue_redraw()

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed: zoom_by(1.15, e.position)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed: zoom_by(1 / 1.15, e.position)
		elif e.button_index == MOUSE_BUTTON_LEFT: dragging = e.pressed
		accept_event()
	elif e is InputEventMouseMotion and dragging:
		center -= e.relative / k(); queue_redraw(); accept_event()

func _unhandled_key_input(e: InputEvent) -> void:
	if not visible or not e.is_pressed(): return
	if e is InputEventKey and (e.physical_keycode == KEY_EQUAL or e.physical_keycode == KEY_KP_ADD): zoom_by(1.25); get_viewport().set_input_as_handled()
	elif e is InputEventKey and (e.physical_keycode == KEY_MINUS or e.physical_keycode == KEY_KP_SUBTRACT): zoom_by(0.8); get_viewport().set_input_as_handled()

func _text(s: String, at: Vector2, sz: int, col: Color, centred := true) -> void:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	var p := at - Vector2(w / 2 if centred else 0.0, 0)
	draw_string_outline(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 4, Color(1, 1, 1, 0.85))
	draw_string(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)

func _draw() -> void:
	_clamp()
	draw_rect(Rect2(Vector2.ZERO, size), Color("#0f1c24", 0.92))
	var kk := k()
	var o := to_screen(Vector2.ZERO)
	draw_texture_rect(tex, Rect2(o, Vector2(Town.MW, Town.MH) * kk), false)
	# the king tide over Low Street
	if Game.flooded(): draw_rect(Rect2(o + Vector2(0, 62) * kk, Vector2(37, 4) * kk), Color("#5aa9c9", 0.85))
	var isz := clampf(kk * 0.9, 5.0, 11.0)
	# place names
	var fs := int(clampf(6 + kk * 0.9, 10, 18))
	for l in Town.labels: _text(l.t, o + Vector2(l.x, l.y) * kk, fs, INK)
	# fishing spots: a blue ring, gold once you've caught everything there
	for sp in spots():
		var pr := spot_progress(sp[0])
		var c: Vector2 = o + sp[1] * kk
		draw_circle(c, isz, Color(1, 1, 1, 0.9))
		draw_arc(c, isz, 0, TAU, 24, Color("#f2b134") if pr.x >= pr.y else SPOT_BLUE, 2.5)
		draw_circle(c, isz * 0.35, SPOT_BLUE)
		if zoom >= 1.6: _text("%s  %d/%d" % [sp[2], pr.x, pr.y], c + Vector2(0, isz + 13), 12, SPOT_BLUE.darkened(0.3))
	# Lou's, the marina and home
	var places: Array = PLACES if Town.level == 0 else [["Ladder up to 4th St", Drains.LADDER + Vector2(0, 1.0)]] if Drains.on() else [["Calder River Outfitters", Places.OUTFITTER + Vector2(0, -1.5)], ["Riverview Motor Inn", Places.MOTEL + Vector2(0, -1.5)]]
	for pl in places:
		var c: Vector2 = o + pl[1] * kk
		draw_rect(Rect2(c - Vector2(isz, isz), Vector2(isz, isz) * 2), SHOP_RED)
		draw_rect(Rect2(c - Vector2(isz, isz), Vector2(isz, isz) * 2), Color.WHITE, false, 2.0)
		_text(pl[0], c + Vector2(isz + 4, 5), 13, SHOP_RED.darkened(0.25), false)
	# the bus stops
	for bs in Places.stops():
		var c: Vector2 = o + (bs[1] as Vector2) * kk
		draw_rect(Rect2(c - Vector2(isz, isz) * 0.8, Vector2(isz, isz) * 1.6), Color("#2b7ea6"))
		draw_rect(Rect2(c - Vector2(isz, isz) * 0.8, Vector2(isz, isz) * 1.6), Color.WHITE, false, 2.0)
		_text("Bus", c + Vector2(isz + 3, 5), 12, Color("#2b7ea6").darkened(0.3), false)
	for b in Town.buildings:
		if b.get("home", false) and Town.level == 0:
			var c: Vector2 = o + Vector2(b.x + b.w / 2.0, b.y + b.h / 2.0) * kk
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -isz * 1.3), c + Vector2(isz * 1.2, 0), c + Vector2(isz * 0.8, 0), c + Vector2(isz * 0.8, isz), c + Vector2(-isz * 0.8, isz), c + Vector2(-isz * 0.8, 0), c + Vector2(-isz * 1.2, 0)]), Color("#c4572f"))
			_text("Home", c + Vector2(isz * 1.4, 5), 13, Color("#c4572f"), false)
	# lure parts lying about (the ones still there) and the workbench at home
	if Crafting.spots.is_empty(): Crafting.build_spots()
	for i in Crafting.spots.size():
		if not Crafting.available(i): continue
		var pc: Vector2 = o + Crafting.spots[i][0] * kk
		var sr := isz * 0.7
		draw_colored_polygon(PackedVector2Array([pc + Vector2(0, -sr), pc + Vector2(sr * 0.3, -sr * 0.3), pc + Vector2(sr, 0), pc + Vector2(sr * 0.3, sr * 0.3), pc + Vector2(0, sr), pc + Vector2(-sr * 0.3, sr * 0.3), pc + Vector2(-sr, 0), pc + Vector2(-sr * 0.3, -sr * 0.3)]), Color("#f2b134"))
	if Town.level == 0:
		var wb: Vector2 = o + Crafting.BENCH * kk
		draw_rect(Rect2(wb - Vector2(isz, isz) * 0.6, Vector2(isz, isz) * 1.2), Color("#9a6a3f"))
		if zoom >= 1.6: _text("Workbench", wb + Vector2(isz + 3, isz + 8), 12, Color("#7a4f2c"), false)
	# the boats you left somewhere
	var pk := Boats.parked() if not Drains.on() else {}
	for kind in pk:
		if not Game.S.gear.has(kind) or (Game.S.boat and Game.S.boat_kind == kind): continue
		var v: Array = pk[kind]
		var c := o + Vector2(float(v[0]), float(v[1])) * kk
		draw_set_transform(c, float(v[2]), Vector2.ONE)
		draw_rect(Rect2(-isz * 1.1, -isz * 0.35, isz * 2.2, isz * 0.7), Color("#f2b134") if kind == "kayak" else Color("#f4f1ea"))
		draw_set_transform(Vector2.ZERO)
		_text("Your " + kind, c + Vector2(0, -isz - 4), 12, INK)
	# you: a red arrow pointing the way you face, with a ring that pulses
	var me := o + player.tile_pos() * kk
	var a := player.face
	var t := Time.get_ticks_msec() / 1000.0
	draw_arc(me, isz * (1.6 + 0.4 * sin(t * 4.0)), 0, TAU, 24, Color("#e2583e", 0.6), 2.0)
	var f := Vector2.from_angle(a)
	var r := f.orthogonal()
	draw_colored_polygon(PackedVector2Array([me + f * isz * 1.5, me - f * isz * 0.8 + r * isz, me - f * isz * 0.3, me - f * isz * 0.8 - r * isz]), Color("#e2583e"))
	draw_polyline(PackedVector2Array([me + f * isz * 1.5, me - f * isz * 0.8 + r * isz, me - f * isz * 0.3, me - f * isz * 0.8 - r * isz, me + f * isz * 1.5]), Color.WHITE, 1.5)
	# the title and the keys
	draw_rect(Rect2(0, 0, size.x, 44), Color("#0f1c24", 0.95))
	_text(Town.NAMES[Town.level].to_upper() + "  ·  %s, day %d" % [Game.clock_text(), int(Game.S.day)], Vector2(20, 30), 20, Color("#ffe3a3"), false)
	var help := Touch.k("Scroll or + / − to zoom · drag or WASD to move · M to close")
	var hw := font.get_string_size(help, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	draw_string(font, Vector2(size.x - hw - 20, 29), help, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("#cfd8dc"))
