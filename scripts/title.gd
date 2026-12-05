class_name TitleScreen
extends CanvasLayer
## The title screen, from the 2D game's: the town behind it, seen from a camera drifting slowly round
## Maple Park Pond, with the game's name, the version number and Continue / New game / Controls / Quit.
## The clock stops while it's up; cars and boats carry on. main.gd shows it at start-up and gets
## `closed` when you pick Continue or New game.

signal closed(new_game: bool)

const PAPER := Color("#fbf3e2")
const CORAL := Color("#e2583e")
const SUN := Color("#f2b134")
const DEEP := Color(0.05, 0.1, 0.2)

var cam: Camera3D
var centre := Vector3.ZERO
var ang := 0.0
var box: VBoxContainer
var confirm: VBoxContainer
var menu: GameMenu        # Settings and Controls open on top of the title
var first: Button
var font_logo: Font
var font_bold: Font

static func version() -> String: return str(ProjectSettings.get_setting("application/config/version", "?"))

func _ready() -> void:
	layer = 20
	font_logo = load("res://fonts/LilitaOne-Regular.ttf")
	font_bold = load("res://fonts/AtkinsonHyperlegible-Bold.ttf")
	var root := Control.new(); root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(root)
	# a dusky wash from the left, so the words read over the town
	var wash := TextureRect.new()
	var gt := GradientTexture2D.new(); gt.width = 64; gt.height = 64
	gt.fill_from = Vector2(0, 0.5); gt.fill_to = Vector2(1, 0.5)
	var g := Gradient.new(); g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	g.colors = PackedColorArray([Color(DEEP, 0.86), Color(DEEP, 0.6), Color(DEEP, 0.05)])
	gt.gradient = g; wash.texture = gt; wash.stretch_mode = TextureRect.STRETCH_SCALE
	wash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(wash)
	box = VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	box.offset_left = 90; box.offset_top = -280; box.offset_right = 760; box.offset_bottom = 260
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 10)
	root.add_child(box)
	_text(box, "PORT MULLET, FLORIDA", 15, SUN, font_bold)
	var logo := _text(box, "Urban Fishing 3D", 86, PAPER, font_logo)
	logo.add_theme_color_override("font_shadow_color", CORAL)
	logo.add_theme_constant_override("shadow_offset_x", 5); logo.add_theme_constant_override("shadow_offset_y", 6)
	_text(box, "Every pond in town has fish in it.\nHalf of them say NO FISHING.", 19, Color(PAPER, 0.85))
	var gap := Control.new(); gap.custom_minimum_size = Vector2(0, 8); box.add_child(gap)
	if Game.S.get("x") != null:
		first = _button(box, "Continue", true, func(): _go(false))
		_text(box, "Day %d · %s · %s · %d in the cooler" % [int(Game.S.day), Game.clock_text(), Game.money(Game.S.cash), Game.S.cooler.size()], 13, Color(PAPER, 0.7))
		_button(box, "New game", false, _ask_new)
	else:
		first = _button(box, "New game", true, func(): _go(true))
	_button(box, "Settings", false, func(): menu.open("settings", true))
	_button(box, "Controls", false, func(): menu.open("controls", true))
	_button(box, "Quit", false, func(): get_tree().quit())
	# starting over over a saved game asks first
	confirm = VBoxContainer.new(); confirm.visible = false; confirm.add_theme_constant_override("separation", 10)
	confirm.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	confirm.offset_left = 90; confirm.offset_top = -120; confirm.offset_right = 760; confirm.offset_bottom = 120
	root.add_child(confirm)
	_text(confirm, "Start over?", 40, PAPER, font_logo)
	_text(confirm, "Your money, gear, cooler, journal and story go back to the start.", 18, Color(PAPER, 0.85))
	_button(confirm, "Keep my game", true, func(): confirm.visible = false; box.visible = true; first.grab_focus())
	_button(confirm, "Start over", false, func(): _go(true))
	# the version, bottom left, and the fonts' credit
	var foot := Label.new()
	foot.text = "v%s  ·  Fonts: Lilita One and Atkinson Hyperlegible (SIL OFL)" % version()
	foot.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	foot.offset_left = 90; foot.offset_top = -44; foot.offset_bottom = -20; foot.offset_right = 900
	foot.add_theme_font_size_override("font_size", 14)
	foot.add_theme_color_override("font_color", Color(PAPER, 0.6))
	root.add_child(foot)
	var ver := _text(root, "v" + version(), 22, SUN, font_bold)
	ver.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	ver.offset_left = -200; ver.offset_right = -30; ver.offset_top = 22; ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	# slide the menu in
	box.modulate.a = 0.0
	box.position.x -= 30
	var tw := create_tween().set_parallel()
	tw.tween_property(box, "modulate:a", 1.0, 0.6).set_delay(0.2)
	tw.tween_property(box, "position:x", box.position.x + 30, 0.6).set_delay(0.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	first.grab_focus.call_deferred()
	if menu: menu.closed.connect(_menu_closed)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## The camera that drifts round the pond while the title is up.
func setup_camera(parent: Node3D, at: Vector3) -> void:
	centre = at
	cam = Camera3D.new(); cam.fov = 55.0
	parent.add_child(cam)
	_place()
	cam.make_current()

func _place() -> void:
	cam.global_position = centre + Vector3(cos(ang) * 30.0, 11.0, sin(ang) * 30.0)
	cam.look_at(centre + Vector3(0, 1.0, 0), Vector3.UP)

func _process(dt: float) -> void:
	if cam == null: return
	ang += dt * 0.035
	_place()

func _text(parent: Control, s: String, sz: int, col: Color, f: Font = null) -> Label:
	var l := Label.new(); l.text = s
	if f: l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	parent.add_child(l)
	return l

func _button(parent: Control, s: String, hot: bool, cb: Callable) -> Button:
	var b := Button.new(); b.text = s; b.focus_mode = Control.FOCUS_ALL
	b.custom_minimum_size = Vector2(300, 48); b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_override("font", font_bold); b.add_theme_font_size_override("font_size", 22)
	var n := StyleBoxFlat.new(); n.bg_color = CORAL if hot else Color("#2b7ea6"); n.set_corner_radius_all(8)
	n.content_margin_left = 18; n.content_margin_right = 18; n.content_margin_top = 8; n.content_margin_bottom = 8
	var h := n.duplicate(); h.bg_color = n.bg_color.lightened(0.15)
	var fo := h.duplicate(); fo.border_color = Color("#f6c86d"); fo.set_border_width_all(3)
	b.add_theme_stylebox_override("normal", n); b.add_theme_stylebox_override("hover", h); b.add_theme_stylebox_override("pressed", h)
	b.add_theme_stylebox_override("focus", fo)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.pressed.connect(func(): Sound.play("ui_click", -6.0, 0.0); cb.call())
	parent.add_child(b)
	return b

func _menu_closed() -> void:
	if box and box.visible and first: first.grab_focus()

func _ask_new() -> void:
	box.visible = false; confirm.visible = true
	(confirm.get_child(2) as Button).grab_focus()

func _go(new_game: bool) -> void:
	for b in [box, confirm]: for c in b.get_children(): if c is Button: c.disabled = true
	var fade := ColorRect.new(); fade.color = Color(DEEP, 0.0); fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(fade)
	var tw := create_tween()
	tw.tween_property(fade, "color:a", 1.0, 0.35)
	tw.tween_callback(func():
		for c in get_children(): if c != fade: c.queue_free()
		if cam: cam.queue_free(); cam = null
		closed.emit(new_game))
	tw.tween_property(fade, "color:a", 0.0, 0.5)
	tw.tween_callback(queue_free)
