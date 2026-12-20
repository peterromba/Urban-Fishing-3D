class_name Hud
extends CanvasLayer
## On-screen bits: the clock and bait, what to press, messages, the cast power meter, the fight meter
## (tension and how close the fish is), the catch card with the fish's 3D model, the journal, help and Lou's shop.

var fishing: Fishing
var lous: Lous
var guards: Guards
var goals: Label
var shop: Shop
var map: MapView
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
var journal_page := 0    # 0 the fish, 1 the Gazette
# the Gazette pop-up: a strip of newsprint under the goals, one headline at a time
var toast: PanelContainer
var toast_mast: Label
var toast_head: Label
var toast_q: Array = []
var toast_t := 0.0
var font_big := 30
var cpm := 0.0         # the Geiger counter's reading, 0 when you don't have one
var geiger_dir := NAN  # in the storm drains: which way the strongest reading is (tile-plane angle), or NAN

func _ready() -> void:
	var root := Control.new(); root.set_anchors_preset(Control.PRESET_FULL_RECT); root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	top = _label(root, 20); top.position = Vector2(18, 12)
	prompt = _label(root, 22)
	prompt.anchor_left = 0; prompt.anchor_right = 1; prompt.anchor_top = 1; prompt.anchor_bottom = 1
	prompt.offset_left = 0; prompt.offset_right = 0; prompt.offset_top = -52; prompt.offset_bottom = -18
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg = _label(root, 26)
	msg.anchor_left = 0.5; msg.anchor_right = 0.5; msg.offset_left = -500; msg.offset_right = 500; msg.offset_top = 150; msg.offset_bottom = 240
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	meter = Control.new(); meter.set_anchors_preset(Control.PRESET_FULL_RECT); meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	meter.draw.connect(_draw_meter); root.add_child(meter)
	_build_card(root)
	help = _panel(root, "Controls\n\nWASD / left stick   walk (Shift to run)\nMouse / right stick   look around (click to grab the mouse, Esc to let go)\nScroll   zoom\n\nF / Space / A   cast, then cast again at the right power\n    WASD while aiming   move the cast marker\n    Hold F   reel in · A / D   twitch the lure\n    Strike (F) when the bobber goes under\n    In the fight: hold F to reel, ease off when it jumps or runs,\n    A / D to pull against it, F to lift it out at the end\nBackspace   reel your line in\nB   switch bait\nF at Lou's counter   sell your catch, buy gear, Lou's orders and the story\nK   launch or land your kayak or skiff at a canal, the river or the bay\n    (Lou sells the kayak, the marina on the bay sells the skiff)\nF on a manhole cover (with Lou's pry bar)   fish the sewer from the street\nThe storm drain grate needs a flashlight and waders from Lou's\nThe hatch in front of it goes down to the storm drains at night (pry bar too)\nGuards: stay out of their yellow cones. Bushes hide you; a disguise from Lou's\n    gets you past some by day. Fishing in front of them gives you away.\nJ   journal (again for the Gazette, again for the Wall of Fame) · M   map\nC   camera lock (the camera follows behind you) · H   this help\nF10 twice   start a new game (the game saves by itself)")
	help.visible = false   # the Controls page in the menu (H) took over from this
	journal = _panel(root, "")
	journal_text = journal.get_child(0)
	journal.visible = false
	goals = _label(root, 18)
	goals.anchor_left = 1; goals.anchor_right = 1; goals.offset_left = -620; goals.offset_right = -18; goals.offset_top = 12
	goals.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; goals.add_theme_color_override("font_color", Color("#ffe3a3"))
	shop = Shop.new(); root.add_child(shop)
	_build_toast(root)
	Game.news.connect(func(text: String, mast: String): toast_q.append([text, mast]))
	map = MapView.new(); root.add_child(map)

func _build_toast(root: Control) -> void:
	toast = PanelContainer.new()
	var sb := StyleBoxFlat.new(); sb.bg_color = Color("#f4efe4"); sb.border_color = Color("#1d3b4f"); sb.set_border_width_all(2)
	sb.set_corner_radius_all(6); sb.content_margin_left = 14; sb.content_margin_right = 14; sb.content_margin_top = 8; sb.content_margin_bottom = 10
	sb.shadow_color = Color(0, 0, 0, 0.3); sb.shadow_size = 6
	toast.add_theme_stylebox_override("panel", sb)
	toast.anchor_left = 1; toast.anchor_right = 1; toast.offset_left = -400; toast.offset_right = -18; toast.offset_top = 104
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 4); toast.add_child(v)
	toast_mast = Label.new(); toast_mast.add_theme_font_size_override("font_size", 12); toast_mast.add_theme_color_override("font_color", Color("#e2583e")); v.add_child(toast_mast)
	var rule := ColorRect.new(); rule.color = Color("#1d3b4f"); rule.custom_minimum_size = Vector2(0, 2); v.add_child(rule)
	toast_head = Label.new(); toast_head.add_theme_font_size_override("font_size", 19); toast_head.add_theme_color_override("font_color", Color("#1d3b4f"))
	toast_head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; toast_head.custom_minimum_size = Vector2(350, 0); v.add_child(toast_head)
	toast.visible = false
	root.add_child(toast)

## One Gazette headline at a time, for six seconds each, sliding in from the right.
func _update_toast(dt: float) -> void:
	toast_t -= dt
	if toast_t <= 0.0 and not toast_q.is_empty():
		var n: Array = toast_q.pop_front()
		toast_head.text = n[0]; toast_mast.text = n[1]; toast_t = 6.0
		Sound.play("ui_click", -10.0)
	toast.visible = toast_t > 0.0 and not shop.visible and not card.visible and not journal.visible
	var k := clampf(minf(6.0 - toast_t, toast_t) * 3.0, 0.0, 1.0)
	toast.modulate.a = k
	toast.offset_left = -400 + (1.0 - k) * 60.0; toast.offset_right = -18 + (1.0 - k) * 60.0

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
	var m := FishModels.make(c.n, 2.3)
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
	if Game.S.gear.has("camera") and not c.junk: lines.append("Snap! You got a photo for the regulars at Lou's.")
	lines.append("\nCaught at %s" % Game.spots.get(int(c.spot), { "name": "?" }).name)
	if c.release: lines.append("[Enter] Let it go")
	elif Game.cooler_full(): lines.append("Your cooler's full.  [Enter] Let it go")
	else: lines.append("[Enter] Into the cooler (%d/%d)    [Backspace] Let it go" % [Game.S.cooler.size() + 1, Game.S.cooler_cap])
	card_body.text = Touch.k("\n".join(lines))
	(card.get_theme_stylebox("panel") as StyleBoxFlat).border_color = Color("#d9a521") if c.legend else Color("#2b7ea6")
	card.visible = true

func close_card() -> void: card.visible = false

static func _lb(w: float) -> String: return ("%.2f" % w) if w < 3 else ("%.1f" % w)

func say(text: String, secs := 3.5) -> void:
	msg.text = Touch.k(text); msg_t = secs

func toggle_help() -> void: help.visible = not help.visible; journal.visible = false
## J: the fish you've caught, J again: the Gazette, again: Lou's Wall of Fame, again: closed.
func toggle_journal() -> void:
	help.visible = false
	if not journal.visible: journal.visible = true; journal_page = 0
	elif journal_page < 2: journal_page += 1
	else: journal.visible = false; return
	if journal_page == 2:
		journal_text.text = Touch.k("\n".join(Story.fame_lines() + ["\n[J] close"]))
		return
	if journal_page == 1:
		var g := ["THE PORT MULLET GAZETTE\n"]
		for n in Game.S.news.slice(0, 12): g.append("Day %d   %s" % [int(n.day), n.text])
		if Game.S.news.is_empty(): g.append("Nothing newsworthy yet. Give it time.")
		g.append("\n[J] Lou's Wall of Fame")
		journal_text.text = Touch.k("\n".join(g))
		return
	var lines := ["Journal  ·  %d caught, worth %s\n" % [Game.S.caught, Game.money(Game.S.worth)]]
	var names: Array = Game.S.journal.keys(); names.sort()
	for n in names:
		var j: Dictionary = Game.S.journal[n]
		lines.append("%s%s   ×%d   best %s lb" % ["★ " if j.legend else "", n, j.n, _lb(j.w)])
	if names.is_empty(): lines.append("Nothing yet. Go catch something!")
	lines.append("\n[J] the Gazette")
	journal_text.text = Touch.k("\n".join(lines))

func _process(dt: float) -> void:
	msg_t -= dt
	msg.modulate.a = clampf(msg_t, 0.0, 1.0)
	if card.visible: card_pivot.rotation.y += dt * 0.8
	_update_toast(dt)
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
	if Drain.inside(fishing.ppos()): spot_name = "Storm Drain"
	top.text = "%s · Day %d · %s\nBait: %s\nCash: %s · Cooler: %d/%d · Rep %d (%s)%s" % [Game.clock_text(), Game.S.day, Weather.label(), Game.bait_name(), Game.money(Game.S.cash), Game.S.cooler.size(), Game.S.cooler_cap, int(Game.S.rep), Game.rep_title(), ("\n" + spot_name) if spot_name != "" else ""]
	var s := fishing.state
	match s:
		"idle": prompt.text = _idle_prompt()
		"power": prompt.text = "[F] Cast when the ring is green    [WASD] Move the marker    [Backspace] Stop"
		"wait", "tap", "nibble", "fake": prompt.text = "Watch the %s…    [Hold F] Reel    [A][D] %s    [Backspace] Reel in" % ["lure" if Crafting.is_lure(Game.S.bait) else "bobber", {"popper": "Pop it", "jig": "Hop it", "spoon": "Twitch it"}.get(Game.S.bait, "Twitch")]
		"bite": prompt.text = "STRIKE! [F]"
		"reel": prompt.text = "[Hold F] Reel, keep the needle in the green    [A][D] Steer the fish back to the middle"
		"lift": prompt.text = "LIFT IT OUT! [F]"
	prompt.text = Touch.k(prompt.text)
	if card.visible or shop.visible: prompt.text = ""
	# the story and Lou's order, top right
	var gl := []
	var g := Story.goal_text()
	if g != "": gl.append(g)
	var tc := Story.tour_chip()
	if tc != "": gl.append(tc)
	var kt := Game.tide_chip()
	if kt != "": gl.append(kt)
	var o = Game.cur_order()
	if o != null and Town.level == 0: gl.append("Lou's order: done ✓" if Game.S.order.done else "Lou wants: %s (%d/%d)" % [o.s, mini(Game.order_matches().size(), int(o.count)), int(o.count)])
	goals.text = "\n".join(gl)
	goals.visible = not help.visible and not journal.visible
	# keep clear of a phone's notch or camera hole
	top.position.x = 18 + Touch.inset_l; goals.offset_right = -18 - Touch.inset_r
	meter.queue_redraw()

## The fight panel, as in the 2D game: what the fish is doing, then three gauges. TENSION (keep the needle
## in the green), REELED IN (or, at the end, how long you've got to lift it out) and FISH RUN: where the fish
## has swung the line, left or right. Out in the red it strains the line, and all the way out it runs the line
## sideways, so pull the other way (A / D) to steer it back to the middle, where you reel in fastest.
func _draw_fight(vs: Vector2, f: Fishing) -> void:
	var font := ThemeDB.fallback_font
	var ink := Color("#22313a")
	var muted := Color("#6b6f74")
	var coral := Color("#e2583e")
	var w := 520.0
	var box := Rect2(vs.x / 2 - w / 2, vs.y - 196, w, 140)
	meter.draw_rect(box, Color("#fbf3e2"))
	meter.draw_rect(box, ink, false, 3)
	var title := "Something HUGE is on!" if f.fish.pull > 0.85 else "Something big is on!" if f.fish.pull > 0.55 else "Fish on!"
	var slipping: bool = f.strain > 0 and f.tension >= 1.0
	var urgent := slipping
	var note: Array = f.fight_note()
	if slipping: title = "DRAG SLIPPING! Ease off!"
	elif not note.is_empty(): title = note[0]; urgent = note[1]
	elif absf(f.ang) > 0.55: title = "It's pulling the line %s! Pull %s" % (["right", "◀ left (A)"] if f.ang > 0 else ["left", "right (D) ▶"]); urgent = true
	meter.draw_string(font, box.position + Vector2(0, 26), title, HORIZONTAL_ALIGNMENT_CENTER, w, 20, coral if urgent else ink)
	var rows := [["TENSION", 40], ["REELED IN", 70], ["FISH RUN", 100]]
	for row in rows:
		var y: float = box.position.y + row[1]
		meter.draw_string(font, Vector2(box.position.x + 16, y + 15), row[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, muted)
		var r := Rect2(box.position.x + 116, y, w - 136, 20)
		meter.draw_rect(r, Color("#e9dcc0"))
		match row[0]:
			"TENSION":
				meter.draw_rect(Rect2(r.position.x + r.size.x * f.BAND[0], r.position.y, r.size.x * (f.BAND[1] - f.BAND[0]), r.size.y), Color("#8fd19e"))
				meter.draw_rect(Rect2(r.position.x + r.size.x * clampf(f.tension, 0, 1) - 3, r.position.y - 4, 6, r.size.y + 8), coral if f.tension > f.BAND[1] else ink)
			"REELED IN":
				if f.state == "lift":
					meter.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(f.lift_t / (f.LIFT_WIN + 0.1 * Game.rod_level()), 0, 1), r.size.y)), coral)
				else: meter.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(f.progress, 0, 1), r.size.y)), Color("#2b7ea6"))
			"FISH RUN":
				meter.draw_rect(Rect2(r.position, Vector2(r.size.x * 0.22, r.size.y)), Color("#f3b7a8"))
				meter.draw_rect(Rect2(r.position.x + r.size.x * 0.78, r.position.y, r.size.x * 0.22, r.size.y), Color("#f3b7a8"))
				meter.draw_rect(Rect2(r.position.x + r.size.x / 2 - 1, r.position.y, 2, r.size.y), Color(ink, 0.4))
				var fx := r.position.x + r.size.x * (0.5 + clampf(f.ang, -1, 1) * 0.5)
				meter.draw_circle(Vector2(fx, r.position.y + r.size.y / 2), 9, coral if absf(f.ang) > 0.55 else Color("#2b7ea6"))
				# which way you're pulling right now
				if f.pull != 0:
					var ax := r.position.x - 14 if f.pull < 0 else r.end.x + 4
					meter.draw_string(font, Vector2(ax, r.position.y + 16), "◀" if f.pull < 0 else "▶", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, ink)
		meter.draw_rect(r, ink, false, 2)

## The Geiger counter: a little yellow box, bottom left, with the counts per minute and your dose.
func _draw_geiger(vs: Vector2) -> void:
	var font := ThemeDB.fallback_font
	var r := Rect2(18, vs.y - 118, 170, 70)
	meter.draw_rect(r, Color("#f2c230"))
	meter.draw_rect(r, Color("#22313a"), false, 3)
	var scr := Rect2(r.position + Vector2(10, 10), Vector2(150, 28))
	meter.draw_rect(scr, Color("#c9d6b0"))
	var hot := cpm > 400.0
	meter.draw_string(font, scr.position + Vector2(6, 21), "%d CPM" % roundi(cpm), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("#c8402a") if hot else Color("#22313a"))
	var dose := float(Game.S.dose)
	meter.draw_string(font, r.position + Vector2(12, 60), "Dose %.1f%s" % [dose, "  (waders ½)" if Game.S.gear.has("waders") else ""], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("#22313a"))
	# down in the storm drains a needle points to the strongest reading, turned to match the camera
	if not is_nan(geiger_dir) and fishing and fishing.player:
		var c := Vector2(r.end.x + 34, r.position.y + 35)
		meter.draw_circle(c, 30, Color("#f2c230")); meter.draw_arc(c, 30, 0, TAU, 32, Color("#22313a"), 3)
		meter.draw_circle(c, 23, Color("#c9d6b0"))
		var cam_a: float = fishing.player.cam_fwd().angle()
		var a := geiger_dir - cam_a - PI / 2
		var tipv := c + Vector2.from_angle(a) * 20.0
		var side := Vector2.from_angle(a + PI / 2) * 6.0
		meter.draw_colored_polygon(PackedVector2Array([tipv, c - Vector2.from_angle(a) * 6.0 + side, c - Vector2.from_angle(a) * 6.0 - side]), Color("#c8402a"))
		meter.draw_circle(c, 3, Color("#22313a"))

## What you can do standing (or floating) here.
func _idle_prompt() -> String:
	var pl: Player = fishing.player
	var p := fishing.ppos()
	if lous and lous.at_counter(p): return "[F] Talk to Lou"
	if not pl.in_boat() and Parts3D.at_bench(p): return "[F] Workbench: make lures"
	var part := Crafting.near(p) if not pl.in_boat() else -1
	if part >= 0: return "[F] Pick up the %s" % Crafting.PARTS[Crafting.spots[part][1]].to_lower()
	if Drains.near_hatch(p) and not pl.in_boat():
		var why := Drains.hatch_block()
		return "[F] Climb down the drain-access hatch (nights, 9 PM to 5 AM)" if why == "" else why
	if Drains.near_ladder(p): return "[F] Climb the ladder up to 4th St"
	if fishing.manhole_near() >= 0: return "[F] Fish the manhole    [B] Bait" if Game.S.gear.has("prybar") else "A manhole. The cover's too heavy: Lou sells a pry bar."
	if not pl.in_boat() and Town.level == 0 and p.distance_to(Boats.MARINA_DOOR) < 1.5: return "[F] Marina counter"
	if not pl.in_boat():
		if Places.at_outfitter(p): return "[F] Calder River Outfitters: sell your catch, buy gear"
		if Places.at_motel(p): return "[F] Riverview Motor Inn: rest"
		if Places.at_walt(p, pl.face): return "[F] Talk to Walt"
		var lc := Places.local_at(p, pl.face)
		if lc != "": return "[F] Talk to %s" % Places.LOCALS[lc].name.split(" ")[0]
		if Places.at_oldtimer(p, pl.face): return "[F] Talk to the old-timer"
		if Places.at_rosa(p, pl.face): return "[F] Talk to Rosa"
		var st := Places.stop_near(p)
		if st >= 0: return "[F] Bus stop, %s: the bus and the coach to %s" % [Places.stops()[st][0], Town.NAMES[1 - Town.level]]
	var k := ""
	if Drains.on(): pass
	elif pl.in_boat():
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
	if cpm > 0.0 and not shop.visible: _draw_geiger(vs)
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
		_draw_fight(vs, f)
