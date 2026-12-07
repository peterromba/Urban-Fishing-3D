class_name Weather
extends Node3D
## The 2D game's weather in 3D: sunny, cloudy, rainy days and afternoon thunderstorms, wet streets
## that dry out over a few hours, and mist on the water around dawn. The forecast itself (kind,
## compute, wetness, mist, label, forecast_news) is the 2D game's, so a given day has the same
## weather in both. Game.wx holds the current weather; main.gd tints the sky and light from it, and
## this node rains on the camera and throws the lightning.

var flash := 0.0          # the current lightning flash, 0..1
var rain: GPUParticles3D
var splash: GPUParticles3D

static func kind(day: int) -> String:
	if day <= 2: return "sunny"
	var r := Town.hash2(int(Town.hash2(day, 41) * 1e6), day * 7 + 3)
	return "sunny" if r < 0.42 else "cloudy" if r < 0.62 else "storm" if r < 0.86 else "rain"

static func compute(day: int, h: float) -> Dictionary:
	var k := kind(day)
	var rn := 0.0
	var cloud := 0.6 if k == "cloudy" else 0.1 if k == "sunny" else 0.3
	var storm := false
	if k == "storm":
		if h > 12.5 and h < 18: cloud = 0.9
		if h > 13.5 and h < 17.5:
			rn = minf(1.0, minf((h - 13.5) * 2, (17.5 - h) * 2)); storm = rn > 0.6
	if k == "rain":
		cloud = 0.85
		if h > 8 and h < 19: rn = maxf(0.0, minf(0.75, minf(h - 8, 19 - h)) * (0.55 + 0.45 * sin(h * 1.7)))
	return { "k": k, "rain": rn, "cloud": cloud, "storm": storm }

## How wet the streets are: soaked while it rains, drying out over about four hours after it stops.
static func wetness(day: int, h: float) -> float:
	var w := 0.0
	for k in 17:
		var hh := h - k * 0.25
		var dd := day
		if hh < 0: hh += 24.0; dd -= 1
		if dd < 1: break
		var r: float = compute(dd, hh).rain
		if r > 0.01: w = maxf(w, minf(1.0, r * 1.6) * (1.0 - k / 17.0))
	return w

## Mist over the water around dawn, thicker the morning after a wet day.
static func mist(day: int, h: float) -> float:
	var m := smoothstep(4.6, 5.8, h) * (1.0 - smoothstep(6.8, 8.2, h))
	if m <= 0: return 0.0
	var yk := kind(day - 1) if day > 1 else "sunny"
	return m * (0.8 if yk == "rain" or yk == "storm" else 0.55)

static func label() -> String:
	var wx: Dictionary = Game.wx
	if wx.rain > 0.05: return "Thunderstorm" if wx.storm else "Raining"
	return { "sunny": "Sunny", "cloudy": "Cloudy", "storm": "Storms at 1:30 PM" if Game.hour() < 13.5 else "Clearing up", "rain": "Rain on and off" }[wx.k]

static func forecast_news(day: int) -> String:
	match kind(day):
		"storm": return ["Forecast: Afternoon Thunderstorms, 1:30 to 5:30; Fish Expected to 'Go Nuts'", "Storms This Afternoon; Guards Plan to 'Mostly Stand Under Awnings'"].pick_random()
		"rain": return ["Forecast: Rain All Day; Old-Timer Calls It 'Perfect'", "Soggy Day Ahead; Bait Shop Expects Rush on Ponchos"].pick_random()
	return ""

func _ready() -> void:
	# falling rain: thin streaks in a box that follows the camera
	rain = GPUParticles3D.new()
	rain.amount = 6000
	rain.lifetime = 1.1
	rain.preprocess = 1.1
	rain.local_coords = false
	rain.visibility_aabb = AABB(Vector3(-30, -30, -30), Vector3(60, 60, 60))
	rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(22, 0.5, 22)
	pm.direction = Vector3(0.12, -1, 0.05); pm.spread = 2.0
	pm.initial_velocity_min = 16.0; pm.initial_velocity_max = 20.0
	pm.gravity = Vector3.ZERO
	rain.process_material = pm
	var q := QuadMesh.new(); q.size = Vector2(0.012, 0.55)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	m.albedo_color = Color(0.8, 0.86, 0.94, 0.32)
	# fade the streaks right in front of the camera, which would otherwise be long white bars
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	m.distance_fade_min_distance = 1.5; m.distance_fade_max_distance = 5.0
	q.material = m
	rain.draw_pass_1 = q
	rain.emitting = false
	add_child(rain)
	# little white splashes where it lands
	splash = GPUParticles3D.new()
	splash.amount = 900
	splash.lifetime = 0.25
	splash.local_coords = false
	splash.visibility_aabb = AABB(Vector3(-20, -5, -20), Vector3(40, 10, 40))
	splash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sp := ParticleProcessMaterial.new()
	sp.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	sp.emission_box_extents = Vector3(14, 0, 14)
	sp.direction = Vector3.UP; sp.spread = 40.0
	sp.initial_velocity_min = 0.6; sp.initial_velocity_max = 1.2
	sp.gravity = Vector3(0, -9.8, 0)
	sp.scale_min = 0.5; sp.scale_max = 1.0
	splash.process_material = sp
	var sq := QuadMesh.new(); sq.size = Vector2(0.04, 0.04)
	var smat := m.duplicate(); smat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED; smat.albedo_color = Color(0.85, 0.9, 0.96, 0.4)
	sq.material = smat
	splash.draw_pass_1 = sq
	splash.emitting = false
	add_child(splash)

## Rain around the camera (and the player's feet), and now and then lightning and thunder in a storm.
func update(dt: float, cam: Vector3, feet: Vector3, indoors: bool) -> void:
	var r: float = Game.wx.rain
	var on := r > 0.03 and not indoors
	rain.emitting = on
	splash.emitting = on
	if on:
		rain.amount_ratio = clampf(r, 0.05, 1.0)
		splash.amount_ratio = clampf(r, 0.05, 1.0)
		rain.global_position = cam + Vector3(0, 12, 0)
		splash.global_position = Vector3(feet.x, maxf(feet.y, Town3D.WL) + 0.02, feet.z)
	if flash > 0: flash = maxf(0.0, flash - dt * 2.5)
	if Game.wx.storm and randf() < dt * 0.1:
		flash = 1.0
		# a close strike cracks right away; a far one rolls in a second or two after the flash
		if randf() < 0.3: Sound.play_later("thunder_close", randf_range(0.05, 0.2))
		else: Sound.play_later("thunder", randf_range(0.4, 1.8))
