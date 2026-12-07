class_name Parts3D
extends Node3D
## The lure parts lying around town, as in the 2D game: a little something on a bank with a twinkle over
## it (gone for a couple of days once you pick it up), and the workbench in the side yard at home.

const TS := Game.TS
var glints: Array = []      # [Node3D, star MeshInstance3D] per Crafting spot
var check_t := 0.0

func build() -> void:
	Crafting.build_spots()
	var star_tex := _star()
	for i in Crafting.spots.size():
		var p: Vector2 = Crafting.spots[i][0]
		var n := Node3D.new()
		n.position = Town3D.w3(p.x, p.y, Town3D.top_h(floori(p.x), floori(p.y)))
		# the part itself: a small grey glint of metal on the ground
		var bit := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = 0.09; sm.height = 0.18; bit.mesh = sm
		bit.scale = Vector3(1.0, 0.35, 1.0); bit.position.y = 0.04
		var bm := StandardMaterial3D.new(); bm.albedo_color = Color("#c9d3d8"); bm.metallic = 0.9; bm.roughness = 0.25
		bit.material_override = bm; n.add_child(bit)
		var pid: String = Crafting.spots[i][1]
		if pid in Crafting.ROD_PARTS:
			# rod parts look like what they are: a blank lying in the grass, an old reel, corks, a length of pool noodle
			var cy := CylinderMesh.new(); cy.radial_segments = 10
			var look: Array = { "p_glass": [0.012, 1.1, "#d1b04a", 0.0], "p_graphite": [0.01, 1.1, "#26292e", 0.0], "p_reel": [0.06, 0.07, "#7d8a92", 0.8],
				"p_bigreel": [0.07, 0.09, "#b03a2e", 0.8], "p_cork": [0.035, 0.09, "#b8875a", 0.0], "p_foam": [0.06, 0.5, "#3f9fd6", 0.0] }[pid]
			cy.top_radius = look[0]; cy.bottom_radius = look[0]; cy.height = look[1]
			bit.mesh = cy; bit.scale = Vector3.ONE; bit.rotation = Vector3(PI / 2, 0, Town.hash2(i * 13, 7) * TAU); bit.position.y = float(look[0]) + 0.01
			bm.albedo_color = Color(look[2]); bm.metallic = look[3]; bm.roughness = 0.5
		# a twinkle over it that pulses, seen from a way off
		var star := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2(0.7, 0.7); star.mesh = q
		var smat := StandardMaterial3D.new(); smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; smat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		smat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED; smat.albedo_texture = star_tex; smat.albedo_color = Color(1.0, 0.95, 0.6)
		smat.no_depth_test = false
		star.material_override = smat; star.position.y = 0.35; star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(star)
		add_child(n)
		glints.append([n, star])
	if Town.level == 0: _bench()   # the workbench is at home, in Port Mullet
	_refresh()

## A soft four-pointed star, drawn once.
func _star() -> ImageTexture:
	var s := 64
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	for y in s:
		for x in s:
			var d := Vector2(x - s / 2 + 0.5, y - s / 2 + 0.5) / (s / 2.0)
			var a := maxf(0.0, 1.0 - d.length()) * 0.35
			a += maxf(0.0, 1.0 - absf(d.x) * 9.0) * maxf(0.0, 1.0 - absf(d.y))
			a += maxf(0.0, 1.0 - absf(d.y) * 9.0) * maxf(0.0, 1.0 - absf(d.x))
			img.set_pixel(x, y, Color(1, 1, 1, clampf(a, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)

## The workbench against the side of the house: a plank top on legs, a vise, a jar of bits, a tackle box
## and a clamp lamp that comes on after dark. You bump into it rather than walk through it.
var lamp: OmniLight3D
func _bench() -> void:
	var b := Node3D.new()
	b.position = Town3D.w3(Crafting.BENCH.x, Crafting.BENCH.y, 0.02)
	add_child(b)
	var wood := StandardMaterial3D.new(); wood.albedo_color = Color("#9a6a3f"); wood.roughness = 0.8
	var dark := StandardMaterial3D.new(); dark.albedo_color = Color("#4a3a2c")
	var steel := StandardMaterial3D.new(); steel.albedo_color = Color("#5d6a72"); steel.metallic = 0.7; steel.roughness = 0.4
	var box := func(sz: Vector3, at: Vector3, m: Material) -> void:
		var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = sz; mi.mesh = bm; mi.position = at; mi.material_override = m; b.add_child(mi)
	# the bench runs along the wall (north to south), you stand on its east side
	box.call(Vector3(0.75, 0.08, 2.4), Vector3(0, 0.92, 0), wood)
	for z in [-1.05, 1.05]:
		for x in [-0.28, 0.28]: box.call(Vector3(0.08, 0.9, 0.08), Vector3(x, 0.45, z), dark)
	box.call(Vector3(0.7, 0.05, 2.3), Vector3(0, 0.3, 0), dark)   # a shelf underneath
	box.call(Vector3(0.08, 0.9, 2.4), Vector3(-0.36, 1.4, 0), wood)   # a pegboard on the wall
	# the vise at one end, a tackle box at the other, a jar and some tools on the pegboard
	box.call(Vector3(0.22, 0.14, 0.2), Vector3(0.18, 1.03, -0.85), steel)
	box.call(Vector3(0.1, 0.06, 0.32), Vector3(0.18, 1.12, -0.85), steel)
	var tb := StandardMaterial3D.new(); tb.albedo_color = Color("#2f7d4a")
	box.call(Vector3(0.36, 0.2, 0.5), Vector3(0.05, 1.06, 0.8), tb)
	var jar := MeshInstance3D.new(); var cy := CylinderMesh.new(); cy.top_radius = 0.07; cy.bottom_radius = 0.07; cy.height = 0.18; jar.mesh = cy
	var glass := StandardMaterial3D.new(); glass.albedo_color = Color(0.8, 0.9, 1.0, 0.5); glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	jar.material_override = glass; jar.position = Vector3(0.15, 1.05, 0.1); b.add_child(jar)
	for z in [-0.4, -0.15, 0.25, 0.5]: box.call(Vector3(0.04, 0.3, 0.05), Vector3(-0.3, 1.45, z), steel)
	# a clamp lamp over it
	box.call(Vector3(0.05, 0.4, 0.05), Vector3(-0.3, 2.0, -0.2), steel)
	var shade := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.04; cm.bottom_radius = 0.12; cm.height = 0.14; shade.mesh = cm
	shade.material_override = steel; shade.position = Vector3(-0.15, 2.15, -0.2); shade.rotation.z = -0.6; b.add_child(shade)
	lamp = OmniLight3D.new(); lamp.position = Vector3(0.0, 1.9, -0.2); lamp.omni_range = 3.5; lamp.light_energy = 0.0
	lamp.light_color = Color("#ffd9a0"); b.add_child(lamp)
	var body := StaticBody3D.new(); body.collision_layer = 1
	var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(0.8, 1.0, 2.4); cs.shape = bs; cs.position.y = 0.5
	body.add_child(cs); b.add_child(body)

## Within reach of the bench.
static func at_bench(p: Vector2) -> bool: return Town.level == 0 and p.distance_to(Crafting.BENCH + Vector2(0.55, 0.0)) < 1.0

func _refresh() -> void:
	for i in glints.size(): glints[i][0].visible = Crafting.available(i)

func update(dt: float) -> void:
	check_t -= dt
	if check_t <= 0.0: check_t = 1.0; _refresh()
	var t := Time.get_ticks_msec() / 1000.0
	for i in glints.size():
		var k := 0.5 + 0.5 * sin(t * 3.0 + i * 1.7)
		var star: MeshInstance3D = glints[i][1]
		star.scale = Vector3.ONE * (0.55 + 0.45 * k)
		(star.material_override as StandardMaterial3D).albedo_color.a = 0.55 + 0.45 * k
	if lamp: lamp.light_energy = 1.4 * clampf(Game.darkness() / 0.4, 0.0, 1.0)
