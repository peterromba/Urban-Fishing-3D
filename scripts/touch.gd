extends CanvasLayer
## Autoload "Touch": on-screen controls for phones and tablets. On when the game runs on Android or iOS
## (or with `-- touch` on the command line, for testing on a computer).
##
##  - Left side: a thumbstick that appears where you put your thumb. It walks (push it all the way to run),
##    moves the cast marker, twitches the lure and pulls against the fish, exactly like WASD or the left stick.
##  - Right side: drag anywhere to look around, pinch to zoom.
##  - The big button does what F does (cast, strike, hold to reel, lift, talk, use); it says what it will do.
##    Round it: Reel in / Bait, Boat and Ride, when they make sense. On the catch card: Keep and Let go.
##  - Along the top: Menu, Map, Journal and Cam (camera lock).
## Every button sends the same input action as its key, so the game itself doesn't know the difference.
## Text on screen that names keys ("[F] Cast", "press K") is reworded for touch by k().

var on := false
var main: Node = null          # main.gd, while a game is running
var pad: Control

const STICK_R := 84.0          # how far the thumbstick's knob can go from its centre
var stick_id := -1
var stick_at := Vector2.ZERO   # where the thumb came down
var stick_v := Vector2.ZERO    # -1..1 each way
var looks := {}                # finger index -> last position, for fingers turning the camera
var pinch_d := 0.0
var held := {}                 # finger index -> the action its button is holding down
var buttons: Array = []        # this frame's buttons: [centre, radius or size, label, action, style]
var inset_l := 0.0             # how far in from the left and right edges to keep clear of a notch or camera hole
var inset_r := 0.0

func _ready() -> void:
	on = wanted()
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	pad = Control.new(); pad.set_anchors_preset(Control.PRESET_FULL_RECT); pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.draw.connect(_paint); add_child(pad)
	visible = on
	if on:
		# bigger text and buttons than on a monitor on a phone, whose screen is small and wide;
		# a tablet (closer to 4:3) has the room to stay as it is
		var ws := Vector2(DisplayServer.screen_get_size()) if OS.has_feature("mobile") else Vector2(get_window().size)
		if maxf(ws.x, ws.y) / maxf(minf(ws.x, ws.y), 1.0) > 1.7: get_window().content_scale_factor = 1.25

## A phone's notch, camera hole or rounded corners, as canvas units in from the left and right edges.
func safe_insets() -> void:
	if not OS.has_feature("mobile"): return
	var safe := DisplayServer.get_display_safe_area()
	var scr := DisplayServer.screen_get_size()
	var k := pad.get_viewport().get_final_transform().get_scale().x
	if k <= 0.0 or safe.size.x <= 0: return
	inset_l = float(safe.position.x) / k
	inset_r = float(scr.x - safe.end.x) / k

## Touch controls on phones and tablets, or when asked for on the command line.
static func wanted() -> bool:
	return OS.has_feature("mobile") or "touch" in OS.get_cmdline_user_args()

# ---------- what's on screen ----------
func _mode() -> String:
	if main == null or not is_instance_valid(main) or main.title != null: return "off"
	if main.menu.visible or main.hud.shop.visible: return "off"
	if main.hud.map.visible: return "map"
	if main.hud.card_open(): return "card"
	return "play"

func _process(_dt: float) -> void:
	if not on: return
	# no mouse to grab on a touch screen: keep it free so a finger never turns the camera by itself
	if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var m := _mode()
	visible = m != "off"
	safe_insets()
	if m == "off" or m == "map": _let_go_all(m == "off")
	_layout(m)
	_apply_stick()
	pad.queue_redraw()

func _layout(m: String) -> void:
	buttons = []
	if m == "off": return
	var vs := pad.get_viewport_rect().size
	vs.x -= inset_r
	if m == "map":
		# the map has its own title bar along the top: close and zoom go down the right
		buttons.append([Vector2(vs.x - 80, 90), Vector2(124, 48), "Close map", "map", "bar"])
		buttons.append([Vector2(vs.x - 80, 160), 34.0, "+", "zoom_in", "small"])
		buttons.append([Vector2(vs.x - 80, 240), 34.0, "−", "zoom_out", "small"])
		return
	var c := Vector2(vs.x - 130, vs.y - 128)
	if m != "card":
		# the top row (not over the catch card, which reaches the top of a phone screen)
		var names := [["Menu", "pause"], ["Map", "map"], ["Journal", "journal"], ["Cam", "camlock"]]
		var bw := 104.0; var gap := 10.0
		var x0 := (vs.x + inset_l) / 2 - (names.size() * bw + (names.size() - 1) * gap) / 2 + bw / 2
		for i in names.size():
			buttons.append([Vector2(x0 + i * (bw + gap), 34), Vector2(bw, 44), names[i][0], names[i][1], "bar"])
	if m == "card":
		buttons.append([c, 70.0, "Keep", "keep", "big"])
		buttons.append([c + Vector2(-165, 40), 48.0, "Let go", "cancel", "small"])
		return
	var f: Fishing = main.fishing
	var pl: Player = main.player
	buttons.append([c, 70.0, _action_label(f, pl), "action", "big"])
	if f.state != "idle": buttons.append([c + Vector2(-165, 40), 46.0, "Reel in", "cancel", "small"])
	else: buttons.append([c + Vector2(-165, 40), 46.0, "Bait", "bait", "small"])
	if f.state == "idle" and (pl.in_boat() or Boats.has_boat()): buttons.append([c + Vector2(-140, -105), 46.0, "Boat", "boat", "small"])
	if f.state == "idle" and not pl.in_boat() and not Rides.owned().is_empty():
		buttons.append([c + Vector2(-10, -160), 46.0, "Get off" if pl.riding() != "" else "Ride", "ride", "small"])

## What the big button will do now, in a word or two.
func _action_label(f: Fishing, pl: Player) -> String:
	match f.state:
		"power": return "Cast"
		"bite": return "Strike!"
		"lift": return "Lift!"
		"reel", "wait", "tap", "nibble", "fake": return "Reel"
	if pl.riding() != "": return "Get off"
	var p := String(main.hud._idle_prompt())
	if p.begins_with("[F] Talk"): return "Talk"
	if p.begins_with("[F] Cast"): return "Cast"
	if p.begins_with("[F] Pick up"): return "Pick up"
	if p.begins_with("[F] Fish the manhole"): return "Fish"
	if p.begins_with("[F] Climb"): return "Climb"
	if p.begins_with("[F] Bus stop"): return "Bus"
	if p.begins_with("[F] Riverview"): return "Rest"
	if p.begins_with("[F]"): return "Go in" if (p.contains("counter") or p.contains("Outfitters")) else "Use"
	return "Cast"

# ---------- fingers ----------
func _input(e: InputEvent) -> void:
	if not on or not visible: return
	if e is InputEventScreenTouch:
		if e.pressed: _finger_down(e.index, e.position)
		else: _finger_up(e.index)
	elif e is InputEventScreenDrag:
		_finger_move(e.index, e.position, e.relative)

func _hit(p: Vector2) -> Array:
	for b in buttons:
		if b[4] == "bar":
			if Rect2(b[0] - b[1] / 2, b[1]).grow(8).has_point(p): return b
		elif p.distance_to(b[0]) <= float(b[1]) + 12.0: return b
	return []

func _finger_down(i: int, p: Vector2) -> void:
	var b := _hit(p)
	if not b.is_empty():
		held[i] = b[3]; _send(b[3], true)
		Sound.play("ui_click", -10.0, 0.0)
		get_viewport().set_input_as_handled(); return
	if _mode() != "play": return
	var vs := pad.get_viewport_rect().size
	if p.x < vs.x * 0.42 and p.y > 80 and stick_id < 0:
		stick_id = i; stick_at = p; stick_v = Vector2.ZERO
	elif p.x >= vs.x * 0.42:
		looks[i] = p
		if looks.size() == 2: pinch_d = _pinch()
	get_viewport().set_input_as_handled()

func _finger_up(i: int) -> void:
	if held.has(i):
		_send(held[i], false); held.erase(i)
	if i == stick_id:
		stick_id = -1; stick_v = Vector2.ZERO
	looks.erase(i)

func _finger_move(i: int, p: Vector2, rel: Vector2) -> void:
	if i == stick_id:
		var d := p - stick_at
		if d.length() > STICK_R * 1.6: stick_at = p - d.normalized() * STICK_R * 1.6   # the stick follows a thumb that wanders off
		stick_v = (p - stick_at) / STICK_R
		if stick_v.length() > 1.0: stick_v = stick_v.normalized()
	elif looks.has(i):
		looks[i] = p
		var pl: Player = main.player
		if looks.size() >= 2:
			var d := _pinch()
			if pinch_d > 0.0: pl.dist = clampf(pl.dist * pinch_d / maxf(d, 1.0), 3.0, 22.0)
			pinch_d = d
		else:
			pl.touch_look(rel)   # (the viewport has already turned window pixels into canvas ones)

func _pinch() -> float:
	var ps: Array = looks.values()
	return (ps[0] as Vector2).distance_to(ps[1])

## The stick drives the four walking actions, with strength, as an analogue stick would.
func _apply_stick() -> void:
	var v := stick_v if stick_id >= 0 else Vector2.ZERO
	var dead := 0.12
	_axis("left", -v.x, dead); _axis("right", v.x, dead); _axis("up", -v.y, dead); _axis("down", v.y, dead)
	var run: bool = v.length() > 0.92 and main != null and is_instance_valid(main) and main.fishing.state == "idle"
	if run and not Input.is_action_pressed("run"): Input.action_press("run")
	elif not run and Input.is_action_pressed("run") and not held.values().has("run"): Input.action_release("run")

func _axis(a: String, x: float, dead: float) -> void:
	if x > dead: Input.action_press(a, clampf((x - dead) / (1.0 - dead), 0.0, 1.0))
	elif Input.is_action_pressed(a): Input.action_release(a)

func _send(action: String, down: bool) -> void:
	if action == "zoom_in" or action == "zoom_out":
		if down: main.hud.map.zoom_by(1.3 if action == "zoom_in" else 1 / 1.3)
		return
	var ev := InputEventAction.new(); ev.action = action; ev.pressed = down; ev.strength = 1.0 if down else 0.0
	Input.parse_input_event(ev)

func _let_go_all(all: bool) -> void:
	if all:
		for i in held: _send(held[i], false)
		held.clear()
	stick_id = -1; stick_v = Vector2.ZERO; looks.clear()

# ---------- drawing ----------
func _paint() -> void:
	var font := ThemeDB.fallback_font
	var vs := pad.get_viewport_rect().size
	if _mode() == "play":
		var at := stick_at if stick_id >= 0 else Vector2(150 + inset_l, vs.y - 140)
		var a := 0.55 if stick_id >= 0 else 0.22
		pad.draw_circle(at, STICK_R, Color(0, 0, 0, a * 0.5))
		pad.draw_arc(at, STICK_R, 0, TAU, 48, Color(1, 1, 1, a), 3.0, true)
		pad.draw_circle(at + stick_v * STICK_R, 36, Color(1, 1, 1, a + 0.15))
	for b in buttons:
		var down := held.values().has(b[3])
		var lbl: String = b[2]
		if b[4] == "bar":
			var r := Rect2(b[0] - b[1] / 2, b[1])
			pad.draw_style_box(_box(Color(0.07, 0.12, 0.18, 0.62 if not down else 0.85), 10), r)
			_text(font, lbl, b[0], 19, Color.WHITE)
			continue
		var rad: float = b[1]
		var big: bool = b[4] == "big"
		var col := Color("#f2b134") if big else Color(0.07, 0.12, 0.18)
		col.a = 0.9 if down else (0.62 if big else 0.55)
		pad.draw_circle(b[0], rad, col)
		pad.draw_arc(b[0], rad, 0, TAU, 48, Color(1, 1, 1, 0.75), 3.0, true)
		_text(font, lbl, b[0], 26 if big else (30 if lbl.length() == 1 else 18), Color("#1d2b36") if big else Color.WHITE)

func _box(c: Color, r: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new(); sb.bg_color = c; sb.set_corner_radius_all(r)
	sb.border_color = Color(1, 1, 1, 0.5); sb.set_border_width_all(2)
	return sb

func _text(font: Font, s: String, c: Vector2, size: int, col: Color) -> void:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	pad.draw_string(font, c + Vector2(-w / 2, size * 0.36), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

# ---------- words ----------
## Rewords key hints for touch: "[F] Cast" -> "[Tap] Cast", "press K" -> "tap Boat" and so on.
## Without touch it gives the text back as it is.
const WORDS := [
	["[Hold F]", "[Hold]"], ["[F]", "[Tap]"], ["[WASD]", "[Stick]"], ["[A][D]", "[Stick ← →]"],
	["[Backspace] Let it go", "[Let go]"], ["[Enter] Let it go", "[Keep] Let it go"], ["[Enter]", "[Keep]"], ["[Backspace]", "[Reel in]"],
	["    [H] Help", ""], ["  [Esc]", ""], ["[K]", "[Boat]"], ["[B]", "[Bait]"], ["[J]", "[Journal]"],
	["press F to cast", "tap Cast"], ["Press F", "Tap"], ["press F", "tap"], ["press K", "tap Boat"], ["with K", "with Boat"],
	["Press R", "Tap Ride"], ["press B", "tap Bait"], ["Press B", "Tap Bait"], ["Esc for the menu, H for the controls.", "Menu is at the top of the screen."],
	["C to turn it off.", "Cam to turn it off."], ["the mouse or right stick turns the camera.", "drag on the right to turn the camera."],
	["Press F10 again", "Tap again"],
	["Scroll or + / − to zoom · drag or WASD to move · M to close", "Drag to move · + and − to zoom"],
]

func k(s: String) -> String:
	if not on: return s
	for w in WORDS: s = s.replace(w[0], w[1])
	return s

# ---------- the phone itself ----------
func _notification(what: int) -> void:
	if not on: return
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		# Android's back button: close what's open, or bring up the pause menu
		if main != null and is_instance_valid(main):
			if main.hud.shop.visible: main.hud.shop.close()
			elif main.hud.map.visible: main.hud.map.close()
			elif main.menu.visible: main.menu.back()
			elif main.hud.card_open(): _send("keep", true); _send.call_deferred("keep", false)
			elif main.title == null: main.menu.open("pause")
	elif what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		# switched away from the game: save, as a phone may close it without asking
		if main != null and is_instance_valid(main) and main.title == null: main._save()
