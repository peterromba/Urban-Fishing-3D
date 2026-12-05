class_name Places
## The coach between Port Mullet and Ironwater (the 2D game's coaches and bus stops), and Ironwater's
## places to walk up to: Calder River Outfitters (Dot buys your fish and sells Lou's gear), the Riverview
## Motor Inn (a room to rest in) and Walt on the tailwater pier.

## The coach: [from, to] -> [fare, hours], as in the 2D game.
const COACH := { "0-1": [25, 6], "1-0": [25, 6] }
## Kinds of fish to catch in Port Mullet before Lou sends you north (the 2D game's COACH_SPECIES).
const COACH_SPECIES := 8
## Where the coach stops, by town: [name, where, what's near]. The first is where it lets you off.
const STOPS := [
	[["Coach stop at Lou's", Vector2(53.5, 33.5), "US-1, outside Lou's Bait & Tackle."]],
	[["Ironwater Station", Vector2(25.5, 172.5), "Front St. The brewery's up the road."], ["Coach stop, River St", Vector2(40.5, 86.5), "Outside Calder River Outfitters, by Founders Park."]],
]
const OUTFITTER := Vector2(33.5, 88.4)    # Calder River Outfitters' door
const MOTEL := Vector2(32.5, 115.4)       # the Riverview Motor Inn's door
const WALT := Vector2(46.9, 45.55)        # Walt, on his bucket at the end of the tailwater pier

static func stops() -> Array: return STOPS[Town.level]

## The coach stop you're standing at, or -1.
static func stop_near(p: Vector2) -> int:
	var st := stops()
	for i in st.size():
		if p.distance_to(st[i][1]) < 1.4: return i
	return -1

static func at_outfitter(p: Vector2) -> bool: return Town.level == 1 and p.distance_to(OUTFITTER) < 1.3
static func at_motel(p: Vector2) -> bool: return Town.level == 1 and p.distance_to(MOTEL) < 1.3
## Close to Walt and turned toward him, so F still casts when you fish the pier beside him.
static func at_walt(p: Vector2, face: float) -> bool:
	return Town.level == 1 and p.distance_to(WALT) < 1.6 and Vector2.from_angle(face).dot((WALT - p).normalized()) > 0.6

## Kinds of fish (not junk) caught in town lv's water.
static func species_in(lv: int) -> int:
	var n := 0
	var seen := {}
	for sid in Game.spots:
		if Town.spot_town(int(sid)) != lv: continue
		for f in Game.spots[sid].fish:
			if f.get("junk", false) or seen.has(f.n): continue
			seen[f.n] = true
			var j: Variant = Game.S.journal.get(f.n)
			# a fish that swims in both towns counts where you caught it
			if j != null and (lv == 0 or Town.spot_town(int(j.get("spot", sid))) == lv): n += 1
	return n

## Why the coach to Ironwater isn't running for you yet, or "".
static func coach_locked(to: int) -> String:
	if to == 1:
		var have := species_in(0)
		if have < COACH_SPECIES: return "Lou: \"Ironwater? Catch %d kinds of fish around here first.\" You've caught %d." % [COACH_SPECIES, have]
	return ""

static func coach_desc(to: int, hours: int) -> String:
	if to == 0: return "%d hours back down the interstate to Lou's. Your boats ride on the roof rack." % hours
	return "%d hours north to Ironwater, a river city with a big dam and a bigger bridge. Your boats ride on the roof rack." % hours

## Walt's tips (the 2D game's WALT_TIPS), one a visit.
const WALT_TIPS := [
	"\"The boil under the gates is where the big flatheads live. Old Rivet too. The ranger walks the west wing wall till nine at night. After that it's just the cameras. Watch which way they're pointing.\"",
	"\"Walleye come up under the viaduct lights after dark. Worms or a lure, right on the shadow line. Paddle under there if you've got a boat.\"",
	"\"Skipjack are no good to eat, but drop a hot dog where they're busting bait and something big comes looking.\"",
	"\"The Mayor's a muskie. Lures only, dawn or dusk, out on the reservoir. Bring a better rod than that.\"",
	"\"The old mill race runs cold right out of the reservoir. Trout. The foreman goes home at five and the watchman's dog comes on at nine. Do the math.\"",
	"\"That brewery pond? The carp eat the spent grain. Bread. Go in tour hours with a lanyard round your neck and security thinks you're on the tour.\"",
	"\"The ballpark's got a splash pool past center field. Groundskeeper leaves at five, security starts at ten. In between, everybody's watching the game.\"",
	"\"Hook a sturgeon, you let it go. Everybody in this town will hear about it if you don't. The Ghost under the viaduct most of all.\"",
]

## Who's watching Ironwater's guarded places, for walking in (like Story.WATCH for Port Mullet).
const WATCH := {
	20: "The dam. The ranger walks the west wing wall 6 AM to 9 PM, and cameras watch both wing walls all night.",
	21: "The old woolen mill. The demolition foreman is there 7 AM to 5 PM (a lanyard fools him), and the watchman and his dog 9 PM to 5 AM.",
	22: "Calder Brewing. Security walks the pond day and night. A visitor's lanyard gets you in on the tour, 11 AM to 7 PM. A camera on the loading dock after dark.",
	23: "Riverhawks Field. The groundskeeper's cart 7 AM to 5 PM (a golf polo works on him), and a security truck 10 PM to 6 AM. In between, everyone's watching the game.",
}
