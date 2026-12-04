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
	if "save" in OS.get_cmdline_user_args():
		await _save_test(); get_tree().quit(); return
	if "guards" in OS.get_cmdline_user_args():
		await _guards_test(); get_tree().quit(); return
	if "lou" in OS.get_cmdline_user_args():
		await _lou(); get_tree().quit(); return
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

## Lou's: outside, inside, the shop's tabs, buying and selling; and the fishing pose up close.
func _lou() -> void:
	Game.S.min = 11 * 60.0
	_view(Vector2(49.0, 35.0), -PI / 2, 0.25, -0.22, 12.0); await _wait(30); await _shot("lou-1-outside")
	var cs: Vector2 = main.lous.counter_spot()
	_view(cs + Vector2(0.6, 1.6), -PI / 2, 0.3, -0.3, 4.5); await _wait(30); await _shot("lou-2-inside")
	_view(cs + Vector2(0, 0.3), -PI / 2, 0.0, -0.25, 4.5); await _wait(20)
	print("at counter: ", main.lous.at_counter(main.player.tile_pos()), " prompt: ", main.hud.prompt.text)
	Game.S.cooler.append({ "n": "Largemouth Bass", "w": 3.4, "value": 14, "spot": 1, "legend": false, "junk": false })
	Game.S.cooler.append({ "n": "Bluegill", "w": 0.4, "value": 3, "spot": 1, "legend": false, "junk": false })
	main.hud.shop.open(); await _wait(10); await _shot("lou-3-tip")
	main.hud.shop.tab = "sell"; main.hud.shop._draw(); await _wait(10); await _shot("lou-4-sell")
	main.hud.shop._sell_all(); print("cash after selling: ", Game.S.cash, " cooler: ", Game.S.cooler.size())
	main.hud.shop.tab = "gear"; main.hud.shop._draw(); await _wait(10); await _shot("lou-5-gear")
	var rod1: Dictionary = Game.gear[0]
	main.hud.shop._buy(rod1); print("bought rod1: ", Game.S.gear.has("rod1"), " rod: ", Game.rod().name, " cash: ", Game.S.cash)
	var bread: Dictionary = Game.gear.filter(func(g): return g.id == "bread")[0]
	main.hud.shop._buy(bread); print("bait now: ", Game.S.bait, " baits: ", Game.bait_list().map(func(b): return b.id))
	main.hud.shop.close()
	# the fishing pose, from the side
	_view(Vector2(10.0, 16.35), PI / 2, 1.3, -0.15, 4.0); await _wait(10)
	main.fishing.start_cast(); await _wait(20); await _shot("lou-6-pose")

## Saving: change everything, save, wipe it, load it back, and check it all came back.
func _save_test() -> void:
	var S := Game.S
	S.cash = 123; S.day = 3; S.min = 3 * 1440.0 + 600.0; S.gear = { "rod1": 1, "bread": 1 }; S.rod = 1; S.bait = "bread"; S.cooler_cap = 10
	S.cooler.append({ "n": "Largemouth Bass", "w": 3.4, "value": 14, "spot": 1, "legend": false, "junk": false })
	S.journal["Largemouth Bass"] = { "w": 3.4, "n": 2, "spot": 1, "legend": false }; S.caught = 2; S.worth = 28
	main.player.set_tile_pos(Vector2(49.0, 30.0)); await _wait(5)
	main._save()
	Game.S = Game.fresh(); Game.load_game(); S = Game.S
	print("loaded: cash=%s day=%s gear=%s rod=%s bait=%s cap=%s cooler=%d spot type=%d journal n=%s pos=(%.1f, %.1f) rodname=%s" % [S.cash, S.day, S.gear.keys(), S.rod, S.bait, S.cooler_cap, S.cooler.size(), typeof(S.cooler[0].spot), S.journal["Largemouth Bass"].n, S.x, S.y, Game.rod().name])
	print("types ok: ", typeof(S.cash) == TYPE_INT and typeof(S.day) == TYPE_INT and typeof(S.rod) == TYPE_INT)
	main._new_game(); main._new_game()
	Game.S = Game.fresh(); Game.load_game(); S = Game.S
	print("after new game: cash=%s day=%s gear=%s cooler=%d has x=%s" % [S.cash, S.day, S.gear.keys(), S.cooler.size(), S.has("x")])

## Guards, Lou's order and the story.
func _guards_test() -> void:
	var S := Game.S
	Game.S.min = 10 * 60.0
	print("order: ", Game.cur_order().s if Game.cur_order() != null else "none")
	# the golf course: stand in front of the groundskeeper's cart
	var g: Guards = main.guards
	var keeper: Dictionary = g.watchers[0]
	keeper.pos = Vector2(80, 8); keeper.wp = 1; keeper.dir = 0.0
	S.sneak_lesson = true
	S.gear["polo"] = 1
	_view(Vector2(86, 8.5), PI, 0.5, -0.45, 14.0); await _wait(4); await _shot("g-1-golf-day")
	print("with polo: detect %.2f seen=%s" % [g.detect, keeper.seen])
	S.gear.erase("polo")
	keeper.pos = Vector2(80, 8); keeper.wp = 1
	print("detect after a moment: %.2f seen=%s" % [g.detect, keeper.seen])
	var cash0: int = S.cash
	var t := 0
	while not main.hud.shop.visible and t < 600:
		await _wait(1); t += 1
	print("busted: ", main.hud.shop.visible, " cash %d -> %d, at %s, offenses %s" % [cash0, S.cash, main.player.tile_pos(), S.offenses])
	await _wait(5); await _shot("g-2-busted")
	main.hud.shop.close()
	# the power station at night: the floodlight and the cameras
	Game.S.min = 22 * 60.0
	S.gear["lanyard"] = 1; g.player.set_tile_pos(Vector2(84.0, 64.0))
	_view(Vector2(83.0, 64.5), 0.0, 0.0, -0.5, 16.0); await _wait(6); await _shot("g-3-plant-night")
	print("plant: detect %.2f" % g.detect)
	# Heron Lakes gate
	Game.S.min = 12 * 60.0
	_view(Vector2(59.0, 82.0), PI / 2, 0.6, -0.35, 12.0); await _wait(20); g.hoa_t = 2.6; await _wait(2); await _shot("g-4-hoa-gate")
	# Lou's order: two bluegill-ish fish of whatever he wants
	var o = Game.cur_order()
	for i in int(o.count):
		S.cooler.append({ "n": o.match.get("name", o.match.get("has", "Mullet")), "w": float(o.match.get("minw", 2.0)) + 1.0, "value": 5, "spot": int(o.match.get("spot", 1)), "legend": false, "junk": false })
	var cs: Vector2 = main.lous.counter_spot()
	_view(cs + Vector2(0, 0.3), -PI / 2, 0.0, -0.25, 4.5); await _wait(10)
	S.bait_tip = true
	main.hud.shop.open(); main.hud.shop.tab = "order"; main.hud.shop._draw(); await _wait(5); await _shot("g-5-order")
	var c1: int = S.cash
	main.hud.shop._fill_order(); print("order filled: ", S.order.done, " paid ", S.cash - c1)
	main.hud.shop.close()
	# day 7: Chad turns up
	S.day = 7; S.min = 6 * 1440.0 + 9 * 60.0; S.cash = 300
	main.hud.shop.open(); await _wait(5); await _shot("g-6-story")
	print("saga ch: ", S.saga.ch, " goal: ", Story.goal_text())
	main.hud.shop.page_then.call(); await _wait(5); await _shot("g-7-note")
	main.hud.shop._pay(250); await _wait(5); await _shot("g-8-chapter2")
	print("after paying: ch=%d left=%d cash=%d goal=%s" % [S.saga.ch, S.saga.left, S.cash, Story.goal_text()])
	main.hud.shop.close()
	Story.on_catch({ "n": "Old Whiskers", "w": 30.0, "junk": false, "spot": 1 })
	print("caught Old Whiskers: done=", S.saga.done, " goal: ", Story.goal_text())
