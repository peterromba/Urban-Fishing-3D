extends Node3D
## The prototype: Port Mullet in 3D, you, the fishing, the guards, Lou's, the sky and the HUD.

var town: Town3D
var lous: Lous
var player: Player
var fishing: Fishing
var wild: Wildlife
var hud: Hud
var guards: Guards
var boats: Boats
var drain: Drain
var weather: Weather
var traffic: Traffic
var folk: Townsfolk
var harbor: Harbor
var drains: Drains        # the storm drains' tunnels, when you're down there (the bonus level)
var king_note := 0.0      # the Drain King's rumbles, a little apart
var wet_t := 0.0
var wet := 0.0       # how wet the streets are (Weather.wetness), checked twice a second
var mist := 0.0
var grate_seen := -999.0
var geiger_t := 0.0
var dose_note := 0
var drain_dark := 0.0      # the last dose warning given
var boat_seen := -999.0
var watch_zone := -1
var watch_seen := {}
var prev_zone := 0
var prev_pos := Vector2.ZERO
var sun: DirectionalLight3D
var env: Environment
var sky_mat: ShaderMaterial
var night_t := 0.0
var ach_t := 0.0
var title: TitleScreen     # the title screen while it's up
var menu: GameMenu
var parts: Parts3D        # lure parts lying around town, and the workbench at home        # the pause menu, settings and controls
var reset_t := 0.0     # F10 pressed once: press again within 3 seconds to start over
var catch_c := {}      # the fish on the catch card, waiting to go in the cooler or back

## Where you start: on the lawn in front of home, looking at Maple Park Pond.
const START := Vector2(10.0, 11.2)

var cast_after_join := false   # F pressed with the rod in two pieces: cast once it's together

func _ready() -> void:
	_sky()
	town = Town3D.new(); add_child(town); town.build()
	lous = Lous.new(); add_child(lous); lous.build(town)
	boats = Boats.new(); add_child(boats); boats.build()
	drain = Drain.new(); add_child(drain); drain.build(town)
	if Drains.on(): drains = Drains.new(); add_child(drains); drains.build(town)
	Sound.under = Drains.on()
	parts = Parts3D.new(); add_child(parts); parts.build()
	weather = Weather.new(); add_child(weather)
	player = Player.new(); add_child(player)
	player.set_tile_pos(START)
	fishing = Fishing.new(); fishing.player = player; add_child(fishing)
	fishing.message.connect(func(t): hud.say(t))
	fishing.landed.connect(_on_landed)
	guards = Guards.new(); guards.player = player; guards.fishing = fishing; add_child(guards); guards.setup()
	guards.busted.connect(_busted)
	hud = Hud.new(); hud.fishing = fishing; hud.lous = lous; hud.guards = guards; add_child(hud)
	hud.shop.closed.connect(_save)
	hud.map.player = player
	menu = GameMenu.new(); menu.main = self; add_child(menu)
	var busy := func() -> bool: return hud.shop.visible or hud.card_open() or hud.map.visible or title != null
	traffic = Traffic.new(); traffic.player = player; traffic.fishing = fishing; traffic.busy = busy; add_child(traffic); traffic.setup()
	traffic.hit_player.connect(_knocked_down)
	folk = Townsfolk.new(); folk.player = player; add_child(folk); folk.setup()
	wild = Wildlife.new(); wild.player = player; wild.fishing = fishing; wild.town = town; add_child(wild); wild.setup()
	harbor = Harbor.new(); harbor.player = player; harbor.fishing = fishing; harbor.busy = busy; add_child(harbor); harbor.setup(boats)
	harbor.hit_player.connect(_capsized)
	if Game.S.has("x"):
		# carry on where you left off
		player.set_tile_pos(Vector2(Game.S.x, Game.S.y)); player.face = Game.S.face; player.yaw = -player.face + PI / 2 + PI
	Touch.main = self
	Game.new_day.connect(_on_new_day)
	dose_note = int(float(Game.S.dose) / 2.0)
	if Game.cur_order() == null: Game.new_order()
	elif Story.early() and not Game.S.order.done and not Game.order_easy(Game.cur_order()): Game.new_order()
	player.cam_lock = bool(Game.S.get("cam_lock", false))
	prev_zone = Guards.zone_at(player.tile_pos()); prev_pos = player.tile_pos(); watch_zone = prev_zone
	_apply_time(0.0)
	Settings.changed.connect(_apply_quality); _apply_quality()
	# the title screen, when the game is started for real (the test scenes put main under their own node)
	if get_parent() == get_tree().root and not Game.skip_title: _show_title()
	else: Game.skip_title = false; _welcome()

## The pause menu's way out: back to the title screen, or out of the game, saving first.
func quit_to_title() -> void:
	_save()
	get_tree().paused = false
	get_tree().reload_current_scene()

func quit_game() -> void:
	_save()
	get_tree().quit()

## Graphics quality from Settings: Low drops the shadow softening, glow and antialiasing and draws
## shadows nearer; High is the full look.
func _apply_quality() -> void:
	var q := int(Settings.v.quality)
	env.ssao_enabled = q >= 1
	env.ssil_enabled = q >= 2
	env.glow_enabled = q >= 1
	sun.directional_shadow_max_distance = [45.0, 70.0, 90.0][q]
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if q == 0 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.shadow_blur = 0.0 if q == 0 else 1.2
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED if q == 0 else Viewport.MSAA_2X
	RenderingServer.directional_shadow_atlas_set_size(2048 if q == 0 else 4096, true)

func _welcome() -> void:
	if Game.S.get("coach_in", false): _coach_arrival(); return
	if Game.S.get("drains_in", "") != "": _drains_arrival(); return
	if Drains.on():
		hud.say("Back down in the storm drains. The ladder up to 4th St is in the entry shaft. The city flushes the tunnels at 6 AM.", 6.0); return
	if Town.level == 1 and Game.S.has("x"):
		hud.say("Welcome back to Ironwater. Day %d, %s in your pocket and %d in the cooler." % [Game.S.day, Game.money(Game.S.cash), Game.S.cooler.size()]); return
	if Game.S.has("x"):
		hud.say("Welcome back. Day %d, %s in your pocket and %d in the cooler." % [Game.S.day, Game.money(Game.S.cash), Game.S.cooler.size()])
	else:
		hud.say("Port Mullet. Maple Park Pond is right in front of you: walk to the edge and press F to cast. Sell your catch at Lou's Bait & Tackle, southeast of the pond. Esc for the menu, H for the controls.")

# ---------- Ironwater and the coach ----------
## The coach stop: the bus along Ironwater's river, and the coach to the other town (from the 2D game).
func _open_coach(i: int) -> void:
	var lv := Town.level
	var st := Places.stops()
	var rows := []
	for j in st.size():
		if j == i: continue
		var jj := j
		rows.append([st[j][0], st[j][2], "Ride ($2)", func(): _ride_bus(jj), Game.S.cash >= 2])
	var to := 1 - lv
	var c: Array = Places.COACH["%d-%d" % [lv, to]]
	var why := Places.coach_locked(to)
	var tt := to
	rows.append([("Coach home to " if to == 0 else "Coach to ") + Town.NAMES[to], Places.coach_desc(to, int(c[1])) if why == "" else why,
		"Ride (%s)" % Game.money(int(c[0])), func(): _take_coach(tt), why == "" and Game.S.cash >= int(c[0])])
	hud.shop.show_list(("Calder Line bus · " if lv == 1 else "Route 1 bus · ") + st[i][0], "Hop on, hon." if lv == 1 else "Exact change, pal.",
		"Two dollars to anywhere on the line, about 25 minutes, and the driver wants to hear all about your fish." if lv == 1 else "Two dollars to anywhere on the line. The ride takes about 25 minutes, and the driver doesn't want to hear about your fish.",
		rows, "Walk instead")

func _ride_bus(i: int) -> void:
	if Game.S.cash < 2: return
	hud.shop.close()
	Game.S.cash -= 2
	Game.S.min += 25.0
	Game.S.boat = false
	player.force_land(Places.stops()[i][1])
	for w in guards.watchers: w.alert = 0.0
	Sound.play("bus")
	hud.say("The bus wheezes to a stop: %s." % Places.stops()[i][0], 5.0); _save()

## The coach to the other town: you get off at its first stop. The map changes, so the game is saved
## and the scene reloaded in the new town. Your boats ride on the roof rack.
func _take_coach(to: int) -> void:
	var c: Array = Places.COACH["%d-%d" % [Town.level, to]]
	if Game.S.cash < int(c[0]): return
	hud.shop.close()
	fishing.cancel()
	Game.S.cash -= int(c[0])
	Game.S.min += float(c[1]) * 60.0
	Game.S.boat = false
	Game.S.parked = {}
	Game.S.level = to
	var p: Vector2 = Places.STOPS[to][0][1]
	Game.S.x = p.x; Game.S.y = p.y; Game.S.face = PI / 2
	Game.S.coach_in = true
	Game.S.trips = int(Game.S.get("trips", 0)) + 1
	Game.save_game()
	Game.skip_title = true
	get_tree().reload_current_scene()

func _coach_arrival() -> void:
	Game.S.coach_in = false
	Game.save_game()
	Sound.play("bus")
	if Town.level == 0:
		hud.say("The coach pulls in at Lou's. Port Mullet smells like low tide. It's good to be home.", 6.0); return
	if Game.S.get("iw_seen", false):
		hud.say("The coach hisses to a stop at Ironwater Station. You can hear the dam from here.", 6.0); return
	Game.S.iw_seen = true; Game.save_game()
	hud.shop.show_page([["h3", "Ironwater · pop. 41,300 · on the Calder River"], ["h2", "\"You can hear the dam from the station.\""],
		["p", "Six hours north of Port Mullet, the Calder River comes over the Ironwater Dam and roars down the spillway, then runs straight through an old mill town under three street bridges and the high I-90 viaduct."],
		["sub", "Fish the tailwater pier and the river walks for free. The big flatheads live in the boil right under the gates, but the wing walls are restricted. Walleye wait under the viaduct lights at night. The old mill race, the brewery pond and the ballpark splash pool all have someone watching."],
		["sub", "Calder River Outfitters on River St buys your fish and sells the same gear as Lou. The Riverview Motor Inn has rooms. Walt fishes the end of the tailwater pier every day and knows everything. Take the coach home from either bus stop."]], "Let's fish")

## The Riverview Motor Inn: $10 to rest until the next good time to fish.
func _open_motel() -> void:
	var can: bool = Game.S.cash >= 10
	var rows := []
	for r in [["Dawn", "Walleye and sauger bite at first light.", 6.0], ["Noon", "Brewery tour hours: a lanyard gets you to the cooling pond.", 12.0],
			["Dusk", "The mill foreman and the groundskeeper knock off at 5.", 17.5], ["Night", "Old Rivet and the Viaduct Ghost come out.", 21.0]]:
		var h: float = r[2]
		rows.append([r[0], r[1], "Rest until %s ($10)" % _clock(h), func(): _rest(h), can])
	hud.shop.show_list("Riverview Motor Inn · rooms by the night", ["Checkout's at eleven. Ish.", "No cleaning fish in the room.", "Ice machine's down the hall."].pick_random(),
		"A room is $10 a stay, cash. The workbench, the trophy wall and Lou are back home in Port Mullet.", rows, "Back outside")

static func _clock(h: float) -> String:
	var hh := int(h) % 12
	return "%d:%02d %s" % [12 if hh == 0 else hh, int(fmod(h, 1.0) * 60.0), "AM" if h < 12.0 else "PM"]

func _rest(h: float) -> void:
	if Game.S.cash < 10: return
	Game.S.cash -= 10
	hud.shop.close()
	var now := Game.hour()
	Game.S.min += fmod(h - now + 24.0, 24.0) * 60.0
	for w in guards.watchers: w.alert = 0.0
	hud.say("You rest until %s. The ice machine never stops." % Game.clock_text(), 6.0); _save()

## Walt, on his bucket at the end of the tailwater pier: a tip a visit, in turn.
func _talk_walt() -> void:
	var i := int(Game.S.get("walt", 0))
	Game.S.walt = i + 1
	hud.shop.show_page([["h3", "Walt · on the tailwater pier since 1971"], ["h2", "\"Pull up a bucket.\""], ["quote", Places.WALT_TIPS[i % Places.WALT_TIPS.size()]],
		["sub", "Walt has more where that came from. Come back and ask him again."]], "Thanks, Walt")

## The old-timer by the Mullet Canal bridge: a new tip each visit, more as your rep grows (the 2D game's tips.json).
func _talk_oldtimer() -> void:
	var avail := Game.tips.filter(func(tp): return int(Game.S.rep) >= int(tp.rep))
	var heard := int(Game.S.get("tips_heard", 0))
	var fresh: bool = avail.size() > heard
	var tip: Dictionary = avail[heard] if fresh else avail.pick_random()
	if fresh: Game.S.tips_heard = heard + 1
	var nxt = null
	for tp in Game.tips:
		if int(tp.rep) > int(Game.S.rep) and (nxt == null or int(tp.rep) < int(nxt.rep)): nxt = tp
	_save()
	hud.shop.show_page([["h3", "The old-timer by the canal bridge"], ["h2", "\"C'mere. I'll tell you something.\"" if fresh else "\"Like I said…\""], ["quote", tip.t],
		["sub", ("He'll tell you more once you're better known around here (%d rep). Tell your fish stories at Lou's to build a name." % int(nxt.rep)) if nxt != null else "He's told you everything he knows. Probably."]], "Thanks, old-timer")

## One of Ironwater's locals (Places.LOCALS): the next tip your rep has earned, or one you've heard before.
func _talk_local(id: String) -> void:
	var l: Dictionary = Places.LOCALS[id]
	if not (Game.S.get("locals") is Dictionary): Game.S.locals = {}
	var heard := int(Game.S.locals.get(id, 0))
	var avail: Array = l.tips.filter(func(tp): return int(Game.S.rep) >= int(tp[0]))
	var fresh: bool = avail.size() > heard
	var tip: Array = avail[heard] if fresh else avail.pick_random()
	if fresh: Game.S.locals[id] = heard + 1
	var nxt := -1
	for tp in l.tips:
		if int(tp[0]) > int(Game.S.rep): nxt = int(tp[0]); break
	_save()
	var sub := String(l.about) + " " + (("Come back when you're better known around here (%d rep)." % nxt) if nxt >= 0 and not fresh else ("There's more where that came from, once you're better known (%d rep)." % nxt) if nxt >= 0 else "That's everything. Come and sit anyway.")
	hud.shop.show_page([["h3", l.title], ["h2", l.first if heard == 0 else (l.again as Array).pick_random()], ["quote", "\"" + String(tip[1]) + "\""], ["sub", sub]], l.thanks)

## Rosa Delgado at the end of the Municipal Pier: a tip about the bay each visit (the 2D game's tips2.json).
func _talk_rosa() -> void:
	var n := int(Game.S.get("rosa", 0))
	Game.S.rosa = n + 1; _save()
	hud.shop.show_page([["h3", "Rosa Delgado · end of the Municipal Pier"], ["h2", "\"Sit. You're scaring the snapper.\"" if n == 0 else "\"You again. Good.\""], ["quote", Game.tips2[n % Game.tips2.size()]],
		["sub", "Rosa has fished this pier every day since 1979. She has something new each time you ask."]], "Thanks, Rosa")

## The title screen: the clock stops, you and the HUD wait, and a camera drifts round Maple Park Pond.
func _show_title() -> void:
	title = TitleScreen.new(); title.menu = menu; add_child(title)
	Game.hold_clock = true
	hud.visible = false
	player.process_mode = Node.PROCESS_MODE_DISABLED
	var pond := Vector2(14.0, 16.0)
	for sp in MapView.spots(): if sp[0] == ([1, 26, Drains.GLOW][Town.level]): pond = sp[1]
	title.setup_camera(self, Town3D.w3(pond.x, pond.y))
	title.closed.connect(_title_closed)

func _title_closed(new_game: bool) -> void:
	title = null
	Game.hold_clock = false
	hud.visible = true
	player.process_mode = Node.PROCESS_MODE_INHERIT
	player.cam.make_current()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if new_game:
		fishing.cancel(); catch_c = {}
		Game.reset(); Game.new_order()
		if Town.level != 0: Game.save_game(); Game.skip_title = true; get_tree().reload_current_scene(); return
		Game.S.erase("x")
		player.force_land(START); player.face = PI / 2; player.yaw = -player.face + PI / 2 + PI
		player.cam_lock = false
	_welcome()

func _on_new_day() -> void:
	Game.new_order()
	if Game.tide_day(): hud.say("King tide today: Low Street floods from 10 AM to 2 PM.", 6.0)
	for w in guards.watchers: w.alert = 0.0

## Caught on private ground: a fine that goes up each time, and you're walked back out. Your cooler is safe.
func _busted(w: Dictionary) -> void:
	Sound.play("whistle", 0.0, 0.0)
	fishing.cancel(); hud.close_card(); catch_c = {}
	var z := int(w.zone)
	var off: Dictionary = Game.S.offenses
	off[str(z)] = int(off.get(str(z), 0)) + 1
	var n: int = off[str(z)]
	var fine := 10 + 10 * n
	var paid := mini(int(Game.S.cash), fine)
	Game.S.cash -= paid; Game.S.stats.busts += 1
	player.force_land(guards.exits.get(z, player.tile_pos()))
	prev_zone = Guards.zone_at(player.tile_pos()); prev_pos = player.tile_pos(); watch_zone = prev_zone
	_save()
	var zn: String = guards.znames.get(z, "private property")
	hud.shop.show_page([["h3", "Busted at " + zn], ["h2", w.who + " spotted you"], ["quote", w.caught],
		["p", ("You paid a %s fine" % Game.money(fine) if paid >= fine else "You paid what you had, %s, and got a stern look" % Game.money(paid) if paid > 0 else "You were broke, so they let you off with a warning") + " and got walked back out. Your cooler is safe."],
		["sub", "Offense #%d here. Fines go up each time. Try hiding in bushes, waiting for patrols to turn, or a disguise from Lou's." % n]], "Walk it off")

const DRIVER_SHOUTS := ["\"Get out of the road!\"", "\"Sidewalk's right there, pal!\"", "\"You're gonna get yourself killed!\"", "\"Hey! I'm walkin' here! I mean, drivin'!\"", "\"Watch it, bait-for-brains!\""]

## A car you didn't get out of the way of (from the 2D game). Most of the time it just bumps you back
## onto the sidewalk, with another honk and a shout from the driver. About 1 in 3 knocks you down: you
## come to on the sidewalk half an hour later with a small ER bill. Nobody's badly hurt and your cooler is safe.
func _knocked_down(car) -> void:
	if hud.shop.visible or hud.card_open(): return
	fishing.cancel()
	var side := _sidewalk_near(player.tile_pos(), car.p)
	var what: String = "%s %s" % [Traffic.colour_name(car.col), "pickup" if car.pickup else "car"]
	if randf() >= 1.0 / 3.0:
		Sound.play("thump", -6.0)
		Sound.play("horn", -2.0, 0.06)
		player.set_tile_pos(side)
		hud.say("The %s bumps you onto the sidewalk. %s" % [what, DRIVER_SHOUTS.pick_random()], 5.0)
		return
	Sound.play("thump", 0.0, 0.0)
	var bill := 10
	var paid := mini(int(Game.S.cash), bill)
	Game.S.cash -= paid
	Game.S.knockdowns = int(Game.S.get("knockdowns", 0)) + 1
	Game.S.min += 30.0
	player.set_tile_pos(side)
	_save()
	hud.shop.show_page([["h3", "Knocked down in the street"], ["h2", "The " + what + " didn't stop"], ["quote", "\"I honked! You heard me honk!\""],
		["p", "You land on your backside and see stars. Half an hour later you come to on the sidewalk with a bruise the shape of a side mirror and a paramedic checking your eyes. " +
			("The bill for the ambulance visit was %s." % Game.money(bill) if paid >= bill else "The bill was %s; they took the %s you had." % [Game.money(bill), Game.money(paid)] if paid > 0 else "They let you off the bill.") + " Your cooler is safe."],
		["sub", "Cars honk when you're in their lane. Most just bump you out of the way, but some knock you flat, so when you hear a horn, step onto the sidewalk. Cars always wait while you have a line out."]], "Ouch")

## The nearest spot off the road you can stand on, on the far side from the car that hit you.
func _sidewalk_near(p: Vector2, from: Vector2) -> Vector2:
	var best := p
	var bd := INF
	for dy in range(-5, 6):
		for dx in range(-5, 6):
			var x := floori(p.x) + dx
			var y := floori(p.y) + dy
			if not Town.inb(x, y): continue
			var t := Town.t_at(x, y)
			if t == Town.T.ROAD or t in Town.BLOCK or Town.in_bridge(x, y) or t in [Town.T.BLD, Town.T.GATE, Town.T.HGATE, Town.T.PGATE]: continue
			if Town.floodable[Town.idx(x, y)] and Game.flooded(): continue
			var w := Vector2(x + 0.5, y + 0.5)
			var d := w.distance_to(p) + (0.5 if (w - from).dot(p - from) < 0.0 else 0.0)
			if d < bd: bd = d; best = w
	return best

## A boat coming in or going out of the marina that you didn't get out of the way of (from the 2D game):
## it rolls your boat over, you swim it to the nearest bank, and a fish slips out of the cooler.
func _capsized(b) -> void:
	if hud.shop.visible or hud.card_open() or not player.in_boat(): return
	Sound.play("splash", 2.0, 0.0)
	fishing.cancel()
	var kind := player.boat_kind()
	var start := player.tile_pos()
	var best := Vector2(-1, -1)
	var bd := INF
	for dy in range(-14, 15):
		for dx in range(-14, 15):
			var x := floori(start.x) + dx
			var y := floori(start.y) + dy
			if not Boats.boatable(x, y, kind) or Town.in_bridge(x, y): continue
			var w := Vector2(x + 0.5, y + 0.5)
			var dd := w.distance_squared_to(start)
			if dd >= bd: continue
			player.set_tile_pos(w)
			if player.beach_spot() != null: bd = dd; best = w
	player.set_tile_pos(best if best.x >= 0 else start)
	if best.x >= 0: player.toggle_boat()
	var lost := ""
	for i in range(Game.S.cooler.size() - 1, -1, -1):
		var c: Dictionary = Game.S.cooler[i]
		if not c.get("legend", false):
			lost = c.n
			Game.S.cooler.remove_at(i)
			break
	Game.S.capsizes = int(Game.S.get("capsizes", 0)) + 1
	Game.S.min += 45.0
	boats.update()
	_save()
	hud.shop.show_page([["h3", "Capsized in Mullet Bay"], ["h2", "The " + b.what + " didn't stop"], ["quote", "\"Didn't you hear the horn?\" somebody yells from the deck."],
		["p", "Your %s rolls over and you come up spluttering. You swim it to the nearest bank and drag it out, and it takes the best part of an hour to dry off. " % ("skiff" if kind == "skiff" else "kayak") +
			("Your %s slipped out of the cooler and swam away." % lost if lost != "" else "Your cooler was empty, so nothing got away.")],
		["sub", "Boats leaving or coming back to the marina blow their horn when you're in their way. Get out of their path when you hear it. They wait for you while they ease in and out of their slips."]], "Wring out your hat")

## Walking into a guarded place: Lou's sneaking lesson the first time, then a line about who's watching and when.
func _watch_hint() -> void:
	var z := Guards.zone_at(player.tile_pos())
	if z == watch_zone: return
	watch_zone = z
	var note := Story.watch_note(z)
	if note == "": return
	if z in Story.GUARDED_ZONES and not Game.S.sneak_lesson and fishing.state == "idle":
		Game.S.sneak_lesson = true; Game.save_game()
		hud.shop.show_page(Story.sneak_lesson(z), "Got it"); return
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(watch_seen.get(z, -999.0)) < 90.0: return
	watch_seen[z] = now
	hud.say(note, 7.0)

## Lou's gear at work: the flashlight and waders in the storm drain, the grate, and the Geiger counter.
func _gear_fx(dt: float) -> void:
	var pp := player.tile_pos()
	var in_drain := Drain.inside(pp) or Drains.on()
	player.set_gear(Game.S.gear.has("flashlight") and (in_drain or Game.darkness() > 0.3), in_drain and Game.S.gear.has("waders"))
	# the lamp's pool on the water, a couple of metres in front of you
	town.water_mat.set_shader_parameter("lamp", player.flashlight.light_energy / 3.0 if player.flashlight.visible else 0.0)
	var fw := Vector2.from_angle(player.face) * 2.2
	town.water_mat.set_shader_parameter("lamp_at", player.global_position + Vector3(fw.x, 0.0, fw.y))
	# walking up to the grate without the gear: say what you need
	if Drain.near_grate(pp) and not drain.open:
		var now := Time.get_ticks_msec() / 1000.0
		if now - grate_seen > 20.0: grate_seen = now; hud.say(Drain.block_reason(), 6.0)
	# the Geiger counter ticks near the power station's warm outflow (and the glowing things in it)
	hud.cpm = 0.0
	hud.geiger_dir = NAN
	if Game.S.gear.has("geiger") and Drains.on():
		# down here it reads the mutants in the water, and points to the strongest
		var g := Drains.geiger(pp, fishing)
		hud.cpm = g[0]
		if float(g[2]) > 25.0: hud.geiger_dir = float(g[1])
		geiger_t -= dt
		if geiger_t <= 0.0:
			geiger_t = randf_range(0.2, 1.8) * 60.0 / maxf(hud.cpm, 1.0) * 6.0
			Sound.play("ui_click", lerpf(-26.0, -10.0, clampf(hud.cpm / 1500.0, 0.0, 1.0)), 0.3)
	elif Game.S.gear.has("geiger"):
		var d := 99.0
		for dy in range(-8, 9, 2):
			for dx in range(-8, 9, 2):
				var x := floori(pp.x) + dx
				var y := floori(pp.y) + dy
				if Town.t_at(x, y) == Town.T.WARM: d = minf(d, Vector2(x + 0.5, y + 0.5).distance_to(pp))
		var hot := 0.0
		for c in Game.S.cooler: if c.get("spot", 0) == 6: hot += 0.6
		hud.cpm = 18.0 + 2600.0 / (1.0 + d * d * 0.35) + hot * 120.0
		geiger_t -= dt
		if geiger_t <= 0.0:
			geiger_t = randf_range(0.2, 1.8) * 60.0 / maxf(hud.cpm, 1.0) * 6.0
			Sound.play("ui_click", lerpf(-26.0, -10.0, clampf(hud.cpm / 1500.0, 0.0, 1.0)), 0.3)
		# the dose builds up when it's hot; waders halve it
		if hud.cpm > 120.0:
			Game.S.dose = float(Game.S.dose) + (hud.cpm - 120.0) / 60000.0 * dt * (0.5 if Game.S.gear.has("waders") else 1.0)
		var lvl := int(float(Game.S.dose) / 2.0)
		if lvl > dose_note:
			dose_note = lvl
			hud.say(["", "The Geiger counter's dose reading is climbing. Lou says that's \"mostly fine\".", "That's a real dose now. Waders halve it, if you have them.", "Your dose is high. Maybe don't eat anything from the outflow."][mini(lvl, 3)], 6.0)

## At the marina's counter (you walk up to its door, as in the 2D game).
func at_marina() -> bool: return Town.level == 0 and not player.in_boat() and player.tile_pos().distance_to(Boats.MARINA_DOOR) < 1.5

## K: launch or land the boat, or pay to have a far-off one brought over, or say why not.
## R gets on your bike or skateboard, again for the other one if you have both, and again to get off.
## You step off by yourself to fish, to take out a boat, and to go into Lou's or the storm drain.
func _ride_keys(f: Fishing) -> void:
	var tp := player.tile_pos()
	var r := player.riding()
	var cant: bool = player.in_boat() or lous.inside(tp) or Drain.inside(tp) or f.state != "idle"
	if r != "" and (cant or Input.is_action_just_pressed("action")):
		player.set_ride(""); return
	if Input.is_action_just_pressed("ride") and not cant:
		var own := Rides.owned()
		if own.is_empty(): hud.say("Nothing to ride. Lou sells a skateboard and a bicycle.", 3.0); return
		var i := own.find(r)
		player.set_ride(own[i + 1] if i + 1 < own.size() else "")
		Sound.play("ui_click", -6.0)

func _toggle_boat() -> void:
	if fishing.state != "idle" or hud.card_open(): return
	if Drains.on(): hud.say("No room for a boat down here. Fish from the ledges."); return
	var m := player.toggle_boat()
	if m == "" and not player.in_boat() and player.fetch_spot() != null: m = player.fetch_boat()
	if m != "":
		Sound.play("paddle" if not player.in_boat() or player.boat_kind() == "kayak" else "clunk", -6.0)
		hud.say(m, 5.0); _save(); return
	if player.in_boat(): hud.say("Get close to a bank or a dock to get out. Not under a bridge."); return
	if not Boats.has_boat(): hud.say("You don't have a boat. Lou sells a kayak; the marina sells a skiff."); return
	var pk := Boats.parked()
	var left := []
	for k in ["kayak", "skiff"]:
		if Game.S.gear.has(k) and pk.has(k): left.append(k)
	if left.size() == int(Game.S.gear.has("kayak")) + int(Game.S.gear.has("skiff")):
		hud.say("Your %s is where you left it%s. Or stand at a canal, the river or the bay to have it brought over." % [" and ".join(left), " (the skiff starts at the marina docks)" if "skiff" in left else ""])
	else: hud.say("Stand right at the edge of a canal, the river or the bay to launch.")

## Paddling up to water your boat can't take: the kayak at the open ocean, the skiff at the warm outflow.
func _boat_hint() -> void:
	if not player.in_boat(): return
	var kind := player.boat_kind()
	var ahead := player.tile_pos() + Vector2.from_angle(player.face) * 1.6
	var t := Town.t_at(floori(ahead.x), floori(ahead.y))
	var why := ""
	if t == Town.T.DEEP and kind != "skiff": why = "Past the channel markers it's open ocean, too rough for a kayak. You need a skiff. The marina sells one."
	elif t == Town.T.WARM and kind == "skiff": why = "The outflow channel is too tight and shallow for the skiff. Bring the kayak."
	if why == "": return
	var now := Time.get_ticks_msec() / 1000.0
	if now - boat_seen < 30.0 or Input.get_vector("left", "right", "up", "down").length() < 0.1: return
	boat_seen = now
	hud.say(why, 5.0)

## Sunsplash Jungle: $8 admission from 9 to 6, and staff sweep the park at closing. The restroom is a good place to wait.
func _park() -> void:
	var pp := player.tile_pos()
	var z := Guards.zone_at(pp)
	var h := Game.hour()
	if z == 5 and prev_zone != 5 and h >= 9 and h < 18 and int(Game.S.park_day) != int(Game.S.day):
		if Game.S.cash >= 8: Game.S.cash -= 8; Game.S.park_day = Game.S.day; hud.say("Paid $8 admission. The park closes at 6 PM.")
		else: player.set_tile_pos(prev_pos); hud.say("Admission is $8. Come back with cash."); pp = prev_pos; z = prev_zone
	if h >= 18 and h < 18.4 and z == 5 and int(Game.S.swept_day) != int(Game.S.day):
		Game.S.swept_day = Game.S.day
		if Town.t_at(floori(pp.x), floori(pp.y)) == Town.T.HIDE: hud.say("Footsteps outside the restroom… then the lights go off.")
		else:
			fishing.cancel(); hud.close_card(); catch_c = {}
			player.force_land(guards.exits[5]); pp = guards.exits[5]; z = 0
			hud.shop.show_page([["h3", "Sunsplash Jungle Park · 6:00 PM"], ["h2", "\"The park is now closed!\""], ["quote", "A cheerful teen in a safari hat walks you to the exit and wishes you a jungle-tastic evening."],
				["sub", "Staff sweep the whole park at closing. They don't check the restroom."]], "Rats")
	prev_zone = z; prev_pos = pp

func _sky() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new(); sky_mat = ShaderMaterial.new()
	sky_mat.shader = load("res://scripts/sky.gdshader")
	sky.sky_material = sky_mat; env.sky = sky
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color("#d8d2c4"); env.ambient_light_sky_contribution = 0.45
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_ACES; env.tonemap_exposure = 1.0; env.tonemap_white = 6.0
	env.adjustment_enabled = true; env.adjustment_saturation = 1.08; env.adjustment_contrast = 1.05
	env.glow_enabled = true; env.glow_intensity = 0.45; env.glow_hdr_threshold = 1.6; env.glow_bloom = 0.05
	env.fog_enabled = true; env.fog_light_color = Color("#cfe6f2"); env.fog_density = 0.0009; env.fog_aerial_perspective = 0.15; env.fog_sky_affect = 0.3
	env.ssao_enabled = true; env.ssao_radius = 1.2; env.ssao_intensity = 1.6
	env.ssil_enabled = true; env.ssil_intensity = 0.6
	we.environment = env; add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 90.0
	sun.light_angular_distance = 0.6
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.shadow_blur = 1.2
	add_child(sun)

## The sun crosses the sky with the game clock; at night a dim blue moon and the street lamps take over.
func _apply_time(dt: float) -> void:
	var h := Game.hour()
	var dk := Game.darkness() / 0.62
	var day_u := clampf((h - 6.0) / 13.0, 0.0, 1.0)        # 6 AM to 7 PM
	var elev := sin(day_u * PI) * 1.05 + 0.08
	var az := lerpf(-1.9, 1.9, day_u)
	if dk > 0.95:
		elev = 0.9; az = 0.6                                   # the moon, high up
	sun.rotation = Vector3(-elev, az + PI, 0)
	var warm := clampf(1.0 - absf(day_u - 0.5) * 2.0, 0.0, 1.0)
	sun.light_color = Color(1.0, 0.68, 0.45).lerp(Color(1.0, 0.96, 0.88), warm).lerp(Color(0.5, 0.6, 0.95), dk)
	sun.light_energy = lerpf(1.35, 0.12, dk)
	# the weather: cloud dims the sun and softens the shadows, rain greys everything and closes in the fog
	var wx: Dictionary = Game.wx
	var cloud: float = wx.cloud
	var rain: float = wx.rain
	var heavy := clampf((cloud - 0.3) / 0.6, 0.0, 1.0)
	sun.light_energy *= 1.0 - heavy * 0.6 - rain * 0.2
	sun.shadow_opacity = 1.0 - heavy * 0.55
	# the sky: blue by day, sunset colours low down at dawn and dusk, deep navy with stars at night
	var dusk := (1.0 - warm) * (1.0 - dk)
	sky_mat.set_shader_parameter("glow_col", Color("#ffd9a0").lerp(Color("#ff8a4a"), dusk))
	sky_mat.set_shader_parameter("night", dk)
	var grey := clampf(heavy * 0.6 + rain * 0.4, 0.0, 1.0)
	sky_mat.set_shader_parameter("top_col", Color("#3a86d4").lerp(Color("#3d5a8f"), dusk * 0.5).lerp(Color("#56616b"), grey * (1.0 - dk)).lerp(Color("#050b1c"), dk))
	sky_mat.set_shader_parameter("horizon_col", Color("#bfe0f2").lerp(Color("#f0a070"), dusk * 0.7 * (1.0 - heavy)).lerp(Color("#7d878f"), grey * (1.0 - dk)).lerp(Color("#14203c"), dk))
	sky_mat.set_shader_parameter("cloud_cover", lerpf(0.3, 1.0, cloud))
	sky_mat.set_shader_parameter("storm", clampf(heavy * 0.7 + rain * 0.5, 0.0, 1.0))
	sky_mat.set_shader_parameter("flash", weather.flash if weather else 0.0)
	# at night the light mostly comes from the lamps and windows, so the ambient goes right down
	env.ambient_light_energy = lerpf(0.42, 0.12, dk) * (1.0 - rain * 0.15)
	if weather: env.ambient_light_energy += weather.flash * weather.flash * 1.6
	# under the culvert roof it's dark whatever the time: bring a flashlight
	drain_dark = move_toward(drain_dark, 1.0 if player and Drain.inside(player.tile_pos()) else 0.0, dt * 1.5)
	env.ambient_light_energy *= lerpf(1.0, 0.12, drain_dark)
	env.ambient_light_sky_contribution = lerpf(0.5, 0.8, dk)
	env.fog_light_color = Color("#cfe6f2").lerp(Color("#7a858d"), grey).lerp(Color("#0c1428"), dk)
	env.fog_density = 0.0009 + rain * 0.009 + heavy * 0.0012
	# morning mist lying low over the water
	# (a light haze you can see the water through, not a white blanket filling the canals)
	env.fog_height = -0.35
	env.fog_height_density = mist * 0.8
	env.fog_light_color = env.fog_light_color.lerp(Color("#e4ebee"), mist * 0.45 * (1.0 - dk * 0.6))
	env.tonemap_exposure = lerpf(0.95, 1.3, dk) * (1.0 - grey * 0.22 * (1.0 - dk))
	if Town.level == 1: town.update_iw(dt, clampf(Game.darkness() / 0.4, 0.0, 1.0))
	night_t -= dt
	if night_t <= 0:
		night_t = 0.5
		town.update_night(Game.darkness(), player.global_position if player else Vector3.ZERO)
		town.water_mat.set_shader_parameter("night", dk)
		town.water_mat.set_shader_parameter("rain", rain)
		wet = Weather.wetness(int(Game.S.day), h)
		mist = Weather.mist(int(Game.S.day), h)
		for m in town.ground_mats: m.set_shader_parameter("wet", wet)
	# the king tide rises over Low Street from 9:30 and goes back down by 2:30
	var fl := Game.flood_level()
	town.flood.visible = fl > 0.0
	if fl > 0.0: town.flood.position.y = Town3D.FLOOD_Y * fl - 0.002
	if Drains.on(): _drains_env()

## Down in the storm drains: no sun or sky, only the lamps, the glow and your flashlight, in a damp haze.
func _drains_env() -> void:
	sun.visible = false
	env.background_mode = Environment.BG_COLOR; env.background_color = Color("#020403")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color("#7f9a88"); env.ambient_light_energy = 0.2
	env.fog_light_color = Color("#101a15"); env.fog_density = 0.012; env.fog_height_density = 0.0; env.fog_sky_affect = 0.0
	env.tonemap_exposure = 1.35
	town.water_mat.set_shader_parameter("night", 0.6); town.water_mat.set_shader_parameter("rain", 0.0)

## Saves the game, with where you're standing (only when you're not mid-cast, so you never load up
## holding a fish that isn't there).
func _save() -> void:
	if fishing.state == "idle" and not hud.card_open():
		var p := player.tile_pos()
		Game.S.x = p.x; Game.S.y = p.y; Game.S.face = player.face
	Game.save_game()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST: _save()

## F10 twice: a new game.
func _new_game() -> void:
	if reset_t <= 0.0:
		reset_t = 3.0; hud.say("Press F10 again to start a new game. Your money, gear, cooler and journal go back to the start.")
		return
	reset_t = 0.0
	fishing.cancel(); hud.close_card(); catch_c = {}
	Game.reset()
	if Town.level != 0: Game.skip_title = true; get_tree().reload_current_scene(); return
	player.force_land(START); player.face = PI / 2; player.yaw = -player.face + PI / 2 + PI
	hud.say("A new game. Day 1, $30 and a rod. Maple Park Pond is right in front of you.")

func _on_landed(c: Dictionary) -> void:
	catch_c = c
	Story.on_catch(c)
	if Drains.on(): _drains_catch(c)
	var worn := Crafting.wear(c)
	hud.show_catch(c)
	if worn != "": hud.say(worn, 6.0)

## The catch card's choice: into the cooler to sell at Lou's, or back in the water.
func _keep_catch() -> void:
	var c := catch_c
	hud.close_card(); catch_c = {}
	if c.is_empty(): return
	if c.release or Game.cooler_full(): _let_go(c); return
	Game.S.cooler.append({ "n": c.n, "w": c.w, "value": c.value, "spot": c.spot, "legend": c.legend, "junk": c.junk, "day": Game.S.day, "tm": Game.S.min })
	Game.S.rep = int(Game.S.rep) + 1
	hud.say("Into the cooler. Lou pays %s for it." % Game.money(c.value) if not Game.cooler_full() else "Into the cooler. That's it full: sell at Lou's.")
	_save()
func _let_go(c: Dictionary) -> void:
	hud.close_card(); catch_c = {}
	if not c.is_empty(): hud.say("You let the %s go." % String(c.n).to_lower() if not c.junk else "You toss it back.")

func _toggle_map() -> void:
	if hud.map.visible: hud.map.close()
	else: hud.help.visible = false; hud.journal.visible = false; hud.map.open()

func _unhandled_input(e: InputEvent) -> void:
	if title != null or hud.shop.visible: return
	if hud.map.visible:
		if e.is_action_pressed("map") or e.is_action_pressed("pause") or e.is_action_pressed("cancel"): hud.map.close(); get_viewport().set_input_as_handled()
		return
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if e.is_action_pressed("pause"):
		if hud.card_open(): _keep_catch()
		else: menu.open("pause")
		get_viewport().set_input_as_handled(); return
	if e.is_action_pressed("fullscreen"): Settings.set_value("fullscreen", not Settings.v.fullscreen)
	if e.is_action_pressed("help"): menu.open("controls"); get_viewport().set_input_as_handled(); return
	if e.is_action_pressed("new_game"): _new_game()
	if e.is_action_pressed("journal"): hud.toggle_journal()
	if e.is_action_pressed("camlock"):
		player.cam_lock = not player.cam_lock; Game.S.cam_lock = player.cam_lock
		hud.say("Camera lock on: the camera swings round behind you as you go. C to turn it off." if player.cam_lock else "Camera lock off: the mouse or right stick turns the camera.")
	if e.is_action_pressed("map") and not hud.card_open(): _toggle_map()

func _process(dt: float) -> void:
	_apply_time(dt)
	if title != null:
		# the town carries on behind the title: water, cars, boats and the weather
		weather.update(dt, title.cam.global_position if title.cam else player.global_position, player.global_position, false)
		boats.update(); traffic.update(dt); folk.update(dt); wild.update(dt); harbor.update(dt); lous.update(dt, player.global_position)
		return
	var cam := get_viewport().get_camera_3d()
	weather.update(dt, cam.global_position if cam else player.global_position, player.global_position, lous.inside(player.tile_pos()) or Drain.inside(player.tile_pos()) or Drains.on())
	var f := fishing
	boats.update()
	traffic.update(dt)
	folk.update(dt)
	wild.update(dt)
	harbor.update(dt)
	drain.update()
	parts.update(dt)
	_gear_fx(dt)
	if drains: _drains_update(dt)
	lous.update(dt, player.global_position)
	reset_t -= dt
	Game.save_t += dt
	if Game.save_t >= 30.0 and f.state == "idle" and not hud.card_open(): _save()
	# inside Lou's the camera stays close, under the ceiling
	player.max_dist = 4.5 if lous.inside(player.tile_pos()) or Drain.inside(player.tile_pos()) else 7.5 if Drains.on() else 99.0
	if not hud.shop.visible and not hud.card_open() and not hud.map.visible:
		guards.update(dt)
		_watch_hint()
		ach_t += dt
		if ach_t > 1.0: ach_t = 0.0; Story.check_ach(); _drains_rumor()
		_park()
	if hud.map.visible:
		player.locked = true
		f.update(dt)
		return
	if hud.shop.visible:
		player.locked = true
		f.update(dt)
		return
	if hud.card_open():
		player.locked = true
		# Enter keeps it, not F: F is what you were mashing to reel it in
		if Input.is_action_just_pressed("keep"): _keep_catch()
		elif Input.is_action_just_pressed("cancel"): _let_go(catch_c)
		f.update(dt)
		return
	_boat_hint()
	if cast_after_join and player.angler.fold <= 0.0:
		cast_after_join = false
		if f.state == "idle" and f.near_water(): f.start_cast()
	if cast_after_join and not player.angler.want_join: cast_after_join = false   # walked off instead
	_ride_keys(f)
	if Input.is_action_just_pressed("boat"): _toggle_boat()
	if Input.is_action_just_pressed("action"):
		if f.state == "idle":
			var part := Crafting.near(player.tile_pos()) if not player.in_boat() else -1
			if lous.at_counter(player.tile_pos()): hud.shop.open()
			elif not player.in_boat() and Parts3D.at_bench(player.tile_pos()): hud.shop.open_bench()
			elif part >= 0: Sound.play("ui_click"); hud.say(Crafting.pick(part), 5.0); parts._refresh()
			elif at_marina(): hud.shop.open_marina()
			elif not player.in_boat() and Places.at_outfitter(player.tile_pos()): hud.shop.open_dot()
			elif not player.in_boat() and Places.at_motel(player.tile_pos()): _open_motel()
			elif not player.in_boat() and Places.at_walt(player.tile_pos(), player.face): _talk_walt()
			elif not player.in_boat() and Places.local_at(player.tile_pos(), player.face) != "": _talk_local(Places.local_at(player.tile_pos(), player.face))
			elif not player.in_boat() and Places.at_oldtimer(player.tile_pos(), player.face): _talk_oldtimer()
			elif not player.in_boat() and Places.at_rosa(player.tile_pos(), player.face): _talk_rosa()
			elif not player.in_boat() and Places.stop_near(player.tile_pos()) >= 0: _open_coach(Places.stop_near(player.tile_pos()))
			elif Drains.near_hatch(player.tile_pos()) and not player.in_boat(): _enter_drains()
			elif Drains.near_ladder(player.tile_pos()): _leave_drains()
			elif f.manhole_near() >= 0: f.start_manhole(f.manhole_near())
			elif f.near_water():
				# put the rod back together first, if it's in two pieces
				if player.angler.fold > 0.0: player.angler.want_join = true; cast_after_join = true
				else: f.start_cast()
			else: hud.say("Walk up to the water's edge to cast.")
		else: f.action_down()
	if Input.is_action_just_released("action"): f.action_up()
	if Input.is_action_just_pressed("cancel") and f.state != "idle":
		f.cancel(); hud.say("You reel your line in.")
	if Input.is_action_just_pressed("bait") and f.state == "idle":
		Game.next_bait(); hud.say("Bait: %s" % Game.bait_name() + ("  (Lou sells more)" if Game.bait_list().size() == 1 else ""))
	# the arrows: steer the marker while aiming, twitch while waiting, pull in the fight
	var input := Input.get_vector("left", "right", "up", "down")
	f.steer = Vector2.ZERO
	f.pull = 0
	match f.state:
		"power": f.steer = player.cam_right() * input.x + player.cam_fwd() * -input.y
		"wait":
			if Input.is_action_just_pressed("left"): f.twitch_side(-1)
			elif Input.is_action_just_pressed("right"): f.twitch_side(1)
		"reel": f.pull = int(signf(input.x)) if absf(input.x) > 0.3 else 0
	player.locked = f.state != "idle"
	f.update(dt)

# ---------- the storm drains (the bonus level: drains.gd) ----------
## Climbing down the drain-access hatch in front of the storm drain, at night, with the gear.
func _enter_drains() -> void:
	var why := Drains.hatch_block()
	if why != "": hud.say(why, 7.0); return
	_change_level(2, Drains.START, PI / 2, "down")

## Up the ladder and out through the hatch onto the apron in front of the storm drain.
func _leave_drains() -> void:
	_change_level(0, Drains.HATCH + Vector2(0, -1.1), -PI / 2, "up")

## Off to another map: the game is saved there and the scene reloaded, as with the coach.
func _change_level(lv: int, p: Vector2, face: float, how: String) -> void:
	fishing.cancel(); hud.close_card(); catch_c = {}
	player.set_ride("")
	Game.S.boat = false
	Game.S.level = lv
	Game.S.x = p.x; Game.S.y = p.y; Game.S.face = face
	Game.S.drains_in = how
	Sound.play("clunk", -2.0)
	Game.save_game()
	Game.skip_title = true
	get_tree().reload_current_scene()

func _drains_arrival() -> void:
	var how := String(Game.S.drains_in)
	Game.S.drains_in = ""
	Game.save_game()
	if how == "up": hud.say("You heave the hatch back over the hole. Fresh air. Port Mullet never smelled so good.", 6.0); return
	if how == "flushed": _flushed_page(); return
	Drains.tonight()
	if Game.S.get("drains_seen", false):
		hud.say("Down the ladder into the dark. The ladder back up is right behind you. The city flushes the tunnels at 6 AM.", 6.0); return
	Game.S.drains_seen = true; Game.save_game()
	hud.shop.show_page([["h3", "Under Port Mullet · the storm drains · %s" % Game.clock_text()], ["h2", "\"Who turned off the sun?\""],
		["p", "The ladder drops you into the old storm sewer: miles of 1931 concrete tunnel with water running down the middle. Your flashlight is the brightest thing for a long way."],
		["sub", "The Main Interceptor runs east to the Junction. South of it the water glows green: that's the Glow Pool, where the mutants breed, and a Geiger counter from Lou's points the way to them. East along the dry service tunnel is the old overflow cistern."],
		["sub", "Sewer crews say something enormous lives in the cistern. Catch three mutants in one night and it comes up to feed."],
		["sub", "Climb back up the ladder before 6 AM, when the city flushes the tunnels. Time drags down here: you have the whole night."]], "Into the dark")

## Every frame down there: the lamps, the 6 AM flush and its warnings, and the Drain King.
func _drains_update(dt: float) -> void:
	drains.update(dt, player.tile_pos())
	var h := Game.hour()
	var tn := Drains.tonight()
	# the warning sirens before the flush
	for w in [[5.0, "w1", "A siren whoops somewhere up the tunnel. The city flushes the drains at 6 AM: one hour."], [5.5, "w2", "Second siren. The water's starting to rise. Half an hour to get up the ladder."],
			[5.85, "w3", "The water's roaring now. Get to the ladder!"]]:
		if h >= w[0] and h < Drains.FLUSH and not tn.get(w[1], false):
			tn[w[1]] = true; Sound.play("alert", -4.0); hud.say(w[2], 7.0)
	if h >= Drains.FLUSH and h < Drains.OPEN_FROM and not hud.card_open() and not hud.shop.visible: _flush(); return
	# the King, rumbling under the cistern once he's awake, and gone back down once he's been caught
	if not Drains.king_awake():
		for sh in fishing.shadows: if sh.fish.get("boss", false) and not sh.hooked: sh.leaving = true
	else:
		fishing.summon(Drains.CISTERN, Drains.KING)
		king_note -= dt
		if king_note <= 0.0:
			king_note = 40.0
			if player.tile_pos().distance_to(Drains.CIS) > 18.0: hud.say("A deep rumble rolls down the tunnels from the cistern. The Drain King is up and feeding.", 5.0)

## A mutant caught down here counts toward waking the King.
func _drains_catch(c: Dictionary) -> void:
	var tn := Drains.tonight()
	if c.n == Drains.KING:
		tn.caught = true; tn.king = false
		Game.S.stats.king = int(Game.S.stats.get("king", 0)) + 1
		return
	if not c.get("mutant", false) or tn.king or tn.caught: return
	tn.mutants = int(tn.mutants) + 1
	if int(tn.mutants) >= Drains.KING_AFTER:
		tn.king = true
		Sound.play("legend", -2.0)
		hud.say("The whole tunnel shudders. Something huge just turned over in the King's Cistern, east down the service tunnel. The Drain King is awake.", 8.0)
	else:
		hud.say("Mutants tonight: %d of %d. Something in the cistern is stirring." % [int(tn.mutants), Drains.KING_AFTER], 5.0)

## 6 AM down in the drains: the flush washes you out through the storm drain culvert. You lose a fish.
func _flush() -> void:
	var lost := ""
	for i in range(Game.S.cooler.size() - 1, -1, -1):
		var c: Dictionary = Game.S.cooler[i]
		if not c.get("legend", false):
			lost = c.n; Game.S.cooler.remove_at(i); break
	Game.S.flush_lost = lost
	Game.S.min += 30.0
	Game.S.stats.flushed = int(Game.S.stats.get("flushed", 0)) + 1
	_change_level(0, Vector2(47.5, 68.0), -PI / 2, "flushed")

func _flushed_page() -> void:
	var lost := String(Game.S.get("flush_lost", ""))
	Sound.play("splash", 2.0, 0.0)
	hud.shop.show_page([["h3", "The 6 AM flush"], ["h2", "\"Whoooosh.\""], ["quote", "A wall of water comes down the Main Interceptor and takes you with it."],
		["p", "You go round the Junction twice, down a pipe you didn't know was there, and out through the storm drain culvert under the office park, half an hour later and very clean. " +
			("Your %s washed out of the cooler on the way." % lost if lost != "" else "Your cooler was empty, so nothing got away.")],
		["sub", "Climb the ladder in the entry shaft before 6 AM. Sirens go off at 5 and 5:30."]], "Wring out your hat")

## Once you have everything it takes to get down there, the Gazette lets slip that something's in the drains.
func _drains_rumor() -> void:
	if Town.level != 0 or Game.S.get("drains_news", false): return
	for g in ["prybar", "flashlight", "waders"]: if not Game.S.gear.has(g): return
	Game.S.drains_news = true
	Game.add_news("Sewer Crews Report 'Glowing Things' Under Office Park; City Says Stay Out of the Storm Drains After Dark")
