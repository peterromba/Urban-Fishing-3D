class_name Story
extends RefCounted
## From the 2D game's story.gd and unlocks.gd: Act I (Lou's note: Chad Brickell wants $5,000 or the shop),
## Act II (Trent Marlowe, the TV angler with the megastore downtown), the Mullet Bay Slam at the marina,
## Lou's early tips, his daily orders' tips, and the sneaking lesson. All state lives in Game.S.
## The 2D game's story ends with Act II, and all of it happens in Port Mullet.

const DEBT := 5000
## The day Chad Brickell turns up at Lou's with the note and the story starts.
const NOTE_DAY := 7

const SAGA := [
	{},
	{ "t": "Bad News in Boat Shoes", "goal": "Pay $200 toward Lou's note", "kind": "pay", "amt": 200,
		"intro": ["A man in boat shoes and a salmon-colored polo is leaning on Lou's counter. He doesn't buy anything.",
			"\"Chad Brickell, Brickell Coastal Development. Lou here borrowed against the shop back in '09, and the note came to me.\" He taps a folder. \"Five thousand dollars, or this becomes Mullet Pointe Luxury Residences. Ciao.\"",
			"Lou watches him go. \"I can't pay that. But you can catch fish.\" He slides a coffee can across the counter. It says THE NOTE in marker."],
		"done": "Lou counts the bills twice. \"Two hundred. It's a start. Chad called it 'adorable.'\"" },
	{ "t": "The Lunker Wall", "goal": "Catch Old Whiskers in Maple Park Pond (night)", "kind": "catch", "fish": "Old Whiskers", "reward": 500,
		"intro": ["\"Business is dead,\" Lou says. \"Nobody believes this town has big fish anymore. We need a legend on the wall.\"",
			"\"Old Whiskers. The catfish in Maple Park Pond. Night only. Catch him and every guy in the county comes in to buy whatever bait you used.\""],
		"done": "The photo of you and Old Whiskers goes up by the register. By lunch there's a line out the door. Lou drops $500 in the coffee can." },
	{ "t": "Neighborhood Watch", "goal": "Catch The Board President at Heron Lakes (day)", "kind": "catch", "fish": "The Board President", "reward": 500,
		"intro": ["\"Guess who lives in Heron Lakes,\" Lou says. \"Chad. He told the whole HOA meeting he's turning my shop into a parking lot for his condos.\"",
			"\"Their pond has a grass carp that's run that HOA since 1994. Go catch it. In Chad's own backyard. In broad daylight.\""],
		"done": "The Gazette runs your photo with the carp. The HOA fines Chad for \"letting a non-resident embarrass the board.\" His neighbors put $500 in Lou's can, out of spite." },
	{ "t": "Operation Hot Water", "goal": "Night raid: catch a mutant fish at the Power Station Outflow", "kind": "mutant", "reward": 1500,
		"intro": ["A woman in a lab coat is waiting at the counter. \"Dr. Oyelaran, from the university. I hear you go places you shouldn't.\"",
			"\"Something in the power station outflow is mutating. I need one specimen, caught at night, no questions asked. Fifteen hundred dollars.\"",
			"Lou leans in. \"Plant security takes his coffee break at 2 AM. They run a floodlight off the turbine hall at night. Come in through the mangroves. And don't start glowing.\""],
		"done": "Dr. Oyelaran holds the jar up to the light. The fish waves at her. She pays $1,500 in cash and leaves very quickly." },
	{ "t": "Pay the Man", "goal": "Pay off the rest of Lou's note", "kind": "payoff",
		"intro": ["Lou empties the coffee can and counts it. \"We're close. Real close. Whatever's left is on us.\"",
			"\"Sell fish. Fill my orders. Every dollar in that can is a dollar Chad doesn't get to keep.\""],
		"done": "Chad counts the money on the counter very slowly, like he's hoping some of it will disappear." },
	{ "t": "The Bet", "goal": "Beat Lou's 1987 record: land a fish over 142 lb", "kind": "big", "lb": 142,
		"intro": ["Chad doesn't leave. \"There's a late fee. A thousand dollars. It's in the fine print.\" It is not in the fine print.",
			"\"Or,\" he says, eyeing the tarpon over the register, \"a bet. Lou's famous 142-pounder. Everybody knows it was 80, tops. Land something over 142 pounds, on a line, in this town, and I tear up the note and leave Florida.\"",
			"Lou says quietly, \"It was 142.\" Then louder: \"Go get him something big, kid.\""],
		"done": "You slap the photo on the counter. Chad stares at it for a long time. Then he tears up the note, gets back into his boat shoes, and moves to Ohio." },
]

const ACT2 := [
	{},
	{ "t": "The Reel Deal", "goal": "Catch a fish in Mullet Bay, off the pier or the seawall downtown", "kind": "spot", "spot": 14, "reward": 150,
		"intro": ["Lou has a TV bolted over the counter now. A man with very white teeth and a shirt covered in sponsor logos holds a bass up to the camera. \"I'm Trent Marlowe, and this is REEL DEAL. This week: Port Mullet, Florida. Small town. Small fish. Small-time bait shop.\"",
			"\"He opened a megastore downtown,\" Lou says. \"FINTASTIC. Forty aisles. He says on TV that our legends were made up by a guy who sells worms.\"",
			"\"Downtown's south of the airport, down Canal Road. Go see the bay. Catch something off the Municipal Pier so I can tell people we fish downtown too.\""],
		"done": "Lou tapes your pier photo next to the register. \"Downtown fish. See? We go everywhere.\" He hands you $150 out of the till." },
	{ "t": "The Golden Arowana", "goal": "Catch the Golden Arowana in the Marlowe Tower pool", "kind": "catch", "fish": "The Golden Arowana", "reward": 400, "rep": 10,
		"intro": ["Trent's back on TV, standing at a reflecting pool at the foot of a glass tower. \"MARLOWE TOWER. And in my pool, the rarest fish in Florida: a Golden Arowana. Forty thousand dollars. No local yokel is ever touching it.\"",
			"Lou turns the TV off. \"You heard the man.\"",
			"\"The lobby guard goes home at 10 PM. After that it's one patrol and two cameras. In the daytime a suit gets you past the patrol, but not the lobby guy. Hide in the planters. Arowanas like lures.\""],
		"done": "The Gazette runs your photo with the arowana on the front page under the headline \"YOKEL.\" Lou has it framed. Somebody slips $400 under the shop door with a note: \"from a Marlowe Tower janitor.\"" },
	{ "t": "Sea Legs", "goal": "Buy the used skiff at Mullet Bay Marina", "kind": "gear", "gear": "skiff", "reward": 100,
		"intro": ["\"Trent does his big stuff offshore,\" Lou says. \"Sailfish. Mahi. He's got a boat with three engines and a hot tub.\"",
			"\"We need a boat. Not a kayak, a boat. The marina on the bay has a used skiff for four-fifty. Buy it and I'll put in a hundred for gas.\""],
		"done": "Lou walks all the way down to the marina just to look at it. He paints COFFEE CAN on the side and gives you $100 for gas." },
	{ "t": "The Mullet Bay Slam", "goal": "Win a Mullet Bay Slam at the marina", "kind": "tourney",
		"intro": ["\"There's a tournament at the marina every seventh day,\" Lou says. \"Trent fishes it every week, on camera, and he wins it every week. On camera.\"",
			"\"Sign up at the marina before noon on tournament day. Bring your best by 7 PM. Beat him.\""],
		"done": "Trent has to hand you the trophy on his own show. He smiles so hard a veneer cracks. Lou watches the clip eleven times." },
	{ "t": "Old Glory", "goal": "Catch Old Glory, the blue marlin, far offshore (daytime)", "kind": "catch", "fish": "Old Glory", "reward": 1000,
		"intro": ["Trent is furious on TV. \"Next week, LIVE: I land Old Glory. The marlin this whole town brags about. Eleven seasons I've been after her. This is MY week.\"",
			"Lou stands up. \"Then she's ours. Take the skiff way past the markers, in daylight. Squid, and the biggest rod you can carry. Lou's Bait & Tackle catches her first.\""],
		"done": "You come in with a photo of Old Glory next to the COFFEE CAN, and you let her go. Trent's live broadcast is forty minutes of empty ocean. Lou wins $1,000 betting against him at the VFW and gives it all to you." },
]

## The Gazette's front page after each chapter (from the 2D game).
const SAGA_NEWS := ["", "Developer Seen Leaving Bait Shop; Lou Calls Him 'A Polo Shirt With Legs'", "Maple Park's 'Old Whiskers' Caught at Last; Bait Shop Sells Out",
	"HOA Board President Caught, Released; Board 'Will Be Reviewing This'", "University Scientist Pays Cash for 'Normal Fish, Totally Normal'", "Bait Shop Pays Off Its Note; Developer 'Weirdly Upset'"]
const ACT2_NEWS := ["", "Bait Shop Takes Downtown Pier 'By Storm,' Says Bait Shop", "Marlowe Tower Arowana Caught on Camera by Local Angler; Trent Marlowe 'Considering Options'",
	"Lou's Bait & Tackle Buys Boat, Names It After Coffee Can", "Local Angler Beats TV Star at Mullet Bay Slam; TV Star Blames 'Humidity'"]

static func fresh_state() -> Dictionary:
	return { "saga": { "ch": 0, "done": false, "paid_ch": 0, "left": DEBT, "finished": false, "fin_day": 0 },
		"act2": { "ch": 0, "done": false, "since": 0, "finished": false }, "trophies": [], "tour": {},
		"stats": { "catches": 0, "night": 0, "orders": 0, "busts": 0, "storm": 0, "offshore": 0, "full_fl": 0 }, "ach": {},
		"offenses": {}, "order": {}, "park_day": 0, "swept_day": 0, "sneak_lesson": false }

static func saga_cur() -> Dictionary:
	var ch := int(Game.S.saga.ch)
	return SAGA[ch] if ch >= 1 and ch < SAGA.size() else {}

static func act2_cur() -> Dictionary:
	var ch := int(Game.S.act2.ch)
	return ACT2[ch] if ch >= 1 and ch < ACT2.size() else {}

## The goal line for the top-left of the screen, or "" when there's no story right now.
static func goal_text() -> String:
	var S: Dictionary = Game.S.saga
	var c := saga_cur()
	if not c.is_empty():
		if S.done: return "Story: head back to Lou's"
		if c.kind == "pay": return "Story: %s (%s of %s)" % [c.goal, Game.money(S.paid_ch), Game.money(c.amt)]
		if c.kind == "payoff": return "Story: %s, %s left" % [c.goal, Game.money(S.left)]
		return "Story: " + c.goal
	var a := act2_cur()
	if not a.is_empty(): return "Story: head back to Lou's" if Game.S.act2.done else "Act II: " + a.goal
	if int(S.ch) == 0 and int(Game.S.day) >= NOTE_DAY: return "Lou called. Stop by the shop"
	if S.finished and int(Game.S.act2.ch) == 0 and int(Game.S.day) > int(S.fin_day): return "Lou wants you to see something on TV"
	return ""

static func _complete(which := "saga") -> void:
	if Game.S[which].done: return
	Game.S[which].done = true
	Game.save_game()

## Every catch, kept or let go: does it finish a story chapter?
static func on_catch(c: Dictionary) -> void:
	var c1 := saga_cur()
	if not c1.is_empty() and not Game.S.saga.done and not c.junk:
		if (c1.kind == "catch" and c.n == c1.fish) or (c1.kind == "mutant" and c.get("mutant", false) and int(c.spot) == 6) or (c1.kind == "big" and c.w > c1.lb):
			_complete()
	var a := act2_cur()
	if not a.is_empty() and not Game.S.act2.done:
		if (a.kind == "catch" and c.n == a.fish) or (a.kind == "spot" and int(c.spot) == int(a.spot) and not c.junk): _complete("act2")
	Game.S.stats.catches += 1
	if c.get("mutant", false) and not Game.S.get("mutant_news", false):
		Game.S.mutant_news = true
		Game.add_news(["Three-Eyed Fish Reported in Power Station Outflow; Plant 'Looking Into It'", "Angler Lands Fish That 'Looked Back at Him Twice'"].pick_random())
	if c.legend: Game.add_news("Local Angler Lands %d-lb '%s' at %s" % [roundi(c.w), c.n, Game.spots[int(c.spot)].name])
	if Game.darkness() > 0.3: Game.S.stats.night += 1
	if Game.wx.storm: Game.S.stats.storm += 1
	if int(c.spot) == 15: Game.S.stats.offshore += 1

static func check() -> void:
	var S: Dictionary = Game.S.saga
	var c := saga_cur()
	if not c.is_empty() and not S.done:
		if (c.kind == "pay" and S.paid_ch >= c.amt) or (c.kind == "payoff" and S.left <= 0): _complete()
	var a := act2_cur()
	if not a.is_empty() and not Game.S.act2.done:
		if (a.kind == "gear" and Game.S.gear.has(a.gear)) or (a.kind == "tourney" and Game.S.trophies.any(func(t): return int(t.place) == 1 and int(t.day) >= int(Game.S.act2.since))):
			_complete("act2")

## Puts up to n dollars in Lou's coffee can.
static func pay(n: int) -> void:
	var S: Dictionary = Game.S.saga
	n = mini(n, mini(int(Game.S.cash), int(S.left)))
	if n <= 0 or saga_cur().is_empty(): return
	Game.S.cash -= n; S.left -= n; S.paid_ch += n
	check(); Game.save_game()

## If Lou has a story beat waiting, returns its page (and moves the story on). Otherwise [].
static func scene() -> Array:
	var r := _saga_scene()
	if r.is_empty(): r = _act2_scene()
	return r

static func _saga_scene() -> Array:
	var S: Dictionary = Game.S.saga
	if S.finished: return []
	if int(S.ch) == 0:
		if int(Game.S.day) < NOTE_DAY: return []
		S.ch = 1; S.done = false; S.paid_ch = 0; Game.save_game()
		return _card(0, 1)
	if not S.done or saga_cur().is_empty(): return []
	var prev := int(S.ch)
	var c: Dictionary = SAGA[prev]
	if c.has("reward"): S.left = maxi(0, int(S.left) - int(c.reward))
	S.ch = prev + 1; S.done = false; S.paid_ch = 0
	if int(S.ch) >= SAGA.size():
		S.finished = true; S.fin_day = Game.S.day
		Game.add_news("Developer Tears Up Bait Shop's Note, Moves to Ohio; Lou 'Not Surprised'")
	else: Game.add_news(SAGA_NEWS[prev])
	if int(S.ch) == 5 and int(S.left) <= 0: S.done = true
	Game.save_game()
	return _card(prev, 0 if S.finished else int(S.ch))

static func _card(prev: int, next: int) -> Array:
	var S: Dictionary = Game.S.saga
	var parts := []
	if next: parts += [["h3", "Story · Chapter %d of %d" % [next, SAGA.size() - 1]], ["h2", SAGA[next].t]]
	else: parts += [["h3", "Story · The end of Act I"], ["h2", "Lou's Bait & Tackle is saved"]]
	if prev: parts.append(["quote", SAGA[prev].done])
	if next:
		for p in SAGA[next].intro: parts.append(["p", p])
		parts.append(["goal", "Goal: " + SAGA[next].goal + "  ·  %s still owed" % Game.money(S.left)])
	else:
		parts.append(["p", "Lou hangs your photo next to his tarpon. The sign out front gets repainted: LOU'S BAIT, TACKLE & LEGENDS. Mullet Pointe Luxury Residences is never built. The coffee can stays on the counter, empty, for luck."])
		parts.append(["sub", "That's Act I. Come back tomorrow: somebody downtown has been saying things about Lou on television."])
	return parts

static func _act2_scene() -> Array:
	var A: Dictionary = Game.S.act2
	if not Game.S.saga.finished or A.finished: return []
	if int(A.ch) == 0:
		if int(Game.S.day) <= int(Game.S.saga.fin_day): return []
		A.ch = 1; A.done = false; A.since = Game.S.day; Game.save_game()
		return _act2_card(0, 1)
	check()
	if not A.done: return []
	var prev := int(A.ch)
	var c: Dictionary = ACT2[prev]
	if c.has("reward"): Game.S.cash += int(c.reward)
	if c.has("rep"): Game.S.rep += int(c.rep)
	A.ch = prev + 1; A.done = false; A.since = Game.S.day
	if int(A.ch) >= ACT2.size():
		A.finished = true
		Game.add_news("REEL DEAL Cancelled; Former Host Now Works the Shrimp Tank at Lou's")
	else:
		Game.add_news(ACT2_NEWS[prev])
		check()    # Sea Legs is done already if you bought the skiff before
	Game.save_game()
	return _act2_card(prev, 0 if A.finished else int(A.ch))

static func _act2_card(prev: int, next: int) -> Array:
	var parts := []
	if next: parts += [["h3", "Act II · Chapter %d of %d" % [next, ACT2.size() - 1]], ["h2", ACT2[next].t]]
	else: parts += [["h3", "Act II · The end"], ["h2", "The real deal"]]
	if prev: parts.append(["quote", ACT2[prev].done])
	if next:
		for p in ACT2[next].intro: parts.append(["p", p])
		var g: String = "Goal: " + ACT2[next].goal
		if Game.S.act2.done: g += "  ·  already done! Talk to Lou again"
		parts.append(["goal", g])
	else:
		parts.append(["p", "REEL DEAL is cancelled after the Old Glory episode. FINTASTIC! closes its doors. A week later, Trent Marlowe walks into Lou's in a plain T-shirt and asks if there's any work."])
		parts.append(["p", "Lou hands him an apron that says TRENT and points at the shrimp tank."])
		parts.append(["sub", "That's the end of the story. The town, the bay and every legend in the journal are still out there."])
	return parts

## The "Lou's note" tab: where the story stands and the coffee can. Rows of [kind, text].
static func note_parts() -> Array:
	var S: Dictionary = Game.S.saga
	var c := saga_cur()
	if S.finished:
		var out := [["p", "The note is torn up and framed above the register, next to a photo of Chad's moving truck."]]
		var a := act2_cur()
		if Game.S.act2.finished: out += [["p", "Next to it: a framed REEL DEAL cancellation letter, and a name tag that says TRENT."], ["sub", "Both acts done. Every legend in the journal is still out there."]]
		elif not a.is_empty(): out.append(["goal", "Act II, chapter %d: %s · %s" % [int(Game.S.act2.ch), a.t, "done! Come back to the counter" if Game.S.act2.done else a.goal]])
		else: out.append(["sub", "Lou keeps glancing at the TV over the counter. Come back tomorrow."])
		return out
	if c.is_empty(): return [["sub", "Lou's counting the till and humming. Business as usual."]]
	var paid := DEBT - int(S.left)
	return [["goal", "Chapter %d: %s · %s" % [int(S.ch), c.t, "done! Come back to the counter" if S.done else goal_text().trim_prefix("Story: ")]],
		["p", "Owed to Chad: %s   ·   Paid back: %s   ·   Your cash: %s" % [Game.money(S.left), Game.money(paid), Game.money(Game.S.cash)]],
		["sub", "Put cash in the coffee can. Every dollar goes to Chad." if int(S.left) > 0 else "The note is paid off."]]

# ---------- Lou's tips (from the 2D game's unlocks.gd) ----------
## While you've caught fewer kinds of fish than this, or haven't filled an order yet,
## Lou gives tips in the Sell tab and keeps his orders easy.
const SPECIES_EARLY := 5
## Public water you can fish from day one with no gear and nobody chasing you off.
const EASY := [1, 2, 9, 13, 14, 17]
## Zones with guards, staff or cameras.
const GUARDED_ZONES := [1, 2, 3, 5, 6, 7, 8]

## Who's watching each guarded zone and when it's your turn. Shown when you walk in.
const WATCH := {
	1: "Pelican Point golf course. The groundskeeper drives his cart around 6 AM to 7 PM. Come after dark, or wear a golf polo from Lou's.",
	2: "Sunrise Executive Park. Security walks the koi plaza day and night, but sees less after dark. A lanyard from Lou's gets you past him 8 AM to 6 PM.",
	3: "The power station. A gate guard and cameras around the clock, and a floodlight 8 PM to 5 AM. Plant security takes his coffee break 2 to 2:30 AM. Watch the camera sweeps.",
	5: "Sunsplash Jungle. Open 9 AM to 6 PM for $8, and staff sweep the park at closing. A night guard walks it 7 PM to 6 AM. Hide in the restroom at closing and the lagoon is yours for a while.",
	6: "Heron Lakes. Slip in behind a resident's car when the gate opens. The HOA president walks the pond 7 AM to 9 PM.",
	7: "The airport. A gate guard and a patrol truck around the clock, and a tower spotlight 7 PM to 6 AM. When a jet comes over, nobody's watching.",
	8: "Marlowe Tower. A lobby guard until 10 PM, a patrol and cameras all night. A suit gets you past the patrol 8 AM to 6 PM.",
	9: "Mullet Bay Marina. The docks are private after 9 PM: a watchman and his dog walk them until 5 AM.",
}

static func all_fish() -> Array:
	var seen := {}
	var out := []
	for k in Game.spots:
		for f in Game.spots[k].fish:
			if not seen.has(f.n): seen[f.n] = true; out.append(f)
	return out
static func legends_got() -> int: return all_fish().filter(func(f): return f.get("legend", false) and Game.S.journal.has(f.n)).size()
static func legends_all() -> int: return all_fish().filter(func(f): return f.get("legend", false)).size()
static func junk_got() -> int: return all_fish().filter(func(f): return f.get("junk", false) and Game.S.journal.has(f.n)).size()
static func species_got() -> int: return all_fish().filter(func(f): return not f.get("junk", false) and Game.S.journal.has(f.n)).size()
static func early() -> bool: return species_got() < SPECIES_EARLY or int(Game.S.stats.orders) < 1
static func spot_easy(sid: int) -> bool: return sid in EASY or (sid == 8 and Game.S.gear.has("prybar"))

## The "who's watching" line for walking into a zone right now, or "".
static func watch_note(z: int) -> String:
	if not WATCH.has(z): return ""
	if z == 9 and Game.hour() < 21 and Game.hour() >= 5: return ""
	return WATCH[z]

## Lou's sneaking lesson, the first time you walk onto guarded ground.
static func sneak_lesson(z: int) -> Array:
	return [["h3", "Lou's sneaking lesson"], ["h2", "\"Time you learned to sneak.\""],
		["p", "You remember what Lou told you. \"The good water is behind a fence. Every guard's got a cone where he's looking. Stay out of it.\""],
		["quote", "\"See the yellow cone in front of a guard? That's where he's looking. Walls, buildings and trees block it, and bushes hide you. A disguise from my shop gets you past most of them by day, and plenty of them go home at night.\""],
		["sub", WATCH.get(z, "") + " Get caught and you pay a fine that goes up every time."]]

const BAIT_WORDS := { "worms": "worms", "shrimp": "live shrimp", "lure": "a spinner lure", "rubberworm": "a rubber worm", "hotdog": "hot dogs", "bread": "bread", "squid": "squid" }
const TIME_WORDS := { "day": "by day", "low": "at dawn and dusk", "night": "at night" }

## How Lou would tell you to catch a fish: where, on what, and when.
static func how_to_catch(f: Dictionary, sid: int) -> String:
	var out := "%s: in %s" % [f.n, Game.spots[sid].name]
	var pref: Variant = Game.baitpref.get(f.n)
	if pref != null: out += ", on " + " or ".join(pref.map(func(b): return BAIT_WORDS.get(b, b)))
	if f.has("t"): out += ", " + " or ".join(f.t.map(func(b): return TIME_WORDS.get(b, b)))
	return out + "."

## Lou's pointers to fish you haven't caught yet on the easy public water, easiest first.
static func lou_tips(n := 3) -> Array:
	var seen := {}
	var lst := []
	for sid in Game.spots:
		if not spot_easy(sid): continue
		for f in Game.spots[sid].fish:
			if f.get("junk", false) or f.get("legend", false) or Game.S.journal.has(f.n) or seen.has(f.n): continue
			seen[f.n] = true
			lst.append([float(f.r) * (0.5 if f.has("t") else 1.0), how_to_catch(f, sid)])
	lst.sort_custom(func(a, b): return a[0] > b[0])
	return lst.slice(0, n).map(func(x): return x[1])

## Where and how to catch something that fills Lou's order, or "". Easy public water first.
static func order_tip(o: Dictionary) -> String:
	var best := []
	for sid in Game.spots:
		for f in Game.spots[sid].fish:
			if f.get("legend", false) or f.get("junk", false) or f.get("release", false): continue
			var score := float(f.r) + (1000.0 if spot_easy(sid) else 0.0)
			if Game.order_match(o, { "n": f.n, "junk": false, "w": float(f.w[1]) * 0.8, "spot": sid }) and (best.is_empty() or score > best[0]): best = [score, how_to_catch(f, sid)]
	return "" if best.is_empty() else best[1]

# ---------- the Mullet Bay Slam: every seventh day at the marina (from the 2D game) ----------
const TFMT := { "big": ["Big Fish", "Heaviest single fish wins."], "bag": ["Three-Fish Bag", "Your three heaviest fish, added up."], "junk": ["Junk Jamboree", "The three most valuable pieces of junk. Lou's idea."] }
const RIVALS := [["Trent Marlowe", 1.45], ["Big Earl", 1.1], ["Rosa Delgado", 1.0], ["Kyle from the Jet Ski Place", 0.7]]

static func tour_day(d: int) -> bool: return d % 7 == 6
static func tour_fmt(d: int) -> String: return ["big", "bag", "junk"][int(d / 7.0) % 3]
static func ordinal(n: int) -> String: return str(n) + ("st" if n == 1 else "nd" if n == 2 else "rd" if n == 3 else "th")
static func fmt_score(fmt: String, v: float) -> String: return Game.money(v) if fmt == "junk" else "%.1f lb" % v

static func tour_state() -> Dictionary:
	if Game.S.tour.is_empty() or int(Game.S.tour.day) != int(Game.S.day):
		Game.S.tour = { "day": Game.S.day, "signed": false, "at": 0.0, "done": false, "place": 0 }
	return Game.S.tour

## The fish in your cooler caught today after you signed up, in the format's order (best first).
static func _entries(fmt: String) -> Array:
	var S: Dictionary = Game.S
	var at: float = float(S.tour.at) if not S.tour.is_empty() and int(S.tour.day) == int(S.day) else 1e12
	var mine: Array = S.cooler.filter(func(c): return int(c.get("day", 0)) == int(S.day) and float(c.get("tm", -1.0)) >= at and bool(c.junk) == (fmt == "junk"))
	if fmt == "junk": mine.sort_custom(func(x, y): return float(x.value) > float(y.value))
	else: mine.sort_custom(func(x, y): return float(x.w) > float(y.w))
	return mine.slice(0, 1 if fmt == "big" else 3)

static func tour_score(fmt: String) -> float:
	var v := 0.0
	for c in _entries(fmt): v += float(c.value) if fmt == "junk" else float(c.w)
	return v

## The fish that count for today's Slam, while you're signed up and haven't weighed in. Selling
## everything at Lou's leaves these in your cooler.
static func slam_fish() -> Array:
	var S: Dictionary = Game.S
	if S.tour.is_empty() or int(S.tour.day) != int(S.day) or not S.tour.get("signed", false) or S.tour.get("done", false): return []
	return _entries(tour_fmt(int(S.day)))

static func rival_scores(day: int, fmt: String) -> Array:
	var n := int(day / 7.0)
	var base: float = 22.0 + n * 9 if fmt == "junk" else 14.0 + n * 6 if fmt == "bag" else 7.0 + n * 3.5
	var out := []
	for i in RIVALS.size():
		var v: float = base * RIVALS[i][1] * (0.65 + Town.hash2(day * 7 + i, 31) * 0.7)
		out.append({ "n": RIVALS[i][0], "v": float(roundi(v)) if fmt == "junk" else snappedf(v, 0.1) })
	return out

## A line for the top-left of the screen on Slam days (and the afternoon before), or "".
static func tour_chip() -> String:
	var d := int(Game.S.day)
	var h := Game.hour()
	if tour_day(d + 1) and h >= 12: return "Mullet Bay Slam tomorrow: " + TFMT[tour_fmt(d + 1)][0]
	if not tour_day(d): return ""
	var ts: Dictionary = Game.S.tour if not Game.S.tour.is_empty() and int(Game.S.tour.day) == d else {}
	var fmt := tour_fmt(d)
	if ts.get("done", false): return "Slam: you placed " + ordinal(int(ts.place)) if int(ts.place) else "Slam: over for today"
	if ts.get("signed", false): return "Slam (%s): %s. Weigh in at the marina by 7 PM" % [TFMT[fmt][0], fmt_score(fmt, tour_score(fmt))]
	return "Mullet Bay Slam today (%s). Sign up at the marina by noon" % TFMT[fmt][0] if h < 12 else "Slam sign-ups are closed"

## The Slam tab at the marina counter: rows of [kind, text], and what the button can do ("sign", "weigh" or "").
static func slam_parts() -> Array:
	var d := int(Game.S.day)
	if not tour_day(d):
		var nd := d + ((6 - d % 7) + 7) % 7
		var f := tour_fmt(nd)
		return [["p", "The Mullet Bay Slam runs every seventh day. Next one: day %d, %s. %s" % [nd, TFMT[f][0], TFMT[f][1]]],
			["sub", "Sign up here before noon that day for $20, then go fishing: only fish you catch after you sign up count. Weigh in by 7 PM. Prizes: $400, $150 and $60, plus rep."]]
	var ts := tour_state()
	var fmt := tour_fmt(d)
	if ts.done: return [["p", ("You finished %s today." % ordinal(int(ts.place)) if int(ts.place) else "You didn't weigh anything in today.") + " The next Slam is in a week."]]
	if not ts.signed:
		if Game.hour() >= 12: return [["sub", "Sign-ups closed at noon. Trent is already doing interviews by the scale."]]
		return [["p", "Today's format: %s. %s" % [TFMT[fmt][0], TFMT[fmt][1]]], ["sub", "Entry is $20. Only fish you catch after you sign up count, so sign up first and then go fishing. Keep them in your cooler."], ["btn", "sign"]]
	return [["p", "You're signed up. Format: %s. %s" % [TFMT[fmt][0], TFMT[fmt][1]]],
		["p", "Your score: %s   ·   Weigh-in closes 7:00 PM   ·   Trent says: \"Cute.\"" % fmt_score(fmt, tour_score(fmt))],
		["sub", "Weighing in ends your Slam for today. Your fish stay in your cooler afterward."], ["btn", "weigh"]]

static func sign_up() -> bool:
	if not tour_day(int(Game.S.day)) or Game.hour() >= 12 or Game.S.cash < 20: return false
	var ts := tour_state()
	if ts.signed: return false
	ts.signed = true; ts.at = Game.S.min; Game.S.cash -= 20; Game.save_game()
	return true

## Weighs in: places you against Trent and the regulars, pays the prize, and returns the results page.
static func weigh_in() -> Array:
	var ts := tour_state()
	if not ts.signed or ts.done or Game.hour() >= 19: return []
	var fmt := tour_fmt(int(Game.S.day))
	var me := tour_score(fmt)
	var rows := rival_scores(int(Game.S.day), fmt)
	rows.append({ "n": "You", "v": me, "me": true })
	rows.sort_custom(func(a, b): return a.v > b.v)
	var place := 0
	for i in rows.size():
		if rows[i].get("me", false): place = i + 1
	ts.done = true; ts.place = place if me > 0 else 0
	var prize: int = [0, 400, 150, 60, 0, 0][int(ts.place)]
	var rep: int = [0, 15, 6, 3, 0, 0][int(ts.place)]
	Game.S.cash += prize; Game.S.rep += rep
	if int(ts.place): Game.S.trophies.append({ "day": Game.S.day, "fmt": fmt, "place": ts.place, "v": me })
	if int(ts.place) == 1: Game.add_news(["Local Angler Beats TV Star at Mullet Bay Slam; Trent Marlowe Blames 'Humidity'", "Upset at the Marina: Trent Marlowe Finishes Behind Guy With a Garage-Sale Cooler"].pick_random())
	else: Game.add_news("%s Wins Mullet Bay Slam; Local Angler Finishes %s" % [rows[0].n, ordinal(place)])
	check(); Game.save_game()
	var p := int(ts.place)
	var out := [["h3", "Mullet Bay Slam · day %d · %s" % [int(Game.S.day), TFMT[fmt][0]]], ["h2", "You won the Slam!" if p == 1 else "You finished " + ordinal(p) if p else "Nothing to weigh"]]
	for i in rows.size():
		out.append(["goal" if rows[i].get("me", false) else "p", "%d.  %s  ·  %s" % [i + 1, rows[i].n, fmt_score(fmt, rows[i].v)]])
	out.append(["quote", "Trent Marlowe hands you the trophy on camera. His smile doesn't move at all." if p == 1 else "Trent waves to the camera with the trophy. The trophy is shaped like Trent." if p else "The weighmaster looks at your cooler, then at you. \"You know this is a fishing tournament?\""])
	out.append(["p", "Prize: %s and +%d rep. Your fish stay in your cooler." % [Game.money(prize), rep] if prize else "No prize this time. The next Slam is a week from today."])
	return out

# ---------- Lou's Wall of Fame (from the 2D game; its Ironwater and Gannet Harbor plaques are left out) ----------
const ACH := [
	["first", "First Cast", "Land anything at all."],
	["leg1", "That's a Legend", "Land your first legend."],
	["leg10", "Lunker Hunter", "Land 10 different legends."],
	["legall", "Every Legend in Town", "Land every legend in the journal."],
	["species", "Marine Biologist", "Catch 40 different species."],
	["junk", "One Man's Trash", "Find 15 different kinds of junk."],
	["night", "Night Owl", "Land 25 fish after dark."],
	["orders", "Lou's Favorite", "Fill 10 of Lou's orders."],
	["liar", "Full Florida", "Get away with a full-Florida fish story."],
	["busted", "Frequent Trespasser", "Get busted 10 times."],
	["storm", "Lightning Rod", "Land a fish in a thunderstorm."],
	["blue", "Blue Water", "Land a fish offshore."],
	["champ", "Champion", "Win a Mullet Bay Slam."],
	["rich", "High Roller", "Hold $2,500 in cash."],
	["act1", "Lou's Is Saved", "Finish Act I: Lou's note."],
	["act2", "The Real Deal", "Finish Act II: Trent Marlowe."],
	["drains", "Midnight Shift", "Climb down into the storm drains."],
	["king", "Long Live the King", "Land the Drain King."],
]

static func ach_ok(id: String) -> bool:
	var st: Dictionary = Game.S.stats
	match id:
		"first": return int(st.catches) >= 1 or not Game.S.journal.is_empty()
		"leg1": return legends_got() >= 1
		"leg10": return legends_got() >= 10
		"legall": return legends_got() >= legends_all()
		"species": return species_got() >= 40
		"junk": return junk_got() >= 15
		"night": return int(st.night) >= 25
		"orders": return int(st.orders) >= 10
		"liar": return int(st.full_fl) >= 1
		"busted": return int(st.busts) >= 10
		"storm": return int(st.storm) >= 1
		"blue": return int(st.offshore) >= 1
		"champ": return Game.S.trophies.any(func(t): return int(t.place) == 1)
		"rich": return int(Game.S.cash) >= 2500
		"act1": return Game.S.saga.finished
		"act2": return Game.S.act2.finished
		"drains": return Game.S.get("drains_seen", false)
		"king": return Game.S.journal.has(Drains.KING)
	return false

## Hands out any plaques just earned ($50 and 3 rep each, as in the 2D game) and pops each one up.
static func check_ach() -> Array:
	var out := []
	for a in ACH:
		if not Game.S.ach.has(a[0]) and ach_ok(a[0]):
			Game.S.ach[a[0]] = int(Game.S.day); Game.S.cash += 50; Game.S.rep = int(Game.S.rep) + 3
			Game.news.emit("%s: %s +$50, +3 rep" % [a[1], a[2]], "LOU'S WALL OF FAME")
			out.append(a)
	if not out.is_empty(): Game.save_game()
	return out

## The Wall of Fame page of the journal.
static func fame_lines() -> Array:
	var S: Dictionary = Game.S
	var st: Dictionary = S.stats
	var got := ACH.filter(func(a): return S.ach.has(a[0])).size()
	var out := ["LOU'S WALL OF FAME  ·  %d of %d plaques\n" % [got, ACH.size()],
		"Legends %d/%d  ·  Species %d  ·  Junk %d  ·  Fish landed %d  ·  Orders %d  ·  Busted %d\n" % [legends_got(), legends_all(), species_got(), junk_got(), int(st.catches), int(st.orders), int(st.busts)]]
	for a in ACH:
		out.append(("✓ %s  ·  %s  (day %d)" % [a[1], a[2], int(S.ach[a[0]])]) if S.ach.has(a[0]) else ("   %s  ·  %s" % [a[1], a[2]]))
	if not S.trophies.is_empty():
		var tr: Array = S.trophies.slice(-4); tr.reverse()
		out.append("\nSlam: " + "  ·  ".join(tr.map(func(t): return "day %d %s" % [int(t.day), ordinal(int(t.place))])))
	return out
