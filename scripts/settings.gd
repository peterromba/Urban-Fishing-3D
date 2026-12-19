extends Node
## Autoload "Settings": the player's settings, kept in user://settings.cfg apart from the save, so a new
## game keeps them. Display (window or full screen, window size, vsync, frame cap), graphics (quality,
## resolution scale), sound (master, effects and ambience volumes), camera (mouse and stick speed, invert,
## field of view) and the keys. `changed` tells main.gd and the player to pick up new values.

signal changed

const PATH := "user://settings.cfg"
const SIZES := [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440)]
const FPS := [30, 60, 120, 144, 0]
const QUALITY := ["Low", "Medium", "High"]
## The actions you can rebind, in the order the Controls page lists them, with what they do.
const REBIND := [["up", "Walk forward"], ["down", "Walk back"], ["left", "Walk left (twitch, pull left)"], ["right", "Walk right (twitch, pull right)"],
	["run", "Run"], ["action", "Cast, strike, reel, lift, talk to Lou"], ["cancel", "Reel your line in, let a catch go"], ["keep", "Put a catch in the cooler"], ["bait", "Switch bait"],
	["boat", "Launch or land your boat"], ["ride", "Get on or off your bike or skateboard"], ["journal", "Journal, Gazette, Wall of Fame"], ["map", "Map"], ["camlock", "Camera lock"],
	["help", "Controls"], ["fullscreen", "Full screen"]]

var v := {
	"fullscreen": false, "size": 0, "vsync": true, "fps": 1,
	"quality": 2, "scale": 100,
	"master": 8, "sfx": 8, "ambience": 7,
	"sens": 10, "pad_sens": 10, "invert": false, "fov": 60,
	"keys": {},     # action -> [physical keycodes], only the ones you've changed
}
var defaults := {}   # action -> [physical keycodes] as the game sets them up

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in REBIND: defaults[a[0]] = _keys_of(a[0])
	if OS.has_feature("mobile"):
		# a phone: start on the fast settings, and turn the camera a little quicker for a thumb
		v.quality = 0; v.scale = 75; v.fov = 65
	var cf := ConfigFile.new()
	if cf.load(PATH) == OK:
		for k in v: v[k] = cf.get_value("settings", k, v[k])
	apply_keys()
	apply.call_deferred(true)

func save() -> void:
	var cf := ConfigFile.new()
	for k in v: cf.set_value("settings", k, v[k])
	cf.save(PATH)

func set_value(k: String, x: Variant) -> void:
	v[k] = x
	apply(k in ["fullscreen", "size"])
	save()

## Puts every setting into effect. The window is only moved and resized when that's what changed.
func apply(window := false) -> void:
	var w := get_window()
	if window and not OS.has_feature("mobile") and not "touch" in OS.get_cmdline_user_args():
		if v.fullscreen:
			w.mode = Window.MODE_FULLSCREEN
		else:
			w.mode = Window.MODE_WINDOWED
			var scr := DisplayServer.screen_get_usable_rect(w.current_screen)
			var s: Vector2i = SIZES[clampi(int(v.size), 0, SIZES.size() - 1)]
			s = Vector2i(mini(s.x, scr.size.x), mini(s.y, scr.size.y - 40))
			w.size = s
			w.position = scr.position + (scr.size - s) / 2
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if v.vsync else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = FPS[clampi(int(v.fps), 0, FPS.size() - 1)]
	w.scaling_3d_scale = clampf(float(v.scale) / 100.0, 0.5, 1.0)
	_bus("Master", v.master); _bus("SFX", v.sfx); _bus("Ambience", v.ambience)
	changed.emit()

func _bus(name: String, level: Variant) -> void:
	var i := AudioServer.get_bus_index(name)
	if i < 0: return
	var x := clampf(float(level) / 10.0, 0.0, 1.0)
	AudioServer.set_bus_mute(i, x <= 0.0)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(x, 0.001)))

## How far the camera turns per pixel of mouse, and per second of stick.
func mouse_k() -> float: return float(v.sens) / 10.0
func pad_k() -> float: return float(v.pad_sens) / 10.0
func invert_k() -> float: return -1.0 if v.invert else 1.0

# ---------- keys ----------
func _keys_of(action: String) -> Array:
	var out := []
	for e in InputMap.action_get_events(action):
		if e is InputEventKey: out.append(int(e.physical_keycode))
	return out

func keys_for(action: String) -> Array:
	return v.keys.get(action, defaults.get(action, []))

func key_text(action: String) -> String:
	var names := []
	for k in keys_for(action): names.append(OS.get_keycode_string(DisplayServer.keyboard_get_keycode_from_physical(k)) if k != 0 else "?")
	return " / ".join(names) if not names.is_empty() else "(none)"

## Gives an action one key (replacing its keys); a key another action had is taken off that one.
func rebind(action: String, key: int) -> String:
	var took := ""
	for a in REBIND:
		var other: String = a[0]
		if other == action: continue
		var ks: Array = keys_for(other).duplicate()
		if key in ks:
			ks.erase(key); v.keys[other] = ks; took = other
	v.keys[action] = [key]
	apply_keys(); save()
	return took

func reset_keys() -> void:
	v.keys = {}
	apply_keys(); save()

## Puts the keys into the InputMap, leaving the controller buttons and sticks as they are.
func apply_keys() -> void:
	for a in REBIND:
		var act: String = a[0]
		for e in InputMap.action_get_events(act):
			if e is InputEventKey: InputMap.action_erase_event(act, e)
		for k in keys_for(act):
			var e := InputEventKey.new(); e.physical_keycode = k; InputMap.action_add_event(act, e)
