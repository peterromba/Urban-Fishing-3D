extends Node
## Autoload "Game": the fishing data from the 2D game, the clock, what you've caught, and the controls.
## Trimmed down from the 2D game's game.gd: money, the cooler and Lou's gear are in, but no story or saving yet.

const MINUTES_PER_SECOND := 4.0       # one game hour every 15 seconds, as in the 2D game
const TS := 2.0                       # one 2D tile is 2 m across in 3D

var spots := {}        # region id -> { name, access, fish: [...] }, Port Mullet's 17 spots
var baits: Array = []
var baitpref := {}
var rods: Array = []
var fish_models := {}  # fish name -> "fish/bass" etc. under res://models/
var gear: Array = []   # what Lou sells: rods, baits and the bigger cooler (from the 2D game's gear.json)

## The game state. The same keys the 2D game uses where they matter for fishing.
var S := fresh()
## The test scenes (tools/shots.tscn) start fresh and save to their own file, so they never touch yours.
var testing := "res://tools/shots.tscn" in OS.get_cmdline_args()
var save_t := 0.0

static func fresh() -> Dictionary:
	return {
		"day": 1, "min": 6 * 60 + 30.0, "bait": "worms", "rod": 0,
		"cash": 30, "gear": {}, "cooler": [], "cooler_cap": 5,   # as you start in the 2D game
		"journal": {},     # fish name -> { w, n, spot, legend }
		"caught": 0, "worth": 0, "bait_tip": false,
	}

func _ready() -> void:
	var sp: Dictionary = _load_json("res://data/spots.json")
	for k in sp: spots[int(k)] = sp[k]
	baits = _load_json("res://data/baits.json")
	baitpref = _load_json("res://data/baitpref.json")
	rods = _load_json("res://data/rod.json")
	fish_models = _load_json("res://data/fish_models.json")
	gear = _load_json("res://data/gear.json")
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
	for k in d: S[k] = d[k]
	# JSON brings every number back as a float; keep the counters whole
	for k in ["day", "cash", "cooler_cap", "rod", "caught", "worth"]: S[k] = int(S[k])
	S.min = float(S.min)
	for c in S.cooler:
		c.spot = int(c.spot); c.value = int(c.value)
	for n in S.journal: S.journal[n].n = int(S.journal[n].n); S.journal[n].spot = int(S.journal[n].spot)
	# a bait you don't own any more (or a save from an older version) goes back to worms
	if not bait_list().any(func(b): return b.id == S.bait): S.bait = "worms"

## Starts over: a fresh game, saved straight away.
func reset() -> void:
	S = fresh(); save_game()

func _load_json(path: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(path))

func _process(dt: float) -> void:
	S.min += dt * MINUTES_PER_SECOND
	if S.min >= 1440.0 * S.day: S.day += 1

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
	var lv := int(S.rod)
	var d: Dictionary = rods[lv]
	return { "t": float(d.t), "r": float(d.r), "hook": lv * 0.1, "name": d.name, "lvl": lv }
func rod_level() -> int: return int(S.rod)

## The baits you own: worms, plus whatever you've bought at Lou's (no home-made lures in the prototype).
## B cycles through them. Baits never run out, as in the 2D game.
func bait_list() -> Array: return baits.filter(func(b): return not b.get("craft", false) and (not b.has("gear") or S.gear.has(b.gear)))
func bait_name() -> String:
	for b in baits:
		if b.id == S.bait: return b.n
	return "Worms"
func next_bait() -> void:
	var l := bait_list()
	var i := 0
	for k in l.size():
		if l[k].id == S.bait: i = k
	S.bait = l[(i + 1) % l.size()].id

func bait_mul(f: Dictionary) -> float:
	if f.get("junk", false): return 1.0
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
	}
	var pads := {
		"action": [JOY_BUTTON_A], "cancel": [JOY_BUTTON_B], "bait": [JOY_BUTTON_X], "journal": [JOY_BUTTON_BACK],
		"pause": [JOY_BUTTON_START], "left": [JOY_BUTTON_DPAD_LEFT], "right": [JOY_BUTTON_DPAD_RIGHT],
		"up": [JOY_BUTTON_DPAD_UP], "down": [JOY_BUTTON_DPAD_DOWN], "run": [JOY_BUTTON_LEFT_STICK],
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
const COOLER_MAX := 20
func cooler_full() -> bool: return S.cooler.size() >= int(S.cooler_cap)

## Buys something from Lou: a rod goes straight in your hands, a bait goes on your hook.
func buy(g: Dictionary) -> bool:
	var price: int = int(g.price)
	if S.cash < price or owns(g) or locked(g): return false
	S.cash -= price
	if g.id == "cooler": S.cooler_cap = mini(COOLER_MAX, int(S.cooler_cap) + 5)
	else: S.gear[g.id] = 1
	if g.has("rod"): S.rod = maxi(int(S.rod), int(g.rod))
	for b in baits:
		if b.get("gear", "") == g.id: S.bait = b.id
	return true
func owns(g: Dictionary) -> bool: return int(S.cooler_cap) >= COOLER_MAX if g.id == "cooler" else S.gear.has(g.id)
func locked(g: Dictionary) -> bool: return g.get("req") != null and not S.gear.has(g.req)

## Sells one thing from the cooler, or everything. Returns what Lou paid.
func sell(c: Dictionary) -> int:
	if not S.cooler.has(c): return 0
	S.cooler.erase(c); S.cash += int(c.value)
	return int(c.value)
func sell_all() -> int:
	var total := 0
	for c in S.cooler: total += int(c.value)
	S.cooler.clear(); S.cash += total
	return total
