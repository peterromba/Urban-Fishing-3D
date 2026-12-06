extends Node
## A playtest bot: plays the 3D game from a new game through Act I and Act II with the real controls
## (walking, casting, hooking, fighting, the shop's buttons), and logs what happens and anything that
## looks wrong. Runs headless at a fixed frame rate, so it goes as fast as the computer allows:
##   godot --headless --fixed-fps 60 --path . res://tools/playtest.tscn -- journey [--days=60] [--seed=1]
## Other modes: fights (fight each style a few times), walk (walk between the main places).
## Lines starting "!!! ISSUE" are things a player would trip over.

var FPS := 60.0
const REACT := 0.35       # how long the bot takes to notice a jump or a run, like a person

var M: Node              # main
var F: Fishing
var issues: Array = []
var events := {}
var log_f: FileAccess
var out_dir := "user://playtest"
var last_msg := ""
var days_max := 60
var catches_at := {}     # spot -> count
var t0 := 0

func L(s: String) -> void:
	var line := "[d%d %s $%d] %s" % [int(Game.S.day), Game.clock_text(), int(Game.S.cash), s]
	print(line)
	if log_f: log_f.store_line(line); log_f.flush()
func ISSUE(s: String) -> void: issues.append("d%d %s: %s" % [int(Game.S.day), Game.clock_text(), s]); L("!!! ISSUE: " + s)
func ev(k: String, n := 1) -> void: events[k] = int(events.get(k, 0)) + n

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--days="): days_max = int(a.split("=")[1])
		if a.begins_with("--seed="): seed(int(a.split("=")[1]))
		if a.begins_with("--out="): out_dir = a.split("=")[1]
		if a.begins_with("--fps="): FPS = float(a.split("=")[1])
	DirAccess.make_dir_recursive_absolute(out_dir)
	log_f = FileAccess.open(out_dir.path_join("log.txt"), FileAccess.WRITE)
	Game.reset()
	if "iw" in args:
		# Ironwater: get off the coach at the station with some money and the basic gear
		var S := Game.S
		S.level = 1; S.x = 25.5; S.y = 172.5; S.face = PI / 2; S.coach_in = true
		S.cash = 300; S.bait_tip = true; S.sneak_lesson = true
		for id in ["rod1", "bait", "lure", "rod2", "hotdog", "bread", "rubberworm"]: S.gear[id] = 1
		S.rod = 2; S.cooler_cap = 15
	M = load("res://scenes/main.tscn").instantiate()
	add_child(M)
	F = M.fishing
	t0 = Time.get_ticks_msec()
	_run.call_deferred()

func _process(_dt: float) -> void:
	if M == null or M.hud == null: return
	if F != null:
		for sh in F.shadows:
			if sh.fish.get("legend", false) and not sh.has("seen_log"):
				sh.seen_log = true; ev("legend_shadow"); L("LEGEND SHADOW: %s at %s (%.0f tiles away)" % [sh.fish.n, Game.spots[sh.reg].name, sh.pos.distance_to(M.player.tile_pos())])
	var m: String = M.hud.msg.text if M.hud.msg.visible else ""
	if m != "" and m != last_msg: L("  say: " + m)
	last_msg = m

func fr(n := 1) -> void:
	for i in n: await get_tree().process_frame
func secs(s: float) -> void: await fr(maxi(1, int(s * FPS)))

func press(a: String, down: bool, strength := 1.0) -> void:
	if down: Input.action_press(a, strength)
	else: Input.action_release(a)
func tap(a: String) -> void:
	press(a, true); await fr(2); press(a, false); await fr(2)
func release_all() -> void:
	for a in ["up", "down", "left", "right", "action", "run", "cancel", "boat"]: press(a, false)

# ---------- the shop and the pages ----------
func _buttons(n: Node, out: Array) -> void:
	if n is Button and n.is_visible_in_tree(): out.append(n)
	for c in n.get_children(): _buttons(c, out)
func buttons() -> Array:
	var out := []; _buttons(M.hud.shop, out); return out
func click(prefix: String, quiet := false) -> bool:
	for b in buttons():
		if (b as Button).text.begins_with(prefix):
			if b.disabled:
				if not quiet: L("button '%s' is disabled" % b.text)
				return false
			b.pressed.emit(); await fr(3); return true
	if not quiet: L("no button '%s' (have: %s)" % [prefix, ", ".join(buttons().map(func(x): return x.text))])
	return false
func _labels(n: Node, out: Array) -> void:
	if n is Label and n.is_visible_in_tree(): out.append(n.text)
	for c in n.get_children(): _labels(c, out)
func page_text() -> String:
	var out := []; _labels(M.hud.shop, out); return " | ".join(out)

## Clears pages (story, busted, sneaking lesson...) and the catch card, keeping the fish.
func popups(max_n := 6) -> void:
	for i in max_n:
		await fr(2)
		if M.hud.card_open():
			await tap("action"); continue
		var sh: Shop = M.hud.shop
		if sh.visible and sh.tab == "page":
			L("PAGE: " + page_text().left(400))
			var bs := buttons()
			if bs.is_empty(): ISSUE("a page with no button"); sh.close(); continue
			bs[-1].pressed.emit(); await fr(3)
			if sh.visible and sh.tab != "page": sh.close(); await fr(2)
			continue
		if sh.visible: sh.close(); await fr(2); continue
		return

# ---------- walking ----------
func pt() -> Vector2: return M.player.tile_pos()

func passable(x: int, y: int, zones: Array) -> bool:
	if not Town.inb(x, y): return false
	var t := Town.t_at(x, y)
	if t in Town.BLOCK: return false
	if t in [Town.T.GATE, Town.T.HGATE, Town.T.PGATE]: return Town.zone[Town.idx(x, y)] in zones or 0 in zones
	var z := int(Town.zone[Town.idx(x, y)])
	if z != 0 and not z in zones: return false
	if Town.floodable[Town.idx(x, y)] and Game.flooded(): return false
	return true

## A* over the tiles, 8 ways, roads cost more (cars). Returns tile centres, or [] if there's no way.
func path_to(goal: Vector2, zones := [0]) -> Array:
	var s := Vector2i(floori(pt().x), floori(pt().y))
	var g := Vector2i(floori(goal.x), floori(goal.y))
	if s == g: return [goal]
	var W := Town.MW
	var si := s.y * W + s.x
	var gi := g.y * W + g.x
	var cost := PackedFloat32Array(); cost.resize(Town.MW * Town.MH); cost.fill(1e9)
	var came := PackedInt32Array(); came.resize(Town.MW * Town.MH); came.fill(-1)
	var heap := [[0.0, si]]   # a binary heap of [f, index]
	var closed := PackedByteArray(); closed.resize(Town.MW * Town.MH)
	cost[si] = 0.0; came[si] = si
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]
	var sneaky := zones.size() > 1
	var n := 0
	while not heap.is_empty() and n < 150000:
		n += 1
		var top: Array = heap[0]
		var last: Array = heap.pop_back()
		if not heap.is_empty():
			heap[0] = last
			var i := 0
			while true:
				var l := i * 2 + 1
				if l >= heap.size(): break
				var m := l
				if l + 1 < heap.size() and heap[l + 1][0] < heap[l][0]: m = l + 1
				if heap[m][0] >= heap[i][0]: break
				var tmp: Array = heap[i]; heap[i] = heap[m]; heap[m] = tmp; i = m
		var ci: int = top[1]
		if closed[ci]: continue
		closed[ci] = 1
		if ci == gi: break
		var cur := Vector2i(ci % W, ci / W)
		for d in dirs:
			var nx: Vector2i = cur + d
			var ni := nx.y * W + nx.x
			if nx != g and not passable(nx.x, nx.y, zones): continue
			if d.x != 0 and d.y != 0 and (not passable(cur.x + d.x, cur.y, zones) or not passable(cur.x, cur.y + d.y, zones)): continue
			if sneaky and Town.zone[ni] != 0 and seen_at(Vector2(nx.x + 0.5, nx.y + 0.5), 1.0): continue
			var c: float = cost[ci] + (1.414 if d.x != 0 and d.y != 0 else 1.0) * (3.0 if Town.t_at(nx.x, nx.y) == Town.T.ROAD else 1.0)
			if c < cost[ni]:
				cost[ni] = c; came[ni] = ci
				heap.append([c + Vector2(nx - g).length(), ni])
				var j := heap.size() - 1
				while j > 0:
					var p := (j - 1) / 2
					if heap[p][0] <= heap[j][0]: break
					var tmp2: Array = heap[j]; heap[j] = heap[p]; heap[p] = tmp2; j = p
	if came[gi] < 0: return []
	var out := []
	var c2 := gi
	while c2 != si:
		out.push_front(Vector2(c2 % W + 0.5, c2 / W + 0.5)); c2 = came[c2]
	out[-1] = goal
	var slim := []
	for i in out.size():
		if i == 0 or i == out.size() - 1 or (out[i] - out[i - 1]).normalized() != (out[i + 1] - out[i]).normalized(): slim.append(out[i])
	return slim

func steer(dir: Vector2, run := true) -> void:
	var cr: Vector2 = M.player.cam_right()
	var cf: Vector2 = M.player.cam_fwd()
	var ix := dir.dot(cr)
	var iy := -dir.dot(cf)
	press("right", ix > 0.05, absf(ix)); press("left", ix < -0.05, absf(ix))
	press("down", iy > 0.05, absf(iy)); press("up", iy < -0.05, absf(iy))
	press("run", run)

## Walks there with the arrows along an A* path. Pages that pop up on the way get cleared.
## Teleports (and logs an issue) if it gets stuck.
func walk(goal: Vector2, why := "", zones := [0], timeout := 120.0) -> bool:
	if M.player.in_boat(): ISSUE("walk() while in a boat"); return false
	var path := path_to(goal, zones)
	if path.is_empty():
		if zones.size() == 1: L("no path to %s (%s) from %s" % [goal, why, pt()])
		ev("nopath")
		return false
	var t := 0.0
	var i := 0
	var best := 1e9
	var stuck := 0.0
	timeout = maxf(timeout, path.size() * 4.0 + pt().distance_to(goal) * 1.5)
	var prev := pt()
	var tries := 0
	var busts0 := int(Game.S.stats.busts)
	while i < path.size() and t < timeout:
		await fr(); t += 1.0 / FPS
		if M.hud.shop.visible or M.hud.card_open():
			release_all(); await popups()
			if int(Game.S.stats.busts) > busts0: L("busted on the way %s" % why); return false
			path = path_to(goal, zones); i = 0; best = 1e9; prev = pt()
			if path.is_empty(): return false
			continue
		var p: Vector2 = path[i]
		var d := pt().distance_to(p)
		var gt := Town.t_at(floori(p.x), floori(p.y))
		if (gt == Town.T.HGATE and M.guards.gate_blocks("hoa")) or (gt == Town.T.PGATE and M.guards.gate_blocks("park")):
			if d < 2.2:
				release_all(); stuck = 0.0
				continue
		if d < (0.3 if i == path.size() - 1 else 0.45): prev = p; i += 1; best = 1e9; stuck = 0.0; continue
		# follow the line between waypoints (look a little ahead along it), like a player keeping to a path
		var seg := p - prev
		var aim := p
		if seg.length() > 0.01:
			var k := clampf((pt() - prev).dot(seg) / seg.length_squared(), 0.0, 1.0)
			var on := prev + seg * k
			aim = on + seg.normalized() * minf(0.9, (p - on).length())
		steer((aim - pt()).normalized(), d > 2.0)
		if d < best - 0.05: best = d; stuck = 0.0
		else: stuck += 1.0 / FPS
		if stuck > 1.5:
			# step sideways a bit and try again, as a player would
			tries += 1
			var kc: KinematicCollision3D = M.player.get_last_slide_collision()
			var side := (p - pt()).normalized().orthogonal() * (1.0 if tries % 2 else -1.0)
			if kc and kc.get_normal().y < 0.7: side = Vector2(kc.get_normal().x, kc.get_normal().z).normalized()
			steer(side, false); await secs(0.35); release_all()
			stuck = 0.0; best = 1e9
			if tries >= 4:
				var col := " (fishing %s, locked %s)" % [F.state, M.player.locked]
				for ci in M.player.get_slide_collision_count():
					var cc: KinematicCollision3D = M.player.get_slide_collision(ci)
					if cc.get_normal().y < 0.7: col += " against %s %s at %s" % [cc.get_collider().get_class() if cc.get_collider() else "?", cc.get_collider().name if cc.get_collider() else "", cc.get_position()]
				ISSUE("stuck walking %s at %s (tile %d) heading for %s%s" % [why, pt(), Town.t_at(floori(pt().x), floori(pt().y)), p, col])
				M.player.set_tile_pos(p); ev("stuck"); tries = 0
	release_all(); await fr(3)
	if pt().distance_to(goal) > 1.0:
		L("walk to %s (%s) timed out at %s" % [goal, why, pt()]); ev("walk_timeout")
		M.player.set_tile_pos(goal); await fr(3)
	return true

# ---------- fishing ----------
## Land tiles you can stand on beside the given water region, nearest first, in allowed zones.
var _stands := {}
func stands(reg: int, zones := [0], from := Vector2(-1, -1)) -> Array:
	var key := "%d %s %s" % [reg, zones, Game.flooded()]
	if not _stands.has(key): _stands[key] = _stands_scan(reg, zones)
	var out: Array = _stands[key].duplicate()
	var o: Vector2 = pt() if from.x < 0 else from
	out.sort_custom(func(a, b): return a.distance_to(o) < b.distance_to(o))
	return out
func _stands_scan(reg: int, zones: Array) -> Array:
	var out := []
	for y in Town.MH:
		for x in Town.MW:
			if not passable(x, y, zones): continue
			var near := false
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nx: int = x + d.x
				var ny: int = y + d.y
				if Town.inb(nx, ny) and Town.is_water_t(Town.t_at(nx, ny)) and Town.region[Town.idx(nx, ny)] == reg: near = true
			if near: out.append(Vector2(x + 0.5, y + 0.5))
	return out

func face_water(reg: int) -> bool:
	for r in [2.0, 3.0, 1.5, 4.0]:
		for k in 16:
			var d := Vector2.from_angle(k * TAU / 16)
			if F.region_at(pt() + d * r) == reg:
				M.player.face = d.angle()
				# put the camera behind you, as a player would
				M.player.yaw = -M.player.face + PI / 2 + PI
				return true
	return false

func best_bait(reg: int) -> String:
	var have0 := Game.bait_list().map(func(b): return b.id)
	if want_fish != "" and Game.baitpref.has(want_fish):
		for b in Game.baitpref[want_fish]:
			if b in have0: return b
	var score := {}
	for f in Game.spots[reg].fish:
		if f.get("junk", false): continue
		var pref: Variant = Game.baitpref.get(f.n)
		if pref == null: continue
		for b in pref: score[b] = float(score.get(b, 0.0)) + float(f.r) * (3.0 if f.get("legend", false) else 1.0) * float(f.get("value", 5))
	var have := Game.bait_list().map(func(b): return b.id)
	var best := "worms"
	var bs := -1.0
	for b in score:
		if b in have and score[b] > bs: bs = score[b]; best = b
	return best

func set_bait(b: String) -> void:
	for i in 12:
		if Game.S.bait == b: return
		await tap("bait")
	L("couldn't put %s on (have %s)" % [b, Game.bait_list().map(func(x): return x.id)])

var react_t := 0.0
var want_fish := ""   # the story fish being hunted: cast at its shadow when it shows
## One cast: aim at the marker, wait for a bite, hook it, fight it, keep it. Returns a short result.
func cast_once(wait_max := 45.0) -> String:
	if M.hud.shop.visible or M.hud.card_open(): await popups()
	if F.state != "idle": F.cancel()
	await fr(2)
	if Game.cooler_full(): return "!full"
	if not F.near_water(): return "!nowater"
	if want_fish != "":
		for sh in F.shadows:
			if F.visible_shadow(sh) and sh.fish.n == want_fish and sh.pos.distance_to(pt()) <= F.reach() and sh.pos.distance_to(pt()) >= Fishing.MINR:
				M.player.face = (sh.pos - pt()).angle(); ev("aimed_at_legend"); break
	await tap("action")
	# the rod may be in two pieces from walking: it goes together first, then the cast starts
	for i in int(FPS * 1.5):
		if F.state != "idle" or M.hud.shop.visible: break
		await fr()
	if F.state != "power": L("F didn't start a cast (state %s)" % F.state); return "!nocast"
	var t := 0.0
	while t < 6.0:
		await fr(); t += 1.0 / FPS
		if absf(F.power - F.green) < 0.03 and t > 0.3: break
	press("action", true); await fr(2); press("action", false); await fr(1)
	if F.state != "wait": ev("cast_dry"); return "!dry"
	ev("cast")
	t = 0.0
	var tw := 0
	while t < wait_max:
		await fr(); t += 1.0 / FPS
		if M.hud.shop.visible: release_all(); await popups(); return "!interrupted"
		if F.state == "idle": return "!lost"
		if M.guards.detect > 0.3 and F.state in ["wait", "nibble", "tap", "fake"]:
			await tap("cancel"); return "!spotted"
		if F.state == "wait" and ((t > 6 and tw == 0) or (t > 13 and tw == 1) or (t > 20 and tw == 2)):
			tw += 1; ev("twitch"); await tap("right" if tw % 2 else "left")
		if F.state == "bite":
			await secs(randf_range(0.15, 0.45))
			if F.state != "bite": continue
			press("action", true); await fr(2)
			if F.state == "reel": ev("hooked"); break
			press("action", false)
	if F.state != "reel":
		if F.state != "idle": await tap("cancel")
		return "!nobite"
	var fish_n: String = F.fish.n
	var res := await fight()
	release_all(); await fr(4)
	if M.hud.card_open():
		var c: Dictionary = M.catch_c
		ev("landed")
		await tap("action"); await fr(3)
		if M.hud.shop.visible: await popups()
		catches_at[int(c.spot)] = int(catches_at.get(int(c.spot), 0)) + 1
		return "%s%s %.1f lb $%d" % [c.n, " (junk)" if c.junk else "", float(c.w), int(c.value)]
	ev("escaped:" + res)
	return "!escaped %s (%s)" % [fish_n, res]

## Fights like a person: holds while the tension is low, lets go in a jump, pulls against the swing.
func fight() -> String:
	var t := 0.0
	var holding := true
	var lr := 0
	var seen := ""
	var since := 0.0
	var last := ""
	press("action", true)
	while F.state in ["reel", "lift"] and t < 120:
		await fr(); t += 1.0 / FPS
		if M.hud.msg.visible: last = M.hud.msg.text
		if F.state == "lift":
			if holding: press("action", false); holding = false
			await secs(randf_range(0.2, 0.45))
			press("action", true); await fr(2); press("action", false); await fr(2)
			continue
		var mk: String = "jump" if F.move in ["up", "air"] else F.move
		if mk != seen: seen = mk; since = 0.0
		else: since += 1.0 / FPS
		var mv: String = F.move if since >= REACT else ""
		var want: bool = F.tension < (0.0 if mv in ["up", "air"] else 0.4 if mv == "run" else 0.3 if mv == "surge" else 0.6)
		if want != holding: press("action", want); holding = want
		var w := 0
		if F.ang > 0.2: w = -1
		elif F.ang < -0.2: w = 1
		if w != lr:
			press("left", w == -1); press("right", w == 1); lr = w
	release_all()
	if t >= 120: ISSUE("a fight with %s went on for 2 minutes" % (F.fish.n if F.fish else "?")); F.cancel()
	return last

## Fishes a spot from its banks: n casts, moving along the bank now and then.
func fish_spot(reg: int, casts: int, zones := [0], walking := true, stop := Callable()) -> int:
	var st := stands(reg, zones)
	if st.is_empty(): ISSUE("nowhere to stand at %s" % Game.spots[reg].name); return 0
	await set_bait(best_bait(reg))
	var got := 0
	var tried := 0
	for p in st.slice(0, 24).filter(func(_x): return randf() < 0.5):
		if F.state != "idle": await tap("cancel")
		if M.hud.card_open() or M.hud.shop.visible: await popups()
		if walking and pt().distance_to(p) > 0.6:
			if not await walk(p, "to fish " + Game.spots[reg].name, zones): continue
		else: M.player.set_tile_pos(p); await fr(3)
		if not face_water(reg): continue
		await fr(5)
		for k in 4:
			if Game.cooler_full(): return got
			if stop.is_valid() and stop.call(): return got
			var r := await cast_once()
			tried += 1
			if r.begins_with("!"):
				if r in ["!nowater", "!nocast"]:
					L("can't cast from %s at %s: %s" % [p, Game.spots[reg].name, r]); ev("cant_cast"); break
				if r.begins_with("!escaped"): L("  " + r)
			else:
				got += 1; L("CATCH at %s: %s" % [Game.spots[reg].name, r])
			if tried >= casts: return got
	return got

# ---------- Lou's ----------
const LOU_DOOR := Vector2(48.5, 32.7)
func go_lous() -> void:
	await walk(LOU_DOOR, "to Lou's door")
	# in through the door and up to the counter
	var cs: Vector2 = M.lous.counter_spot()
	var t := 0.0
	while pt().distance_to(cs) > 0.5 and t < 8.0:
		await fr(); t += 1.0 / FPS
		steer((cs - pt()).normalized(), false)
	release_all(); await fr(3)
	if not M.lous.at_counter(pt()): ISSUE("couldn't walk up to Lou's counter (at %s, counter %s)" % [pt(), cs]); M.player.set_tile_pos(cs); await fr(3)

func open_shop() -> void:
	await tap("action"); await fr(4)
	if not M.hud.shop.visible: ISSUE("F at Lou's counter didn't open the shop"); M.hud.shop.open(); await fr(3)
	var sh: Shop = M.hud.shop
	while sh.visible and (sh.tab == "page" or sh.tab == "tip"):
		L("LOU: " + page_text().left(600))
		var bs := buttons(); bs[-1].pressed.emit(); await fr(3)

func shop_tab(name: String) -> void:
	await click(name, true); await fr(2)

## Sells, fills the order, pays the note, buys what's useful.
func lous_visit(plan: Callable) -> void:
	await go_lous()
	await open_shop()
	var sh: Shop = M.hud.shop
	if Game.cur_order() != null and not Game.S.order.done:
		await shop_tab("Today's order")
		if Game.order_matches().size() >= int(Game.cur_order().count):
			var pay := int(Game.cur_order().pay)
			if await click("Hand it over"): L("filled Lou's order for $%d" % pay); ev("orders")
	await shop_tab("Sell")
	if not Game.S.cooler.is_empty():
		var n: int = Game.S.cooler.size()
		var c0: int = Game.S.cash
		await click("Sell everything")
		L("sold %d for $%d" % [n, int(Game.S.cash) - c0])
	await shop_tab("Tell a story")
	if await click("\"", true):
		ev("stories"); L("STORY: " + page_text().left(300))
		if sh.tab == "page": await click("Back to the counter")
	await plan.call()
	if sh.visible:
		var p := page_text()
		sh.close(); await fr(3)
	await popups()
	await leave_lous()

func leave_lous() -> void:
	if not M.lous.inside(pt()): return
	var t := 0.0
	while M.lous.inside(pt()) and t < 8.0:
		await fr(); t += 1.0 / FPS
		steer((LOU_DOOR + Vector2(0, 0.6) - pt()).normalized(), false)
	release_all(); await fr(2)
	if M.lous.inside(pt()): ISSUE("couldn't walk out of Lou's (at %s)" % pt()); M.player.set_tile_pos(LOU_DOOR)

func buy(id: String) -> bool:
	var g: Dictionary = Game.gear.filter(func(x): return x.id == id)[0]
	if Game.owns(g) or Game.S.cash < int(g.price) or Game.locked(g): return false
	var sh: Shop = M.hud.shop
	await shop_tab("Gear" if sh.where == "lou" else "Boats")
	for b in buttons():
		var row: Node = b.get_parent()
		var lbls := []; _labels(row, lbls)
		if lbls.size() > 0 and String(lbls[0]).begins_with(String(g.n)) and not b.disabled:
			var c0 := int(Game.S.cash)
			b.pressed.emit(); await fr(3)
			if int(Game.S.cash) < c0: L("BOUGHT %s for $%d" % [g.n, int(g.price)]); return true
			break
	L("couldn't find a buy button for %s; rows: %s" % [g.n, buttons().map(func(b): var l := []; _labels(b.get_parent(), l); return [b.text, l.slice(0, 1)])])
	if Game.buy(g): L("bought %s directly" % g.n); ISSUE("buy button for %s not found" % g.n); return true
	return false

func pay_note(keep := 0) -> void:
	if Story.saga_cur().is_empty() or int(Game.S.saga.left) <= 0: return
	var amt := int(Game.S.cash) - keep
	if amt <= 0: return
	await shop_tab("Lou's note")
	var before := int(Game.S.saga.left)
	while amt >= 50 and int(Game.S.saga.left) > 0:
		if not await click("Pay $50", true): break
		amt -= 50
	if int(Game.S.saga.left) < before: L("paid $%d on the note (%d left)" % [before - int(Game.S.saga.left), int(Game.S.saga.left)])

# ---------- the run ----------
func _run() -> void:
	await fr(20)
	var args := OS.get_cmdline_user_args()
	if "fights" in args: await fights()
	elif "walk" in args: await walk_test()
	elif "iw" in args: await iw_tour()
	else: await journey()
	finish()

func finish() -> void:
	L("==== done in %d s. events: %s" % [(Time.get_ticks_msec() - t0) / 1000, events])
	L("catches by spot: %s" % catches_at)
	L("story: act I ch %d%s, act II ch %d%s, day %d, cash %d, rep %d, rod %d, gear %s" % [int(Game.S.saga.ch), " (finished)" if Game.S.saga.finished else "", int(Game.S.act2.ch), " (finished)" if Game.S.act2.finished else "", int(Game.S.day), int(Game.S.cash), int(Game.S.rep), int(Game.S.rod), Game.S.gear.keys()])
	L("==== %d issues" % issues.size())
	for i in issues: L("  - " + i)
	get_tree().quit()

func walk_test() -> void:
	for p in [[LOU_DOOR, "Lou's"], [Vector2(30, 47.5), "the canal"], [Vector2(40.5, 112.0), "downtown"], [Boats.MARINA_DOOR, "the marina"], [Vector2(30.5, 157.5), "the pier"], [M.START, "home"]]:
		var t := Time.get_ticks_msec()
		await walk(p[0], p[1])
		L("walked to %s: at %s, %.1f s of game time" % [p[1], pt(), (Time.get_ticks_msec() - t) / 1000.0])

const FIGHT_FISH := ["Bluegill", "Largemouth Bass", "Channel Catfish", "Snook", "Tarpon", "American Eel", "Jack Crevalle"]
func fights() -> void:
	M.player.set_tile_pos(stands(1, [0], Vector2(10, 14))[0]); face_water(1); await fr(10)
	for n in FIGHT_FISH:
		var f = null
		for k in Game.spots: for x in Game.spots[k].fish: if x.n == n: f = x
		if f == null: continue
		var won := 0
		for i in 5:
			await tap("action")
			F.power = F.green; press("action", true); await fr(2); press("action", false); await fr(2)
			if F.state != "wait": continue
			F.fish = f; F.fw = F.fish_weight(f); F.state = "bite"; F.t = 0.1; F.target = null
			press("action", true); await fr(2)
			var r := await fight()
			release_all(); await fr(4)
			if M.hud.card_open(): won += 1; await tap("cancel")
			else: L("  lost %s: %s" % [n, r])
		L("FIGHT %s: landed %d of 5" % [n, won])

# ---------- the journey: a new game through Act II ----------
func journey() -> void:
	M.hud.help.visible = false
	await fr(5)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--from="): start_from(a.split("=")[1])
	L("new game: %s" % M.hud.msg.text)
	while int(Game.S.day) <= days_max and not Game.S.act2.finished:
		await day_plan()
	if not Game.S.act2.finished: ISSUE("didn't finish Act II in %d days" % days_max)

## What to do next, decided from where the story is.
func day_plan() -> void:
	await popups()
	var c := Story.saga_cur()
	var a := Story.act2_cur()
	var goal := Story.goal_text()
	if goal != "" and goal != _last_goal: L("GOAL: " + goal); _last_goal = goal
	if goal.begins_with("Lou") or goal.contains("head back to Lou's") or goal.begins_with("Lou wants"):
		await lous_visit(_shopping); return
	if Game.cooler_full() or Game.S.cooler.size() >= int(Game.S.cooler_cap) - 1:
		await lous_visit(_shopping); return
	# the boat and big-game gear for the late chapters
	if (int(Game.S.saga.ch) >= 6 or int(Game.S.act2.ch) >= 3) and not Game.S.saga.done:
		for id in ["skiff", "squid", "rod4"]:
			if not Game.S.gear.has(id):
				var g: Dictionary = Game.gear.filter(func(x): return x.id == id)[0]
				if Game.locked(g): break
				if int(Game.S.cash) >= int(g.price) + 10:
					await marina_counter(); await buy(id); M.hud.shop.close(); await fr(3); return
				await money_run(); return
	# the story's next fish
	if not c.is_empty() and not Game.S.saga.done:
		match c.kind:
			"catch":
				if c.fish == "Old Whiskers": await hunt(1, "night", [0]); return
				if c.fish == "The Board President": await hunt(11, "day", [0, 6]); return
			"mutant": await hunt(6, "night", [0, 3]); return
			"big":
				# a bull shark offshore by day, or the Bridge Troll under the canal bridges at night
				if time_ok("night"): await hunt(2, "night", [0]); return
				await hunt(15, "day", [0], "skiff"); return
	if not a.is_empty() and not Game.S.act2.done:
		match a.kind:
			"spot": await hunt(14, "", [0]); return
			"catch":
				if a.fish == "The Golden Arowana": await hunt(16, "", [0, 8]); return
				if a.fish == "Old Glory": await hunt(15, "day", [0], "skiff"); return
			"tourney": await slam(); return
	await money_run()

var _last_goal := ""

func _shopping() -> void:
	# keep enough to live on, then gear up, then the note
	for id in ["rod1", "bait", "lure", "cooler", "rod2", "kayak", "camera", "flashlight", "geiger", "waders", "rod3", "suit"]:
		var g: Dictionary = Game.gear.filter(func(x): return x.id == id)[0]
		if Game.owns(g) or Game.locked(g): continue
		if int(Game.S.cash) - int(g.price) >= 20: await buy(id)
		break
	await pay_note(150 if int(Game.S.saga.ch) >= 5 else 300)

## Fishes the easy public water for money, sells when the cooler fills.
func money_run() -> void:
	want_fish = ""
	if M.player.in_boat(): await land_near(Boats.MARINA_DOOR + Vector2(0, 3))
	if Game.S.gear.has("skiff") and Game.S.gear.has("squid") and Game.hour() > 6.5 and Game.hour() < 17.0 and randf() < 0.5:
		L("money run offshore"); await boat_hunt(15, "skiff", func(): return Game.hour() >= 18.0); return
	var regs := [1, 2, 9, 13, 14, 17]
	var reg: int = regs[randi() % (3 if int(Game.S.day) < 4 else regs.size())]
	L("money run at %s" % Game.spots[reg].name)
	await fish_spot(reg, 10)


## Goes after a story fish at the right time of day.
func hunt(reg: int, when: String, zones: Array, boat := "") -> void:
	if when != "" and not time_ok(when):
		L("waiting for %s to fish %s" % [when, Game.spots[reg].name])
		await money_run(); return
	L("HUNT at %s (%s)" % [Game.spots[reg].name, when])
	want_fish = String(Story.saga_cur().get("fish", "")) if not Story.saga_cur().is_empty() else String(Story.act2_cur().get("fish", ""))
	if boat != "":
		await boat_hunt(reg, boat, func(): return not time_ok(when)); return
	if zones.size() > 1: await sneak_fish(reg, zones, func(): return not time_ok(when))
	else: await fish_spot(reg, 12, zones, true, func(): return not time_ok(when) or Game.cooler_full())

func time_ok(when: String) -> bool:
	if when == "": return true
	var b := Game.time_band()
	if when == "day": return b == "day" or (b == "low" and Game.hour() > 7.0 and Game.hour() < 18.5)
	if when == "night": return b == "night"
	return b == when

# ---------- sneaking ----------
## Would a guard on duty see you standing at p right now (ignoring hiding)?
func seen_at(p: Vector2, margin := 1.5) -> bool:
	for w in M.guards.watchers:
		if not M.guards.active(w) or Guards.zone_at(p) != int(w.zone): continue
		if M.guards.disguised(w): continue
		var d: float = p.distance_to(w.pos)
		if d > M.guards.radius(w) + margin: continue
		if Guards.los_clear(w.pos, p): return true
	return false

func zone_guards_near(p: Vector2, r := 9.0) -> bool:
	for w in M.guards.watchers:
		if M.guards.active(w) and Guards.zone_at(p) == int(w.zone) and p.distance_to(w.pos) < r: return true
	return false

## Fishes guarded water: stands where no guard is looking, reels in and backs off when one turns up.
func sneak_fish(reg: int, zones: Array, stop: Callable) -> void:
	var st := stands(reg, zones)
	if st.is_empty(): ISSUE("nowhere to stand at %s" % Game.spots[reg].name); return
	await set_bait(best_bait(reg))
	var busts0 := int(Game.S.stats.busts)
	var casts := 0
	var waited := 0.0
	while casts < 14 and not stop.call() and not Game.cooler_full():
		if int(Game.S.stats.busts) > busts0 + 1: L("busted twice at %s; giving up for now" % Game.spots[reg].name); return
		# the stand furthest from any guard that nobody can see right now
		var ok := st.filter(func(p): return not seen_at(p) and not zone_guards_near(p, 6.0))
		if ok.is_empty():
			await secs(2.0); waited += 2.0
			if waited > 120.0: L("no safe place to stand at %s for 2 minutes" % Game.spots[reg].name); ev("no_safe_stand"); return
			continue
		var p: Vector2 = ok[randi() % mini(6, ok.size())]
		if pt().distance_to(p) > 0.6:
			if not await walk(p, "sneaking to " + Game.spots[reg].name, zones):
				# the cameras sweep and the guards walk: wait a moment and look again
				await secs(1.5); waited += 1.5
				if waited > 240.0: L("couldn't find a way in to %s for 4 minutes" % Game.spots[reg].name); ev("no_way_in"); return
				continue
		if Guards.zone_at(pt()) == 0 and Guards.zone_at(p) != 0: L("never got into the zone at %s" % Game.spots[reg].name); return
		if not face_water(reg): continue
		var r := await cast_once(30.0)
		casts += 1
		if r == "!spotted": L("  spotted while fishing; backing off"); ev("spotted"); continue
		if not r.begins_with("!"): L("CATCH at %s: %s" % [Game.spots[reg].name, r])
	L("sneak fishing at %s: %d casts, busted %d times" % [Game.spots[reg].name, casts, int(Game.S.stats.busts) - busts0])

# ---------- boats ----------
func boat_path(goal: Vector2, kind: String) -> Array:
	var s := Vector2i(floori(pt().x), floori(pt().y))
	var g := Vector2i(floori(goal.x), floori(goal.y))
	var q := [s]
	var came := { s: s }
	var h := 0
	while h < q.size():
		var cur: Vector2i = q[h]; h += 1
		if cur == g: break
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nx: Vector2i = cur + d
			if came.has(nx) or not Boats.boatable(nx.x, nx.y, kind): continue
			# keep a tile off the banks where there's room
			came[nx] = cur; q.append(nx)
	if not came.has(g): return []
	var out := []
	var c := g
	while c != s: out.push_front(Vector2(c.x + 0.5, c.y + 0.5)); c = came[c]
	var slim := []
	for i in out.size():
		if i % 3 == 2 or i == out.size() - 1: slim.append(out[i])
	return slim

func drive(goal: Vector2, why := "", timeout := 240.0) -> bool:
	var kind: String = M.player.boat_kind()
	var path := boat_path(goal, kind)
	if path.is_empty(): ISSUE("no water route for the %s %s (to %s from %s)" % [kind, why, goal, pt()]); return false
	var t := 0.0
	var i := 0
	var best := 1e9
	var stuck := 0.0
	while i < path.size() and t < timeout:
		await fr(); t += 1.0 / FPS
		if M.hud.shop.visible or M.hud.card_open():
			release_all(); await popups()
			continue
		if not M.player.in_boat(): release_all(); L("out of the boat (%s)" % M.hud.msg.text); return false
		var p: Vector2 = path[i]
		var d := pt().distance_to(p)
		if d < 1.0: i += 1; best = 1e9; stuck = 0.0; continue
		steer((p - pt()).normalized(), true)
		if d < best - 0.05: best = d; stuck = 0.0
		else: stuck += 1.0 / FPS
		if stuck > 4.0:
			var col := ""
			for ci in M.player.get_slide_collision_count():
				var cc: KinematicCollision3D = M.player.get_slide_collision(ci)
				col += " against %s %s at %s" % [cc.get_collider().get_class() if cc.get_collider() else "?", cc.get_collider().name if cc.get_collider() else "", cc.get_position()]
			ISSUE("boat stuck %s at %s heading for %s (tile %d)%s" % [why, pt(), p, Town.t_at(floori(p.x), floori(p.y)), col]); ev("boat_stuck")
			M.player.set_tile_pos(p); stuck = 0.0
	release_all(); await secs(1.0)
	return i >= path.size()

## Walks to the boat (or the water's edge) and launches it with K.
func board(kind: String) -> bool:
	if M.player.in_boat(): return M.player.boat_kind() == kind
	var pk := Boats.parked()
	var where := Vector2(-1, -1)
	if pk.has(kind): where = Vector2(float(pk[kind][0]), float(pk[kind][1]))
	if where.x >= 0:
		# a land tile near where it's tied up
		var best := Vector2(-1, -1)
		for dy in range(-3, 4):
			for dx in range(-3, 4):
				var x := floori(where.x) + dx
				var y := floori(where.y) + dy
				if passable(x, y, [0, 9]) and Vector2(x + 0.5, y + 0.5).distance_to(where) < 2.55 and (best.x < 0 or Vector2(x + 0.5, y + 0.5).distance_to(where) < best.distance_to(where)): best = Vector2(x + 0.5, y + 0.5)
		if best.x < 0: ISSUE("the %s is tied up at %s, with no dry ground beside it" % [kind, where]); return false
		await walk(best, "to the " + kind, [0, 9])
	else:
		var regs: Array = Town.launch_s if kind == "skiff" else Town.launch_k
		var st := []
		for r in regs: st += stands(r).slice(0, 3)
		st.sort_custom(func(a, b): return a.distance_to(pt()) < b.distance_to(pt()))
		if st.is_empty(): return false
		await walk(st[0], "to launch the " + kind)
	await tap("boat"); await fr(5)
	if not M.player.in_boat(): ISSUE("K didn't launch the %s at %s (%s)" % [kind, pt(), M.hud.msg.text]); return false
	L("launched the %s" % kind)
	return M.player.boat_kind() == kind

## Drives next to a land tile near goal and gets out.
func land_near(goal: Vector2) -> bool:
	if not M.player.in_boat(): return true
	var kind: String = M.player.boat_kind()
	var best := Vector2(-1, -1)
	for r in range(1, 12):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var x := floori(goal.x) + dx
				var y := floori(goal.y) + dy
				if Boats.boatable(x, y, kind) and not Town.in_bridge(x, y) and (best.x < 0 or Vector2(x, y).distance_to(goal) < best.distance_to(goal)): best = Vector2(x + 0.5, y + 0.5)
		if best.x >= 0: break
	if best.x < 0: return false
	await drive(best, "to land")
	if not M.player.in_boat(): return true
	await tap("boat"); await fr(5)
	if M.player.in_boat():
		ISSUE("K didn't land the %s at %s (%s)" % [kind, pt(), M.hud.msg.text])
		M.player.force_land(goal); Game.S.boat = false; await fr(3)
	L("landed at %s" % pt())
	return true

func boat_hunt(reg: int, kind: String, stop: Callable) -> void:
	if not Game.S.gear.has(kind): await money_run(); return
	if not await board(kind): await money_run(); return
	var tiles := []
	for y in Town.MH:
		for x in Town.MW:
			if Town.region[Town.idx(x, y)] == reg and Town.is_water_t(Town.t_at(x, y)) and Boats.boatable(x, y, kind): tiles.append(Vector2(x + 0.5, y + 0.5))
	if reg == 15 and Story.act2_cur().get("fish", "") == "Old Glory": tiles = tiles.filter(func(p): return p.y >= 177.5)
	if tiles.is_empty(): ISSUE("no water to fish at %s" % Game.spots[reg].name); return
	await set_bait("squid" if Game.bait_list().any(func(b): return b.id == "squid") else best_bait(reg))
	var n := 0
	while n < 4 and not stop.call() and not Game.cooler_full():
		var p: Vector2 = tiles[randi() % tiles.size()]
		if not await drive(p, "to fish " + Game.spots[reg].name): continue
		M.player.yaw = -M.player.face + PI / 2 + PI
		for k in 4:
			if stop.call() or Game.cooler_full(): break
			var r := await cast_once()
			if not r.begins_with("!"): L("CATCH at %s: %s" % [Game.spots[reg].name, r])
			elif r.begins_with("!escaped"): L("  " + r)
		n += 1
	await land_near(Boats.MARINA_DOOR + Vector2(0, 3) if kind == "skiff" else LOU_DOOR)
	if kind == "skiff" and pt().distance_to(Boats.MARINA_DOOR) > 30: ISSUE("landed far from the marina at %s" % pt())

# ---------- the Mullet Bay Slam ----------
func marina_counter() -> void:
	if M.player.in_boat(): await land_near(Boats.MARINA_DOOR + Vector2(0, 3))
	await walk(Boats.MARINA_DOOR, "to the marina counter")
	await tap("action"); await fr(4)
	if not M.hud.shop.visible: ISSUE("F at the marina door didn't open the counter (at %s)" % pt()); M.hud.shop.open_marina(); await fr(3)

func slam() -> void:
	var d := int(Game.S.day)
	if not Story.tour_day(d):
		# get the gear that wins it, then fish for money
		if not Game.S.gear.has("skiff") or not Game.S.gear.has("squid"):
			if int(Game.S.cash) >= 470: await marina_counter(); await buy("skiff"); await buy("squid"); M.hud.shop.close(); await fr(3)
		await money_run(); return
	var ts := Story.tour_state()
	if not ts.signed and not ts.done:
		if Game.hour() >= 11.0: L("missed the Slam sign-up"); await money_run(); return
		await marina_counter()
		await click("Mullet Bay Slam"); await fr(2)
		L("SLAM: " + page_text().left(300))
		await click("Sign up")
		M.hud.shop.close(); await fr(3)
		if not Story.tour_state().signed: ISSUE("couldn't sign up for the Slam"); return
		L("signed up for the Slam (%s)" % Story.tour_fmt(d))
	if ts.signed and not ts.done:
		if Game.hour() < 16.5 and not Game.cooler_full():
			if Story.tour_fmt(d) != "junk" and Game.S.gear.has("skiff"): await boat_hunt(15, "skiff", func(): return Game.hour() >= 16.5)
			else: await fish_spot(14, 8, [0], true, func(): return Game.hour() >= 16.5)
			return
		await marina_counter()
		await click("Mullet Bay Slam"); await fr(2)
		await click("Weigh in")
		L("WEIGH-IN: " + page_text().left(500))
		await popups()
		M.hud.shop.close(); await fr(3)
		return
	await money_run()

## Jumps ahead to a point in the story with the gear and cash a player would have by then.
func start_from(k: String) -> void:
	var S := Game.S
	S.bait_tip = true; S.sneak_lesson = true
	for id in ["rod1", "bait", "lure", "rod2", "camera", "hotdog", "bread", "rubberworm"]: S.gear[id] = 1
	S.rod = 2; S.cooler_cap = 15; S.cash = 400; S.day = 9
	for n in ["Bluegill", "Tilapia", "Largemouth Bass", "Channel Catfish", "Mullet"]: S.journal[n] = { "w": 1.0, "n": 1, "spot": 1 }
	S.stats.orders = 2
	var ch := { "whiskers": 2, "hoa": 3, "mutant": 4, "payoff": 5, "big": 6 }
	if ch.has(k):
		S.saga.ch = ch[k]; S.saga.left = 5000 - 200 - 500 * maxi(0, ch[k] - 2) - (1500 if ch[k] > 4 else 0)
		if ch[k] >= 4: for id in ["kayak", "flashlight", "geiger", "waders", "rod3"]: S.gear[id] = 1
		if ch[k] >= 4: S.rod = 3
		if ch[k] == 6: S.saga.left = 0; S.cash = 900
	else:
		S.saga.ch = 7; S.saga.finished = true; S.saga.left = 0; S.saga.fin_day = 8; S.day = 10
		for id in ["kayak", "flashlight", "geiger", "waders", "rod3", "suit", "skiff", "squid", "rod4"]: S.gear[id] = 1
		S.rod = 4; S.cash = 600
		var a2 := { "act2": 0, "arowana": 2, "slam": 4, "glory": 5 }
		S.act2.ch = a2.get(k, 0); S.act2.since = 9
		if k == "act2": for id in ["skiff", "squid", "rod4", "suit"]: S.gear.erase(id)
		if k == "act2": S.rod = 3
		if k == "slam": S.day = 12
	S.min = (int(S.day) - 1) * 1440.0 + 8 * 60.0
	Game.new_order()
	L("START FROM %s: act I ch %d, act II ch %d, day %d" % [k, int(S.saga.ch), int(S.act2.ch), int(S.day)])

# ---------- Ironwater ----------
## Off the coach in Ironwater: fish every spot that's open to the public, sell to Dot, rest at the
## motel, talk to Walt, and check the coach home.
func iw_tour() -> void:
	await popups()
	L("Ironwater: level %d at %s, %s" % [Town.level, pt(), M.hud.msg.text])
	for day in 3:
		for reg in [26, 22, 21, 20, 23, 24, 25]:
			var got := await fish_spot(reg, 6, [0])
			L("SPOT %s: %d caught" % [Game.spots[reg].name, got])
			await popups()
			if Game.S.cooler.size() >= int(Game.S.cooler_cap) - 1: await iw_sell()
		await iw_sell()
		# the motel, then Walt
		if await walk(Places.MOTEL, "to the motel", [0]):
			await tap("action"); await fr(5)
			L("MOTEL: " + page_text().left(300))
			var bs := buttons()
			if bs.size() > 1: bs[0].pressed.emit(); await fr(5); L("rested: " + M.hud.msg.text)
			M.hud.shop.close(); await fr(3)
		else: ISSUE("couldn't walk to the motel")
		if await walk(Places.WALT + Vector2(-0.8, 0), "to Walt", [0]):
			M.player.face = 0.0; await fr(2)
			await tap("action"); await fr(5)
			L("WALT: " + page_text().left(300)); await popups()
		else: ISSUE("couldn't walk to Walt")
	# the coach home, from the River St stop
	var stop: Vector2 = Places.STOPS[1][1][1]
	if await walk(stop, "to the bus stop", [0]):
		await tap("action"); await fr(5)
		L("COACH: " + page_text().left(400))
		M.hud.shop.close()
	else: ISSUE("couldn't walk to the River St bus stop")

func iw_sell() -> void:
	if not await walk(Places.OUTFITTER, "to Calder River Outfitters", [0]): ISSUE("couldn't walk to Dot's"); return
	await tap("action"); await fr(5)
	if not M.hud.shop.visible or M.hud.shop.where != "dot": ISSUE("F at Dot's door didn't open the shop"); return
	var before := int(Game.S.cash)
	await click("Sell everything", false)
	await fr(5)
	L("SOLD to Dot for $%d: %s" % [int(Game.S.cash) - before, page_text().left(200)])
	M.hud.shop.close(); await fr(3)
