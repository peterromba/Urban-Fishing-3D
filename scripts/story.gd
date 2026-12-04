class_name Story
extends RefCounted
## From the 2D game's story.gd and unlocks.gd: Act I (Lou's note: Chad Brickell wants $5,000 or the shop),
## Lou's early tips, his daily orders' tips, and the sneaking lesson. All state lives in Game.S.
## Act II (Trent Marlowe) needs the boats and the marina, so it comes with them.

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

static func fresh_state() -> Dictionary:
	return { "saga": { "ch": 0, "done": false, "paid_ch": 0, "left": DEBT, "finished": false, "fin_day": 0 },
		"stats": { "catches": 0, "night": 0, "orders": 0, "busts": 0 },
		"offenses": {}, "order": {}, "park_day": 0, "swept_day": 0, "sneak_lesson": false }

static func saga_cur() -> Dictionary:
	var ch := int(Game.S.saga.ch)
	return SAGA[ch] if ch >= 1 and ch < SAGA.size() else {}

## The goal line for the top-left of the screen, or "" when there's no story right now.
static func goal_text() -> String:
	var S: Dictionary = Game.S.saga
	var c := saga_cur()
	if not c.is_empty():
		if S.done: return "Story: head back to Lou's"
		if c.kind == "pay": return "Story: %s (%s of %s)" % [c.goal, Game.money(S.paid_ch), Game.money(c.amt)]
		if c.kind == "payoff": return "Story: %s, %s left" % [c.goal, Game.money(S.left)]
		return "Story: " + c.goal
	if int(S.ch) == 0 and int(Game.S.day) >= NOTE_DAY: return "Lou called. Stop by the shop"
	if S.finished: return "Act I done. Act II comes with the boats"
	return ""

static func _complete() -> void:
	if Game.S.saga.done: return
	Game.S.saga.done = true
	Game.save_game()

## Every catch, kept or let go: does it finish a story chapter?
static func on_catch(c: Dictionary) -> void:
	var c1 := saga_cur()
	if not c1.is_empty() and not Game.S.saga.done and not c.junk:
		if (c1.kind == "catch" and c.n == c1.fish) or (c1.kind == "mutant" and c.get("mutant", false) and int(c.spot) == 6) or (c1.kind == "big" and c.w > c1.lb):
			_complete()
	Game.S.stats.catches += 1
	if Game.darkness() > 0.3: Game.S.stats.night += 1

static func check() -> void:
	var S: Dictionary = Game.S.saga
	var c := saga_cur()
	if not c.is_empty() and not S.done:
		if (c.kind == "pay" and S.paid_ch >= c.amt) or (c.kind == "payoff" and S.left <= 0): _complete()

## Puts up to n dollars in Lou's coffee can.
static func pay(n: int) -> void:
	var S: Dictionary = Game.S.saga
	n = mini(n, mini(int(Game.S.cash), int(S.left)))
	if n <= 0 or saga_cur().is_empty(): return
	Game.S.cash -= n; S.left -= n; S.paid_ch += n
	check(); Game.save_game()

## If Lou has a story beat waiting, returns its page (and moves the story on). Otherwise [].
static func scene() -> Array:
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
	elif int(S.ch) == 5 and int(S.left) <= 0: S.done = true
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
		parts.append(["sub", "That's Act I. Act II, with Trent Marlowe, comes with the boats."])
	return parts

## The "Lou's note" tab: where the story stands and the coffee can. Rows of [kind, text].
static func note_parts() -> Array:
	var S: Dictionary = Game.S.saga
	var c := saga_cur()
	if S.finished: return [["p", "The note is torn up and framed above the register, next to a photo of Chad's moving truck."]]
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
