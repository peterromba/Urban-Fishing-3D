# Urban Fishing 3D

A 3D prototype of [Urban Fishing](https://github.com/Paulrizzoli/urban-fishing), made in Godot 4.4 (the same version as the 2D game). Walk around Port Mullet in 3D and fish its ponds, canals, river and bay with the 2D game's fishing rules.

## Open it

1. Download **Godot 4.4.1** (the standard version, not .NET) from https://godotengine.org/download/archive/4.4.1-stable/ and unzip it.
2. In the Project Manager, click **Import**, pick this folder's `project.godot`, and click **Import & Edit**. The first import takes a minute (the fish models).
3. Press **F5** to play.

It uses the Forward+ renderer, so it needs a graphics card with Vulkan (almost any PC from the last ten years).

## Controls

| What | Keyboard and mouse | Controller |
|---|---|---|
| Walk (Shift to run) | WASD / arrows | Left stick |
| Look around | Mouse (click to grab it, Esc to let go) | Right stick |
| Zoom | Scroll wheel | |
| Cast, cast again at the right power, strike, hold to reel, lift | F / Space | A / RT |
| Move the cast marker while aiming | WASD | Left stick |
| Twitch the lure, pull against a fish | A / D | Left stick |
| Reel your line in | Backspace | B |
| Switch bait | B | X |
| Launch or land your kayak or skiff | K | Y |
| Journal (twice for the Gazette) | J | Back |
| Help | H | |
| Full screen | F11 | |

## What's in it

- **Port Mullet, the whole town**, built tile for tile from the 2D game's map (`scripts/town.gd` is a copy of the 2D `town.gd`, Port Mullet only): the neighborhoods and Maple Park Pond, Lou's, the golf course, the office park, Mullet Canal, the power station, Sunsplash Jungle, Heron Lakes, the airport, downtown with its towers, the marina, Mullet Beach, the pier and Bird Key. `scripts/town_3d.gd` turns the tiles into ground, curbs, banks, water, bridges, docks, buildings, palms, fences and street lamps.
- **Fishing**, ported from the 2D game's `fishing.gd`: fish shadows swimming in every spot, aiming and cast power, quiet casts and splashy ones that spook fish, twitching, taps, nibbles, legends' fake-outs, the hookset (solid or barely hooked), and the reel fight with jumpers, runners, bulldogs and thrashers, the drag slipping, the last surge and lifting the fish out. The fight panel is the 2D game's: TENSION, REELED IN and FISH RUN, which shows where the fish has swung the line. Steer it back to the middle with A / D (left and right on screen), where you reel in fastest; out in the red it strains the line.
- **You** (`scripts/angler.gd`): a jointed angler in a red cap with a moustache, a fishing shirt, shorts and sneakers, holding a spinning rod with a working reel. He walks and runs with bending knees and swinging arms, carries the rod tip-up, winds the cast back over his shoulder (further the more power) and snaps it forward with the bail open, holds the rod out in front with his left hand on the reel handle, cranks it when you reel, leans in when something's nibbling, strikes on the hookset, leans back into the fight and swings round when you steer, and hauls the rod high for the lift. His hands stay on the paddle in the kayak and he goes into chest waders in the storm drain.
- **The Blender fish and junk models** from the 2D repo's `tools/blender` scripts, for every catch in Port Mullet. You see the hooked fish under the water and jumping, and on the catch card, where it's bigger now. `tools/detail_glb.py` prepares them: 1024 px skins, and normal maps that give the fish overlapping scales and raised fin rays (the Blender models only have colour), then gltfpack simplifies the meshes.
- **Lou's Bait & Tackle, which you can walk into**: a wooden floor, shelves of tackle, rod racks, the live bait tank, a mounted tarpon and Lou behind the counter (`scripts/lous.gd`). Press F at the counter for the 2D game's shop (`scripts/shop.gd`): sell what's in your cooler, and buy rods, baits and a bigger cooler. You start with $30, worms and a 5-fish cooler; catches go in the cooler from the catch card.
- **Guards and sneaking** (`scripts/guards.gd`, from the 2D game): every patrol, gate guard, golf cart, airport truck, camera and floodlight in Port Mullet, with their hours, routes and yellow cones of view. Walls, buildings and trees block them, bushes and the Sunsplash restroom hide you, and the polo, lanyard and suit from Lou's get you past some of them by day. Get spotted and a ring fills up; when it's full you're busted, fined (more each time) and walked out. The Heron Lakes gate opens behind a resident's car, Sunsplash Jungle charges $8 and sweeps the park at 6 PM, and nobody at the airport can hear anything when a jet goes over.
- **Lou's daily order and the whole story** (`scripts/story.gd`): Lou wants something different every day and pays extra for it. On day 7 Chad Brickell turns up with Lou's $5,000 note, and the six chapters of Act I play out at the counter, with the coffee can in the Lou's note tab. The day after you save the shop, Lou has a TV over the counter, and Act II begins: Trent Marlowe, a TV angler with a megastore downtown, says Lou's legends are made up. Its five chapters (a fish from Mullet Bay, the Golden Arowana in the Marlowe Tower pool, buying the skiff, winning the Mullet Bay Slam and catching Old Glory offshore) all happen in Port Mullet, and they're the end of the 2D game's story.
- **The Mullet Bay Slam**, every seventh day at the marina counter: sign up before noon for $20, and the fish you catch after that count. The format rotates between Big Fish, a Three-Fish Bag and the Junk Jamboree. Weigh in by 7 PM against Trent Marlowe, Big Earl, Rosa Delgado and Kyle from the Jet Ski Place for $400, $150 or $60 and rep. Selling everything at Lou's leaves your Slam fish in the cooler until you weigh in.
- **The kayak and the skiff** (`scripts/boats.gd`, from the 2D game): buy the kayak at Lou's for $120 and launch it with K from the edge of Mullet Canal, the Back Canal, the downtown river or the bay. Paddle the canals, lie back to slip under the bridges and fish from the water. The marina on the bay sells the COFFEE CAN, a 16-foot skiff with an outboard ($450). It waits in the first slip, and it's the only boat that can go past the red and green channel markers to Offshore, where the mahi, kingfish, tuna, sailfish and sharks are. The kayak can't take the open ocean and the skiff can't fit up the power station's outflow. Boats stay where you leave them, and if you're far from yours, a marina hand or someone from Lou's brings it over for $25 or $10. The marina also sells frozen squid, the big-game rod and a marine cooler.
- **Lou's gear and what it opens up** (`scripts/drain.gd`, from the 2D game): Lou also sells a camera ($40), flashlight ($20), waders ($60), Geiger counter ($35) and pry bar ($15), and the marina sells polarized sunglasses ($55). With the flashlight and waders the grate into the storm drain under the office park swings open, and you can wade into the dark culvert and fish the Storm Drain by your flashlight. The pry bar lifts the manhole covers on the roads (F next to one) to fish the sewer, where the eels and whatever else lives down there bite. The Geiger counter ticks louder near the power station's warm water and shows your dose (waders halve it). The sunglasses name the fish shadows near you by day. The flashlight also comes on by itself after dark.
- **Lou's fish stories**: tell Lou about your last catch at the counter ("Tell a story"): straight, rounded up or full Florida. The bigger the story the more rep if he buys it, and a photo from the camera makes him likelier to. Rep also comes from keeping fish and filling his orders.
- **The Port Mullet Gazette**, from the 2D game: headlines pop up at the top right when something happens (each story chapter, a legend landed, a mutant from the outflow, a Slam result or the Slam the day before, a new boat, a Full Florida story the regulars bought, the odd filled order), and press J twice for the Gazette page with the latest twelve.
- **Lou's Wall of Fame**, from the 2D game: sixteen plaques on Lou's east wall (the 2D game's, minus the ones for the other towns), dark until you earn one and brass after, each worth $50 and 3 rep, and a board on the west wall for every Port Mullet legend, with the fish mounted on it once you've landed it. A pop-up tells you when you earn a plaque, and J three times shows the Wall of Fame page with your plaques, stats and Slam finishes.
- **Weather and the king tide** (`scripts/weather.gd`, from the 2D game, which has the same weather on the same day): sunny, cloudy and rainy days, and afternoon thunderstorms from 1:30 to 5:30 with lightning and thunder. Cloud dims the sun and greys the sky, rain falls around you and rings the water, the fog closes in, and the roads, pavements and docks stay dark and shiny, with puddles, for a few hours after. Fish bite better in the rain and guards can't see as far through it. Around dawn mist lies on the water, thicker after a wet day. Every fourth day the king tide floods Low Street from 10 AM to 2 PM: wade in and fish the flood (the 2D game's Low Street fish), and they leave when the water goes down. The weather is next to the clock, the next king tide is in the goals list, and the Gazette prints the forecast and the tide.
- **Saving**: the game saves by itself (when a fish goes in the cooler, when you buy or sell, every 30 seconds and when you quit) and carries on where you left off: money, gear, cooler, journal, the day and time, and where you were standing. F10 twice starts a new game. The save is `user://save.json` (on Windows, `%APPDATA%\Godot\app_userdata\Urban Fishing 3D`); the test scenes use their own file.
- **The look**: pastel stucco houses with shingled gable roofs, porches, doors and chimneys; office and glass towers with real window rows that light up at night; paving, asphalt, lane lines, sand and dock planks drawn by shaders (`scripts/building.gdshader`, `scripts/ground.gdshader`); a sky with clouds, sunsets, stars and a moon (`scripts/sky.gdshader`); and street lamps that light the road at night.
- **The 2D game's fish data, sounds and day/night clock**: all 17 Port Mullet spots and their fish (some only bite at night or at dawn and dusk), bait preferences, catch values and the journal.

## Not in it yet

The other shops and buyers, gear for things that aren't built yet, home-made lures, boat traffic and cars. The other two towns aren't built.

## Files

- `scripts/`: the game. `main.gd` sets things up, `town.gd` is the map, `town_3d.gd` builds it in 3D, `player.gd` is you and the camera, `angler.gd` your body and its poses, `fishing.gd` is the fishing, `hud.gd` the screen, `fish_models.gd` loads the fish.
- `data/`: the 2D game's fish, bait and rod data (Port Mullet only), and `fish_models.json`, which model each fish uses.
- `models/`: the fish and junk models. They're the 2D repo's Blender models (from `urban-fishing-3d-models-v0.9.52.zip`), slimmed down from about 2 MB to about 250 KB each by `tools/slim_glb.py` (smaller textures) and [gltfpack](https://github.com/zeux/meshoptimizer) (`-si 0.3 -noq -kn -km -ke`, fewer triangles).
- `audio/`: the 2D game's sound effects and ambience.
- `tools/shots.gd`: takes screenshots of the prototype for checking how it looks (`godot --path . res://tools/shots.tscn -- <folder>`).
