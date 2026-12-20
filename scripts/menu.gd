class_name GameMenu
extends CanvasLayer
## The menus: the pause menu (Esc or Start), Settings and Controls, the same from the title screen.
## A panel in the middle of the screen that scrolls when it's taller than the window, worked with the
## mouse, the keyboard (arrows, Enter, Esc) or a controller (D-pad or stick, A, B). In the game it pauses
## everything; on the title screen the town carries on behind it.

signal closed

const PAPER := Color("#fbf3e2")
const CORAL := Color("#e2583e")
const SUN := Color("#f2b134")
const BLUE := Color("#2b7ea6")
const DEEP := Color(0.05, 0.1, 0.2)

## The rest of the controls, which can't be changed, shown under the ones that can.
const FIXED := [
	["Mouse", "Look around (click in the game to grab the mouse). Scroll to zoom the camera"],
	["Right stick", "Look around"],
	["Esc / Start", "This menu"],
	["While aiming a cast", "Walk keys move the cast marker; cast again at the right power"],
	["Bobber goes under", "Strike with the cast key"],
	["In the fight", "Hold the cast key to reel, ease off when it jumps or runs. Left and right pull against it. Cast key again to lift it out"],
	["F at Lou's counter", "Sell your catch, buy gear, Lou's orders and the story (the marina counter too)"],
	["F on a manhole cover", "Fish the sewer (with Lou's pry bar)"],
	["F10 twice", "Start a new game"],
]
const PAD := [["A / right trigger", "Cast, strike, reel"], ["B", "Reel in"], ["X", "Switch bait"], ["Y", "Launch or land your boat"],
	["Back", "Journal"], ["RB", "Map"], ["Right stick click", "Camera lock"], ["Left stick click", "Run"]]
const TIPS := "Guards: stay out of their yellow cones. Bushes hide you, and a polo, lanyard or suit from Lou's gets you past some of them by day. Fishing in front of them gives you away.\nThe storm drain grate under the office park needs a flashlight and waders from Lou's.\nThe steel hatch in front of the storm drain goes down into the tunnels under town, 9 PM to 5 AM, with a pry bar too. A Geiger counter finds the mutants down there.\nThe game saves by itself: when a fish goes in the cooler, when you buy or sell, every 30 seconds and when you quit."

var main: Node            # main.gd, for saving and quitting
var in_title := false     # opened from the title screen: no pause, no Quit to title
var page := ""
var stack: Array[String] = []
var paused_it := false
var waiting_for := ""     # the action waiting for a key on the Controls page
var font_logo: Font
var font_bold: Font
var root: Control
var panel: PanelContainer
var head: Label
var scroll: ScrollContainer
var body: VBoxContainer
var note: Label

func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	font_logo = load("res://fonts/LilitaOne-Regular.ttf")
	font_bold = load("res://fonts/AtkinsonHyperlegible-Bold.ttf")
	root = Control.new(); root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(root)
	var dim := ColorRect.new(); dim.color = Color(DEEP, 0.55); dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); root.add_child(dim)
	panel = PanelContainer.new()
	var sb := StyleBoxFlat.new(); sb.bg_color = Color(DEEP, 0.95); sb.set_corner_radius_all(14); sb.set_content_margin_all(22)
	sb.border_color = Color(SUN, 0.5); sb.set_border_width_all(2)
	panel.add_theme_stylebox_override("panel", sb)
	# as tall as the window allows, 900 wide in the middle
	panel.anchor_left = 0.5; panel.anchor_right = 0.5; panel.anchor_top = 0.0; panel.anchor_bottom = 1.0
	panel.offset_left = -450; panel.offset_right = 450; panel.offset_top = 28; panel.offset_bottom = -28
	root.add_child(panel)
	var col := VBoxContainer.new(); col.add_theme_constant_override("separation", 12); panel.add_child(col)
	var top := HBoxContainer.new(); col.add_child(top)
	head = _label(top, "", 40, PAPER, font_logo); head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var ver := _label(top, "v" + TitleScreen.version(), 16, Color(SUN, 0.8), font_bold); ver.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	scroll = ScrollContainer.new(); scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; scroll.follow_focus = true
	col.add_child(scroll)
	body = VBoxContainer.new(); body.size_flags_horizontal = Control.SIZE_EXPAND_FILL; body.add_theme_constant_override("separation", 10)
	scroll.add_child(body)
	note = _label(col, "", 14, Color(PAPER, 0.6))
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	visible = false

func is_open() -> bool: return visible

## Opens the menus on a page: "pause", "settings" or "controls".
func open(p: String, from_title := false) -> void:
	in_title = from_title
	stack.clear()
	if not visible:
		visible = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if not in_title and not get_tree().paused: get_tree().paused = true; paused_it = true
	_show(p)

func close() -> void:
	waiting_for = ""
	visible = false
	if paused_it: get_tree().paused = false; paused_it = false
	if not in_title: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	closed.emit()

func back() -> void:
	if waiting_for != "": waiting_for = ""; _show(page); return
	if stack.is_empty(): close()
	else: page = ""; _show(stack.pop_back(), false)

func _go(p: String) -> void:
	stack.append(page); _show(p, false)

func _show(p: String, reset := true) -> void:
	if reset: stack.clear()
	page = p
	for c in body.get_children(): body.remove_child(c); c.queue_free()
	scroll.scroll_vertical = 0
	note.text = "Esc or B to go back" if not stack.is_empty() or in_title else "Esc or Start to carry on"
	if Touch.on: note.text = "Drag to scroll"
	match p:
		"pause": _pause_page()
		"settings": _settings_page()
		"controls": _touch_page() if Touch.on else _controls_page()
	# no Esc on a phone: a Back button at the bottom of every page but the pause page
	if Touch.on and (p != "pause" or in_title): _button(body, "Back", true, back)
	if waiting_for == "":
		var first := _first_focus(body)
		if first: _focus.call_deferred(first)

## Focus a control a frame later, if it's still on the page by then.
func _focus(c: Control) -> void:
	if is_instance_valid(c) and c.is_inside_tree(): c.grab_focus()

func _first_focus(n: Node) -> Control:
	for c in n.get_children():
		if c is Control and (c as Control).focus_mode == Control.FOCUS_ALL and c.visible: return c
		var d := _first_focus(c)
		if d: return d
	return null

func _input(e: InputEvent) -> void:
	if not visible: return
	if waiting_for != "":
		if e is InputEventKey and e.pressed and not e.echo:
			get_viewport().set_input_as_handled()
			if e.physical_keycode == KEY_ESCAPE: waiting_for = ""; _show(page, false); return
			var a := waiting_for; waiting_for = ""
			var took := Settings.rebind(a, int(e.physical_keycode))
			_show(page, false)
			if took != "": note.text = "%s was on %s; that one has no key now, so give it another." % [OS.get_keycode_string(DisplayServer.keyboard_get_keycode_from_physical(e.physical_keycode)), _action_name(took)]
		return
	if e.is_action_pressed("pause") or e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		back()

# ---------- pages ----------
func _pause_page() -> void:
	head.text = "Gone fishin'"
	_label(body, "Paused  ·  Day %d  ·  %s" % [int(Game.S.day), Game.clock_text()], 16, Color(PAPER, 0.75))
	_button(body, "Resume", true, close)
	_button(body, "Settings", false, func(): _go("settings"))
	_button(body, "Controls", false, func(): _go("controls"))
	_button(body, "Save and quit to the title", false, func(): close(); main.quit_to_title())
	_button(body, "Save and quit the game", false, func(): main.quit_game())

func _settings_page() -> void:
	head.text = "Settings"
	var S: Dictionary = Settings.v
	if not Touch.on: _display_settings(S)
	_heading("Graphics")
	_choice("Quality", ["Low (fastest)", "Medium", "High"], int(S.quality), func(i): Settings.set_value("quality", i))
	_slider("Resolution scale", 50, 100, 5, int(S.scale), "%d%%", func(x): Settings.set_value("scale", int(x)))
	if Touch.on: _choice("Frame rate cap", ["30", "60", "120", "144", "No cap"], int(S.fps), func(i): Settings.set_value("fps", i))
	_heading("Sound")
	_slider("Master volume", 0, 10, 1, int(S.master), "%d", func(x): Settings.set_value("master", int(x)))
	_slider("Effects", 0, 10, 1, int(S.sfx), "%d", func(x): Settings.set_value("sfx", int(x)))
	_slider("Ambience", 0, 10, 1, int(S.ambience), "%d", func(x): Settings.set_value("ambience", int(x)))
	_heading("Camera")
	_slider("Touch look speed" if Touch.on else "Mouse sensitivity", 1, 30, 1, int(S.sens), "%d", func(x): Settings.set_value("sens", int(x)))
	if not Touch.on: _slider("Controller look speed", 1, 30, 1, int(S.pad_sens), "%d", func(x): Settings.set_value("pad_sens", int(x)))
	_toggle("Invert look up and down", S.invert, func(on): Settings.set_value("invert", on))
	_slider("Field of view", 50, 90, 1, int(S.fov), "%d°", func(x): Settings.set_value("fov", int(x)))
	_label(body, "Settings are saved as you change them, and a new game keeps them.", 14, Color(PAPER, 0.6))

## Window, size, vsync and the frame cap: only on a computer.
func _display_settings(S: Dictionary) -> void:
	_heading("Display")
	_choice("Window", ["Windowed", "Full screen"], 1 if S.fullscreen else 0, func(i): Settings.set_value("fullscreen", i == 1); _show(page, false))
	var sizes := []
	for s in Settings.SIZES: sizes.append("%d × %d" % [s.x, s.y])
	var sz := _choice("Window size", sizes, int(S.size), func(i): Settings.set_value("size", i))
	if S.fullscreen: sz.disabled = true; sz.tooltip_text = "Switch to Windowed to change the size"
	_toggle("VSync", S.vsync, func(on): Settings.set_value("vsync", on))
	_choice("Frame rate cap", ["30", "60", "120", "144", "No cap"], int(S.fps), func(i): Settings.set_value("fps", i))

## The Controls page on a phone or tablet.
func _touch_page() -> void:
	head.text = "Controls"
	_heading("Touch")
	for f in [["Left thumb", "Walk. Push all the way to run. While fishing it moves the cast marker, twitches the lure and pulls against the fish."],
			["Right side", "Drag to look around. Pinch with two fingers to zoom."],
			["Big yellow button", "Cast, strike, hold to reel, lift the fish out. It also talks, opens shops and picks things up: it says what it will do."],
			["Reel in / Bait", "Reel your line in while fishing; switch bait when you're not."],
			["Boat · Ride", "Launch or land your boat; get on or off your bike or skateboard. They show up once you own one."],
			["Keep · Let go", "On the catch card."],
			["Menu · Map · Journal · Cam", "Along the top. Journal again for the Gazette and the Wall of Fame. Cam makes the camera follow behind you."],
			["Back button", "Closes what's open, or pauses."]]:
		_pair(f[0], f[1])
	_heading("Tips")
	var t := _label(body, TIPS, 16, Color(PAPER, 0.85)); t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func _controls_page() -> void:
	head.text = "Controls"
	_heading("Keys (click one to change it)")
	for a in Settings.REBIND:
		var act: String = a[0]
		var row := _row(a[1])
		var b := _button(row, "Press a key…  (Esc to cancel)" if waiting_for == act else Settings.key_text(act), waiting_for == act, func():
			waiting_for = act; _show(page, false); note.text = "Press the key for: " + str(a[1]))
		b.custom_minimum_size = Vector2(300, 40); b.add_theme_font_size_override("font_size", 18)
		if waiting_for == act: _focus.call_deferred(b)
	_button(body, "Put the keys back as they were", false, func(): Settings.reset_keys(); _show(page, false))
	_heading("Also")
	for f in FIXED: _pair(f[0], f[1])
	_heading("Controller")
	for f in PAD: _pair(f[0], f[1])
	_heading("Tips")
	var t := _label(body, TIPS, 16, Color(PAPER, 0.85)); t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func _action_name(act: String) -> String:
	for a in Settings.REBIND: if a[0] == act: return a[1]
	return act

# ---------- bits ----------
func _label(parent: Control, s: String, sz: int, c: Color, f: Font = null) -> Label:
	var l := Label.new(); l.text = s
	if f: l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", sz); l.add_theme_color_override("font_color", c)
	parent.add_child(l)
	return l

func _heading(s: String) -> void:
	var gap := Control.new(); gap.custom_minimum_size = Vector2(0, 4); body.add_child(gap)
	_label(body, s.to_upper(), 15, SUN, font_bold)

func _row(name: String) -> HBoxContainer:
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 16); body.add_child(row)
	var l := _label(row, name, 18, PAPER); l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return row

func _pair(k: String, what: String) -> void:
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 16); body.add_child(row)
	var kl := _label(row, k, 16, SUN, font_bold); kl.custom_minimum_size = Vector2(210, 0)
	var wl := _label(row, what, 16, Color(PAPER, 0.9)); wl.size_flags_horizontal = Control.SIZE_EXPAND_FILL; wl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func _style(c: Color) -> Array:
	var n := StyleBoxFlat.new(); n.bg_color = c; n.set_corner_radius_all(8)
	n.content_margin_left = 16; n.content_margin_right = 16; n.content_margin_top = 6; n.content_margin_bottom = 6
	var h := n.duplicate(); h.bg_color = c.lightened(0.15)
	var fo := h.duplicate(); fo.border_color = Color("#f6c86d"); fo.set_border_width_all(3)
	var d := n.duplicate(); d.bg_color = Color(0.4, 0.42, 0.45)
	return [n, h, fo, d]

func _skin(b: Control, c: Color) -> void:
	var st := _style(c)
	b.add_theme_stylebox_override("normal", st[0]); b.add_theme_stylebox_override("hover", st[1]); b.add_theme_stylebox_override("pressed", st[1])
	b.add_theme_stylebox_override("focus", st[2]); b.add_theme_stylebox_override("disabled", st[3])
	b.add_theme_color_override("font_color", Color.WHITE); b.add_theme_font_override("font", font_bold)

func _button(parent: Control, s: String, hot: bool, cb: Callable) -> Button:
	var b := Button.new(); b.text = s; b.focus_mode = Control.FOCUS_ALL
	b.custom_minimum_size = Vector2(360, 46); b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.add_theme_font_size_override("font_size", 20)
	_skin(b, CORAL if hot else BLUE)
	b.pressed.connect(func(): Sound.play("ui_click", -6.0, 0.0); cb.call())
	parent.add_child(b)
	return b

func _choice(name: String, items: Array, at: int, cb: Callable) -> OptionButton:
	var row := _row(name)
	var o := OptionButton.new(); o.focus_mode = Control.FOCUS_ALL; o.custom_minimum_size = Vector2(300, 40)
	for it in items: o.add_item(str(it))
	o.select(clampi(at, 0, items.size() - 1))
	_skin(o, BLUE); o.add_theme_font_size_override("font_size", 17)
	o.get_popup().add_theme_font_size_override("font_size", 18)
	o.item_selected.connect(func(i): cb.call(i))
	row.add_child(o)
	return o

func _toggle(name: String, on: bool, cb: Callable) -> CheckButton:
	var row := _row(name)
	var t := CheckButton.new(); t.button_pressed = on; t.focus_mode = Control.FOCUS_ALL
	t.text = "On" if on else "Off"; t.custom_minimum_size = Vector2(300, 40)
	t.add_theme_color_override("font_color", PAPER); t.add_theme_color_override("font_pressed_color", PAPER)
	t.add_theme_color_override("font_hover_color", PAPER); t.add_theme_color_override("font_focus_color", SUN)
	t.add_theme_font_size_override("font_size", 17)
	t.toggled.connect(func(x): t.text = "On" if x else "Off"; cb.call(x))
	row.add_child(t)
	return t

func _slider(name: String, lo: float, hi: float, step: float, at: float, fmt: String, cb: Callable) -> HSlider:
	var row := _row(name)
	var box := HBoxContainer.new(); box.custom_minimum_size = Vector2(300, 40); box.add_theme_constant_override("separation", 10); row.add_child(box)
	var s := HSlider.new(); s.min_value = lo; s.max_value = hi; s.step = step; s.value = at
	s.focus_mode = Control.FOCUS_ALL; s.size_flags_horizontal = Control.SIZE_EXPAND_FILL; s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.custom_minimum_size = Vector2(0, 28)
	var grab := StyleBoxFlat.new(); grab.bg_color = Color(SUN, 0.9); grab.content_margin_top = 5; grab.content_margin_bottom = 5; grab.set_corner_radius_all(4)
	var track := StyleBoxFlat.new(); track.bg_color = Color(PAPER, 0.18); track.content_margin_top = 5; track.content_margin_bottom = 5; track.set_corner_radius_all(4)
	s.add_theme_stylebox_override("grabber_area", grab); s.add_theme_stylebox_override("grabber_area_highlight", grab); s.add_theme_stylebox_override("slider", track)
	box.add_child(s)
	var l := _label(box, fmt % at, 17, PAPER); l.custom_minimum_size = Vector2(56, 0); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	s.value_changed.connect(func(x): l.text = fmt % x)
	# set it when you let go (or each step with the keys), so dragging doesn't save fifty times
	s.drag_ended.connect(func(ch): if ch: cb.call(s.value))
	s.value_changed.connect(func(x): if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT): cb.call(x))
	return s
