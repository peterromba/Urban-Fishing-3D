class_name Shop
extends PanelContainer
## Lou's counter, from the 2D game's shop: Sell (everything in your cooler, one at a time or all at once),
## Today's order, Gear (rods, baits, a bigger cooler and disguises) and Lou's note (the story's coffee can).
## The first time in, Lou tells you which bait catches what, and story chapters open here too.
## The marina's counter (open_marina) uses the same panel: the skiff, squid, the big-game rod and the marine cooler.
## The workbench at home (open_bench) uses it too: the parts you have and the lures they make.
## It also shows plain pages (getting busted, Lou's sneaking lesson, the park closing).
## Works with the mouse, or the arrows / stick and Enter / A.

signal closed

const BAIT_TIP := "\"Worms catch a bit of everything. Bread for mullet, tilapia and koi. Hot dogs for catfish. Lures for bass. Live shrimp for snook, tarpon and redfish. Press B to switch.\""
const MARINA_HELLO := ["Mind the dock lines.", "No running on the docks.", "Fuel's on the left.", "You smell like Lou's."]
const DOT_HELLO := ["Florida plates on that cooler? Huh.", "Walleye are on. Or they will be.", "Don't let Walt tell you the dam's haunted.", "Wipe your boots, hon."]
const HELLO := ["What'd you catch?", "Wipe your feet.", "Back again?", "Don't touch the shrimp.", "Tell me it's a big one."]

var tab := "sell"
var where := "lou"            # "lou" or "marina"
var page_parts: Array = []     # a page to show instead of the shop: [[kind, text], ...]
var page_btn := ""
var page_then := Callable()    # what the page's button does; closes it if empty
var hello := ""
var rod_pick := ["p_glass", "p_reel", ""]    # the blank, reel and grip picked on the workbench's rod tab
var last_sale := 0
var strip_msg := ""            # what you got from the last bit of junk you stripped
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
	where = "lou"
	hello = HELLO.pick_random()
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Sound.play("bell", -6.0)
	var sc := Story.scene()
	if not sc.is_empty():
		show_page(sc, "Into the shop", func(): tab = "note"; _rebuild()); return
	if not Game.S.bait_tip:
		tab = "tip"; Game.S.bait_tip = true
	_rebuild()

## The marina's counter: boats and offshore gear. Lou still buys the fish.
func open_marina() -> void:
	where = "marina"; tab = "boats"
	hello = MARINA_HELLO.pick_random()
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Sound.play("bell", -8.0)
	_rebuild()

## The workbench in the side yard at home: make lures from the parts you've found.
func open_bench() -> void:
	where = "bench"; tab = "bench"
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Sound.play("ui_click", -6.0)
	_rebuild()

## Dot's counter at Calder River Outfitters in Ironwater: sell your catch and buy Lou's gear.
func open_dot() -> void:
	where = "dot"; tab = "sell"
	hello = DOT_HELLO.pick_random()
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Sound.play("bell", -6.0)
	_rebuild()

## A list to pick from (the coach, the motel): a heading, a line said, some text, then rows of
## [name, description, button, callable, enabled], and a button to walk away.
var list_parts: Array = []
func show_list(head: String, said: String, text: String, rows: Array, back: String) -> void:
	list_parts = [head, said, text, rows, back]; where = "list"; tab = "list"
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_rebuild()

func _draw_list() -> void:
	var first: Button = null
	_label(String(list_parts[0]).to_upper(), 15, Color("#e2583e"))
	_label("\"%s\"" % list_parts[1], 28)
	_label(list_parts[2], 17, Color("#5a4a3a"))
	var scroll := ScrollContainer.new(); scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL; scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	list = VBoxContainer.new(); list.size_flags_horizontal = Control.SIZE_EXPAND_FILL; list.add_theme_constant_override("separation", 6); scroll.add_child(list)
	for r in list_parts[3]:
		var on: Callable = r[3]
		var b := _row(r[0], r[1], r[2], func(): on.call(), r[4])
		if first == null and not b.disabled: first = b
	var foot := HBoxContainer.new(); foot.add_theme_constant_override("separation", 18); body.add_child(foot)
	_label("Cash %s    Cooler %d/%d" % [Game.money(Game.S.cash), Game.S.cooler.size(), Game.S.cooler_cap], 20, Color("#1d3b4f"), foot).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var back := _button(list_parts[4] + "  [Esc]", close, true, true, foot)
	_focus.call_deferred(first if first else back)

## A page of text with one button, over the game. then runs when you press it (it closes the page if empty).
func show_page(parts: Array, btn: String, then := Callable()) -> void:
	page_parts = parts; page_btn = btn; page_then = then; tab = "page"
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_rebuild()

func close() -> void:
	visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if tab in ["tip", "page", "boats", "slam", "bench", "rodbench", "list"]: tab = "sell"
	where = "lou"
	closed.emit()

func _unhandled_input(e: InputEvent) -> void:
	if not visible: return
	if e.is_action_pressed("pause") or e.is_action_pressed("cancel"):
		close(); get_viewport().set_input_as_handled()

# ---------- drawing ----------
func _label(text: String, size: int, col := Color("#1d3b4f"), parent: Control = null) -> Label:
	var l := Label.new(); l.text = Touch.k(text); l.add_theme_font_size_override("font_size", size); l.add_theme_color_override("font_color", col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	(parent if parent else body).add_child(l)
	return l

func _button(text: String, on: Callable, enabled := true, hot := false, parent: Control = null) -> Button:
	var b := Button.new(); b.text = Touch.k(text); b.disabled = not enabled; b.focus_mode = Control.FOCUS_ALL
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

func _rebuild() -> void:
	for c in body.get_children(): body.remove_child(c); c.queue_free()
	var S := Game.S
	var first: Button = null
	if tab == "page":
		for p in page_parts:
			match p[0]:
				"h3": _label(String(p[1]).to_upper(), 15, Color("#e2583e"))
				"h2": _label(p[1], 28)
				"p": _label(p[1], 18)
				"quote": _label(p[1], 18, Color("#5a4a3a"))
				"sub": _label(p[1], 16, Color("#6b6f74"))
				"goal": _label(p[1], 18, Color("#c8402a"))
		var gap := Control.new(); gap.size_flags_vertical = Control.SIZE_EXPAND_FILL; body.add_child(gap)
		var then := page_then
		first = _button(page_btn, func(): (then.call() if then.is_valid() else close()), true, true)
		_focus.call_deferred(first)
		return
	if where == "marina": _draw_marina(); return
	if where == "bench": _draw_bench(); return
	if where == "list": _draw_list(); return
	var dot := where == "dot"
	if dot and tab not in ["sell", "gear"]: tab = "sell"
	_label("CALDER RIVER OUTFITTERS · IRONWATER" if dot else "LOU'S BAIT & TACKLE · SINCE 1977", 15, Color("#e2583e"))
	if tab == "tip":
		# the first time in: Lou's bait lesson
		_label("\"First time? Listen up.\"", 28)
		_label("Lou taps the bait chart behind the counter. \"Every fish wants something different. Put the wrong thing on and you'll sit there all day.\"", 18)
		_label(BAIT_TIP, 18, Color("#5a4a3a"))
		_label("You start with worms. Lou sells the rest in the Gear tab.", 16, Color("#6b6f74"))
		var sp := Control.new(); sp.size_flags_vertical = Control.SIZE_EXPAND_FILL; body.add_child(sp)
		first = _button("Into the shop", func(): tab = "sell"; _rebuild(), true, true)
		_focus.call_deferred(first)
		return
	_label("\"%s\"" % hello, 28)
	var tabs := HBoxContainer.new(); tabs.add_theme_constant_override("separation", 8); body.add_child(tabs)
	var tsell := _button("Sell", func(): tab = "sell"; _rebuild(), true, tab == "sell", tabs)
	if not dot: _button("Today's order", func(): tab = "order"; _rebuild(), true, tab == "order", tabs)
	var tgear := _button("Gear", func(): tab = "gear"; _rebuild(), true, tab == "gear", tabs)
	if not dot: _button("Tell a story", func(): tab = "story"; _rebuild(), true, tab == "story", tabs)
	if int(S.saga.ch) > 0 and not dot: _button("Lou's note", func(): tab = "note"; _rebuild(), true, tab == "note", tabs)
	elif tab == "note": tab = "sell"
	var scroll := ScrollContainer.new(); scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL; scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	list = VBoxContainer.new(); list.size_flags_horizontal = Control.SIZE_EXPAND_FILL; list.add_theme_constant_override("separation", 6); scroll.add_child(list)
	if tab == "sell":
		if strip_msg != "": _label(strip_msg + " Make lures from parts at the workbench beside your house.", 16, Color("#2f7d4a"), list); strip_msg = ""
		if S.cooler.is_empty():
			_label(("Sold for %s. " % Game.money(last_sale) if last_sale else "") + ("Your cooler is empty. Dot buys anything that swims in the Calder." if dot else "Your cooler is empty. Lou buys anything with fins, and some things without."), 18, Color("#1d3b4f"), list)
		else:
			var total := 0
			for c in S.cooler: total += int(c.value)
			for c in S.cooler:
				var cc: Dictionary = c
				var b := _row(c.n + (" ★" if c.legend else ""), "%s lb · %s" % [Hud._lb(c.w), Game.spots.get(int(c.spot), { "name": "?" }).name] + (" · or strip it for %s" % Crafting.PARTS[Crafting.salvage_part(c.n)].to_lower() if c.junk else ""), "Sell for " + Game.money(c.value), func(): _sell_one(cc), true)
				if c.junk:
					# junk can be taken apart for lure parts instead of sold
					var sb := _button("Strip for parts", func(): strip_msg = Crafting.salvage(cc); Sound.play("ui_click"); _rebuild(), true, false, b.get_parent())
					sb.custom_minimum_size = Vector2(130, 0); sb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				if first == null: first = b
			var all := _button("Sell everything for " + Game.money(total), _sell_all, true, true, list)
			if first == null: first = all
		_label("Dot pays the same as Lou, every day. Lou still wants to hear your fish stories back home." if dot else "Lou pays the same every day.", 15, Color("#6b6f74"), list)
		if not dot and Story.species_got() < Story.SPECIES_EARLY:
			var tips := Story.lou_tips(3)
			if not tips.is_empty():
				_label("Lou: \"Still learning? Here's what's biting on the public water. No gear, no guards.\"", 16, Color("#5a4a3a"), list)
				for tp in tips: _label(tp, 15, Color("#6b6f74"), list)
	elif tab == "order":
		var o = Game.cur_order()
		if o == null: _label("No order today.", 18, Color("#1d3b4f"), list)
		elif S.order.done: _label("You filled today's order. Lou: \"Same time tomorrow.\"", 18, Color("#1d3b4f"), list)
		else:
			var have := Game.order_matches().size()
			_label("\"%s\"" % o.t, 22, Color("#5a4a3a"), list)
			_label("Pays %s, today only. You have %d of %d in your cooler." % [Game.money(o.pay), mini(have, int(o.count)), int(o.count)], 18, Color("#1d3b4f"), list)
			var tip := Story.order_tip(o)
			if tip != "": _label("Lou's tip: " + tip, 15, Color("#6b6f74"), list)
			first = _button("Hand it over" if have >= o.count else "Not enough yet", _fill_order, have >= o.count, true, list)
	elif tab == "story":
		var s: Dictionary = S.story
		if s.is_empty() or int(S.story_day) != int(S.day): _label("Sell a fish today and Lou will want to hear how you caught it.", 18, Color("#1d3b4f"), list)
		elif S.story_told: _label("You already told Lou about the %s today. Come back tomorrow with a new one." % s.n, 18, Color("#1d3b4f"), list)
		else:
			var w: float = s.w
			var photo: bool = S.gear.has("camera")
			_label("Lou leans on the counter. \"So. That %s. How big was it really?\"" % s.n, 18, Color("#5a4a3a"), list)
			_label("It weighed %s lb.%s" % [Hud._lb(w), " You have a photo, which helps." if photo else " No photo. Stretch it too far and the regulars will laugh you out. (Lou sells a camera.)"], 15, Color("#6b6f74"), list)
			first = _row("Tell it straight", "Always believed. Small rep.", "\"%s lb\"" % Hud._lb(w), func(): _tell_story(0), true)
			_row("Round it up", ("Usually believed" if photo else "Coin flip") + ". Double rep, or lose some.", "\"%d lb\"" % roundi(w * 1.6), func(): _tell_story(1), true)
			_row("Full Florida", ("Even with a photo it's a stretch" if photo else "Long shot") + ". Big rep if they buy it.", "\"%d lb\"" % roundi(w * 4), func(): _tell_story(2), true)
	elif tab == "note":
		for p in Story.note_parts():
			_label(p[1], 18 if p[0] != "sub" else 15, Color("#c8402a") if p[0] == "goal" else Color("#6b6f74") if p[0] == "sub" else Color("#1d3b4f"), list)
		var can := mini(int(S.cash), int(S.saga.left))
		if int(S.saga.left) > 0 and not Story.saga_cur().is_empty():
			var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 8); list.add_child(row)
			var b1 := _button("Pay " + Game.money(mini(50, can)), func(): _pay(50), can >= 1, false, row)
			_button("Pay " + Game.money(mini(250, can)), func(): _pay(250), can >= 51, false, row)
			_button("Pay " + Game.money(can), func(): _pay(99999), can >= 1, true, row)
			if not b1.disabled: first = b1
	else:
		if dot: _label("Dot: \"Same catalog as Lou. We order from the same guy.\" River fish like worms, crawlers on the bottom and lures in the current.", 15, Color("#6b6f74"), list)
		else: _label("Lou's bait chart: " + BAIT_TIP.trim_prefix("\"").trim_suffix("\""), 15, Color("#6b6f74"), list)
		for g in Game.gear_at(""):
			var gd: Dictionary = g
			var owned := Game.owns(g)
			var locked := Game.locked(g)
			var btn := "Owned" if owned else "Needs a better rod" if locked else Game.money(g.price)
			var name: String = g.n + (" (%d now)" % S.cooler_cap if g.id == "cooler" else "")
			var b := _row(name, g.ds, btn, func(): _buy(gd), not owned and not locked and S.cash >= int(g.price))
			if first == null and not b.disabled: first = b
		_label(("Your rod: %s. The marina's boats and big-game tackle are back in Port Mullet." if dot else "Your rod: %s. Boats, squid and big-game tackle are at the marina, on the bay.") % Game.rod().name, 15, Color("#6b6f74"), list)
	var foot := HBoxContainer.new(); foot.add_theme_constant_override("separation", 18); body.add_child(foot)
	_label("Cash %s    Cooler %d/%d    Rep %d" % [Game.money(S.cash), S.cooler.size(), S.cooler_cap, int(S.rep)], 20, Color("#1d3b4f"), foot).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var back := _button(("Back outside" if dot else "Back to the shop floor") + "  [Esc]", close, true, true, foot)
	if first == null: first = tsell if tab != "sell" else tgear
	_focus.call_deferred(first)
	last_sale = 0

## The workbench: every lure, what it takes and how many casts you have left on it, and your parts.
func _draw_bench() -> void:
	var S := Game.S
	var first: Button = null
	_label("YOUR WORKBENCH", 15, Color("#e2583e"))
	_label("Home-made lures" if tab == "bench" else "Build a rod", 28)
	var tabs := HBoxContainer.new(); tabs.add_theme_constant_override("separation", 8); body.add_child(tabs)
	var t_l := _button("Lures", func(): tab = "bench"; _rebuild(), true, tab == "bench", tabs)
	var t_r := _button("Build a rod", func(): tab = "rodbench"; _rebuild(), true, tab == "rodbench", tabs)
	if tab == "rodbench": _draw_rod_bench(t_r); return
	var scroll := ScrollContainer.new(); scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL; scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	list = VBoxContainer.new(); list.size_flags_horizontal = Control.SIZE_EXPAND_FILL; list.add_theme_constant_override("separation", 8); scroll.add_child(list)
	if hello.begins_with("You made"): _label(hello, 17, Color("#2f7d4a"), list); hello = ""
	for l in Crafting.LURES:
		var lid: String = l.id
		var need := []
		for p in l.needs: need.append("%s %d/%d" % [Crafting.PARTS[p].to_lower(), mini(Crafting.count(p), int(l.needs[p])), int(l.needs[p])])
		var lft := Crafting.left(lid)
		var on := String(S.bait) == lid
		var name: String = l.n + ("  ·  %d catches left%s" % [lft, ", on your line" if on else ""] if lft > 0 else "")
		var ln: String = l.n
		var b := _row(name, "%s\nNeeds %s. Lasts %d catches." % [l.ds, ", ".join(need), int(l.uses)], "Make one" if Crafting.can_make(l) else "Need parts",
			func(): Crafting.make(lid); Sound.play("ui_click"); hello = "You made a %s. It's on your line now." % ln.to_lower(); _rebuild(), Crafting.can_make(l))
		if first == null and not b.disabled: first = b
	var have := []
	for p in Crafting.PARTS:
		if Crafting.count(p) > 0: have.append("%s %d" % [Crafting.PARTS[p], Crafting.count(p)])
	_label("Your parts: " + (", ".join(have) if not have.is_empty() else "none yet."), 17, Color("#1d3b4f"), list)
	_label("Parts turn up on the banks around town (look for a twinkle, press F) and come back every couple of days. Lou lets you strip junk from your cooler for parts at the counter. A lure wears out after a few catches; press B to switch to it or away from it.", 15, Color("#6b6f74"), list)
	var foot := HBoxContainer.new(); foot.add_theme_constant_override("separation", 18); body.add_child(foot)
	_label("Bait: %s" % Game.bait_name(), 20, Color("#1d3b4f"), foot).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var back := _button("Done  [Esc]", close, true, true, foot)
	_focus.call_deferred(first if first else back)

## The workbench's "Build a rod" tab, as in the 2D game: the rod you've built (and which rod is in your
## hands), the rod your picks would make, then a blank, a reel and a grip to pick.
func _draw_rod_bench(tab_btn: Button) -> void:
	var S := Game.S
	var scroll := ScrollContainer.new(); scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL; scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	list = VBoxContainer.new(); list.size_flags_horizontal = Control.SIZE_EXPAND_FILL; list.add_theme_constant_override("separation", 8); scroll.add_child(list)
	if hello.begins_with("You "): _label(hello, 17, Color("#2f7d4a"), list); hello = ""
	if not S.homerod.is_empty():
		var hr: Dictionary = S.homerod
		var using := Game.using_home_rod()
		_row(String(hr.name) + ("  ·  in your hands" if using else ""), Crafting.stat_text(hr) + ".", "Use the shop rod" if using else "Use it",
			func(): S.use_home = not using; Game.save_game(); Sound.play("ui_click"); hello = "You pick up your %s." % String(Game.rod().name).to_lower(); _rebuild(), true)
	else:
		_label("Find a blank and a reel around town (the canals, the golf lake, the bay, the river) and build a rod of your own. A good one fishes like the rods Lou sells for hundreds.", 16, Color("#6b6f74"), list)
	var st := Crafting.rod_stats(rod_pick)
	var ok := Crafting.can_build(rod_pick)
	var sn: String = st.name
	var build := _row("Build: " + sn, Crafting.stat_text(st) + (". Building a new one replaces the old one." if not S.homerod.is_empty() else ".") + ("" if ok else " Pick parts you have."),
		"Build it" if ok else "Need parts", func(): Crafting.build_rod(rod_pick); Sound.play("ui_click"); hello = "You build a %s. It's in your hands." % sn.to_lower(); _rebuild(), ok)
	for i in 3:
		var slot: Array = Crafting.ROD_SLOTS[i]
		_label(String(slot[1]).to_upper(), 14, Color("#e2583e"), list)
		for o in slot[2]:
			var oid: String = o.id
			var si := i
			var picked: bool = rod_pick[i] == oid
			var have := Crafting.has_opt(o)
			var need := "" if oid == "" else " Needs %s (you have %d)." % [("%d wine corks" % Crafting.opt_need(o)) if oid == "p_cork" else Crafting._a(Crafting.PARTS[oid]), Crafting.count(oid)]
			_row(String(o.n), String(o.ds) + need, "Picked" if picked else "Pick" if have else "Need it", func(): rod_pick[si] = oid; _rebuild(), have and not picked)
	_label("Rod parts turn up on the banks like lure parts do. A paddle strips down to a fiberglass blank at Lou's, and a message in a bottle gives up its cork.", 15, Color("#6b6f74"), list)
	var foot := HBoxContainer.new(); foot.add_theme_constant_override("separation", 18); body.add_child(foot)
	_label("Rod: %s" % Game.rod().name, 20, Color("#1d3b4f"), foot).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var back := _button("Done  [Esc]", close, true, true, foot)
	_focus.call_deferred(build if not build.disabled else tab_btn)

func _draw_marina() -> void:
	var S := Game.S
	var first: Button = null
	_label("MULLET BAY MARINA · FUEL, ICE, SQUID", 15, Color("#2b7ea6"))
	_label("\"%s\"" % hello, 28)
	var tabs := HBoxContainer.new(); tabs.add_theme_constant_override("separation", 8); body.add_child(tabs)
	var tb := _button("Boats & tackle", func(): tab = "boats"; _rebuild(), true, tab == "boats", tabs)
	var ts := _button("Mullet Bay Slam", func(): tab = "slam"; _rebuild(), true, tab == "slam", tabs)
	var scroll := ScrollContainer.new(); scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL; scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	list = VBoxContainer.new(); list.size_flags_horizontal = Control.SIZE_EXPAND_FILL; list.add_theme_constant_override("separation", 6); scroll.add_child(list)
	if tab == "slam":
		for p in Story.slam_parts():
			match p[0]:
				"btn":
					if p[1] == "sign": first = _button("Sign up ($20)", _slam_sign, S.cash >= 20, true, list)
					else: first = _button("Weigh in now", _slam_weigh, Game.hour() < 19, true, list)
				_: _label(p[1], 18 if p[0] != "sub" else 15, Color("#6b6f74") if p[0] == "sub" else Color("#1d3b4f"), list)
		var wins: int = S.trophies.filter(func(t): return int(t.place) == 1).size()
		if not S.trophies.is_empty(): _label("Your Slam finishes: %d, with %d win%s." % [S.trophies.size(), wins, "" if wins == 1 else "s"], 15, Color("#6b6f74"), list)
	for g in (Game.gear_at("marina") if tab != "slam" else []):
		var gd: Dictionary = g
		var owned := Game.owns(g)
		var locked := Game.locked(g)
		var btn := "Owned" if owned else "Needs a better rod" if locked else Game.money(g.price)
		var b := _row(g.n, g.ds, btn, func(): _buy(gd), not owned and not locked and S.cash >= int(g.price))
		if first == null and not b.disabled: first = b
	if tab == "slam": pass
	elif S.gear.has("skiff"):
		_label("The COFFEE CAN is tied up at the end of the docks. Walk out to it and press K." if Boats.parked().has("skiff") else "You have the COFFEE CAN out. Tie it up at any dock or bank with K.", 15, Color("#6b6f74"), list)
	else: _label("Lou still buys the fish. We just sell the stuff to catch them. The good stuff's past the channel markers.", 15, Color("#6b6f74"), list)
	var foot := HBoxContainer.new(); foot.add_theme_constant_override("separation", 18); body.add_child(foot)
	_label("Cash %s    Cooler %d/%d    Rep %d" % [Game.money(S.cash), S.cooler.size(), S.cooler_cap, int(S.rep)], 20, Color("#1d3b4f"), foot).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var back := _button("Back outside  [Esc]", close, true, true, foot)
	if first == null: first = ts if tab == "boats" else tb
	_focus.call_deferred(first)

func _slam_sign() -> void:
	if Story.sign_up(): Sound.play("cash", -6.0); hello = "You're in. Go catch something."
	_rebuild()

func _slam_weigh() -> void:
	var r := Story.weigh_in()
	if r.is_empty(): _rebuild(); return
	Sound.play("cash", -4.0)
	show_page(r, "Back to the counter", func(): where = "marina"; tab = "slam"; _rebuild())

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
	_rebuild()

func _sell_all() -> void:
	var v := Game.sell_all()
	if v > 0: Sound.play("cash", -4.0)
	last_sale = v
	Game.save_game()
	_rebuild()

func _fill_order() -> void:
	var paid := Game.fill_order()
	if paid > 0: Sound.play("cash", -4.0); hello = "Lou pays %s. Same time tomorrow." % Game.money(paid)
	Game.save_game()
	_rebuild()

func _pay(n: int) -> void:
	var was: bool = Game.S.saga.done
	Story.pay(n)
	Sound.play("cash", -4.0)
	if Game.S.saga.done and not was:
		# that finished the chapter: Lou has the next bit of story
		var sc := Story.scene()
		if not sc.is_empty(): show_page(sc, "Back to the counter", func(): tab = "note"; _rebuild()); return
	_rebuild()

const STORY_OK := ["Lou whistles. The regulars nod.", "Somebody buys you a soda.", "Lou writes it on the whiteboard."]
const STORY_NO := ["Lou laughs so hard he has to sit down.", "A regular holds his hands two inches apart.", "\"Sure it was, buddy.\""]

## Tells Lou the story of the best fish you sold today, as in the 2D game: the bigger the claim, the more
## rep if they buy it, and the camera makes them a lot likelier to.
func _tell_story(lv: int) -> void:
	var S := Game.S
	var s: Dictionary = S.story
	var photo: bool = S.gear.has("camera")
	var base: int = maxi(1, roundi(float(s.value) / 12.0)) + (5 if s.legend else 0)
	var odds: float = [1.0, 0.85 if photo else 0.5, 0.45 if photo else 0.18][lv]
	var ok := randf() < odds
	var claim: String = [Hud._lb(float(s.w)), str(roundi(float(s.w) * 1.6)), str(roundi(float(s.w) * 4))][lv]
	var gain: int = base * [1, 2, 5][lv] if ok else -base * [0, 1, 2][lv]
	S.rep = maxi(0, int(S.rep) + gain); S.story_told = true
	if ok and lv == 2: S.stats.full_fl = int(S.stats.get("full_fl", 0)) + 1; Game.add_news("Bait Shop Regulars Confirm %s-lb %s 'Totally Real'" % [claim, s.n])
	Game.save_game()
	Sound.play("cash" if ok else "splash", -8.0)
	show_page([["h3", "Fish story"], ["h2", "\"It was %s pounds.\"" % claim], ["quote", (STORY_OK if ok else STORY_NO).pick_random()],
		["p", ("They bought it. +%d rep." % gain) if ok else ("Nobody bought it. %d rep." % gain) if gain else "Nobody's impressed, but nobody can argue."],
		["sub", "Rep %d: %s." % [int(S.rep), Game.rep_title()]]], "Back to the counter", func(): tab = "story"; _rebuild())

func _buy(g: Dictionary) -> void:
	if Game.buy(g):
		Sound.play("cash", -4.0)
		# the skiff waits for you in the first slip at the docks, bow out
		if g.id == "skiff": Boats.parked()["skiff"] = [Boats.SKIFF_SLIP.x, Boats.SKIFF_SLIP.y, PI / 2, Boats.SKIFF_SLIP.x, Boats.SKIFF_SLIP.y]
		if g.id == "skiff": hello = "She's yours. First slip on the docks. Don't let her run dry."
		elif g.id == "kayak": hello = "It's out back. Carry it to any canal and press K."
		elif g.id == "skate": hello = "Don't break your neck. Press R to hop on."
		elif g.id == "bike": hello = "Tires are pumped. Press R to ride it."
	Game.save_game()
	_rebuild()
