extends Node
## Takes screenshots of the prototype for checking how it looks:
##   godot --path . res://tools/shots.tscn -- <out folder>
## Needs a real renderer (not --headless).

var out := "user://shots"
var main: Node

func _ready() -> void:
	get_tree().create_timer(600.0).timeout.connect(func(): print("timed out"); get_tree().quit(1))
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	_run.call_deferred()

func _wait(n: int) -> void:
	for i in n: await get_tree().process_frame

func _shot(name: String) -> void:
	await _wait(3)
	var img := get_viewport().get_texture().get_image()
	img.save_png(out.path_join(name + ".png"))
	print("shot ", name, " ", Time.get_ticks_msec())

func _view(p: Vector2, face: float, yaw_off := 0.0, pitch := -0.42, dist := 9.0) -> void:
	var pl: Player = main.player
	pl.set_tile_pos(p); pl.face = face
	pl.yaw = -face + PI / 2 + PI + yaw_off; pl.pitch = pitch; pl.dist = dist; pl.arm.spring_length = dist

func _run() -> void:
	await _wait(10)
	main.hud.help.visible = false
	Game.S.min = 10 * 60.0
	if "look" in OS.get_cmdline_user_args():
		# a quick look at the lighting: downtown by day and the houses at night
		_view(Vector2(40.5, 112.0), PI / 2, 0.3, -0.25, 20.0); await _wait(30); await _shot("look-day")
		Game.S.min = 21 * 60.0
		_view(Vector2(10.0, 11.2), PI / 2, 0.0, -0.3, 10.0); await _wait(30); await _shot("look-night")
		get_tree().quit(); return
	_view(main.START, PI / 2); await _wait(30); await _shot("01-home-pond")
	if "quick" not in OS.get_cmdline_user_args():
		_view(Vector2(30, 47.5), PI / 2, 0.6, -0.35, 14.0); await _wait(20); await _shot("02-canal")
		_view(Vector2(40.5, 112.0), PI / 2, 0.3, -0.25, 20.0); await _wait(20); await _shot("03-downtown")
		_view(Vector2(30.5, 157.5), PI / 2, 1.2, -0.3, 8.0); await _wait(20); await _shot("04-pier")
	# a cast at the pond
	_view(Vector2(10.0, 16.35), PI / 2, 0.0, -0.5, 7.0); await _wait(10)
	main.fishing.start_cast(); await _wait(20); await _shot("05-aiming")
	main.fishing.power = main.fishing.green; main.fishing.release_cast(); await _wait(30); await _shot("06-waiting")
	if main.fishing.bob == null: print("cast missed the water"); get_tree().quit(); return
	# a hooked fish, mid-jump
	var f: Dictionary = Game.spots[1].fish[2]
	main.fishing.fish = f; main.fishing.fw = 4.0; main.fishing.state = "bite"; main.fishing.t = 0.1
	main.fishing.action_down(); main.fishing.holding = false; main.fishing.style = ""; main.fishing.move = "air"; main.fishing.move_t = 0.4; main.fishing.move_len = 0.8
	await _wait(1); await _shot("07-jump")
	main.fishing.move = ""; main.fishing.move_t = 0.0; main.fishing.next_t = 99.0; main.fishing.tension = 0.5; main.fishing.thrash_t = 99.0; await _wait(4); await _shot("08-fight")
	main.fishing.state = "lift"; main.fishing._land(); await _wait(30); await _shot("09-catch-card")
	main.hud.close_card(); main.fishing.cancel()
	Game.S.min = 21 * 60.0
	_view(Vector2(40.5, 112.0), PI / 2, 0.3, -0.25, 20.0); await _wait(40); await _shot("10-downtown-night")
	_view(Vector2(10.0, 11.2), PI / 2, 0.0, -0.3, 10.0); await _wait(30); await _shot("11-houses-night")
	Game.S.min = 19 * 60.0 + 30.0
	_view(Vector2(40.5, 112.0), PI / 2, 0.3, -0.25, 20.0); await _wait(30); await _shot("12-downtown-dusk")
	Game.S.min = 12 * 60.0
	_view(Vector2(10.0, 11.2), PI / 2, 0.0, -0.3, 10.0); await _wait(30); await _shot("13-houses-day")
	get_tree().quit()
