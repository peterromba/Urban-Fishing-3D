extends Node
## Autoload "Sound": the 2D game's sound effects and ambience (rendered by its tools/make_audio.py),
## with the same play() / play_later() calls as its sound.gd.

var streams := {}
var pool: Array[AudioStreamPlayer] = []
var last_played := {}
var amb := {}
var under := false     # down in the storm drains: no birds, no gulls, no rain (drains.gd has its own drips)          # "day", "night", "gulls" -> AudioStreamPlayer
var reel: AudioStreamPlayer
var motor: AudioStreamPlayer   # the skiff's outboard, louder and higher the faster you go

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# effects and ambience on their own buses, so Settings can set their volumes apart
	for b in ["SFX", "Ambience"]:
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus(); AudioServer.set_bus_name(AudioServer.bus_count - 1, b)
	for i in 16:
		var p := AudioStreamPlayer.new(); p.bus = &"SFX"; add_child(p); pool.append(p)
	for k in ["day", "night", "gulls", "rain"]:
		var p := AudioStreamPlayer.new(); p.bus = &"Ambience"; p.volume_db = -80; p.stream = _stream("amb_" + k, true); add_child(p); p.play(); amb[k] = p
	reel = AudioStreamPlayer.new(); reel.bus = &"SFX"; reel.stream = _stream("amb_reel", true); reel.volume_db = -6; add_child(reel)
	motor = AudioStreamPlayer.new(); motor.bus = &"SFX"; motor.stream = _stream("amb_motor", true); motor.volume_db = -80; add_child(motor)

## The outboard: 0 is off, a little above 0 is idling, 1 is flat out.
func set_motor(level: float) -> void:
	if level <= 0.0:
		if motor.playing: motor.stop()
		return
	if not motor.playing: motor.play()
	motor.volume_db = lerpf(-20.0, -7.0, level)
	motor.pitch_scale = lerpf(0.8, 1.25, level)

func _stream(name: String, loop := false) -> AudioStream:
	if not streams.has(name):
		var s: AudioStream = load("res://audio/%s.ogg" % name)
		if s is AudioStreamOggVorbis: s.loop = loop
		streams[name] = s
	return streams[name]

## Plays a one-shot effect. Small pitch changes keep repeats from sounding canned.
func play(name: String, db := 0.0, pitch_var := 0.04) -> void:
	var now := Time.get_ticks_msec()
	if now - int(last_played.get(name, -1000)) < 40: return
	last_played[name] = now
	if not ResourceLoader.exists("res://audio/sfx_%s.ogg" % name): return
	var p: AudioStreamPlayer = null
	for q in pool:
		if not q.playing: p = q; break
	if p == null: p = pool[0]
	p.stream = _stream("sfx_" + name)
	p.volume_db = db
	p.pitch_scale = 1.0 + randf_range(-pitch_var, pitch_var)
	p.play()

func play_later(name: String, delay: float, db := 0.0) -> void:
	get_tree().create_timer(delay).timeout.connect(func(): play(name, db, 0.08))

## Day and night ambience cross-fade with the clock; the reel's whir runs while you reel.
func _process(dt: float) -> void:
	var dk := Game.darkness() / 0.62
	var r: float = Game.wx.rain
	if under:
		for p in amb.values(): _fade(p, -80.0, dt * 4.0)
		return
	_fade(amb.day, lerpf(-14.0, -60.0, dk) - r * 10.0, dt)
	_fade(amb.night, lerpf(-60.0, -14.0, dk) - r * 8.0, dt)
	_fade(amb.gulls, lerpf(-22.0, -60.0, maxf(dk, r)), dt)
	_fade(amb.rain, linear_to_db(maxf(r, 0.001)) - 4.0, dt)

func _fade(p: AudioStreamPlayer, to: float, dt: float) -> void:
	p.volume_db = move_toward(p.volume_db, to, dt * 30.0)

func set_reeling(on: bool) -> void:
	if on and not reel.playing: reel.play()
	elif not on and reel.playing: reel.stop()
