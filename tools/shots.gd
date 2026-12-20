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
	if "iw" in args: Game.S.level = 1; Game.S.x = 25.5; Game.S.y = 172.5; Game.S.face = PI / 2
	if "drains" in args:
		Game.S.level = 2; Game.S.x = Drains.START.x; Game.S.y = Drains.START.y; Game.S.face = PI / 2
		for g in ["flashlight", "waders", "prybar", "geiger"]: Game.S.gear[g] = true
	if "enter" in args and int(Game.S.get("enter_step", 0)) == 0:
		Game.S.min = 22 * 60.0; Game.S.x = Drains.HATCH.x; Game.S.y = Drains.HATCH.y - 0.6; Game.S.face = PI / 2
		for g in ["flashlight", "waders", "prybar", "geiger"]: Game.S.gear[g] = true
		Game.S.cooler = [{ "n": "Bluegill", "w": 0.5, "value": 2, "spot": 1, "legend": false, "junk": false, "day": 1, "tm": 0 }]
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
	if not "enter" in OS.get_cmdline_user_args(): Game.S.min = 10 * 60.0
	if "enter" in OS.get_cmdline_user_args():
		await _enter_test(); return
	if "drains" in OS.get_cmdline_user_args():
		await _drains_test(); get_tree().quit(); return
	if "hatch" in OS.get_cmdline_user_args():
		await _hatch_test(); get_tree().quit(); return
	if "save" in OS.get_cmdline_user_args():
		await _save_test(); get_tree().quit(); return
	if "gear" in OS.get_cmdline_user_args():
		await _gear_test(); get_tree().quit(); return
	if "map" in OS.get_cmdline_user_args():
		await _map_test(); get_tree().quit(); return
	if "phone" in OS.get_cmdline_user_args():
		await _phone_test(); get_tree().quit(); return
	if "ponds" in OS.get_cmdline_user_args():
		Game.S.bait_tip = true; Game.S.sneak_lesson = true; main.hud.shop.close()
		var nat := 0
		for v in main.town.natural: if v: nat += 1
		print("natural tiles ", nat)
		_view(Vector2(13.0, 20.5), -PI / 2, 0.3, -0.45, 9.0); await _wait(40); await _shot("pond-1-maple")
		_view(Vector2(13.0, 20.5), -PI / 2, 2.4, -0.75, 16.0); await _wait(20); await _shot("pond-2-maple-high")
		main.guards.process_mode = Node.PROCESS_MODE_DISABLED
		for sp in MapView.spots():
			var nm: String = String(sp[2])
			if nm.contains("Pond") or nm.contains("Lake") or nm.contains("Lagoon") or nm.contains("Hole"):
				print("spot ", sp[0], " ", nm, " ", sp[1])
				_view(sp[1] + Vector2(0, 3.0), -PI / 2, 0.2, -0.7, 13.0); await _wait(30); main.hud.shop.close(); await _wait(3); await _shot("pond-3-%d" % sp[0])
		get_tree().quit(); return
	if "ride" in OS.get_cmdline_user_args():
		Game.S.bait_tip = true; Game.S.sneak_lesson = true; main.hud.shop.close()
		main.guards.process_mode = Node.PROCESS_MODE_DISABLED
		Game.S.gear["bike"] = true; Game.S.gear["skate"] = true
		var pl: Player = main.player
		# the start of the longest straight run of road going east
		var best := Vector2(44.5, 40.0); var bl := 0
		for y in Town.MH:
			var n := 0
			for x in Town.MW:
				n = n + 1 if Town.t_at(x, y) == Town.T.ROAD and Town.t_at(x, y - 1) == Town.T.ROAD else 0
				if n > bl: bl = n; best = Vector2(x - n + 2.5, y + 0.0)
		print("road run ", bl, " from ", best)
		for r in ["bike", "skate"]:
			pl.set_ride(r)
			_view(best + Vector2(30, 0), 0.0, 0.0, -0.3, 6.0); await _wait(5)
			Input.action_press("up")
			for q in 10:
				await _wait(5)
				print(r, " v ", snapped(pl.ride_v, 0.1), " ", pl.tile_pos().snapped(Vector2(0.1, 0.1)), " locked ", pl.locked, " mode ", pl.ride_mode, " in ", Input.get_vector("left", "right", "up", "down"))
			print(r, " speed ", pl.ride_v, " at ", pl.tile_pos())
			Input.action_release("up")
			pl.yaw = -pl.face; pl.pitch = -0.15; pl.dist = 4.0; pl.arm.spring_length = 4.0
			await _wait(4); await _shot("ride-%s-1-side" % r)
			pl.yaw = -pl.face + PI / 2 + PI * 0.8; pl.pitch = -0.3; pl.dist = 5.0; pl.arm.spring_length = 5.0
			Input.action_press("up"); await _wait(8); await _shot("ride-%s-2-behind" % r)
			Input.action_release("up"); await _wait(40)
			pl.yaw = -pl.face + PI / 2 - 0.4; pl.pitch = -0.2; pl.dist = 4.0; pl.arm.spring_length = 4.0
			await _wait(4); await _shot("ride-%s-3-front-still" % r)
		get_tree().quit(); return
	if "roof" in OS.get_cmdline_user_args():
		Game.S.bait_tip = true; main.hud.shop.close()
		_view(Vector2(48.0, 33.5), -PI / 2, 0.2, -0.75, 12.0); await _wait(40); await _shot("roof-1")
		_view(Vector2(48.0, 33.5), -PI / 2, 2.6, -0.45, 14.0); await _wait(20); await _shot("roof-2")
		get_tree().quit(); return
	if "counter" in OS.get_cmdline_user_args():
		Game.S.bait_tip = true; main.hud.shop.close()
		var cs: Vector2 = main.lous.counter_spot()
		_view(cs + Vector2(-0.3, 0.2), -PI / 2, 0.7, -0.3, 3.0); await _wait(40); main.hud.shop.close(); await _wait(5); await _shot("counter-1")
		_view(cs + Vector2(0.0, 0.2), -PI / 2, 1.5, -0.1, 3.2); await _wait(20); main.hud.shop.close(); await _wait(5); await _shot("counter-2-side")
		_view(cs + Vector2(0.0, 1.5), -PI / 2, 0.4, -0.05, 2.0); await _wait(20); await _shot("counter-3-feet")
		get_tree().quit(); return
	if "lamp" in OS.get_cmdline_user_args():
		Game.S.bait_tip = true; main.hud.shop.close(); main.guards.process_mode = Node.PROCESS_MODE_DISABLED
		if "nolamp" not in OS.get_cmdline_user_args(): Game.S.gear["flashlight"] = true
		Game.S.min = 22 * 60.0
		var p := Vector2(37.6, 51.2)
		var fc := 0.0
		for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			if Town.is_water_t(Town.t_at(floori(p.x + d.x * 1.5), floori(p.y + d.y * 1.5))): fc = d.angle()
		print("tiles E ", Town.t_at(39, 51), " W ", Town.t_at(36, 51), " N ", Town.t_at(37, 49), " S ", Town.t_at(37, 53))
		for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			if Town.is_water_t(Town.t_at(floori(p.x + d.x * 1.6), floori(p.y + d.y * 1.6))): fc = d.angle()
		_view(p, fc, 0.0, -0.45, 6.0); await _wait(60); await _shot("lamp-1")
		_view(p, fc, 0.5, -0.3, 4.0); await _wait(20); await _shot("lamp-2")
		get_tree().quit(); return
	if "wild" in OS.get_cmdline_user_args():
		Game.S.bait_tip = true; Game.S.sneak_lesson = true; main.hud.shop.close()
		main.guards.process_mode = Node.PROCESS_MODE_DISABLED
		var w: Wildlife = main.wild
		print("ducks ", w.ducks.size(), " herons ", w.herons.size())
		if w.ducks.size() > 0:
			var d: Dictionary = w.ducks[0]
			_view(d.pos + Vector2(0, 5.0), -PI / 2, 0.25, -0.3, 6.0); await _wait(40); await _shot("wild-1-ducks")
		if w.herons.size() > 0:
			var h: Dictionary = w.herons[0]
			_view(h.pos + Vector2(4.2, 4.2), -PI * 0.75, 0.0, -0.25, 5.0); await _wait(30); await _shot("wild-2-heron")
		# a fish jump: stand by the water and wait for one, then catch it mid-air
		_view(Vector2(13.0, 20.5), -PI / 2, 0.3, -0.35, 8.0)
		for k in 600:
			w.jump_t = minf(w.jump_t, 0.5)
			await _wait(1)
			if not w.jump.is_empty() and w.jump.t > w.jump.len * 0.4:
				var jp: Vector2 = w.jump.a
				print("jump at ", jp, " ", w.jump.len)
				main.player.yaw = -(jp - main.player.tile_pos()).angle() + PI / 2 + PI
				await _shot("wild-3-jump"); break
		await _wait(30); await _shot("wild-4-ring")
		get_tree().quit(); return
	if "locals" in OS.get_cmdline_user_args():
		Game.S.bait_tip = true; main.hud.shop.close()
		main.guards.process_mode = Node.PROCESS_MODE_DISABLED
		Game.S.min = 11 * 60.0
		_view(Vector2(26.5, 79.0), -PI / 2, 0.4, -0.3, 5.0); await _wait(40); await _shot("locals-1-marge")
		main._talk_local("marge"); await _wait(10); await _shot("locals-2-marge-talk")
		main.hud.shop.close(); await _wait(5)
		Game.S.min = 22 * 60.0
		_view(Vector2(46.4, 94.2), 0.3, -0.5, -0.2, 5.0); await _wait(40); await _shot("locals-3-hector")
		Game.S.rep = 60
		main._talk_local("hector"); await _wait(10); await _shot("locals-4-hector-talk")
		get_tree().quit(); return
	if "floor" in OS.get_cmdline_user_args():
		Game.S.bait_tip = true; main.hud.shop.close()
		_view(Vector2(48.0, 29.6), 0.0, 0.35, -0.35, 4.5); await _wait(40); await _shot("floor-1")
		_view(Vector2(48.0, 30.2), -0.3, 0.6, -0.4, 4.5); await _wait(20); await _shot("floor-2")
		get_tree().quit(); return
	if "fold" in OS.get_cmdline_user_args():
		await _fold_test(); get_tree().quit(); return
	if "bus" in OS.get_cmdline_user_args():
		await _bus_test(); get_tree().quit(); return
	if "iw" in OS.get_cmdline_user_args():
		await _iw_test(); get_tree().quit(); return
	if "folk" in OS.get_cmdline_user_args():
		await _folk_test(); get_tree().quit(); return
	if "rods" in OS.get_cmdline_user_args():
		await _rods_test(); get_tree().quit(); return
	if "lures" in OS.get_cmdline_user_args():
		await _lures_test(); get_tree().quit(); return
	if "menu" in OS.get_cmdline_user_args():
		await _menu_test(); get_tree().quit(); return
	if "title" in OS.get_cmdline_user_args():
		await _title_test(); get_tree().quit(); return
	if "edge" in OS.get_cmdline_user_args():
		await _edge_test(); get_tree().quit(); return
	if "windup" in OS.get_cmdline_user_args():
		await _windup_test(); get_tree().quit(); return
	if "traffic" in OS.get_cmdline_user_args():
		await _traffic_test(); get_tree().quit(); return
	if "fame" in OS.get_cmdline_user_args():
		await _fame_test(); get_tree().quit(); return
	if "weather" in OS.get_cmdline_user_args():
		await _weather_test(); get_tree().quit(); return
	if "gazette" in OS.get_cmdline_user_args():
		await _gazette_test(); get_tree().quit(); return
	if "act2" in OS.get_cmdline_user_args():
		await _act2_test(); get_tree().quit(); return
	if "people" in OS.get_cmdline_user_args():
		await _people_test(); get_tree().quit(); return
	if "pose" in OS.get_cmdline_user_args():
		await _pose_test(); get_tree().quit(); return
	if "boats" in OS.get_cmdline_user_args():
		await _boats_test(); get_tree().quit(); return
	if "guards" in OS.get_cmdline_user_args():
		await _guards_test(); get_tree().quit(); return
	if "lou" in OS.get_cmdline_user_args():
		await _lou(); get_tree().quit(); return
	if "look" in OS.get_cmdline_user_args():
		# a quick look at the lighting: downtown by day and the houses at night
		_view(Vector2(40.5, 112.0), PI / 2, 0.3, -0.25, 20.0); await _wait(30); await _shot("look-day")
		Game.S.min = 21 * 60.0
		_view(Vector2(10.0, 11.2), PI / 2, 0.0, -0.3, 10.0); await _wait(30); await _shot("look-night")
		_view(Vector2(40.5, 112.0), PI / 2, 0.3, -0.05, 6.0); await _wait(30); await _shot("look-downtown-night")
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
	main.fishing.move = ""; main.fishing.move_t = 0.0; main.fishing.next_t = 99.0; main.fishing.tension = 0.5; main.fishing.thrash_t = 99.0; main.fishing.run_t = 99.0; main.fishing.run = 0.0
	main.fishing.ang = 0.8; Input.action_press("left"); await _wait(2)
	print("fight: ang %.2f pull %d" % [main.fishing.ang, main.fishing.pull])
	await _shot("08-fight")
	await _wait(6); print("after pulling left: ang %.2f" % main.fishing.ang); Input.action_release("left")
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
	main.hud.shop.tab = "sell"; main.hud.shop._rebuild(); await _wait(10); await _shot("lou-4-sell")
	main.hud.shop._sell_all(); print("cash after selling: ", Game.S.cash, " cooler: ", Game.S.cooler.size())
	main.hud.shop.tab = "gear"; main.hud.shop._rebuild(); await _wait(10); await _shot("lou-5-gear")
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
	main.hud.shop.open(); main.hud.shop.tab = "order"; main.hud.shop._rebuild(); await _wait(5); await _shot("g-5-order")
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
	Story.on_catch({ "n": "Old Whiskers", "w": 30.0, "junk": false, "spot": 1, "legend": true, "mutant": false })
	print("caught Old Whiskers: done=", S.saga.done, " goal: ", Story.goal_text())

## A land tile right beside water of the given region, scanning from (x0, y0).
func _bank(reg: int, x0: int, y0: int) -> Vector2:
	for r in range(0, 60):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r: continue
				var x := x0 + dx
				var y := y0 + dy
				if not Town.inb(x, y): continue
				var t := Town.t_at(x, y)
				if Town.is_water_t(t) or t in Town.BLOCK: continue
				for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var nx: int = x + d.x
					var ny: int = y + d.y
					if Town.inb(nx, ny) and Town.t_at(nx, ny) == Town.T.WATER and Town.region[Town.idx(nx, ny)] == reg:
						return Vector2(x + 0.5, y + 0.5)
	return Vector2(-1, -1)

func _paddle(action: String, frames: int) -> void:
	Input.action_press(action)
	await _wait(frames)
	Input.action_release(action)

## The boats: buy the kayak, launch it on the canal, paddle, duck under a bridge, fish from it, land it;
## then the marina, the skiff, the open ocean past the markers.
func _boats_test() -> void:
	var S := Game.S
	var pl: Player = main.player
	S.cash = 2000; S.bait_tip = true; S.sneak_lesson = true
	var kayak: Dictionary = Game.gear.filter(func(g): return g.id == "kayak")[0]
	print("buy kayak: ", Game.buy(kayak), " cash ", S.cash)
	var bank := _bank(2, 30, 47)
	print("bank: ", bank)
	_view(bank, PI / 2, 0.4, -0.35, 9.0); await _wait(6)
	print("launch: ", pl.launch_spot(), " prompt: ", main.hud._idle_prompt())
	print(pl.toggle_boat())
	await _wait(6)
	pl.yaw = -pl.face + PI / 2 + PI + 0.5; pl.pitch = -0.35
	await _wait(4); await _shot("b-1-kayak")
	var p0 := pl.tile_pos()
	await _paddle("up", 20)
	print("paddled from %s to %s, boat_v %s, in_boat %s" % [p0, pl.tile_pos(), pl.boat_v, pl.in_boat()])
	await _wait(4); await _shot("b-2-paddling")
	# under the first canal bridge
	var br: Dictionary = Town.bridges[0]
	var bx := (float(br.x0) + float(br.x1) + 1.0) / 2.0
	var by := (float(br.y0) + float(br.y1) + 1.0) / 2.0
	print("bridge tile boatable: ", Boats.boatable(int(bx), int(by), "kayak"), " under: ", Boats.under_bridge(Vector2(bx, by)))
	pl.set_tile_pos(Vector2(bx - 2.6, by)); pl.face = 0.0
	pl.yaw = -pl.face + PI / 2 + PI + 1.2; pl.pitch = -0.12; pl.dist = 7.0
	await _wait(4); await _shot("b-3-bridge-approach")
	pl.set_tile_pos(Vector2(bx, by)); await _wait(8)
	print("duck: %.2f" % pl.duck)
	await _shot("b-4-under-bridge")
	# fishing from the kayak
	pl.set_tile_pos(Vector2(bx - 5.0, by)); pl.face = PI; pl.yaw = -pl.face + PI / 2 + PI; pl.pitch = -0.4; pl.dist = 8.0
	await _wait(6)
	main.fishing.start_cast(); await _wait(10)
	main.fishing.power = main.fishing.green; main.fishing.release_cast(); await _wait(20); await _shot("b-5-fishing-kayak")
	print("bob: ", main.fishing.bob, " state ", main.fishing.state)
	main.fishing.cancel(); await _wait(3)
	# land on the nearest bank
	var land_at := _bank(2, floori(bx - 5.0), floori(by))
	var w := land_at
	for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		var q: Vector2 = land_at + d
		if Town.t_at(floori(q.x), floori(q.y)) == Town.T.WATER: w = q; break
	pl.set_tile_pos(w); await _wait(4)
	print("beach: ", pl.beach_spot(), " -> ", pl.toggle_boat(), " parked ", S.parked)
	await _wait(6)
	var kp: Array = S.parked.kayak
	pl.face = (Vector2(kp[0], kp[1]) - pl.tile_pos()).angle(); pl.yaw = -pl.face + PI / 2 + PI + 0.6; pl.pitch = -0.45
	await _wait(4)
	print("parked kayak node: visible %s at %s" % [main.boats.parked_k.visible, main.boats.parked_k.global_position])
	await _shot("b-6-landed")
	# the marina
	_view(Boats.MARINA_DOOR + Vector2(0, 0.2), -PI / 2, 0.0, -0.3, 6.0); await _wait(10)
	print("marina prompt: ", main.hud._idle_prompt())
	main.hud.shop.open_marina(); await _wait(5); await _shot("b-7-marina")
	var skiff: Dictionary = Game.gear.filter(func(g): return g.id == "skiff")[0]
	main.hud.shop._buy(skiff); await _wait(3)
	print("skiff: ", S.gear.has("skiff"), " parked ", S.parked.get("skiff"))
	main.hud.shop.close()
	_view(Vector2(87.5, 161.0), 0.0, 0.8, -0.35, 12.0); await _wait(10)
	await _shot("b-8-docks")
	print("skiff launch: ", pl.launch_spot())
	print(pl.toggle_boat())
	await _wait(5)
	pl.face = PI / 2; pl.yaw = -pl.face + PI / 2 + PI
	await _wait(2)
	Input.action_press("run")
	await _paddle("up", 30)
	Input.action_release("run")
	print("skiff at %s v %s" % [pl.tile_pos(), pl.boat_v])
	pl.yaw = -pl.face + PI / 2 + PI + 0.6; pl.pitch = -0.3
	await _wait(3); await _shot("b-9-skiff")
	# out past the channel markers at sunset
	Game.S.min = 18 * 60.0 + 40.0
	pl.set_tile_pos(Vector2(46.0, 173.5)); pl.face = PI / 2
	pl.yaw = -pl.face + PI / 2 + PI + 2.8; pl.pitch = -0.2; pl.dist = 10.0
	await _wait(20); await _shot("b-10-offshore-dusk")
	print("offshore spot: ", Game.spots[main.fishing.region_at(Vector2(46.0, 178.5))].name)
	_save_check()

func _save_check() -> void:
	Game.save_game()
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Game.save_path()))
	print("saved boat=%s kind=%s parked=%s" % [d.boat, d.boat_kind, d.parked])

## Lou's other gear: the storm drain grate (flashlight and waders), a manhole (pry bar), the Geiger counter
## at the outflow, polarized sunglasses, and a fish story with the camera.
func _gear_test() -> void:
	var S := Game.S
	var pl: Player = main.player
	var f: Fishing = main.fishing
	S.cash = 2000; S.bait_tip = true; S.sneak_lesson = true
	# the grate without the gear
	var g := Vector2(Drain.GRATE.x + 0.5, Drain.GRATE.y - 1.0)
	_view(g, PI / 2, 0.2, -0.25, 7.0); await _wait(8)
	await _paddle("up", 10)
	print("no gear: at %s inside=%s open=%s" % [pl.tile_pos(), Drain.inside(pl.tile_pos()), main.drain.open])
	await _shot("gr-1-grate-locked")
	for id in ["flashlight", "waders"]:
		print("buy ", id, ": ", Game.buy(Game.gear.filter(func(x): return x.id == id)[0]))
	await _wait(3)
	_view(g, PI / 2, 0.0, -0.25, 7.0); await _wait(3)
	await _paddle("up", 25)
	print("with gear: at %s inside=%s open=%s" % [pl.tile_pos(), Drain.inside(pl.tile_pos()), main.drain.open])
	pl.set_tile_pos(Vector2(48.0, 64.0)); pl.face = 0.0; pl.yaw = -pl.face + PI / 2 + PI + 0.4; pl.pitch = -0.3
	await _wait(10); await _shot("gr-2-in-the-drain")
	f.start_cast(); await _wait(6); f.power = f.green; f.release_cast(); await _wait(15)
	print("drain cast: bob ", f.bob, " spot ", f.spot)
	await _shot("gr-3-drain-fishing")
	f.cancel(); await _wait(2)
	# a manhole
	print("manholes: ", f.manholes.size())
	var m: Vector2 = f.manholes[0]
	var best := 9999.0
	for mm in f.manholes:
		var d: float = mm.distance_to(Vector2(30, 40))
		if d < best: best = d; m = mm
	_view(m + Vector2(0, 0.8), -PI / 2, 0.3, -0.45, 6.0); await _wait(8)
	print("manhole prompt (no bar): ", main.hud._idle_prompt())
	print("buy prybar: ", Game.buy(Game.gear.filter(func(x): return x.id == "prybar")[0]))
	print("manhole near: ", f.manhole_near(), " prompt: ", main.hud._idle_prompt())
	f.start_manhole(f.manhole_near()); await _wait(6)
	await _shot("gr-4-manhole")
	f.bite_at = 0.0; await _wait(6)
	print("manhole state: ", f.state, " fish ", f.fish.n if f.fish != null else "none")
	f.cancel(); await _wait(2)
	# the Geiger counter at the power station outflow
	print("buy geiger: ", Game.buy(Game.gear.filter(func(x): return x.id == "geiger")[0]))
	_view(Vector2(90.0, 60.5), PI / 2, 0.4, -0.4, 9.0); await _wait(20)
	print("cpm %.0f dose %.3f" % [main.hud.cpm, float(S.dose)])
	await _shot("gr-5-geiger")
	# polarized sunglasses on the bay in daylight
	S.gear["shades"] = 1
	_view(Vector2(20.5, 156.0), PI / 2, 0.0, -0.5, 9.0); await _wait(30)
	print("shade tags: ", f.shade_labels.size())
	await _shot("gr-6-shades")
	# a fish story with the camera
	S.gear["camera"] = 1
	S.cooler.append({ "n": "Largemouth Bass", "w": 4.2, "value": 17, "spot": 1, "legend": false, "junk": false })
	var cs: Vector2 = main.lous.counter_spot()
	_view(cs + Vector2(0, 0.3), -PI / 2, 0.0, -0.25, 4.5); await _wait(10)
	main.hud.shop.open(); main.hud.shop._sell_all(); main.hud.shop.tab = "story"; main.hud.shop._rebuild(); await _wait(5)
	await _shot("gr-7-story")
	main.hud.shop._tell_story(1); await _wait(5)
	print("rep after story: ", S.rep, " ", Game.rep_title())
	await _shot("gr-8-story-told")
	main.hud.shop.tab = "gear"; main.hud.shop._rebuild(); await _wait(5); await _shot("gr-9-gear")
	main.hud.shop.close()

## Lou and each kind of guard, up close from the front.
func _people_test() -> void:
	Game.S.sneak_lesson = true
	Game.S.min = 11 * 60.0
	var cs: Vector2 = main.lous.counter_spot()
	_view(cs + Vector2(0, 0.3), -PI / 2, 0.0, -0.1, 2.6); await _wait(40); await _shot("pp-1-lou")
	_view(cs + Vector2(0.25, 0.05), -PI / 2, 0.35, -0.02, 1.1); await _wait(20); await _shot("pp-2-lou-close")
	var lp: Vector3 = main.lous.lou.global_position
	var lt := Vector2(lp.x, lp.z) / Town3D.TS
	_view(lt + Vector2(0.9, -0.25), PI, -0.5, -0.05, 2.0); await _wait(20); await _shot("pp-2b-lou-behind")
	# a line-up by the pond: a security guard, a groundskeeper, the HOA and the dog handler, either side of you
	var g: Guards = main.guards
	Game.S.min = 10 * 60.0
	var navy := Color("#24365a")
	var who := [[navy, navy, navy], [Color("#2f8a3e"), Color("#d9c28a"), Color("#d9c28a")], [Color("#f3a6a0"), Color("#f4efe4"), Color("#f4efe4")], [Color("#3d4a52"), navy, navy]]
	var xs := [9.9, 10.55, 11.85, 12.5]
	for i in 4:
		var b: Node3D = g._person(g, who[i][0], who[i][1], who[i][2])
		b.global_position = Town3D.w3(xs[i], 16.35, 0.0); b.rotation.y = PI
	_view(Vector2(11.2, 16.35), PI / 2, PI, -0.05, 3.4); await _wait(30); await _shot("pp-3-lineup")
	_view(Vector2(11.2, 16.35), PI / 2, PI + 0.5, -0.02, 1.6); await _wait(10); await _shot("pp-4-guard-close")
	_view(Vector2(11.2, 16.35), PI / 2, PI + 1.3, -0.05, 3.2); await _wait(10); await _shot("pp-5-side")
	_view(Vector2(11.2, 16.35), PI / 2, 0.5, -0.1, 1.8); await _wait(10); await _shot("pp-6-behind")

## The angler up close: standing, walking, running, the wind-up, the cast, holding, reeling, the fight,
## the lift, waders, and the face.
func _pose_test() -> void:
	var pl: Player = main.player
	var f: Fishing = main.fishing
	Game.S.bait_tip = true; Game.S.sneak_lesson = true
	var at := Vector2(10.0, 16.35)
	_view(at, PI / 2, PI - 0.5, -0.12, 3.2); await _wait(20); await _shot("ps-01-idle")
	_view(at, PI / 2, PI, -0.05, 1.3); await _wait(10); await _shot("ps-02-face")
	_view(at, PI / 2, PI - 0.55, 0.0, 0.8); await _wait(10); await _shot("ps-02b-close")
	# walking and running east along the bank, seen from the side
	_view(Vector2(6.0, 15.5), 0.0, -PI / 2, -0.1, 4.0); await _wait(10)
	Input.action_press("right"); await _wait(14); await _shot("ps-03-walk"); await _wait(5); await _shot("ps-03b-walk")
	Input.action_press("run"); await _wait(14); await _shot("ps-04-run")
	Input.action_release("run"); Input.action_release("right"); await _wait(10)
	# the cast, seen side on
	_view(at, PI / 2, PI / 2 + 0.25, -0.1, 4.0); await _wait(10)
	f.start_cast(); await _wait(30); f.t = 1.2; await _wait(1); print("power ", f.power)
	await _shot("ps-05-windup")
	f.power = f.green; f.release_cast(); await _wait(3); await _shot("ps-06-cast")
	await _wait(40); await _shot("ps-07-hold")
	pl.yaw += 0.9; await _wait(2)
	f.holding = true; await _wait(10); await _shot("ps-08-reeling"); f.holding = false
	# a fish on
	var fd: Dictionary = Game.spots[1].fish[2]
	f.fish = fd; f.fw = 4.0; f.state = "bite"; f.t = 0.1; await _wait(1); await _shot("ps-09-bite")
	f.action_down(); f.holding = true; f.style = ""
	f.move = ""; f.move_t = 0.0; f.next_t = 99.0; f.tension = 0.6; f.thrash_t = 99.0; f.run_t = 99.0; f.run = 0.0
	await _wait(2); await _shot("ps-10-hookset")
	print("state after hookset: ", f.state)
	await _wait(25); await _shot("ps-11-fight")
	f.ang = 0.8; Input.action_press("left"); await _wait(10); await _shot("ps-12-pull"); Input.action_release("left")
	f.state = "lift"; f.lift_t = 9.0; f.t = 0.0; await _wait(15); await _shot("ps-13-lift")
	f.cancel(); await _wait(10)
	Game.S.gear["flashlight"] = 1; Game.S.gear["waders"] = 1
	_view(Vector2(48.0, 64.0), PI / 2, PI - 0.5, -0.12, 3.2); await _wait(20); await _shot("ps-14-drain-waders")

## Act II, start to finish: the TV at Lou's, each chapter's card, the Slam at the marina, the end.
func _act2_test() -> void:
	var S := Game.S
	var sh: Shop = main.hud.shop
	S.bait_tip = true; S.sneak_lesson = true; S.cash = 600
	S.saga.ch = 7; S.saga.finished = true; S.saga.fin_day = 8; S.day = 9; S.min = 11 * 60.0
	var cs: Vector2 = main.lous.counter_spot()
	print("goal before: ", Story.goal_text())
	_view(cs + Vector2(0, 0.3), -PI / 2, 0.0, -0.25, 4.5); await _wait(10)
	sh.open(); await _wait(10); await _shot("a2-1-reel-deal")
	print("act2 ch ", S.act2.ch, " goal: ", Story.goal_text())
	sh.close(); _view(cs + Vector2(0.6, 1.6), -PI / 2, 0.3, -0.12, 4.5); await _wait(20); await _shot("a2-2-tv")
	Story.on_catch({ "n": "Snook", "w": 6.0, "spot": 14, "junk": false, "legend": false, "mutant": false })
	print("ch1 done: ", S.act2.done)
	sh.open(); await _wait(10); await _shot("a2-3-arowana"); sh.close()
	Story.on_catch({ "n": "The Golden Arowana", "w": 12.0, "spot": 16, "junk": false, "legend": true, "mutant": false })
	sh.open(); await _wait(5); sh.close()
	print("ch ", S.act2.ch, " (sea legs) done: ", S.act2.done, " cash ", S.cash, " rep ", S.rep)
	S.cash += 500
	var skiff: Dictionary = Game.gear.filter(func(g): return g.id == "skiff")[0]
	Game.buy(skiff); Story.check(); print("bought skiff, done: ", S.act2.done)
	sh.open(); await _wait(10); await _shot("a2-4-slam-chapter"); sh.close()
	# the Slam: day 13 is a Slam day
	S.day = 13; S.min = 9 * 60.0; Game.new_order()
	print("tour day: ", Story.tour_day(13), " fmt ", Story.tour_fmt(13), " chip: ", Story.tour_chip())
	_view(Boats.MARINA_DOOR, -PI / 2, 0.0, -0.25, 4.5); await _wait(10)
	sh.open_marina(); sh.tab = "slam"; sh._rebuild(); await _wait(10); await _shot("a2-5-slam-signup")
	sh._slam_sign(); print("signed: ", S.tour.signed, " cash ", S.cash)
	S.min = 10 * 60.0
	S.cooler.append({ "n": "Tarpon", "w": 60.0, "value": 90, "spot": 14, "legend": false, "junk": false, "day": 13, "tm": S.min })
	S.cooler.append({ "n": "Snook", "w": 9.0, "value": 20, "spot": 14, "legend": false, "junk": false, "day": 13, "tm": S.min })
	S.cooler.append({ "n": "Mullet", "w": 2.0, "value": 4, "spot": 14, "legend": false, "junk": false, "day": 12, "tm": 600.0 })
	print("chip: ", Story.tour_chip(), " slam fish: ", Story.slam_fish().map(func(c): return c.n))
	var kept := Game.sell_all(); print("sell all kept: ", S.cooler.map(func(c): return c.n), " paid ", kept)
	sh._rebuild(); await _wait(10); await _shot("a2-6-slam-signed")
	sh._slam_weigh(); await _wait(10); await _shot("a2-7-weigh-in")
	print("place ", S.tour.place, " trophies ", S.trophies.size(), " act2 done ", S.act2.done)
	sh.close()
	_view(cs + Vector2(0, 0.3), -PI / 2, 0.0, -0.25, 4.5); await _wait(10)
	sh.open(); await _wait(10); await _shot("a2-8-old-glory"); sh.close()
	Story.on_catch({ "n": "Old Glory", "w": 500.0, "spot": 15, "junk": false, "legend": true, "mutant": false })
	sh.open(); await _wait(10); await _shot("a2-9-the-end")
	print("finished: ", S.act2.finished, " goal: '", Story.goal_text(), "'")
	sh.tab = "note"; sh._rebuild(); sh.close(); sh.open(); sh.tab = "note"; sh._rebuild(); await _wait(10); await _shot("a2-10-note")
	Game.save_game(); Game.load_game(); print("after reload: act2 ", S.act2, " trophies ", Game.S.trophies)

## The Gazette: headlines from a legend, a purchase and the next day's Slam, the pop-up, and the journal's Gazette page.
func _gazette_test() -> void:
	var S := Game.S
	S.bait_tip = true; S.sneak_lesson = true; S.cash = 500
	_view(Vector2(10.0, 16.35), PI / 2, 0.4, -0.3, 8.0); await _wait(10)
	Story.on_catch({ "n": "Old Whiskers", "w": 31.0, "spot": 1, "junk": false, "legend": true, "mutant": false })
	await _wait(40); await _shot("gz-1-legend-toast")
	Game.buy(Game.gear.filter(func(g): return g.id == "kayak")[0])
	S.day = 5; S.min = 5 * 1440.0 - 1.0; await _wait(30)
	print("day ", S.day, " news: ", S.news.map(func(n): return "%d %s" % [int(n.day), n.text]))
	await _wait(400); await _shot("gz-2-slam-eve-toast")
	main.hud.toggle_journal(); main.hud.toggle_journal(); await _wait(5); await _shot("gz-3-gazette-page")
	main.hud.toggle_journal(); print("journal closed: ", not main.hud.journal.visible)
	Game.save_game(); Game.load_game(); print("after reload: ", Game.S.news.size(), " headlines, first day type ", typeof(Game.S.news[0].day))

## Weather and the king tide: a storm afternoon with lightning, wet streets after it, dawn mist,
## and Low Street flooded on a tide day with fish in the flood.
func _weather_test() -> void:
	var S := Game.S
	S.bait_tip = true; S.sneak_lesson = true
	var storm := 3
	while Weather.kind(storm) != "storm": storm += 1
	var tide := storm + 1
	while tide % 4 != 3: tide += 1
	print("storm day ", storm, " tide day ", tide, " kinds 1-16: ", range(1, 17).map(func(d): return Weather.kind(d)))
	var at := func(d: int, h: float): S.day = d; S.min = (d - 1) * 1440.0 + h * 60.0
	if "mist" in OS.get_cmdline_user_args():
		at.call(storm + 1, 5.6); await _wait(5)
		_view(Vector2(10.0, 11.2), PI / 2, 0.0, -0.2, 9.0); await _wait(20)
		print("mist: ", main.mist, " at ", Game.clock_text()); await _shot("wx-4-dawn-mist")
		S.day = tide - 1; S.min = (tide - 1) * 1440.0 - 1.0; await _wait(20)
		print("news: ", S.news.slice(0, 4).map(func(n): return n.text))
		return
	at.call(storm, 15.5); await _wait(5)
	_view(Vector2(36.0, 36.0), 0.3, 0.2, -0.25, 9.0); await _wait(90)
	print("wx ", Game.wx, " label ", Weather.label())
	await _shot("wx-1-storm")
	for i in 3: main.weather.flash = 1.0; await _wait(1)
	main.weather.flash = 1.0; await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out.path_join("wx-2-lightning.png"))
	at.call(storm, 18.6); await _wait(60)
	print("wet at 6:36 PM: ", main.wet)
	await _shot("wx-3-wet-streets")
	at.call(storm + 1, 5.6); await _wait(5)
	_view(Vector2(10.0, 11.2), PI / 2, 0.0, -0.2, 9.0); await _wait(20)
	print("mist: ", main.mist)
	await _shot("wx-4-dawn-mist")
	at.call(tide, 9.0); await _wait(10)
	_view(Vector2(18.0, 61.4), PI / 2, 0.5, -0.38, 11.0); await _wait(30)
	await _shot("wx-5-low-street-before")
	at.call(tide, 11.0); await _wait(160)
	var n7: int = main.fishing.shadows.filter(func(sh): return sh.reg == 7).size()
	print("flood ", Game.flood_level(), " region at Low St: ", main.fishing.region_at(Vector2(18.5, 63.5)), " fish in the flood: ", n7, " chip: ", Game.tide_chip())
	await _shot("wx-6-king-tide")
	main.player.set_tile_pos(Vector2(18.0, 62.5)); _view(Vector2(18.0, 62.5), PI / 2, 0.0, -0.3, 7.0); await _wait(20)
	main.fishing.start_cast(); await _wait(30); await _shot("wx-7-cast-in-flood")
	main.fishing.cancel()
	at.call(tide, 15.0); await _wait(60)
	print("after 3 PM: flood ", Game.flood_level(), " leaving: ", main.fishing.shadows.filter(func(sh): return sh.reg == 7 and not sh.leaving).size())
	S.day = tide - 1; S.min = (tide - 1) * 1440.0 - 1.0; await _wait(20)
	print("news: ", S.news.slice(0, 4).map(func(n): return n.text))

## Lou's Wall of Fame: plaques on the east wall, mounted legends on the west wall, the pop-up and the journal page.
func _fame_test() -> void:
	var S := Game.S
	S.bait_tip = true; S.sneak_lesson = true; S.min = 11 * 60.0
	_view(Vector2(49.5, 29.6), 0.0, 0.0, -0.1, 3.0); await _wait(30); await _shot("fame-1-empty")
	for n in ["Old Whiskers", "The Bridge Troll", "The Gray Ghost", "Old Glory", "The Golden Arowana", "Reactor Goliath"]:
		S.journal[n] = { "n": 1, "w": 20.0 + n.length(), "legend": true, "spot": 1 }
	S.stats.catches = 30; S.stats.storm = 1; S.stats.offshore = 1; S.saga.finished = true
	print("earned: ", Story.check_ach().map(func(a): return a[1]), " cash ", S.cash, " rep ", S.rep)
	await _wait(80); await _shot("fame-2-toast")
	await _wait(5); await _shot("fame-3-plaques")
	_view(Vector2(48.6, 30.0), PI, 0.0, -0.1, 3.0); await _wait(30); await _shot("fame-4-legends")
	_view(Vector2(47.4, 30.8), PI, -0.75, 0.05, 1.6); await _wait(30); await _shot("fame-6-legends-close")
	main.hud.toggle_journal(); main.hud.toggle_journal(); main.hud.toggle_journal(); await _wait(5); await _shot("fame-5-page")
	main.hud.toggle_journal(); print("closed: ", not main.hud.journal.visible)
	Game.save_game(); Game.load_game(); print("after reload: ", Game.S.ach, " again: ", Story.check_ach().size())

## Cars and boat traffic: cars on the streets by day and night, a car honking and bumping you, and a
## marina boat heading out, honking at your kayak and rolling it over.
func _traffic_test() -> void:
	var S := Game.S
	S.bait_tip = true; S.sneak_lesson = true; S.min = 10 * 60.0
	var hits := [0, 0]
	main.traffic.hit_player.connect(func(_c): hits[0] += 1)
	main.harbor.hit_player.connect(func(_b): hits[1] += 1)
	_view(Vector2(37.5, 108.0), PI / 2, 0.3, -0.3, 22.0); await _wait(120); await _shot("tr-1-downtown")
	# stand in a car's lane, four tiles ahead of it
	var c = main.traffic.cars[0]
	c.careful = false
	var at: Vector2 = c.p + Vector2(c.d) * 4.0
	main.player.set_tile_pos(at); main.player.face = Vector2(-Vector2(c.d)).angle()
	_view(at, Vector2(-Vector2(c.d)).angle(), 0.6, -0.2, 7.0)
	for i in 240:
		await get_tree().process_frame
		if i == 25: await _shot("tr-3-honk")
		if hits[0] > 0: break
	print("car hits: ", hits[0], " car ", Traffic.colour_name(c.col), " horn_age ", c.horn_age, " you now ", main.player.tile_pos(), " road? ", Town.t_at(floori(main.player.tile_pos().x), floori(main.player.tile_pos().y)) == Town.T.ROAD)
	await _wait(10); await _shot("tr-4-after-hit")
	if main.hud.shop.visible: main.hud.shop.close()
	S.min = 21 * 60.0
	_view(Vector2(37.5, 108.0), PI / 2, 0.3, -0.2, 18.0); await _wait(90); await _shot("tr-5-night")
	# the marina: your kayak out in the bay, and a boat heading out east toward it
	S.min = 11 * 60.0
	S.gear["kayak"] = 1
	S.boat = true; S.boat_kind = "kayak"
	var b = main.harbor.boats[0]
	var spot := Vector2(b.slip.x + 12.0, 168.5)
	main.player.set_tile_pos(spot); main.player.face = PI
	await _wait(5); main.player.set_tile_pos(spot)
	_view(spot, PI, 0.35, -0.3, 13.0)
	main.harbor.test_route = 1; main.harbor.test_go = true
	var shot_out := false
	var shot_horn := false
	for i in 1500:
		await get_tree().process_frame
		if not shot_out and b.centre.y > 165.0: shot_out = true; await _shot("tr-6-boat-out")
		if not shot_horn and b.horn_age > 0.3: shot_horn = true; await _shot("tr-7-boat-horn")
		if hits[1] > 0: break
	print("boat hits: ", hits[1], " in boat now: ", S.boat, " capsizes ", S.get("capsizes", 0))
	await _wait(10); await _shot("tr-8-capsized")


## The map (M) and the camera lock (C).
func _map_test() -> void:
	var S := Game.S
	S.bait_tip = true; S.sneak_lesson = true; S.min = 10 * 60.0
	S.journal["Bluegill"] = { "n": 1, "w": 0.4, "legend": false, "spot": 1 }
	S.gear["kayak"] = 1; Boats.parked()["kayak"] = [30.0, 47.5, 0.0, 30.0, 47.5]
	_view(Vector2(46.0, 34.5), -PI / 2, 0.0, -0.3, 9.0); await _wait(20)
	main._toggle_map(); await _wait(10); await _shot("map-1-near-you")
	main.hud.map.zoom = 1.0; main.hud.map.queue_redraw(); await _wait(5); await _shot("map-2-whole-town")
	main.hud.map.zoom = 4.0; main.hud.map.center = Vector2(49, 30); await _wait(5); await _shot("map-3-close")
	main._toggle_map(); print("map closed: ", not main.hud.map.visible)
	# camera lock: turn the camera off to one side, then walk forward; it should swing round behind you
	main.player.cam_lock = true
	main.player.face = 0.0; main.player.yaw = -0.0 + PI / 2 + PI + 1.3
	var before := angle_difference(main.player.yaw, PI / 2 + PI)
	Input.action_press("up")
	await _wait(60)
	Input.action_release("up")
	print("cam lock: yaw off behind before ", snappedf(before, 0.01), " after ", snappedf(angle_difference(main.player.yaw, -main.player.face + PI / 2 + PI), 0.01))
	await _shot("map-4-camlock")


## The wind-up while you hold the cast: a run of frames, side on, to see the rod sway.
func _windup_test() -> void:
	var f: Fishing = main.fishing
	Game.S.bait_tip = true; Game.S.sneak_lesson = true
	var at := Vector2(10.0, 16.35)
	_view(at, PI / 2, PI / 2 + 0.25, -0.1, 4.0); await _wait(20)
	f.start_cast()
	for i in 8:
		await get_tree().create_timer(0.3).timeout
		print("wu %d power %.2f rod pitch %.2f" % [i, f.power, main.player.angler._rod_pitch_now()])
		await _shot("wu-%d" % i)


## Past the edges of the map: grass on out, the canals running on, the bay opening into the sea.
func _edge_test() -> void:
	Game.S.bait_tip = true; Game.S.sneak_lesson = true
	for v in [["edge-1-west", Vector2(2.5, 45.0), PI, -0.12], ["edge-2-north", Vector2(40.0, 2.5), -PI / 2, -0.12],
			["edge-3-east-canal", Vector2(109.5, 48.5), 0.3, -0.18], ["edge-4-south-sea", Vector2(3.5, 158.5), PI * 0.8, -0.1],
			["edge-5-high", Vector2(4.5, 40.0), PI * 0.85, -0.6]]:
		_view(v[1], v[2], 0.0, v[3], 9.0); await _wait(25); await _shot(v[0])


## The title screen: up, with the controls card, the start-over question, then Continue into the game.
func _title_test() -> void:
	Game.S.x = 10.0; Game.S.y = 11.2; Game.S.face = PI / 2
	main.hud.help.visible = false
	main._show_title()
	var m0: float = Game.S.min
	await _wait(60); await _shot("title-1")
	print("clock held: ", is_equal_approx(Game.S.min, m0), " version ", TitleScreen.version())
	main.menu.open("settings", true); await _wait(5); await _shot("title-2-settings")
	print("title not paused: ", not get_tree().paused)
	main.menu.back(); print("menu closed: ", not main.menu.visible)
	main.title._ask_new(); await _wait(5); await _shot("title-3-start-over")
	main.title._go(false); await _wait(90)
	print("title gone: ", main.title == null, " hud ", main.hud.visible, " clock moving: ", Game.S.min > m0)
	await _shot("title-4-in-game")


## The pause menu, Settings and Controls: pausing, scrolling, a rebind, quality, and a small window.
func _menu_test() -> void:
	var m: GameMenu = main.menu
	Game.S.bait_tip = true; Game.S.sneak_lesson = true
	_view(Vector2(10.0, 11.2), PI / 2, 0.0, -0.3, 7.0); await _wait(20)
	m.open("pause"); var t0: float = Game.S.min
	await _wait(20); await _shot("menu-1-pause")
	print("paused: ", get_tree().paused, " clock held: ", is_equal_approx(Game.S.min, t0))
	m._go("settings"); await _wait(5); await _shot("menu-2-settings")
	m.scroll.scroll_vertical = 10000; await _wait(5); await _shot("menu-3-settings-bottom")
	m.back(); m._go("controls"); await _wait(5); await _shot("menu-4-controls")
	m.scroll.scroll_vertical = 10000; await _wait(5); await _shot("menu-5-controls-bottom")
	var took := Settings.rebind("map", KEY_N)
	print("rebind map to N: ", Settings.key_text("map"), " took from: ", took, " event ok: ", InputMap.action_get_events("map").any(func(e): return e is InputEventKey and e.physical_keycode == KEY_N))
	Settings.reset_keys(); print("reset: ", Settings.key_text("map"), " / walk ", Settings.key_text("up"))
	m.waiting_for = "bait"; m._show("controls", false); await _wait(5); await _shot("menu-6-waiting-key")
	m.back(); m.back(); m.back()
	print("closed: ", not m.visible, " unpaused: ", not get_tree().paused)
	Settings.set_value("quality", 0); await _wait(10); await _shot("menu-7-low-quality")
	print("low: ssao ", main.env.ssao_enabled, " glow ", main.env.glow_enabled)
	Settings.set_value("quality", 2); Settings.set_value("fov", 75); print("fov ", main.player.cam.fov)
	Settings.set_value("fov", 60)
	# a small window: the panel fits and scrolls
	get_window().size = Vector2i(960, 540); await _wait(10)
	m.open("controls"); await _wait(10); await _shot("menu-8-small-window")
	m.close(); get_window().size = Vector2i(1280, 720)
	DirAccess.remove_absolute(Settings.PATH)


## Home-made lures: a part on a bank, the workbench, making lures, fishing them, wearing one out, stripping junk.
## Townspeople: walkers on the sidewalks (day, rain, late night), dogs, and locals fishing the banks.
func _folk_test() -> void:
	var S := Game.S
	S.bait_tip = true; S.sneak_lesson = true; S.min = 10 * 60.0
	var fk: Townsfolk = main.folk
	print("walkers ", fk.walkers.size(), " anglers ", fk.anglers.size(), " at ", fk.anglers.map(func(a): return [a.at, Town.region[Town.idx(floori(a.at.x), floori(a.at.y))]]))
	for a in fk.anglers: a.erase("on")      # they come and go only while you are away; this is the same as having been away
	var t0 := Time.get_ticks_msec()
	await _wait(60)
	print("60 frames: ", Time.get_ticks_msec() - t0, " ms; visible walkers ", fk.walkers.filter(func(w): return w.visible).size())
	# the angler nearest home
	var a0: Dictionary = fk.anglers[0]
	for a in fk.anglers: if a.at.distance_to(Vector2(10, 16)) < a0.at.distance_to(Vector2(10, 16)): a0 = a
	var back: Vector2 = -a0.d
	_view(a0.at + back * 1.6 + Vector2(-back.y, back.x) * 0.8, (a0.d as Vector2).angle(), 0.3, -0.2, 3.2); await _wait(30); await _shot("fk-1-angler")
	_view(a0.at + Vector2(-back.y, back.x) * 1.3, (a0.d as Vector2).angle(), 2.2, -0.1, 2.6); await _wait(20); await _shot("fk-2-angler-close")
	var t1 := Time.get_ticks_usec()
	for q in 200: fk.update(0.016)
	print("folk.update: ", (Time.get_ticks_usec() - t1) / 200, " usec each")
	var a1: Dictionary = fk.anglers[0]
	back = -a1.d
	_view(a1.at + back * 2.0 + Vector2(-back.y, back.x) * 1.0, (a1.d as Vector2).angle(), 0.3, -0.2, 4.0); await _wait(30); await _shot("fk-2b-bay-angler")
	# bring a crowd to a downtown sidewalk
	var spot := Vector2(40.5, 112.5)
	var k := 0
	for w in fk.walkers:
		for tries in 200:
			var c := Vector2i(floori(spot.x) + randi_range(-7, 7), floori(spot.y) + randi_range(-7, 7))
			if not Townsfolk._walkable(c): continue
			var ex := Townsfolk._exits(c, Vector2i.ZERO)
			if ex.is_empty(): continue
			w.cell = c; w.d = ex.pick_random(); w.next = c + w.d; w.p = Vector2(c) + Vector2(0.5, 0.5); k += 1
			break
	print("moved ", k)
	_view(spot, PI / 2, 0.3, -0.25, 9.0); await _wait(90); await _shot("fk-3-downtown")
	_view(spot, PI / 2, 0.3, -0.1, 3.5); await _wait(60); await _shot("fk-4-street-level")
	var dogw = null
	for w in fk.walkers: if w.dog != null and w.visible: dogw = w
	if dogw != null:
		_view(dogw.p + Vector2(1.5, 0.6), PI, 0.5, -0.1, 2.5); await _wait(8); await _shot("fk-5-dog")
	# someone walking at you stops, then turns back
	var w0: Townsfolk.Walker = fk.walkers[0]
	w0.p = main.player.tile_pos() - Vector2(w0.d) * 0.6; w0.pause = 0.0
	await _wait(10); print("stops for you: ", not w0.moving)
	# rain: umbrellas
	var rd := 2
	while Weather.kind(rd) != "rain": rd += 1
	S.day = rd; S.min = (rd - 1) * 1440.0 + 12 * 60.0
	_view(spot, PI / 2, 0.3, -0.2, 6.0); await _wait(30); await _shot("fk-6-rain")
	print("umbrellas up: ", fk.walkers.filter(func(w): return w.visible and w.umbrella.visible).size())
	# late at night hardly anyone is out (people change only while you're away, so step away and back)
	S.min = (rd - 1) * 1440.0 + 1 * 60.0
	_view(Vector2(10, 16.35), PI / 2, 0.0, -0.3, 5.0); await _wait(20)
	print("out at 1 AM: ", fk.walkers.filter(func(w): return w.out).size(), " of ", fk.walkers.size(), "; anglers out: ", fk.anglers.filter(func(a): return a.on).size())
	await _wait(5)

## Home-built rods: a rod part on a bank, the workbench's rod tab, building one, and fishing it.
func _rods_test() -> void:
	var S := Game.S
	var f: Fishing = main.fishing
	S.bait_tip = true; S.sneak_lesson = true; S.min = 10 * 60.0
	var by := {}
	for i in Crafting.spots.size(): if not by.has(Crafting.spots[i][1]): by[Crafting.spots[i][1]] = i
	print("spots: ", Crafting.spots.size(), " rod parts at: ", Crafting.ROD_PARTS.map(func(p): return [p, Crafting.spots[by[p]][0]] if by.has(p) else [p, "MISSING"]))
	var n := 1
	for pid in ["p_glass", "p_bigreel", "p_foam"]:
		var sp: Vector2 = Crafting.spots[by[pid]][0]
		_view(sp + Vector2(0.7, 0.3), PI, 0.5, -0.4, 3.0); await _wait(20)
		print(pid, " near: ", Crafting.near(main.player.tile_pos()), " prompt: ", main.hud.prompt.text)
		await _shot("rd-%d-%s" % [n, pid]); n += 1
	print(Crafting.pick(by["p_glass"]), " | glass ", Crafting.count("p_glass"))
	print("salvage paddle -> ", Crafting.salvage_part("Kayak Paddle"), ", bottle -> ", Crafting.salvage_part("Message in a Bottle"))
	_view(Crafting.BENCH + Vector2(1.0, 0.0), PI, 0.5, -0.3, 4.5); await _wait(20)
	main.hud.shop.open_bench(); main.hud.shop.tab = "rodbench"; main.hud.shop._rebuild(); await _wait(10); await _shot("rd-4-rod-tab-one-part")
	print("can build with only a blank: ", Crafting.can_build(main.hud.shop.rod_pick))
	for p in Crafting.ROD_PARTS: S.parts[p] = 3
	main.hud.shop.rod_pick = ["p_graphite", "p_bigreel", "p_foam"]; main.hud.shop._rebuild(); await _wait(10); await _shot("rd-5-rod-tab-picked")
	print("before: ", Game.rod(), " level ", Game.rod_level())
	Crafting.build_rod(main.hud.shop.rod_pick); main.hud.shop.hello = "You build a home-built graphite rod. It's in your hands."; main.hud.shop._rebuild(); await _wait(10); await _shot("rd-6-built")
	print("after: ", Game.rod(), " level ", Game.rod_level(), " parts left ", S.parts)
	main.hud.shop.close()
	_view(Vector2(10.0, 16.35), PI / 2, PI - 0.6, -0.1, 2.2); await _wait(20); await _shot("rd-7-graphite-foam")
	Crafting.build_rod(["p_glass", "p_reel", ""]); await _wait(10); await _shot("rd-8-glass-tape")
	print("glass: ", Game.rod())
	_view(Vector2(10.0, 16.35), PI / 2, 0.0, -0.3, 5.0); await _wait(10)
	f.start_cast(); await _wait(6); f.power = f.green; f.release_cast(); await _wait(40); await _shot("rd-9-fishing")
	f.cancel()
	# a shop rod goes straight in your hands; the home one stays in the rack
	S.cash = 5000
	for g in Game.gear_at(""):
		if g.has("rod") and int(g.rod) == 1: print("bought: ", Game.buy(g), " now ", Game.rod().name, " use_home ", S.use_home)
	await _wait(10); await _shot("rd-10-shop-rod-again")
	Game.save_game(); Game.load_game(); print("after load: homerod ", S.homerod.get("name", "none"), " use_home ", Game.S.use_home)

func _lures_test() -> void:
	var S := Game.S
	var f: Fishing = main.fishing
	S.bait_tip = true; S.sneak_lesson = true; S.min = 10 * 60.0
	# the bottle caps on Maple Park Pond's bank
	var i0 := -1
	for i in Crafting.spots.size(): if Crafting.spots[i][1] == "p_caps" and i0 < 0: i0 = i
	var sp: Vector2 = Crafting.spots[i0][0]
	print("spots: ", Crafting.spots.size(), " caps at ", sp)
	_view(sp + Vector2(0.8, -0.3), PI * 0.9, -0.4, -0.35, 3.5); await _wait(20)
	print("near: ", Crafting.near(main.player.tile_pos()), " prompt: ", main.hud.prompt.text)
	await _shot("lu-1-part")
	print(Crafting.pick(i0)); main.parts._refresh(); print("gone: ", not main.parts.glints[i0][0].visible, " caps ", Crafting.count("p_caps"))
	# the workbench
	_view(Crafting.BENCH + Vector2(1.0, 0.0), PI, 0.5, -0.3, 4.5); await _wait(20)
	print("at bench: ", Parts3D.at_bench(main.player.tile_pos()), " prompt: ", main.hud.prompt.text)
	await _shot("lu-2-bench")
	for p in ["p_beads", "p_wire", "p_spoon", "p_feather", "p_glow"]: S.parts[p] = 2
	main.hud.shop.open_bench(); await _wait(10); await _shot("lu-3-bench-page")
	Crafting.make("popper"); main.hud.shop.hello = "You made a bottle-cap popper. It's on your line now."; main.hud.shop._rebuild(); await _wait(5)
	await _shot("lu-4-made")
	main.hud.shop.close()
	print("bait: ", S.bait, " list: ", Game.bait_list().map(func(b): return b.id), " name: ", Game.bait_name())
	# fish the popper on the pond
	_view(Vector2(10.0, 16.35), PI / 2, 0.0, -0.3, 5.0); await _wait(15)
	f.start_cast(); await _wait(6); f.power = f.green; f.release_cast(); await _wait(30)
	await _shot("lu-5-popper")
	main.player.dist = 3.0; main.player.pitch = -0.2; main.player.yaw += 0.0; await _wait(15); await _shot("lu-5b-popper-close")
	f.twitch_side(1); print("popping: ", f.lure_pull()); f.since_tw = 1.0; print("pause: ", f.lure_pull())
	f.cancel()
	Crafting.make("jig"); f.start_cast(); await _wait(6); f.power = f.green; f.release_cast(); await _wait(30)
	await _shot("lu-6-jig")
	f.cancel()
	Crafting.make("spoon"); f.start_cast(); await _wait(6); f.power = f.green; f.release_cast(); await _wait(8)
	print("spoon flutter: ", f.flutter > 0, " ", f.lure_pull())
	await _shot("lu-7-spoon")
	f.cancel()
	# wear one out
	var c := { "n": "Bluegill", "junk": false }
	for k in 7: var m := Crafting.wear(c); if m != "": print("after ", k + 1, ": ", m)
	print("bait now ", S.bait)
	# strip junk at Lou's
	S.cooler.append({ "n": "Shopping Cart", "w": 30.0, "value": 2, "spot": 2, "legend": false, "junk": true, "day": 1, "tm": 0 })
	main.hud.shop.open(); await _wait(10); await _shot("lu-8-strip")
	print(Crafting.salvage(S.cooler[-1]), " wire ", Crafting.count("p_wire"))
	main.hud.shop.close()
	main._toggle_map(); main.hud.map.zoom = 4.0; main.hud.map.center = Vector2(14, 12); await _wait(5); await _shot("lu-9-map")
	main._toggle_map()

## Ironwater: the town from a few places, the coach, Dot's counter, the motel and Walt.
func _iw_test() -> void:
	var S := Game.S
	S.bait_tip = true; S.sneak_lesson = true; S.min = 10 * 60.0
	print("level ", Town.level, " spots ", MapView.spots().map(func(s): return s[0]))
	main.hud.shop.close()
	var views := [["iw-1-station", Vector2(25.5, 172.5), -PI / 2, 0.0, -0.35, 12.0], ["iw-2-outfitter", Places.OUTFITTER + Vector2(0, 1.5), -PI / 2, 0.0, -0.3, 8.0],
		["iw-3-dam", Vector2(56.0, 52.0), -PI / 2, 0.0, -0.3, 22.0], ["iw-4-viaduct", Vector2(40.5, 98.5), -PI / 2, 0.0, -0.15, 14.0],
		["iw-5-walt", Places.WALT + Vector2(-1.6, 1.0), -0.3, 0.0, -0.25, 5.0], ["iw-6-motel", Places.MOTEL + Vector2(0, 1.5), -PI / 2, 0.0, -0.3, 8.0],
		["iw-7-viaduct-river", Vector2(56.0, 106.0), -PI / 2, 0.0, -0.1, 20.0]]
	for v in views:
		_view(v[1], v[2], v[3], v[4], v[5]); await _wait(40); await _shot(v[0])
	S.min = 22 * 60.0; _view(Vector2(40.5, 98.5), -PI / 2, 0.0, -0.15, 14.0); await _wait(60); await _shot("iw-8-viaduct-night")
	S.min = 10 * 60.0
	_view(Places.STOPS[1][1][1] + Vector2(0, 1.5), -PI / 2, 0.4, -0.2, 5.0); await _wait(30); await _shot("iw-16-stop")
	main.player.set_tile_pos(Places.STOPS[1][1][1]); await _wait(5)
	main._open_coach(1); await _shot("iw-9-coach")
	main.hud.shop.close(); main.hud.shop.open_dot(); await _shot("iw-10-dot")
	main.hud.shop.tab = "gear"; main.hud.shop._rebuild(); await _shot("iw-11-dot-gear")
	main.hud.shop.close(); main._open_motel(); await _shot("iw-12-motel")
	main.hud.shop.close(); main._talk_walt(); await _shot("iw-13-walt")
	main.hud.shop.close(); S.coach_in = true; S.iw_seen = false; main._welcome(); await _shot("iw-14-arrival")
	main.hud.shop.close(); main.hud.map.open(); await _wait(10); await _shot("iw-15-map")

## The Route 1 bus: a stop, the bus card and the map with the stops on it.
func _bus_test() -> void:
	var S := Game.S
	S.bait_tip = true; S.sneak_lesson = true; S.min = 10 * 60.0
	main.hud.shop.close()
	var bp: Vector2 = Places.stops()[2][1]
	_view(bp + Vector2(-1.5, 0.5), 0.0, 0.5, -0.2, 5.0); await _wait(40); await _shot("bus-1-stop")
	main.player.set_tile_pos(bp); await _wait(5)
	main._open_coach(2); await _shot("bus-2-card")
	main.hud.shop.close(); main.hud.map.open(); main.hud.map.zoom = 1.0; await _wait(10); await _shot("bus-3-map")
	main.hud.map.close()
	# the old-timer and Rosa
	_view(Places.OLDTIMER + Vector2(-1.2, -1.0), 0.6, 0.6, -0.2, 3.5); await _wait(40); await _shot("bus-4-oldtimer")
	main.player.set_tile_pos(Places.OLDTIMER + Vector2(-1.0, 0)); main.player.face = 0.0; await _wait(3)
	main._talk_oldtimer(); await _shot("bus-5-oldtimer-tip")
	main.hud.shop.close()
	_view(Places.ROSA + Vector2(-1.3, -0.4), 0.3, 0.6, -0.2, 3.5); await _wait(40); await _shot("bus-6-rosa")
	main._talk_rosa(); await _shot("bus-7-rosa-tip")

## The rod in two pieces while you walk, and going back together when you cast.
func _fold_test() -> void:
	var S := Game.S
	S.bait_tip = true; S.sneak_lesson = true; S.min = 10 * 60.0
	main.hud.shop.close()
	var pl: Player = main.player
	var a: Angler = pl.angler
	print("fold at start ", a.fold)
	# walk along the path by the pond for a couple of seconds
	_view(Vector2(10.0, 11.2), 0.0, 1.9, -0.15, 3.2)
	Input.action_press("right"); await _wait(70); Input.action_release("right"); await _wait(25)
	print("fold after walking ", a.fold)
	pl.yaw = -pl.face + PI / 2 + PI + 1.9; await _wait(5); await _shot("fold-1-carried")
	pl.yaw = -pl.face + PI / 2 + PI + 0.5; await _wait(5); await _shot("fold-2-carried-back")
	# cast: it goes back together first
	a.want_join = true
	for i in 6:
		await _wait(4)
		pl.yaw = -pl.face + PI / 2 + PI + 1.9
		if i in [1, 3]: await _shot("fold-3-joining-%d" % i)
	await _wait(20); print("fold after joining ", a.fold); await _shot("fold-4-together")

# ---------- touch controls (run with `-- <dir> phone touch` and --resolution 2400x1080) ----------
func _touch(i: int, at: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new(); e.index = i; e.position = at; e.pressed = down
	Input.parse_input_event(e)

func _drag(i: int, at: Vector2, rel: Vector2) -> void:
	var e := InputEventScreenDrag.new(); e.index = i; e.position = at; e.relative = rel
	Input.parse_input_event(e)

## A canvas point (what the touch layer lays out in) as a window point (what a finger reports).
func _win(p: Vector2) -> Vector2: return get_viewport().get_final_transform() * p

func _tap(canvas_p: Vector2) -> void:
	_touch(5, _win(canvas_p), true); await _wait(3); _touch(5, _win(canvas_p), false); await _wait(3)

func _phone_test() -> void:
	var S := Game.S
	S.bait_tip = true; S.sneak_lesson = true; S.min = 10 * 60.0
	main.hud.shop.close(); main.guards.process_mode = Node.PROCESS_MODE_DISABLED
	await _wait(10)
	var vs := get_viewport().get_visible_rect().size
	print("touch on ", Touch.on, " canvas ", vs, " window ", get_window().size)
	await _shot("phone-1-start")
	# the thumbstick: thumb down on the left, push up
	var p0: Vector2 = main.player.tile_pos()
	var at := Vector2(170, vs.y - 150)
	_touch(0, _win(at), true); await _wait(2)
	for k in 6: _drag(0, _win(at + Vector2(0, -12 * (k + 1))), Vector2(0, -12) * 1.875); await _wait(1)
	await _wait(40)
	print("walked ", snappedf(main.player.tile_pos().distance_to(p0), 0.01), " tiles, run ", Input.is_action_pressed("run"))
	await _shot("phone-2-walk")
	_touch(0, _win(at), false); await _wait(5)
	# at Maple Park Pond's edge now: the big button casts, the bar, then again to let fly
	var big := Vector2(vs.x - 130, vs.y - 128)
	print("near water ", main.fishing.near_water())
	await _tap(big); await _wait(40)
	print("after tap: ", main.fishing.state)
	await _shot("phone-3-power")
	await _tap(big); await _wait(90)
	print("after second tap: ", main.fishing.state)
	await _shot("phone-4-wait")
	for k in 600:
		if main.fishing.state == "bite": break
		await _wait(1)
	if main.fishing.state == "bite":
		_touch(6, _win(big), true); await _wait(60)
		print("holding: ", main.fishing.state)
		await _shot("phone-4b-fight")
		_touch(6, _win(big), false); await _wait(3)
	main.fishing.cancel(); await _wait(5)
	# look: a finger dragged on the right
	var y0: float = main.player.yaw
	var lp := Vector2(vs.x * 0.7, vs.y * 0.5)
	_touch(1, _win(lp), true)
	for k in 5: _drag(1, _win(lp + Vector2(-20 * (k + 1), 0)), Vector2(-20, 0) * 1.875); await _wait(1)
	_touch(1, _win(lp), false)
	print("looked: yaw moved ", snappedf(main.player.yaw - y0, 0.01))
	# the catch card, then Keep
	var fish := { "n": "Bluegill", "w": 0.6, "value": 4, "spot": 1, "legend": false, "junk": false, "release": false, "note": "", "mutant": false, "record": true, "pull": 1.0, "fish": {} }
	main._on_landed(fish); await _wait(10)
	await _shot("phone-5-card")
	await _tap(big)
	print("kept: card open ", main.hud.card_open(), " cooler ", S.cooler.size())
	main.hud.shop.open(); await _wait(10); await _shot("phone-6-shop")
	main.hud.shop.close(); await _wait(5)
	await _tap(Vector2(vs.x / 2 - 171, 34))   # Menu
	await _wait(5); print("menu open ", main.menu.visible)
	await _shot("phone-7-menu")
	main.menu._go("controls"); await _wait(5); await _shot("phone-8-controls")
	main.menu._go("settings"); await _wait(5); await _shot("phone-9-settings")
	main.menu.close(); await _wait(5)
	await _tap(Vector2(vs.x / 2 - 57, 34))   # Map
	await _wait(10); print("map open ", main.hud.map.visible)
	await _shot("phone-10-map")
	await _tap(Vector2(vs.x - 80, 160)); await _wait(5)   # +
	await _shot("phone-11-map-zoomed")
	await _tap(Vector2(vs.x - 80, 90))   # Close map
	print("map closed ", not main.hud.map.visible)

## The storm drains (drains.gd): every room, the Glow Pool's mutants, the Geiger needle, the King waking up.
##   godot --path . res://tools/shots.tscn -- <dir> drains
func _drains_test() -> void:
	var S := Game.S
	Game.S.min = 22 * 60.0; Game.S.bait_tip = true; Game.S.sneak_lesson = true
	main.hud.shop.close()
	var f: Fishing = main.fishing
	print("level ", Town.level, " tiles open ", Town.tile.count(0) , " regions 30/31/32: ", f.regtiles.get(30, []).size(), "/", f.regtiles.get(31, []).size(), "/", f.regtiles.get(32, []).size())
	await _wait(30)
	_view(Drains.START + Vector2(0, 2.5), -PI / 2, 0.25, -0.2, 6.0); await _wait(30); await _shot("dr-1-entry-shaft")
	print("prompt at ladder: ", main.hud._idle_prompt() if Drains.near_ladder(main.player.tile_pos()) else "(not near)")
	_view(Vector2(10.5, 13.6), 0.0, 0.0, -0.18, 6.5); await _wait(30); await _shot("dr-2-interceptor")
	_view(Vector2(36.5, 18.6), 0.0, -0.35, -0.25, 7.0); await _wait(30); await _shot("dr-3-interceptor-catwalk")
	_view(Vector2(58.0, 13.4), 0.0, 0.0, -0.3, 7.0); await _wait(30); await _shot("dr-4-junction")
	_view(Vector2(62.8, 40.0), PI / 2, 0.0, -0.3, 7.0); await _wait(30); await _shot("dr-5-to-glow-pool")
	_view(Vector2(60.0, 49.0), PI / 2, 0.3, -0.45, 7.5); await _wait(40)
	print("geiger at glow pool: ", Drains.geiger(main.player.tile_pos(), f))
	await _shot("dr-6-glow-pool")
	_view(Vector2(84.0, 18.6 - 2.5), 0.0, 0.0, -0.2, 6.5); await _wait(30); await _shot("dr-7-service-tunnel")
	var pil := 0
	for y in range(30, 64):
		for x in range(72, 110): if Town.t_at(x, y) == Town.T.BLD and Drains.open_t(x + 1, y) and Drains.open_t(x - 1, y): pil += 1
	print("cistern pillars ", pil)
	_view(Vector2(90.0, 34.5), PI / 2, 0.15, -0.12, 7.5); await _wait(30); await _shot("dr-8-cistern")
	_view(Vector2(80.5, 56.5), -0.5, 0.0, -0.1, 6.5); await _wait(30); await _shot("dr-8b-cistern-from-pipe")
	# three mutants: the King wakes and comes up
	for i in 3: main._drains_catch({ "n": "Glowing Bass", "mutant": true })
	print("tonight ", Drains.tonight(), " awake ", Drains.king_awake())
	await _wait(5)
	main._drains_update(0.1); await _wait(5)
	var king = null
	for sh in f.shadows: if sh.fish.n == Drains.KING: king = sh
	print("king shadow: ", king != null, " pos ", king.pos if king else null)
	if king: king.pos = Drains.CIS + Vector2(-2, -4); king.goal = king.pos
	_view(Drains.CIS + Vector2(-1.5, -7.6), PI / 2, 0.1, -0.5, 7.5); await _wait(30)
	print("geiger at cistern: ", Drains.geiger(main.player.tile_pos(), f))
	await _shot("dr-9-king-awake")
	# cast at the cistern
	f.start_cast(); await _wait(6)
	var want: float = (f.tgt.pos as Vector2).distance_to(f.ppos())
	f.power = (want - Fishing.MINR) / (f.reach() - Fishing.MINR); f.green = f.power
	print("cistern cast from ", f.ppos(), " at ", f.tgt.pos, " power ", f.power)
	f.release_cast(); await _wait(20)
	print("cistern cast: bob ", f.bob, " spot ", f.spot, " state ", f.state)
	await _shot("dr-10-cistern-cast")
	f.cancel()
	# the King on the catch card
	main._on_landed({ "n": Drains.KING, "w": 187.0, "value": 3000, "spot": 32, "legend": true, "junk": false, "release": false, "note": Game.spots[32].fish[-1].note, "mutant": true, "record": true, "pull": 1.0, "fish": Game.spots[32].fish[-1] })
	await _wait(20); await _shot("dr-11-king-card")
	main._keep_catch(); await _wait(5)
	print("after king: ", Drains.tonight(), " news ", S.news[0])
	# the map down here
	main._toggle_map(); await _wait(10); await _shot("dr-12-map"); main.hud.map.close()
	# 5:31 AM: the second siren
	Game.S.min = float(Game.S.day) * 1440.0 + 5.52 * 60.0
	main._drains_update(0.1); await _wait(10); await _shot("dr-13-siren")

## The hatch in Port Mullet, at night, with and without the gear.
func _hatch_test() -> void:
	Game.S.min = 22 * 60.0; Game.S.bait_tip = true; Game.S.sneak_lesson = true
	main.hud.shop.close()
	_view(Drains.HATCH + Vector2(0, -1.0), PI / 2, 0.3, -0.5, 6.0); await _wait(40)
	print("no gear: ", main.hud._idle_prompt())
	await _shot("dh-1-hatch-no-gear")
	for g in ["flashlight", "waders", "prybar"]: Game.S.gear[g] = true
	await _wait(5)
	print("gear, night: ", main.hud._idle_prompt())
	await _shot("dh-2-hatch-night")
	Game.S.min = 12 * 60.0; await _wait(5)
	print("gear, noon: ", main.hud._idle_prompt())
	_view(Drains.HATCH + Vector2(0, -1.0), PI / 2, 0.3, -0.6, 5.0); await _wait(20)
	await _shot("dh-3-hatch-day")

## Down the hatch, the arrival page, up the ladder, then the 6 AM flush (each one reloads the scene).
func _enter_test() -> void:
	var step := int(Game.S.get("enter_step", 0))
	Game.S.enter_step = step + 1
	print("enter step ", step, " level ", Town.level, " at ", main.player.tile_pos(), " drains_in '", Game.S.get("drains_in", ""), "' clock ", Game.clock_text())
	match step:
		0:
			Game.S.bait_tip = true; Game.S.sneak_lesson = true; main.hud.shop.close()
			print("prompt: ", main.hud._idle_prompt())
			main._enter_drains()
		1:
			await _wait(20); await _shot("de-1-arrival-page")
			main.hud.shop.close(); await _wait(5)
			print("at ladder? ", Drains.near_ladder(main.player.tile_pos()), " prompt: ", main.hud._idle_prompt())
			var m0: float = Game.S.min
			await _wait(60)
			print("clock moved ", Game.S.min - m0, " game minutes in 60 frames")
			main._leave_drains()
		2:
			await _wait(20); await _shot("de-2-back-up")
			main._enter_drains()
		3:
			await _wait(5); main.hud.shop.close()
			Game.S.min = float(Game.S.day) * 1440.0 + 6.01 * 60.0
			await _wait(10)
		4:
			await _wait(20); await _shot("de-3-flushed")
			print("cooler after flush: ", Game.S.cooler.size(), " lost ", Game.S.get("flush_lost", ""))
			get_tree().quit()
