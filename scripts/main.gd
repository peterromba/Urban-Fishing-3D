extends Node3D
## The prototype: Port Mullet in 3D, you, the fishing, the sky and the HUD.

var town: Town3D
var player: Player
var fishing: Fishing
var hud: Hud
var sun: DirectionalLight3D
var env: Environment
var sky_mat: ProceduralSkyMaterial
var night_t := 0.0

## Where you start: on the lawn in front of home, looking at Maple Park Pond.
const START := Vector2(10.0, 11.2)

func _ready() -> void:
	_sky()
	town = Town3D.new(); add_child(town); town.build()
	player = Player.new(); add_child(player)
	player.set_tile_pos(START)
	fishing = Fishing.new(); fishing.player = player; add_child(fishing)
	fishing.message.connect(func(t): hud.say(t))
	fishing.landed.connect(_on_landed)
	hud = Hud.new(); hud.fishing = fishing; add_child(hud)
	hud.say("Port Mullet. Maple Park Pond is right in front of you: walk to the edge and press F to cast.")
	_apply_time(0.0)

func _sky() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new(); sky_mat = ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#3f8fd6"); sky_mat.sky_horizon_color = Color("#bfe0f2")
	sky_mat.ground_horizon_color = Color("#bfe0f2"); sky_mat.ground_bottom_color = Color("#5c7a6a")
	sky.sky_material = sky_mat; env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color("#d8d2c4"); env.ambient_light_sky_contribution = 0.45
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true; env.glow_intensity = 0.5; env.glow_hdr_threshold = 1.2
	env.fog_enabled = true; env.fog_light_color = Color("#cfe6f2"); env.fog_density = 0.0009; env.fog_aerial_perspective = 0.15; env.fog_sky_affect = 0.3
	env.ssao_enabled = true; env.ssao_radius = 1.5; env.ssao_intensity = 1.2
	we.environment = env; add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 90.0
	sun.light_angular_distance = 0.6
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
	sun.light_color = Color(1.0, 0.72, 0.5).lerp(Color(1.0, 0.97, 0.9), warm).lerp(Color(0.55, 0.65, 0.9), dk)
	sun.light_energy = lerpf(1.6, 0.18, dk)
	sky_mat.sky_top_color = Color("#3f8fd6").lerp(Color("#0b1630"), dk)
	sky_mat.sky_horizon_color = Color("#bfe0f2").lerp(Color("#f2a46b"), (1.0 - warm) * (1.0 - dk) * 0.6).lerp(Color("#1c2a48"), dk)
	sky_mat.ground_horizon_color = sky_mat.sky_horizon_color
	env.ambient_light_energy = lerpf(0.55, 0.22, dk)
	env.fog_light_color = Color("#cfe6f2").lerp(Color("#1a2238"), dk)
	night_t -= dt
	if night_t <= 0:
		night_t = 0.5
		town.update_night(Game.darkness(), player.global_position if player else Vector3.ZERO)
		town.water_mat.set_shader_parameter("night", dk)

func _on_landed(c: Dictionary) -> void:
	hud.show_catch(c)

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if e.is_action_pressed("pause"):
		if hud.card_open(): hud.close_card()
		else: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if e.is_action_pressed("fullscreen"):
		var w := get_window()
		w.mode = Window.MODE_WINDOWED if w.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
	if e.is_action_pressed("help"): hud.toggle_help()
	if e.is_action_pressed("journal"): hud.toggle_journal()

func _process(dt: float) -> void:
	_apply_time(dt)
	var f := fishing
	if hud.card_open():
		player.locked = true
		if Input.is_action_just_pressed("action") or Input.is_action_just_pressed("cancel"): hud.close_card()
		f.update(dt)
		return
	if Input.is_action_just_pressed("action"):
		if f.state == "idle":
			if f.near_water(): f.start_cast()
			else: hud.say("Walk up to the water's edge to cast.")
		else: f.action_down()
	if Input.is_action_just_released("action"): f.action_up()
	if Input.is_action_just_pressed("cancel") and f.state != "idle":
		f.cancel(); hud.say("You reel your line in.")
	if Input.is_action_just_pressed("bait") and f.state == "idle":
		Game.next_bait(); hud.say("Bait: %s" % Game.bait_name())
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
