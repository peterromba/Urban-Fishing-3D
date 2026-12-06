extends Node
## Rides the coach to Ironwater and back, checking each end.
func _ready() -> void:
	var S := Game.S
	if not S.has("cc_step"):
		Game.reset(); S = Game.S
		S.cc_step = 0; S.cash = 100; S.bait_tip = true
		for n in ["Bluegill", "Tilapia", "Largemouth Bass", "Channel Catfish", "Mullet", "Koi", "Snook", "Peacock Bass"]: S.journal[n] = { "w": 1.0, "n": 1, "spot": 1 }
		S.gear["kayak"] = 1; S.parked = { "kayak": [50.0, 40.0, 0.0, 50.0, 41.0] }
	var main = load("res://scenes/main.tscn").instantiate(); add_child(main)
	for i in 20: await get_tree().process_frame
	print("step %d: level %d Town %s at %s cash %d msg '%s' page %s parked %s" % [S.cc_step, S.level, Town.NAMES[Town.level], main.player.tile_pos(), S.cash, main.hud.msg.text, main.hud.shop.visible, S.parked])
	for i in Places.stops().size():
		var bp: Vector2 = Places.stops()[i][1]
		var t := Town.t_at(floori(bp.x), floori(bp.y))
		main.player.force_land(bp); await get_tree().process_frame
		print("  stop %d %s tile %d walkable %s prompt '%s' at %s" % [i, Places.stops()[i][0], t, not (t in Town.BLOCK), main.hud._idle_prompt(), main.player.tile_pos()])
	if Places.stops().size() > 2:
		var c0 := int(S.cash)
		main._ride_bus(2); await get_tree().process_frame
		print("  rode to stop 2: at %s, paid %d" % [main.player.tile_pos(), c0 - int(S.cash)])
	match int(S.cc_step):
		0:
			print("species in PM: ", Places.species_in(0), " locked: '", Places.coach_locked(1), "' stop near: ", Places.stop_near(Places.STOPS[0][0][1]))
			S.cc_step = 1; main._take_coach(1)
		1:
			print("watchers ", main.guards.watchers.size(), " shadows ", main.fishing.shadows.size(), " spots ", MapView.spots().size())
			S.cc_step = 2; main.hud.shop.close(); main._take_coach(0)
		_:
			print("home again. day ", S.day, " trips ", S.trips)
			get_tree().quit()
