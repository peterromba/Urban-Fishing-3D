class_name Shop
extends PanelContainer
## Lou's counter, from the 2D game's shop: the Sell tab (everything in your cooler, one at a time or all
## at once) and the Gear tab (rods, baits and a bigger cooler). The first time in, Lou tells you which
## bait catches what. Works with the mouse, or the arrows / stick and Enter / A.

signal closed

const BAIT_TIP := "\"Worms catch a bit of everything. Bread for mullet, tilapia and koi. Hot dogs for catfish. Lures for bass. Live shrimp for snook, tarpon and redfish. Press B to switch.\""
const HELLO := ["What'd you catch?", "Wipe your feet.", "Back again?", "Don't touch the shrimp.", "Tell me it's a big one."]

var tab := "sell"
var hello := ""
var last_sale := 0
var list: VBoxContainer
var body: VBoxContainer

func _ready() -> void:
	var sb := StyleBoxFlat.new(); sb.bg_color = Color("#f4efe4"); sb.set_corner_radius_all(14); sb.set_content_margin_all(18)
	sb.border_color = Color("#e2583e"); sb.set_border_width_all(4)
	add_theme_stylebox_override("panel", sb)
	anchor_left = 0.5; anchor_right = 0.5; anchor_top = 0.5; anchor_bottom = 0.5
	offset_left = -330; offset_right = 330; offset_top = -290; offset_bottom = 290
	grow_horizontal = Control.GROW_DIRECTION_BOTH; grow_vertical = Control.GROW_DIRECTION_BOTH
	body = VBoxContainer.new(); body.add_theme_constant_override("separation", 8); add_child(body)
	visible = false

func open() -> void:
	hello = HELLO.pick_random()
	if not Game.S.bait_tip:
		tab = "tip"; Game.S.bait_tip = true
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Sound.play("bell", -6.0)
	_draw()

func close() -> void:
	visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if tab == "tip": tab = "sell"
	closed.emit()

func _unhandled_input(e: InputEvent) -> void:
	if not visible: return
	if e.is_action_pressed("pause") or e.is_action_pressed("cancel"):
		close(); get_viewport().set_input_as_handled()

# ---------- drawing ----------
func _label(text: String, size: int, col := Color("#1d3b4f"), parent: Control = null) -> Label:
	var l := Label.new(); l.text = text; l.add_theme_font_size_override("font_size", size); l.add_theme_color_override("font_color", col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	(parent if parent else body).add_child(l)
	return l

func _button(text: String, on: Callable, enabled := true, hot := false, parent: Control = null) -> Button:
	var b := Button.new(); b.text = text; b.disabled = not enabled; b.focus_mode = Control.FOCUS_ALL
	b.add_theme_font_size_override("font_size", 18)
	var n := StyleBoxFlat.new(); n.bg_color = Color("#e2583e") if hot else Color("#2b7ea6"); n.set_corner_radius_all(8); n.set_content_margin_all(8)
	var h := n.duplicate(); h.bg_color = n.bg_color.lightened(0.15)
	var f := n.duplicate(); f.bg_color = n.bg_color.lightened(0.15); f.border_color = Color("#f6c86d"); f.set_border_width_all(3)
	var d := n.duplicate(); d.bg_color = Color("#b9b5ab")
	b.add_theme_stylebox_override("normal", n); b.add_theme_stylebox_override("hover", h); b.add_theme_stylebox_override("pressed", h)
	b.add_theme_stylebox_override("focus", f); b.add_theme_stylebox_override("disabled", d)
	b.add_theme_color_override("font_color", Color.WHITE); b.add_theme_color_override("font_disabled_color", Color("#f4efe4"))
	b.pressed.connect(on)
	(parent if parent else body).add_child(b)
	return b

func _draw() -> void:
	for c in body.get_children(): body.remove_child(c); c.queue_free()
	var S := Game.S
	_label("LOU'S BAIT & TACKLE · SINCE 1977", 15, Color("#e2583e"))
	var first: Button = null
	if tab == "tip":
		# the first time in: Lou's bait lesson
		_label("\"First time? Listen up.\"", 28)
		_label("Lou taps the bait chart behind the counter. \"Every fish wants something different. Put the wrong thing on and you'll sit there all day.\"", 18)
		_label(BAIT_TIP, 18, Color("#5a4a3a"))
		_label("You start with worms. Lou sells the rest in the Gear tab.", 16, Color("#6b6f74"))
		var sp := Control.new(); sp.size_flags_vertical = Control.SIZE_EXPAND_FILL; body.add_child(sp)
		first = _button("Into the shop", func(): tab = "sell"; _draw(), true, true)
		_focus.call_deferred(first)
		return
	_label("\"%s\"" % hello, 28)
	var tabs := HBoxContainer.new(); tabs.add_theme_constant_override("separation", 8); body.add_child(tabs)
	var tsell := _button("Sell", func(): tab = "sell"; _draw(), true, tab == "sell", tabs)
	var tgear := _button("Gear", func(): tab = "gear"; _draw(), true, tab == "gear", tabs)
	var scroll := ScrollContainer.new(); scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL; scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	list = VBoxContainer.new(); list.size_flags_horizontal = Control.SIZE_EXPAND_FILL; list.add_theme_constant_override("separation", 6); scroll.add_child(list)
	if tab == "sell":
		if S.cooler.is_empty():
			_label(("Sold for %s. " % Game.money(last_sale) if last_sale else "") + "Your cooler is empty. Lou buys anything with fins, and some things without.", 18, Color("#1d3b4f"), list)
		else:
			var total := 0
			for c in S.cooler: total += int(c.value)
			for c in S.cooler:
				var cc: Dictionary = c
				var b := _row(c.n + (" ★" if c.legend else ""), "%s lb · %s" % [Hud._lb(c.w), Game.spots.get(int(c.spot), { "name": "?" }).name], "Sell for " + Game.money(c.value), func(): _sell_one(cc), true)
				if first == null: first = b
			var all := _button("Sell everything for " + Game.money(total), _sell_all, true, true, list)
			if first == null: first = all
		_label("Lou pays the same every day.", 15, Color("#6b6f74"), list)
	else:
		_label("Lou's bait chart: " + BAIT_TIP.trim_prefix("\"").trim_suffix("\""), 15, Color("#6b6f74"), list)
		for g in Game.gear:
			var gd: Dictionary = g
			var owned := Game.owns(g)
			var locked := Game.locked(g)
			var btn := "Owned" if owned else "Needs a better rod" if locked else Game.money(g.price)
			var name: String = g.n + (" (%d now)" % S.cooler_cap if g.id == "cooler" else "")
			var b := _row(name, g.ds, btn, func(): _buy(gd), not owned and not locked and S.cash >= int(g.price))
			if first == null and not b.disabled: first = b
		_label("Your rod: %s." % Game.rod().name, 15, Color("#6b6f74"), list)
	var foot := HBoxContainer.new(); foot.add_theme_constant_override("separation", 18); body.add_child(foot)
	_label("Cash %s    Cooler %d/%d" % [Game.money(S.cash), S.cooler.size(), S.cooler_cap], 20, Color("#1d3b4f"), foot).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var back := _button("Back to the shop floor  [Esc]", close, true, true, foot)
	if first == null: first = tsell if tab != "sell" else tgear
	_focus.call_deferred(first)
	last_sale = 0

func _focus(b: Button) -> void:
	if is_instance_valid(b) and b.is_inside_tree(): b.grab_focus()

## One line of a list: a name, a smaller description under it, and the button on the right.
func _row(name: String, desc: String, btn: String, on: Callable, enabled: bool) -> Button:
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 10); list.add_child(row)
	var col := VBoxContainer.new(); col.size_flags_horizontal = Control.SIZE_EXPAND_FILL; col.add_theme_constant_override("separation", 0); row.add_child(col)
	_label(name, 19, Color("#1d3b4f"), col)
	_label(desc, 14, Color("#6b6f74"), col)
	var b := _button(btn, on, enabled, false, row)
	b.custom_minimum_size = Vector2(150, 0)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return b

# ---------- buying and selling ----------
func _sell_one(c: Dictionary) -> void:
	var v := Game.sell(c)
	if v > 0: Sound.play("cash", -4.0)
	last_sale = v
	Game.save_game()
	_draw()

func _sell_all() -> void:
	var v := Game.sell_all()
	if v > 0: Sound.play("cash", -4.0)
	last_sale = v
	Game.save_game()
	_draw()

func _buy(g: Dictionary) -> void:
	if Game.buy(g): Sound.play("cash", -4.0)
	Game.save_game()
	_draw()
