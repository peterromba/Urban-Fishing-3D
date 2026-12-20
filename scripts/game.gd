extends Node
## Autoload "Game": the fishing data from the 2D game, the clock, what you've caught, and the controls.
## Trimmed down from the 2D game's game.gd: money, the cooler, Lou's and the marina's gear, boats, the story and saving.

const MINUTES_PER_SECOND := 2.0       # one game hour every 30 seconds (the 2D game's 15 felt too quick here)
const TS := 2.0                       # one 2D tile is 2 m across in 3D

var spots := {}        # region id -> { name, access, fish: [...] }, Port Mullet's 17 spots
var baits: Array = []
var baitpref := {}
var rods: Array = []
var fish_models := {}  # fish name -> "fish/bass" etc. under res://models/
signal new_day
signal news(text: String, mast: String)   # a Gazette headline, for the pop-up
var orders: Array = []  # Lou's daily orders (the 2D game's orders.json)
var tips: Array = []    # the old-timer's tips, each with the rep it takes to hear it
var tips2: Array = []   # Rosa's
var gear: Array = []   # what Lou sells: rods, baits and the bigger cooler (from the 2D game's gear.json)

## The game state. The same keys the 2D game uses where they matter for fishing.
var S := fresh()
## The test scenes (tools/shots.tscn) start fresh and save to their own file, so they never touch yours.
var testing := Array(OS.get_cmdline_args()).any(func(a): return String(a).begins_with("res://tools/"))
var save_t := 0.0
## The weather right now (weather.gd): { k: sunny / cloudy / rain / storm, rain 0..1, cloud 0..1, storm }.
var wx := { "k": "sunny", "rain": 0.0, "cloud": 0.1, "storm": false }

static func fresh() -> Dictionary:
	return {
		"day": 1, "min": 6 * 60 + 30.0, "bait": "worms", "rod": 0,
		"level": 0,        # the town you're in: 0 Port Mullet, 1 Ironwater (the coach goes between them)
		"homerod": {}, "use_home": false,   # the rod you built at the workbench, and whether you're fishing it
		"cash": 30, "gear": {}, "cooler": [], "cooler_cap": 5,   # as you start in the 2D game
		"journal": {},     # fish name -> { w, n, spot, legend }
		"caught": 0, "worth": 0, "bait_tip": false,
		"boat": false, "boat_kind": "kayak",   # out on the water, and in which boat
		"parked": {},      # boat kind -> [x, y, face, water x, water y] where you left it (as in the 2D game)
		"marina_tip": false,
		"rep": 0,          # your name around Lou's: fish you keep, Lou's orders and fish stories
		"story": {}, "story_day": 0, "story_told": false,   # the best fish you sold today, for "Tell a story"
		"mh": {},          # manholes fished today: index -> { day, n }
		"dose": 0.0,       # Geiger counter: your radiation dose, in made-up units
		"news": [{ "day": 1, "text": "Local Angler Buys Garage-Sale Rod, Announces 'Big Plans'" }],   # the Port Mullet Gazette, newest first
	}.merged(Story.fresh_state())

func _ready() -> void:
	var sp: Dictionary = _load_json("res://data/spots.json")
	for k in sp: spots[int(k)] = sp[k]
	baits = _load_json("res://data/baits.json")
	baitpref = _load_json("res://data/baitpref.json")
	rods = _load_json("res://data/rod.json")
	fish_models = _load_json("res://data/fish_models.json")
	gear = _load_json("res://data/gear.json")
	tips = _load_json("res://data/tips.json")
	tips2 = _load_json("res://data/tips2.json")
	orders = _load_json("res://data/orders.json")
	_setup_inputs()
	if not testing: load_game()

# ---------- saving ----------
## One save, in Godot's user folder (on Windows, %APPDATA%/Godot/app_userdata/Urban Fishing 3D).
## It's written when you put a fish in the cooler, buy or sell at Lou's, every 30 seconds, and when you quit.
func save_path() -> String: return "user://save-test.json" if testing else "user://save.json"
func has_save() -> bool: return FileAccess.file_exists(save_path())

func save_game() -> void:
	var f := FileAccess.open(save_path(), FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(S, "", false)); save_t = 0.0

func load_game() -> void:
	S = fresh()
	if not has_save(): return
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(save_path()))
	if not d is Dictionary: return
	for k in d:
		# one level deep for the story and stats, so older saves pick up new fields
		if S.has(k) and S[k] is Dictionary and d[k] is Dictionary and k in ["saga", "stats", "act2"]: S[k].merge(d[k], true)
		else: S[k] = d[k]
	# JSON brings every number back as a float; keep the counters whole
	for k in ["day", "cash", "cooler_cap", "rod", "caught", "worth", "rep", "story_day", "level"]: S[k] = int(S[k])
	S.dose = float(S.dose)
	S.min = float(S.min)
	for k in ["ch", "paid_ch", "left", "fin_day"]: S.saga[k] = int(S.saga[k])
	for k in ["ch", "since"]: S.act2[k] = int(S.act2[k])
	if not S.tour.is_empty(): S.tour.day = int(S.tour.day); S.tour.place = int(S.tour.place); S.tour.at = float(S.tour.at)
	for t in S.trophies: t.day = int(t.day); t.place = int(t.place)
	for n in S.news: n.day = int(n.day)
	for k in S.stats: S.stats[k] = int(S.stats[k])
	for k in S.ach: S.ach[k] = int(S.ach[k])
	for k in ["park_day", "swept_day"]: S[k] = int(S[k])
	for k in S.offenses: S.offenses[k] = int(S.offenses[k])
	if not S.order.is_empty(): S.order.day = int(S.order.day); S.order.i = int(S.order.i)
	for c in S.cooler:
		c.spot = int(c.spot); c.value = int(c.value)
		if c.has("day"): c.day = int(c.day)
	for n in S.journal: S.journal[n].n = int(S.journal[n].n); S.journal[n].spot = int(S.journal[n].spot)
	S.boat = bool(S.get("boat", false))
	if not (S.get("parked") is Dictionary): S.parked = {}
	# a bait you don't own any more (or a save from an older version) goes back to worms
	if not bait_list().any(func(b): return b.id == S.bait): S.bait = "worms"

## Starts over: a fresh game, saved straight away.
func reset() -> void:
	S = fresh(); save_game()

func _load_json(path: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(path))

var skip_title := false  # set when the coach reloads the scene in another town
var hold_clock := false   # the title screen stops the clock while it's up

func _process(dt: float) -> void:
	if hold_clock: return
	S.min += dt * MINUTES_PER_SECOND * (Drains.CLOCK if Drains.on() else 1.0)
	if S.min >= 1440.0 * S.day:
		S.day += 1
		_day_news()
		new_day.emit()
	wx = Weather.compute(int(S.day), hour())

# ---------- the Port Mullet Gazette (from the 2D game) ----------
## Adds a headline to the Gazette (the journal's second page) and pops it up.
func add_news(text: String) -> void:
	S.news.push_front({ "day": S.day, "text": text })
	if S.news.size() > 30: S.news.resize(30)
	news.emit(text, "PORT MULLET GAZETTE · DAY %d" % int(S.day))

## The morning paper: the king tide, the forecast and the Slam, today or tomorrow.
func _day_news() -> void:
	if tide_day(): add_news("King Tide Expected on Low Street Today, 10 AM to 2 PM")
	var f := Weather.forecast_news(int(S.day))
	if f != "": add_news(f)
	if Story.tour_day(int(S.day)): add_news("Mullet Bay Slam Today at the Marina: %s. Sign-Ups Close at Noon" % Story.TFMT[Story.tour_fmt(int(S.day))][0])
	elif Story.tour_day(int(S.day) + 1): add_news("Mullet Bay Slam Tomorrow; TV Angler Trent Marlowe 'Already Practicing His Speech'")

# ---------- the king tide floods Low Street every fourth day, 10 AM to 2 PM (as in the 2D game) ----------
func tide_day() -> bool: return int(S.day) % 4 == 3 and int(S.get("level", 0)) == 0
func flood_level() -> float:
	if not tide_day(): return 0.0
	var h := hour()
	if h < 9.5 or h > 14.5: return 0.0
	if h < 10: return (h - 9.5) * 2
	if h > 14: return (14.5 - h) * 2
	return 1.0
func flooded() -> bool: return flood_level() > 0.5
## The goals list's line about the tide.
func tide_chip() -> String:
	if int(S.get("level", 0)) != 0: return ""   # Low Street's king tide is Port Mullet's
	if tide_day(): return "King tide! Low Street is flooded" if flooded() else "King tide today, 10 AM to 2 PM" if hour() < 10 else "King tide is over for today"
	var d := 3 - int(S.day) % 4
	return "Next king tide: " + ("in %d days" % (4 + d) if d <= 0 else "tomorrow" if d == 1 else "in %d days" % d)

# ---------- the clock (as in the 2D game) ----------
func hour() -> float: return fmod(S.min / 60.0, 24.0)
func time_band() -> String:
	var h := hour()
	if h >= 8 and h < 17: return "day"
	if (h >= 6 and h < 8) or (h >= 17 and h < 20): return "low"
	return "night"
func darkness() -> float:
	var h := hour()
	if h >= 7 and h < 18: return 0.0
	if h >= 18 and h < 20.5: return (h - 18.0) / 2.5 * 0.62
	if h >= 20.5 or h < 5: return 0.62
	return (7.0 - h) / 2.0 * 0.62
func clock_text() -> String:
	var h := int(hour())
	var m := int(fmod(S.min, 60.0))
	return "%d:%02d %s" % [12 if h % 12 == 0 else h % 12, m, "AM" if h < 12 else "PM"]

# ---------- rod and bait ----------
## The rod in your hands: { t, r, hook, name, lvl }. The garage-sale rod until you buy a better one at Lou's.
func rod() -> Dictionary:
	if using_home_rod():
		var h: Dictionary = S.homerod
		return { "t": float(h.t), "r": float(h.r), "hook": float(h.hook) + int(h.lvl) * 0.1, "name": h.name, "lvl": int(h.lvl), "home": true }
	var lv := int(S.rod)
	var d: Dictionary = rods[lv]
	return { "t": float(d.t), "r": float(d.r), "hook": lv * 0.1, "name": d.name, "lvl": lv, "home": false }
## The rod you built at the workbench is in your hands (see crafting.gd).
func using_home_rod() -> bool: return S.get("use_home", false) and not S.get("homerod", {}).is_empty()
func rod_level() -> int: return int(S.homerod.lvl) if using_home_rod() else int(S.rod)

## The best fish you sold today is the one Lou wants to hear about in "Tell a story" (as in the 2D game).
func note_story(sold: Array) -> void:
	var best = null
	for c in sold:
		if not c.junk and (best == null or c.value > best.value or (c.legend and not best.legend)): best = c
	if best != null and (S.story.is_empty() or int(S.story_day) != int(S.day) or best.value > S.story.value):
		S.story = best.duplicate(); S.story_day = S.day; S.story_told = false

## What Port Mullet calls you, from your rep (as in the 2D game).
func rep_title() -> String:
	var t := "Nobody"
	for p in [[0, "Nobody"], [10, "Regular"], [25, "Known Liar"], [45, "Local Legend"], [80, "Port Mullet Royalty"]]:
		if int(S.rep) >= p[0]: t = p[1]
	return t

## The baits you own: worms, whatever you've bought at Lou's, and the home-made lures you have casts
## left on. B cycles through them. Shop baits never run out, as in the 2D game; lures wear out (Crafting).
func bait_list() -> Array: return baits.filter(func(b): return Crafting.left(b.id) > 0 if b.get("craft", false) else not b.has("gear") or S.gear.has(b.gear))
func bait_name() -> String:
	for b in baits:
		if b.id == S.bait: return b.n + (" (%d)" % Crafting.left(b.id) if b.get("craft", false) else "")
	return "Worms"
func next_bait() -> void:
	var l := bait_list()
	var i := 0
	for k in l.size():
		if l[k].id == S.bait: i = k
	S.bait = l[(i + 1) % l.size()].id

func bait_mul(f: Dictionary) -> float:
	if f.get("junk", false): return 1.0
	if Crafting.is_lure(S.bait): return Crafting.mul(f)
	var l: Variant = baitpref.get(f.n)
	if l == null: return 1.0
	if S.bait in l: return 2.3
	if S.bait == "rubberworm" and ("worms" in l or "lure" in l): return 1.4
	return 0.55

# ---------- controls ----------
## Keyboard and controller bindings, close to the 2D game's defaults.
func _setup_inputs() -> void:
	var keys := {
		"up": [KEY_W, KEY_UP], "down": [KEY_S, KEY_DOWN], "left": [KEY_A, KEY_LEFT], "right": [KEY_D, KEY_RIGHT],
		"action": [KEY_F, KEY_SPACE], "cancel": [KEY_BACKSPACE], "bait": [KEY_B], "run": [KEY_SHIFT],
		"help": [KEY_H], "journal": [KEY_J], "pause": [KEY_ESCAPE], "fullscreen": [KEY_F11], "new_game": [KEY_F10],
		"boat": [KEY_K], "map": [KEY_M], "camlock": [KEY_C], "keep": [KEY_ENTER, KEY_KP_ENTER], "ride": [KEY_R],
	}
	var pads := {
		"action": [JOY_BUTTON_A], "cancel": [JOY_BUTTON_B], "bait": [JOY_BUTTON_X], "journal": [JOY_BUTTON_BACK],
		"pause": [JOY_BUTTON_START], "left": [JOY_BUTTON_DPAD_LEFT], "right": [JOY_BUTTON_DPAD_RIGHT],
		"up": [JOY_BUTTON_DPAD_UP], "down": [JOY_BUTTON_DPAD_DOWN], "run": [JOY_BUTTON_LEFT_STICK],
		"boat": [JOY_BUTTON_Y], "map": [JOY_BUTTON_RIGHT_SHOULDER], "camlock": [JOY_BUTTON_RIGHT_STICK], "keep": [JOY_BUTTON_Y], "ride": [JOY_BUTTON_LEFT_SHOULDER],
	}
	for a in keys:
		if not InputMap.has_action(a): InputMap.add_action(a, 0.2)
		for k in keys[a]:
			var e := InputEventKey.new(); e.physical_keycode = k; InputMap.action_add_event(a, e)
		for b in pads.get(a, []):
			var e := InputEventJoypadButton.new(); e.button_index = b; InputMap.action_add_event(a, e)
	# the left stick walks, and steers the cast marker, twitches and pulls like the arrows
	var axes := { "left": [JOY_AXIS_LEFT_X, -1.0], "right": [JOY_AXIS_LEFT_X, 1.0], "up": [JOY_AXIS_LEFT_Y, -1.0], "down": [JOY_AXIS_LEFT_Y, 1.0] }
	for a in axes:
		var e := InputEventJoypadMotion.new(); e.axis = axes[a][0]; e.axis_value = axes[a][1]; InputMap.action_add_event(a, e)
	# right trigger also casts and reels, as in the 2D game
	var rt := InputEventJoypadMotion.new(); rt.axis = JOY_AXIS_TRIGGER_RIGHT; rt.axis_value = 1.0; InputMap.action_add_event("action", rt)

func money(n: float) -> String: return "$%d" % int(round(n))

# ---------- the cooler and Lou's ----------
const COOLER_MAX := 20   # with Lou's upgrades; the marine cooler adds 10 more
func cooler_full() -> bool: return S.cooler.size() >= int(S.cooler_cap)

## Buys something from Lou: a rod goes straight in your hands, a bait goes on your hook.
func buy(g: Dictionary) -> bool:
	var price: int = int(g.price)
	if S.cash < price or owns(g) or locked(g): return false
	S.cash -= price
	if g.id == "cooler": S.cooler_cap = mini(COOLER_MAX + (10 if S.gear.has("mcooler") else 0), int(S.cooler_cap) + 5)
	elif g.id == "mcooler": S.cooler_cap = int(S.cooler_cap) + 10; S.gear[g.id] = 1
	else: S.gear[g.id] = 1
	if g.id == "skiff": add_news("Local Angler Buys Used Skiff; Lou Names It After a Coffee Can")
	if g.id == "kayak": add_news("Kayak Spotted on Mullet Canal; Ducks 'Concerned'")
	if g.has("rod"):
		S.rod = maxi(int(S.rod), int(g.rod))
		S.use_home = false      # a new rod from a shop goes straight in your hands
	for b in baits:
		if b.get("gear", "") == g.id: S.bait = b.id
	return true
func owns(g: Dictionary) -> bool: return int(S.cooler_cap) >= COOLER_MAX + (10 if S.gear.has("mcooler") else 0) if g.id == "cooler" else S.gear.has(g.id)
## What Lou sells (where == "") or the marina (where == "marina").
func gear_at(where: String) -> Array: return gear.filter(func(g): return g.get("where", "") == where)
func locked(g: Dictionary) -> bool: return g.get("req") != null and not S.gear.has(g.req)

## Sells one thing from the cooler, or everything. Returns what Lou paid.
func sell(c: Dictionary) -> int:
	if not S.cooler.has(c): return 0
	S.cooler.erase(c); S.cash += int(c.value)
	note_story([c])
	return int(c.value)
## Everything but the fish that count for today's Mullet Bay Slam, until you weigh in.
func sell_all() -> int:
	var hold := Story.slam_fish()
	var sold: Array = S.cooler.filter(func(c): return not hold.has(c))
	var total := 0
	for c in sold: total += int(c.value)
	note_story(sold)
	S.cooler = hold.duplicate(); S.cash += total
	return total

# ---------- Lou's daily order (as in the 2D game) ----------
func cur_order() -> Variant:
	if S.order.is_empty() or int(S.order.day) != int(S.day): return null
	return orders[int(S.order.i)]
func new_order() -> void:
	var pool := []
	for i in orders.size():
		var o: Dictionary = orders[i]
		var need: String = o.get("need", "")
		if (need == "" or need == "downtown" or S.gear.has(need)) and order_possible(o): pool.append(i)
	if pool.is_empty(): pool = [0]
	# while you're still learning, Lou only asks for things you can catch with what you start with
	if Story.early():
		var easy := pool.filter(func(i): return order_easy(orders[i]))
		if not easy.is_empty(): pool = easy
	S.order = { "day": S.day, "i": pool.pick_random(), "done": false }
## True if a common fish on the easy public water fills the order in daylight, on worms or bread.
func order_easy(o: Dictionary) -> bool:
	for sid in spots:
		if not Story.spot_easy(sid): continue
		for f in spots[sid].fish:
			if f.get("legend", false) or f.get("release", false) or float(f.r) < 10: continue
			if f.has("t") and not ("day" in f.t): continue
			var pref: Variant = baitpref.get(f.n)
			if pref != null and not ("worms" in pref or "bread" in pref): continue
			if order_match(o, { "n": f.n, "junk": f.get("junk", false), "w": float(f.w[1]) * 0.8, "spot": sid }): return true
	return false
## True if some fish somewhere in town could fill the order.
func order_possible(o: Dictionary) -> bool:
	for sid in spots:
		for f in spots[sid].fish:
			if order_match(o, { "n": f.n, "junk": f.get("junk", false), "w": 9999.0, "spot": sid }): return true
	return false
func order_match(o: Dictionary, c: Dictionary) -> bool:
	var m: Dictionary = o.match
	if m.has("name") and c.n != m.name: return false
	if m.has("has") and not (m.has in c.n): return false
	if m.has("minw") and (c.junk or c.w < m.minw): return false
	if m.has("spot") and int(c.spot) != int(m.spot): return false
	if m.get("nojunk", false) and c.junk: return false
	return true
func order_matches() -> Array:
	var o = cur_order()
	if o == null: return []
	return S.cooler.filter(func(c): return order_match(o, c))
## Hands Lou the cheapest fish that fill today's order. Returns what he paid, or 0.
func fill_order() -> int:
	var o = cur_order()
	if o == null or S.order.done: return 0
	var m := order_matches()
	m.sort_custom(func(a, b): return a.value < b.value)
	if m.size() < o.count: return 0
	for c in m.slice(0, int(o.count)): S.cooler.erase(c)
	S.cash += int(o.pay); S.rep = int(S.rep) + 3; S.order.done = true; S.stats.orders += 1
	if randf() < 0.3: add_news(["Bait Shop Owner 'Satisfied for Once,' Customers Report", "Lou's Bait & Tackle Fills Mysterious Order; Questions Remain"].pick_random())
	return int(o.pay)
