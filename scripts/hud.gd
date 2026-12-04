class_name Hud
extends CanvasLayer
## On-screen bits: the clock and bait, what to press, messages, the cast power meter, the fight meter
## (tension and how close the fish is), the catch card with the fish's 3D model, the journal, help and Lou's shop.

var fishing: Fishing
var lous: Lous
var guards: Guards
var goals: Label
var shop: Shop
var top: Label
var prompt: Label
var msg: Label
var msg_t := 0.0
var meter: Control
var card: PanelContainer
var card_vp: SubViewport
var card_pivot: Node3D
var card_title: Label
var card_body: Label
var help: PanelContainer
var journal: PanelContainer
var journal_text: Label
var font_big := 30

func _ready() -> void:
	var root := Control.new(); root.set_anchors_preset(Control.PRESET_FULL_RECT); root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	top = _label(root, 20); top.position = Vector2(18, 12)
	prompt = _label(root, 22)
	prompt.anchor_left = 0; prompt.anchor_right = 1; prompt.anchor_top = 1; prompt.anchor_bottom = 1
	prompt.offset_left = 0; prompt.offset_right = 0; prompt.offset_top = -52; prompt.offset_bottom = -18
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg = _label(root, 26)
	msg.anchor_left = 0.5; msg.anchor_right = 0.5; msg.offset_left = -500; msg.offset_right = 500; msg.offset_top = 70; msg.offset_bottom = 160
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	meter = Control.new(); meter.set_anchors_preset(Control.PRESET_FULL_RECT); meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	meter.draw.connect(_draw_meter); root.add_child(meter)
	_build_card(root)
	help = _panel(root, "Controls\n\nWASD / left stick   walk (Shift to run)\nMouse / right stick   look around (click to grab the mouse, Esc to let go)\nScroll   zoom\n\nF / Space / A   cast, then cast again at the right power\n    WASD while aiming   move the cast marker\n    Hold F   reel in · A / D   twitch the lure\n    Strike (F) when the bobber goes under\n    In the fight: hold F to reel, ease off when it jumps or runs,\n    A / D to pull against it, F to lift it out at the end\nBackspace   reel your line in\nB   switch bait\nF at Lou's counter   sell your catch, buy gear, Lou's orders and the story\nK   launch or land your kayak or skiff at a canal, the river or the bay\n    (Lou sells the kayak, the marina on the bay sells the skiff)\nGuards: stay out of their yellow cones. Bushes hide you; a disguise from Lou's\n    gets you past some by day. Fishing in front of them gives you away.\nJ   journal · H   this help\nF10 twice   start a new game (the game saves by itself)")
	help.visible = true
	get_tree().create_timer(14.0).timeout.connect(func(): help.visible = false)
	journal = _panel(root, "")
	journal_text = journal.get_child(0)
	journal.visible = false
	goals = _label(root, 18)
	goals.anchor_left = 1; goals.anchor_right = 1; goals.offset_left = -620; goals.offset_right = -18; goals.offset_top = 12
	goals.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; goals.add_theme_color_override("font_color", Color("#ffe3a3"))
	shop = Shop.new(); root.add_child(shop)

func _label(parent: Control, size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

func _panel(parent: Control, text: String) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new(); sb.bg_color = Color(0.06, 0.1, 0.13, 0.85); sb.set_corner_radius_all(10); sb.set_content_margin_all(18)
	p.add_theme_stylebox_override("panel", sb)
	p.set_anchors_preset(Control.PRESET_TOP_RIGHT); p.position = Vector2(-560, 16); p.size = Vector2(540, 0)
	p.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := Label.new(); l.text = text; l.add_theme_font_size_override("font_size", 16); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	p.add_child(l)
	parent.add_child(p)
	return p

func _build_card(root: Control) -> void:
	card = PanelContainer.new()
	var sb := StyleBoxFlat.new(); sb.bg_color = Color("#f4efe4"); sb.set_corner_radius_all(14); sb.set_content_margin_all(16)
	sb.border_color = Color("#2b7ea6"); sb.set_border_width_all(4)
	card.add_theme_stylebox_override("panel", sb)
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.custom_minimum_size = Vector2(520, 0)
	card.position = Vector2(-260, -250)
	var vb := VBoxContainer.new(); card.add_child(vb)
	card_title = Label.new(); card_title.add_theme_font_size_override("font_size", 30); card_title.add_theme_color_override("font_color", Color("#1d3b4f"))
	card_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; vb.add_child(card_title)
	var svc := SubViewportContainer.new(); svc.stretch = true; svc.custom_minimum_size = Vector2(488, 240); vb.add_child(svc)
	card_vp = SubViewport.new(); card_vp.own_world_3d = true; card_vp.transparent_bg = true; card_vp.msaa_3d = Viewport.MSAA_4X; svc.add_child(card_vp)
	var cam := Camera3D.new(); cam.position = Vector3(0, 0.15, 2.4); cam.fov = 40; card_vp.add_child(cam)
	var light := DirectionalLight3D.new(); light.rotation = Vector3(-0.7, 0.5, 0); light.light_energy = 1.4; card_vp.add_child(light)
	var env := WorldEnvironment.new(); var e := Environment.new(); e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.85, 0.88, 0.9); e.ambient_light_energy = 0.7; e.background_mode = Environment.BG_CLEAR_COLOR
	env.environment = e; card_vp.add_child(env)
	card_pivot = Node3D.new(); card_vp.add_child(card_pivot)
	card_body = Label.new(); card_body.add_theme_font_size_override("font_size", 19); card_body.add_theme_color_override("font_color", Color("#1d3b4f"))
	card_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; card_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(card_body)
	card.visible = false
	root.add_child(card)

func card_open() -> bool: return card.visible

func show_catch(c: Dictionary) -> void:
	for ch in card_pivot.get_children(): ch.queue_free()
	var m := FishModels.make(c.n, 1.7)
	card_pivot.add_child(m)
	card_pivot.rotation = Vector3.ZERO
	var title: String = c.n
	if c.legend: title = "★ LEGEND ★\n" + title
	card_title.text = title
	var lines := []
	if c.junk: lines.append("Junk. Worth %s." % Game.money(c.value))
	else:
		lines.append("%s lb · %d in" % [_lb(c.w), int(round(FishModels.length_in(c.w)))])
		lines.append("Worth %s at Lou's" % Game.money(c.value))
	if c.record and not c.junk: lines.append("New personal best!")
	if String(c.note) != "": lines.append(String(c.note))
	lines.append("\nCaught at %s" % Game.spots.get(int(c.spot), { "name": "?" }).name)
	if c.release: lines.append("[F] Let it go")
	elif Game.cooler_full(): lines.append("Your cooler's full.  [F] Let it go")
	else: lines.append("[F] Into the cooler (%d/%d)    [Backspace] Let it go" % [Game.S.cooler.size() + 1, Game.S.cooler_cap])
	card_body.text = "\n".join(lines)
	(card.get_theme_stylebox("panel") as StyleBoxFlat).border_color = Color("#d9a521") if c.legend else Color("#2b7ea6")
	card.visible = true

func close_card() -> void: card.visible = false

static func _lb(w: float) -> String: return ("%.2f" % w) if w < 3 else ("%.1f" % w)

func say(text: String, secs := 3.5) -> void:
	msg.text = text; msg_t = secs

func toggle_help() -> void: help.visible = not help.visible; journal.visible = false
func toggle_journal() -> void:
	journal.visible = not journal.visible; help.visible = false
	var lines := ["Journal  ·  %d caught, worth %s\n" % [Game.S.caught, Game.money(Game.S.worth)]]
	var names: Array = Game.S.journal.keys(); names.sort()
	for n in names:
		var j: Dictionary = Game.S.journal[n]
		lines.append("%s%s   ×%d   best %s lb" % ["★ " if j.legend else "", n, j.n, _lb(j.w)])
	if names.is_empty(): lines.append("Nothing yet. Go catch something!")
	journal_text.text = "\n".join(lines)

func _process(dt: float) -> void:
	msg_t -= dt
	msg.modulate.a = clampf(msg_t, 0.0, 1.0)
	if card.visible: card_pivot.rotation.y += dt * 0.8
	var spot_name := ""
	if fishing.player and fishing.near_water():
		var p := fishing.ppos()
		var best := 9.0
		for dy in range(-3, 4):
			for dx in range(-3, 4):
				var q := Vector2(floori(p.x) + dx + 0.5, floori(p.y) + dy + 0.5)
				var r := fishing.region_at(q)
				if r and fishing.is_water(q) and q.distance_to(p) < best: best = q.distance_to(p); spot_name = Game.spots.get(r, { "name": "" }).name
	if lous and lous.inside(fishing.ppos()): spot_name = "Lou's Bait & Tackle"
	top.text = "%s · Day %d\nBait: %s\nCash: %s · Cooler: %d/%d%s" % [Game.clock_text(), Game.S.day, Game.bait_name(), Game.money(Game.S.cash), Game.S.cooler.size(), Game.S.cooler_cap, ("\n" + spot_name) if spot_name != "" else ""]
	var s := fishing.state
	match s:
		"idle": prompt.text = _idle_prompt()
		"power": prompt.text = "[F] Cast when the ring is green    [WASD] Move the marker    [Backspace] Stop"
		"wait", "tap", "nibble", "fake": prompt.text = "Watch the bobber…    [Hold F] Reel    [A][D] Twitch    [Backspace] Reel in"
		"bite": prompt.text = "STRIKE! [F]"
		"reel": prompt.text = "[Hold F] Reel    [A][D] Pull against it    Keep the tension in the band"
		"lift": prompt.text = "LIFT IT OUT! [F]"
	if card.visible or shop.visible: prompt.text = ""
	# the story and Lou's order, top right
	var gl := []
	var g := Story.goal_text()
	if g != "": gl.append(g)
	var o = Game.cur_order()
	if o != null: gl.append("Lou's order: done ✓" if Game.S.order.done else "Lou wants: %s (%d/%d)" % [o.s, mini(Game.order_matches().size(), int(o.count)), int(o.count)])
	goals.text = "\n".join(gl)
	goals.visible = not help.visible and not journal.visible
	meter.queue_redraw()

## What you can do standing (or floating) here.
func _idle_prompt() -> String:
	var pl: Player = fishing.player
	var p := fishing.ppos()
	if lous and lous.at_counter(p): return "[F] Talk to Lou"
	if not pl.in_boat() and p.distance_to(Boats.MARINA_DOOR) < 1.5: return "[F] Marina counter"
	var k := ""
	if pl.in_boat():
		if pl.beach_spot() != null: k = "    [K] Get out"
	else:
		var l = pl.launch_spot()
		if l != null: k = "    [K] " + ("Launch the kayak" if l[1] == "kayak" else "Get in the skiff")
		else:
			var f = pl.fetch_spot()
			if f != null: k = "    [K] Have your %s brought here (%s)" % [f[1], Game.money(f[2])]
	if fishing.near_water(): return "[F] Cast    [B] Bait" + k + "    [H] Help"
	return k.strip_edges()

func _draw_meter() -> void:
	var vs := meter.get_viewport_rect().size
	var f := fishing
	# someone's noticed you: a ring that fills up, then you're busted
	if guards and guards.detect > 0.02 and not shop.visible:
		var c := Vector2(vs.x / 2, 150)
		meter.draw_circle(c, 30, Color("#fbf3e2"))
		meter.draw_arc(c, 30, 0, TAU, 40, Color("#22313a"), 4)
		var pts := PackedVector2Array([c])
		for i in 25: pts.append(c + Vector2.from_angle(-PI / 2 + TAU * guards.detect * i / 24.0) * 25)
		if pts.size() >= 3: meter.draw_colored_polygon(pts, Color("#e2583e") if guards.detect > 0.6 else Color("#f2b134"))
		meter.draw_string(ThemeDB.fallback_font, c + Vector2(-30, 12), "!" if guards.detect > 0.6 else "?", HORIZONTAL_ALIGNMENT_CENTER, 60, 34, Color("#22313a"))
		if guards.detect_by != null: meter.draw_string(ThemeDB.fallback_font, c + Vector2(-200, 58), "%s has seen you" % guards.detect_by.who, HORIZONTAL_ALIGNMENT_CENTER, 400, 18)
	if f.state == "power":
		var w := 360.0
		var r := Rect2(vs.x / 2 - w / 2, vs.y - 120, w, 22)
		meter.draw_rect(r.grow(3), Color(0, 0, 0, 0.6))
		meter.draw_rect(r, Color(0.2, 0.25, 0.3))
		var g0 := r.position.x + (f.green - f.SWEET) * w
		meter.draw_rect(Rect2(g0, r.position.y, f.SWEET * 2 * w, r.size.y), Color("#8fd19e"))
		var x := r.position.x + f.power * w
		meter.draw_rect(Rect2(x - 3, r.position.y - 6, 6, r.size.y + 12), Color.WHITE)
		meter.draw_string(ThemeDB.fallback_font, r.position + Vector2(0, -10), "Power", HORIZONTAL_ALIGNMENT_LEFT, -1, 18)
	elif f.state == "reel" or f.state == "lift":
		var w := 420.0
		var r := Rect2(vs.x / 2 - w / 2, vs.y - 130, w, 20)
		meter.draw_rect(r.grow(3), Color(0, 0, 0, 0.6))
		meter.draw_rect(r, Color(0.2, 0.25, 0.3))
		meter.draw_rect(Rect2(r.position.x + f.BAND[0] * w, r.position.y, (f.BAND[1] - f.BAND[0]) * w, r.size.y), Color(0.56, 0.82, 0.62, 0.55))
		var tc := Color("#e2583e") if f.tension > f.BAND[1] else Color.WHITE
		var x := r.position.x + clampf(f.tension, 0, 1) * w
		meter.draw_rect(Rect2(x - 3, r.position.y - 5, 6, r.size.y + 10), tc)
		meter.draw_string(ThemeDB.fallback_font, r.position + Vector2(0, -8), "Tension", HORIZONTAL_ALIGNMENT_LEFT, -1, 16)
		var p := Rect2(r.position.x, r.position.y + 34, w, 12)
		meter.draw_rect(p.grow(2), Color(0, 0, 0, 0.6))
		meter.draw_rect(Rect2(p.position, Vector2(clampf(f.progress, 0, 1) * w, p.size.y)), Color("#f6c86d"))
		meter.draw_string(ThemeDB.fallback_font, p.position + Vector2(w + 8, 11), "Line in", HORIZONTAL_ALIGNMENT_LEFT, -1, 14)
		var note := f.fight_note()
		if not note.is_empty():
			meter.draw_string(ThemeDB.fallback_font, Vector2(vs.x / 2 - 220, r.position.y - 34), note[0], HORIZONTAL_ALIGNMENT_CENTER, 440, 26, Color("#ffcf6e") if note[1] else Color.WHITE)
