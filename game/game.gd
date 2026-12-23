extends Node3D
# Jedna wyprawa: badacz, broń, przeciwnicy, ślady (doświadczenie), poczytalność, kamera.
# ponytail: przeciwnicy to osobne węzły ze szkieletem, pułap ok. 250 sztuk;
# przy większych hordach przejść na MultiMesh z animacją wypaloną do tekstury.

const Data = preload("res://data.gd")
const WorldGen = preload("res://world.gd")

signal leveled(choices: Array)
signal ended(report: Dictionary)

const RUN_TIME := 180.0
const BOUND := 96.0
const CAM_OFF := Vector3(0, 23.0, 16.5)
const CELL := 1.5
const OCELL := 4.0
enum { CHASE, WINDUP, RECOVER, SPAWN, STALK, LUNGE }

class Foe:
	var kind: String
	var d: Dictionary
	var node: Node3D
	var ap: AnimationPlayer
	var meshes: Array
	var pos: Vector2
	var vel: Vector2
	var push: Vector2
	var aux: Vector2
	var hp: float
	var state := 0
	var st := 0.0
	var cd := 0.0
	var flash := 0.0
	var yaw := 0.0
	var cur := ""
	var side := 1.0

var attract := false
var bot := false
var world: RefCounted
var cam: Camera3D
var focus := Vector3.ZERO
var trauma := 0.0
var zoom := 1.0
var t := 0.0
var over := false
var over_t := 0.0
var survived := false

var hero: Node3D
var hero_c: Dictionary
var muzzle: Node3D
var lantern: OmniLight3D
var flash_light: OmniLight3D
var listener: AudioListener3D
var pos := Vector2(0, 2)
var vel := Vector2.ZERO
var face := 0.0
var hp := 100.0
var hp_max := 100.0
var sanity := 100.0
var sanity_min := 100.0
var madness := 0.0
var invuln := 0.0
var hurt_fx := 0.0
var hurt_anim := 0.0
var shoot_anim := 0.0
var roll_t := 0.0
var roll_cd := 0.0
var roll_dir := Vector2.ZERO
var step_t := 0.0
var cur_anim := ""
var xp := 0
var level := 1
var items := {"rewolwer": 1}
var ammo := 6
var reload_t := 0.0
var reload_len := 1.5
var fire_t := 0.8
var kills := 0
var target: Foe

var foes: Array[Foe] = []
var corpses: Array = []
var grid := {}
var ogrid := {}
var bullets: Array = []
var gems: Array = []
var gem_mm: MultiMesh
var numbers: Array = []
var num_pool: Array = []
var fx_pool: Array = []
var fx_i := 0
var decals: Array = []
var decal_i := 0
var spawn_acc := 0.0
var dog_t := 18.0
var ghoul_t := 70.0
var zwid_t := 3.0
var hit_snd_t := 0.0
var gem_snd_t := 0.0

var _mats := {}
var _anims := {}
var _flash_mat: StandardMaterial3D
var _ghost_mat: StandardMaterial3D
var _soft: GradientTexture2D
var _snd := {}
var _p2d: Array = []
var _p3d: Array = []
var _font: Font = preload("res://assets/fonts/EBGaramond.ttf")


func _ready() -> void:
	_flash_mat = StandardMaterial3D.new()
	_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash_mat.albedo_color = Color(1.0, 0.95, 0.85)
	_ghost_mat = StandardMaterial3D.new()
	_ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_mat.albedo_color = Color(0.45, 1.0, 0.7, 0.28)
	_ghost_mat.cull_mode = BaseMaterial3D.CULL_BACK
	_soft = GradientTexture2D.new()
	_soft.fill = GradientTexture2D.FILL_RADIAL
	_soft.fill_from = Vector2(0.5, 0.5)
	_soft.fill_to = Vector2(0.5, 0.0)
	var gr := Gradient.new()
	gr.set_color(0, Color(1, 1, 1, 1))
	gr.set_color(1, Color(1, 1, 1, 0))
	_soft.gradient = gr
	world = WorldGen.new()
	world.build(self)
	for o in world.obstacles:
		var r: float = o.z
		for cx in range(floori((o.x - r - 1.0) / OCELL), floori((o.x + r + 1.0) / OCELL) + 1):
			for cz in range(floori((o.y - r - 1.0) / OCELL), floori((o.y + r + 1.0) / OCELL) + 1):
				var k := Vector2i(cx, cz)
				if not ogrid.has(k):
					ogrid[k] = []
				ogrid[k].append(o)
	_environment()
	_camera()
	_audio()
	_pools()
	_hero()
	if attract:
		hero.visible = false
		lantern.visible = false
		focus = Vector3(-8, 0, 6)
	else:
		focus = Vector3(pos.x, 0, pos.y)
	_frame_camera(1.0)


# --- scena ------------------------------------------------------------------

func _environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.035, 0.045, 0.055)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.4, 0.44, 0.56)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.2
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 0.9
	env.fog_enabled = true
	env.fog_light_color = Color(0.2, 0.26, 0.3)
	env.fog_density = 0.004
	env.fog_height = 1.2
	env.fog_height_density = 0.35
	env.ssao_enabled = true
	env.ssao_radius = 1.4
	env.ssao_intensity = 2.4
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-52, 38, 0)
	moon.light_color = Color(0.7, 0.78, 0.95)
	moon.light_energy = 1.05
	moon.shadow_enabled = true
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	moon.directional_shadow_max_distance = 75.0
	moon.shadow_blur = 1.5
	add_child(moon)
	# mgła przy ziemi i opadające liście: okolica oddycha
	var mist := GPUParticles3D.new()
	mist.name = "Mist"
	mist.amount = 46
	mist.lifetime = 14.0
	mist.preprocess = 14.0
	mist.visibility_aabb = AABB(Vector3(-60, -5, -60), Vector3(120, 20, 120))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(34, 0.2, 24)
	pm.gravity = Vector3.ZERO
	pm.initial_velocity_min = 0.3
	pm.initial_velocity_max = 0.9
	pm.direction = Vector3(1, 0, 0.3)
	pm.spread = 25.0
	pm.scale_min = 7.0
	pm.scale_max = 13.0
	var ac := Curve.new()
	ac.add_point(Vector2(0, 0))
	ac.add_point(Vector2(0.3, 1))
	ac.add_point(Vector2(0.7, 1))
	ac.add_point(Vector2(1, 0))
	var act := CurveTexture.new()
	act.curve = ac
	pm.alpha_curve = act
	mist.process_material = pm
	var q := QuadMesh.new()
	var qm := StandardMaterial3D.new()
	qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qm.albedo_texture = _soft
	qm.albedo_color = Color(0.55, 0.66, 0.72, 0.075)
	qm.vertex_color_use_as_albedo = true
	qm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	qm.no_depth_test = false
	q.material = qm
	mist.draw_pass_1 = q
	mist.position.y = 0.9
	add_child(mist)
	var leaves := GPUParticles3D.new()
	leaves.name = "Leaves"
	leaves.amount = 70
	leaves.lifetime = 9.0
	leaves.preprocess = 9.0
	leaves.visibility_aabb = AABB(Vector3(-60, -12, -60), Vector3(120, 30, 120))
	var lp := ParticleProcessMaterial.new()
	lp.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	lp.emission_box_extents = Vector3(30, 0.5, 22)
	lp.gravity = Vector3(1.6, -0.75, 0.5)
	lp.initial_velocity_max = 0.8
	lp.angle_min = 0.0
	lp.angle_max = 360.0
	lp.angular_velocity_min = -120.0
	lp.angular_velocity_max = 120.0
	lp.turbulence_enabled = true
	lp.turbulence_noise_strength = 0.6
	lp.color = Color(0.62, 0.34, 0.12)
	leaves.process_material = lp
	var lq := QuadMesh.new()
	lq.size = Vector2(0.2, 0.12)
	var lm := StandardMaterial3D.new()
	lm.vertex_color_use_as_albedo = true
	lm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	lm.cull_mode = BaseMaterial3D.CULL_DISABLED
	lq.material = lm
	leaves.draw_pass_1 = lq
	leaves.position.y = 6.5
	add_child(leaves)


func _camera() -> void:
	cam = Camera3D.new()
	cam.fov = 36.0
	cam.near = 1.0
	cam.far = 160.0
	add_child(cam)
	cam.make_current()
	var quad := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(2, 2)
	quad.mesh = qm
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://post.gdshader")
	sm.render_priority = -100
	quad.material_override = sm
	quad.custom_aabb = AABB(Vector3.ONE * -1e4, Vector3.ONE * 2e4)
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cam.add_child(quad)
	listener = AudioListener3D.new()
	add_child(listener)
	listener.make_current()


func _frame_camera(w: float) -> void:
	var want := Vector3(pos.x + vel.x * 0.32, 0, pos.y + vel.y * 0.32)
	if attract:
		var a := Time.get_ticks_msec() * 0.00004
		want = Vector3(-14 + cos(a) * 26.0, 0, -4 + sin(a) * 20.0)
	focus = focus.lerp(want, w)
	var sh := trauma * trauma
	var tt := Time.get_ticks_msec() * 0.03
	var off := Vector3(sin(tt * 1.3) + sin(tt * 2.9), 0, cos(tt * 1.7) + sin(tt * 3.3)) * 0.22 * sh
	cam.position = focus + CAM_OFF * (1.25 if attract else zoom) + off
	cam.look_at(focus + Vector3(0, 1.0, 0) + off * 0.6)
	listener.position = Vector3(pos.x, 1.5, pos.y) if not attract else focus


# --- postacie ---------------------------------------------------------------

func _char(path: String, kind: String, tints: Dictionary, bone: String, height: float) -> Dictionary:
	var root: Node3D = (load(path) as PackedScene).instantiate()
	var skel: Skeleton3D = root.find_child("Skeleton3D", true, false)
	var ap: AnimationPlayer = root.find_child("AnimationPlayer", true, false)
	var meshes: Array = []
	for m in skel.get_children():
		if m is MeshInstance3D:
			meshes.append(m)
			for i in m.mesh.get_surface_count():
				var src := m.mesh.surface_get_material(i) as BaseMaterial3D
				var mn := src.resource_name
				var key := kind + "|" + mn
				if not _mats.has(key):
					var c: BaseMaterial3D = src.duplicate()
					if tints.has(mn):
						c.albedo_color = tints[mn]
					elif tints.has("*"):
						c.albedo_color = src.albedo_color * (tints["*"] as Color)
					c.roughness = 1.0
					c.metallic = 0.0
					if tints.has("glow:" + mn):
						c.emission_enabled = true
						c.emission = tints["glow:" + mn]
						c.emission_energy_multiplier = 4.0
					_mats[key] = c
				m.set_surface_override_material(i, _mats[key])
	var bx: Transform3D = (skel.get_parent() as Node3D).transform * skel.transform * skel.get_bone_global_rest(skel.find_bone(bone))
	root.scale = Vector3.ONE * (height / bx.origin.y)
	if not _anims.has(kind):
		var map := {}
		for a in ap.get_animation_list():
			var short := String(a).get_slice("|", 1) if "|" in String(a) else String(a)
			if not map.has(short) or "|" in String(a):
				map[short] = a
			if short.begins_with("Idle") or short.begins_with("Run") or short in ["Walk", "Gallop", "Crawl"]:
				if short != "Idle_Gun_Shoot" and short != "Idle_Attack":
					ap.get_animation(a).loop_mode = Animation.LOOP_LINEAR
		_anims[kind] = map
	return {"root": root, "skel": skel, "ap": ap, "meshes": meshes, "kind": kind}


func _bone_rest(c: Dictionary, bone: String) -> Transform3D:
	var skel: Skeleton3D = c.skel
	return (skel.get_parent() as Node3D).transform * skel.transform * skel.get_bone_global_rest(skel.find_bone(bone))


# Dopina element do kości. `offset` w metrach, w osiach modelu, względem kości w pozie spoczynkowej.
func _attach(c: Dictionary, bone: String, node: Node3D, offset: Vector3, basis := Basis.IDENTITY) -> void:
	var s: float = c.root.scale.x
	var bx := _bone_rest(c, bone)
	var want := Transform3D(basis.scaled(Vector3.ONE / s), bx.origin + offset / s)
	var att := BoneAttachment3D.new()
	att.bone_name = bone
	c.skel.add_child(att)
	att.add_child(node)
	node.transform = bx.affine_inverse() * want


func _lathe(profile: Array, col: Color, a0 := 0.0, a1 := TAU, segs := 14) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in profile.size() - 1:
		var p: Vector2 = profile[i]
		var q: Vector2 = profile[i + 1]
		var tn := (q - p).normalized()
		var n2 := Vector2(tn.y, -tn.x)
		for s in segs:
			var u0 := lerpf(a0, a1, float(s) / segs)
			var u1 := lerpf(a0, a1, float(s + 1) / segs)
			var d0 := Vector3(sin(u0), 0, cos(u0))
			var d1 := Vector3(sin(u1), 0, cos(u1))
			var quad := [[p, d0], [q, d0], [q, d1], [p, d0], [q, d1], [p, d1]]
			for v in quad:
				var pr: Vector2 = v[0]
				var dr: Vector3 = v[1]
				st.set_normal((dr * n2.x + Vector3.UP * n2.y).normalized())
				st.add_vertex(dr * pr.x + Vector3.UP * pr.y)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var key := "lathe|%s" % col
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.roughness = 1.0
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mats[key] = m
	mi.material_override = _mats[key]
	return mi


func _box(size: Vector3, col: Color, at := Vector3.ZERO, metal := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.position = at
	var key := "box|%s|%s" % [col, metal]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.roughness = 0.45 if metal > 0.0 else 1.0
		m.metallic = metal
		_mats[key] = m
	mi.material_override = _mats[key]
	return mi


func _hand_basis(c: Dictionary) -> Basis:
	var dir := (_bone_rest(c, "Wrist.R").origin - _bone_rest(c, "LowerArm.R").origin).normalized()
	return Basis.looking_at(-dir, Vector3.UP)


func _hero() -> void:
	hero_c = _char("res://assets/chars/business_man.glb", "hero", {
		"Suit": Color(0.3, 0.24, 0.17), "Black": Color(0.07, 0.06, 0.05), "White": Color(0.72, 0.68, 0.58),
		"Tie": Color(0.36, 0.1, 0.08), "Skin": Color(0.78, 0.6, 0.48), "Hair": Color(0.16, 0.12, 0.09),
		"Eyebrows": Color(0.12, 0.09, 0.07),
	}, "Head", 1.56)
	hero = Node3D.new()
	hero.add_child(hero_c.root)
	add_child(hero)
	# kapelusz: fedora z filcu, z wstążką
	var hat := Node3D.new()
	hat.add_child(_lathe([Vector2(0.21, 0.004), Vector2(0.118, 0.018), Vector2(0.108, 0.115), Vector2(0.086, 0.138), Vector2(0.0, 0.128)], Color(0.2, 0.15, 0.1)))
	hat.add_child(_lathe([Vector2(0.21, 0.004), Vector2(0.118, 0.0)], Color(0.14, 0.1, 0.07)))
	hat.add_child(_lathe([Vector2(0.121, 0.02), Vector2(0.113, 0.052)], Color(0.06, 0.05, 0.04)))
	hat.scale = Vector3(0.95, 1.0, 1.12)
	_attach(hero_c, "Head", hat, Vector3(0, 0.2, 0.01), Basis(Vector3.RIGHT, -0.12))
	# rewolwer
	var gun := Node3D.new()
	gun.add_child(_box(Vector3(0.022, 0.026, 0.17), Color(0.2, 0.2, 0.22), Vector3(0, 0.03, 0.13), 0.7))
	gun.add_child(_box(Vector3(0.042, 0.042, 0.055), Color(0.24, 0.24, 0.26), Vector3(0, 0.022, 0.035), 0.7))
	gun.add_child(_box(Vector3(0.026, 0.085, 0.036), Color(0.3, 0.17, 0.09), Vector3(0, -0.03, -0.012)))
	muzzle = Node3D.new()
	muzzle.position = Vector3(0, 0.03, 0.23)
	gun.add_child(muzzle)
	_attach(hero_c, "Wrist.R", gun, _hand_basis(hero_c) * Vector3(0, 0.0, 0.09), _hand_basis(hero_c))
	lantern = OmniLight3D.new()
	lantern.light_color = Color(1.0, 0.76, 0.48)
	lantern.light_energy = 4.2
	lantern.omni_range = 14.0
	lantern.omni_attenuation = 1.3
	lantern.shadow_enabled = true
	lantern.shadow_blur = 2.0
	add_child(lantern)
	flash_light = OmniLight3D.new()
	flash_light.light_color = Color(1.0, 0.8, 0.5)
	flash_light.light_energy = 0.0
	flash_light.omni_range = 9.0
	add_child(flash_light)
	_hplay("Idle_Gun")


func _hplay(n: String, speed := 1.0, blend := 0.14) -> void:
	var ap: AnimationPlayer = hero_c.ap
	if cur_anim != n:
		cur_anim = n
		ap.play(_anims["hero"][n], blend)
	ap.speed_scale = speed


func _make_foe(kind: String) -> Foe:
	var f := Foe.new()
	f.kind = kind
	f.d = Data.ENEMIES[kind]
	var c: Dictionary
	match kind:
		"pies":
			c = _char("res://assets/chars/wolf.glb", "pies", {
				"Main": Color(0.24, 0.19, 0.15), "Main_Light": Color(0.5, 0.43, 0.34),
				"Eyes_Black": Color(0.9, 0.8, 0.4), "glow:Eyes_Black": Color(0.9, 0.7, 0.3), "Nose": Color(0.05, 0.04, 0.04),
			}, "Head", 0.78)
		"ghul":
			c = _char("res://assets/chars/zombie.glb", "ghul", {"*": Color(1.0, 1.05, 0.9)}, "Head", 1.5)
		_:
			c = _char("res://assets/chars/business_man.glb", "kultysta", {
				"Suit": Color(0.2, 0.1, 0.09), "Black": Color(0.07, 0.05, 0.05), "White": Color(0.6, 0.55, 0.45),
				"Tie": Color(0.5, 0.4, 0.16), "Skin": Color(0.42, 0.42, 0.38), "Hair": Color(0.05, 0.05, 0.05),
				"Eyebrows": Color(0.05, 0.05, 0.05), "Eye": Color(0.5, 1.0, 0.7), "glow:Eye": Data.MYTHOS,
			}, "Head", 1.56)
			var robe := Color(0.36, 0.1, 0.085)
			var hood := Node3D.new() # kaptur: otwarty z przodu, spiczasty
			hood.add_child(_lathe([Vector2(0.17, -0.1), Vector2(0.175, 0.06), Vector2(0.15, 0.17)], robe, 0.55, TAU - 0.55))
			hood.add_child(_lathe([Vector2(0.15, 0.17), Vector2(0.09, 0.27), Vector2(0.0, 0.36)], robe))
			_attach(c, "Head", hood, Vector3(0, 0.1, -0.02), Basis(Vector3.RIGHT, -0.2))
			var cloak := _lathe([Vector2(0.2, 0.1), Vector2(0.27, -0.25), Vector2(0.36, -0.95)], robe, 0.6, TAU - 0.6)
			_attach(c, "Chest", cloak, Vector3(0, 0.12, -0.02))
			var hb := _hand_basis(c)
			_attach(c, "Wrist.R", _box(Vector3(0.016, 0.034, 0.26), Color(0.55, 0.55, 0.5), Vector3.ZERO, 0.8), hb * Vector3(0, 0, 0.19), hb)
			if kind == "zwid":
				for m in c.root.find_children("*", "MeshInstance3D", true, false):
					m.material_override = _ghost_mat
					m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	f.node = c.root
	f.ap = c.ap
	f.meshes = c.meshes
	f.hp = f.d.hp * (1.0 + t / 400.0)
	f.side = 1.0 if randf() < 0.5 else -1.0
	add_child(f.node)
	return f


func _fplay(f: Foe, n: String, speed := 1.0, blend := 0.15) -> void:
	if f.cur != n:
		f.cur = n
		f.ap.play(_anims["kultysta" if f.kind == "zwid" else f.kind][n], blend, speed)


# --- pule efektów i dźwięk --------------------------------------------------

func _pools() -> void:
	for i in 28:
		var p := GPUParticles3D.new()
		p.amount = 10
		p.lifetime = 0.55
		p.one_shot = true
		p.explosiveness = 1.0
		p.emitting = false
		var pm := ParticleProcessMaterial.new()
		pm.direction = Vector3(0, 1, 0)
		pm.spread = 70.0
		pm.initial_velocity_min = 1.5
		pm.initial_velocity_max = 5.0
		pm.gravity = Vector3(0, -9, 0)
		pm.scale_min = 0.5
		pm.scale_max = 1.3
		var sc := Curve.new()
		sc.add_point(Vector2(0, 1))
		sc.add_point(Vector2(1, 0))
		var sct := CurveTexture.new()
		sct.curve = sc
		pm.scale_curve = sct
		p.process_material = pm
		var q := QuadMesh.new()
		q.size = Vector2(0.22, 0.22)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_texture = _soft
		m.vertex_color_use_as_albedo = true
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		q.material = m
		p.draw_pass_1 = q
		add_child(p)
		fx_pool.append(p)
	for i in 40:
		var dc := Decal.new()
		dc.texture_albedo = _soft
		dc.size = Vector3(1.8, 1.5, 1.8)
		dc.modulate = Color(0.05, 0.03, 0.03, 0.0)
		dc.visible = false
		add_child(dc)
		decals.append({"n": dc, "t": 0.0})
	for i in 28:
		var l := Label3D.new()
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		l.font = _font
		l.font_size = 72
		l.outline_size = 14
		l.outline_modulate = Data.INK
		l.pixel_size = 0.0075
		l.visible = false
		add_child(l)
		num_pool.append(l)
	# ślady: drobiny po zabitych, jedno MultiMesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := Vector3(0, 0.26, 0)
	var bot_v := Vector3(0, -0.26, 0)
	var ring := [Vector3(0.11, 0, 0), Vector3(0, 0, 0.11), Vector3(-0.11, 0, 0), Vector3(0, 0, -0.11)]
	for i in 4:
		for tri in [[top, ring[i], ring[(i + 1) % 4]], [bot_v, ring[(i + 1) % 4], ring[i]]]:
			for v in tri:
				st.add_vertex(v)
	st.generate_normals()
	var sh := Shader.new()
	sh.code = "shader_type spatial; render_mode unshaded, cull_disabled; void fragment(){ ALBEDO = COLOR.rgb * (1.6 + 0.9 * sin(TIME * 6.0 + COLOR.a * 40.0)); }"
	var sm := ShaderMaterial.new()
	sm.shader = sh
	var gmesh: ArrayMesh = st.commit()
	gmesh.surface_set_material(0, sm)
	gem_mm = MultiMesh.new()
	gem_mm.transform_format = MultiMesh.TRANSFORM_3D
	gem_mm.use_colors = true
	gem_mm.mesh = gmesh
	gem_mm.instance_count = 700
	gem_mm.visible_instance_count = 0
	var gi := MultiMeshInstance3D.new()
	gi.multimesh = gem_mm
	gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi.custom_aabb = AABB(Vector3.ONE * -300, Vector3.ONE * 600)
	add_child(gi)


func fx(at: Vector3, col: Color, n := 10, speed := 4.0, grav := -9.0, size := 1.0) -> void:
	var p: GPUParticles3D = fx_pool[fx_i]
	fx_i = (fx_i + 1) % fx_pool.size()
	var pm: ParticleProcessMaterial = p.process_material
	pm.color = col
	pm.initial_velocity_max = speed
	pm.initial_velocity_min = speed * 0.3
	pm.gravity = Vector3(0, grav, 0)
	pm.scale_min = 0.5 * size
	pm.scale_max = 1.4 * size
	p.amount = n
	p.position = at
	p.restart()


func _stain(p: Vector2, size: float) -> void:
	var d: Dictionary = decals[decal_i]
	decal_i = (decal_i + 1) % decals.size()
	d.t = 14.0
	d.n.visible = true
	d.n.position = Vector3(p.x, 0.2, p.y)
	d.n.size = Vector3(size, 1.5, size * randf_range(0.7, 1.2))
	d.n.rotation.y = randf() * TAU


func _number(at: Vector3, txt: String, col: Color, big := false) -> void:
	if num_pool.is_empty():
		return
	var l: Label3D = num_pool.pop_back()
	l.text = txt
	l.modulate = col
	l.font_size = 110 if big else 68
	l.position = at + Vector3(randf_range(-0.3, 0.3), 0, 0)
	l.visible = true
	numbers.append({"n": l, "t": 0.0})


func _audio() -> void:
	var a := "res://assets/audio/"
	_snd = {
		"shot": [load(a + "22_magnum.wav")], "boom": [load(a + "black_powder.wav")], "reload": [load(a + "reload.wav")],
		"step": [], "hit": [], "page": [], "ghul": [], "ghul_die": [load(a + "beast8.wav")],
		"dog": [load(a + "dog1.wav"), load(a + "dog7.wav")], "dog_die": [load(a + "dog9.wav")],
		"crow": [load(a + "crows.ogg")], "whisper": [load(a + "beast9.wav")],
	}
	for i in range(1, 7):
		_snd.step.append(load(a + "step%d.ogg" % i))
	_snd.hit = _snd.step # paczka trafień okazała się nieczytelna; głuche uderzenie robi krok o obniżonym tonie
	for i in range(1, 11):
		_snd.page.append(load(a + "page%d.ogg" % i))
	for i in range(10, 17):
		_snd.ghul.append(load(a + "beast%d.wav" % i))
	for i in 14:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_p2d.append(p)
	for i in 12:
		var p := AudioStreamPlayer3D.new()
		p.bus = "SFX"
		p.unit_size = 9.0
		p.max_distance = 55.0
		add_child(p)
		_p3d.append(p)
	for spec in [["wind1.wav", -15.0], ["crickets_1.mp3", -26.0], ["drone.ogg", -11.0]]:
		var p := AudioStreamPlayer.new()
		p.stream = load(a + spec[0])
		p.volume_db = spec[1]
		p.bus = "Amb"
		p.finished.connect(p.play)
		add_child(p)
		p.play()


func sfx(n: String, db := 0.0, pitch := 1.0, var_p := 0.07) -> void:
	for p in _p2d:
		if not p.playing:
			p.stream = _snd[n].pick_random()
			p.volume_db = db
			p.pitch_scale = pitch * randf_range(1.0 - var_p, 1.0 + var_p)
			p.play()
			return


func sfx3(n: String, at: Vector2, db := 0.0, pitch := 1.0, from := 0.0, dur := 0.0) -> void:
	for p in _p3d:
		if not p.playing:
			p.stream = _snd[n].pick_random()
			p.volume_db = db
			p.pitch_scale = pitch * randf_range(0.92, 1.08)
			p.position = Vector3(at.x, 1.0, at.y)
			p.play(from)
			if dur > 0.0:
				get_tree().create_timer(dur, false).timeout.connect(p.stop)
			return


# --- statystyki z przedmiotów -----------------------------------------------

func lvl(id: String) -> int:
	return items.get(id, 0)


func _cd() -> float:
	return 1.0 - 0.09 * lvl("metronom")


func _shot_dmg() -> float:
	var l := lvl("rewolwer")
	return 8.0 * (1.25 if l >= 2 else 1.0) * (1.3 if l >= 5 else 1.0) * (1.25 if l >= 8 else 1.0)


func _pickup() -> float:
	if bot:
		return 40.0
	return 2.6 * (1.0 + 0.45 * lvl("busola"))


func xp_need() -> int:
	return 4 + level * 3


# --- pętla ------------------------------------------------------------------

func _process(dt: float) -> void:
	if attract:
		_frame_camera(1.0 - exp(-dt * 2.0))
		return
	if not over:
		t += dt
	_hero_update(dt)
	_grid()
	_foes_update(dt)
	_bullets_update(dt)
	_gems_update(dt)
	_fx_update(dt)
	if not over:
		_spawner(dt)
		_sanity(dt)
		if t >= RUN_TIME:
			_finish(true)
	else:
		over_t -= dt
		if over_t <= 0.0 and over_t > -100.0:
			over_t = -1000.0
			Engine.time_scale = 1.0
			ended.emit({"survived": survived, "time": t, "kills": kills, "level": level, "items": items.duplicate(), "sanity_min": sanity_min})
	trauma = maxf(trauma - dt * 1.8, 0.0)
	_frame_camera(1.0 - exp(-dt * 6.0))
	RenderingServer.global_shader_parameter_set("madness", madness)
	RenderingServer.global_shader_parameter_set("hero_pos", Vector3(pos.x, 0, pos.y))


func _finish(win: bool) -> void:
	over = true
	survived = win
	over_t = 2.2
	if win:
		for f in foes.duplicate():
			_kill(f, Vector2.ZERO)
		t = RUN_TIME
		sfx("boom", -6.0, 0.5)
	else:
		Engine.time_scale = 0.45


func _input_dir() -> Vector2:
	if bot:
		var away := Vector2.ZERO
		for f in foes:
			var d := pos - f.pos
			var l := d.length()
			if l < 9.0:
				away += d / (l * l + 0.3)
		var a := t * 0.35
		var wander := Vector2(cos(a), sin(a))
		return (away * 5.0 + wander + (Vector2(-6, 4) - pos) * 0.03).limit_length(1.0)
	return Input.get_vector("left", "right", "up", "down")


func _hero_update(dt: float) -> void:
	var inp := Vector2.ZERO if (over and not survived) else _input_dir()
	invuln -= dt
	roll_cd -= dt
	hurt_fx = maxf(hurt_fx - dt * 1.6, 0.0)
	hurt_anim -= dt
	shoot_anim -= dt
	var speed := 5.2
	if roll_t > 0.0:
		roll_t -= dt
		vel = roll_dir * 10.5 * (0.45 + roll_t / 0.5)
	else:
		if not over and roll_cd <= 0.0 and (Input.is_action_just_pressed("roll") or (bot and randf() < dt * 0.25)):
			roll_dir = inp.normalized() if inp.length() > 0.2 else Vector2(sin(face), cos(face))
			roll_t = 0.5
			roll_cd = 1.5 * _cd()
			invuln = maxf(invuln, 0.42)
			sfx("step", -8.0, 0.7)
			fx(Vector3(pos.x, 0.2, pos.y), Color(0.4, 0.36, 0.28, 0.5), 8, 2.5, -2.0, 1.6)
		# bezwładność: rozpęd szybszy niż wyhamowanie
		vel = vel.move_toward(inp * speed, (34.0 if inp.length() > 0.1 else 26.0) * dt)
	pos += vel * dt
	pos = _collide(pos, 0.4).limit_length(BOUND)
	# cel i ogień
	target = null
	var best := 15.0 * 15.0
	for f in foes:
		var d2 := pos.distance_squared_to(f.pos)
		if d2 < best and f.state != SPAWN:
			best = d2
			target = f
	var want_face := face
	if target != null:
		var td := target.pos - pos
		want_face = atan2(td.x, td.y)
	elif vel.length() > 0.5:
		want_face = atan2(vel.x, vel.y)
	if roll_t > 0.0:
		want_face = atan2(roll_dir.x, roll_dir.y)
	face = lerp_angle(face, want_face, 1.0 - exp(-dt * 16.0))
	if not over:
		_weapon(dt)
	# animacja
	var sp := vel.length()
	if over and not survived:
		_hplay("Death", 0.9)
	elif roll_t > 0.0:
		_hplay("Roll", 2.4, 0.06)
	elif hurt_anim > 0.0:
		_hplay("HitRecieve", 1.4, 0.05)
	elif sp > 0.7:
		var fw := Vector2(sin(face), cos(face))
		var mv := vel / sp
		var fwd := mv.dot(fw)
		var side := mv.dot(Vector2(fw.y, -fw.x))
		var rs := clampf(sp / 5.2, 0.5, 1.3) * 1.15
		if fwd > 0.45:
			_hplay("Run_Shoot" if target != null else "Run", rs)
		elif fwd < -0.45:
			_hplay("Run_Back", rs)
		else:
			_hplay("Run_Left" if side > 0.0 else "Run_Right", rs)
		step_t -= dt * sp / 5.2
		if step_t <= 0.0:
			step_t = 0.31
			sfx("step", -17.0, 1.0, 0.12)
	elif shoot_anim > 0.0:
		_hplay("Gun_Shoot", 1.6, 0.04)
	else:
		_hplay("Idle_Gun_Pointing" if target != null else "Idle_Gun")
	hero.position = Vector3(pos.x, 0, pos.y)
	hero.rotation.y = face
	# pochylenie w stronę przyspieszenia: ciężar ciała
	var lean := (inp * speed - vel) * 0.012
	var lb := Basis(Vector3.UP, -face)
	var ll := lb * Vector3(lean.x, 0, lean.y)
	hero_c.root.rotation.x = lerpf(hero_c.root.rotation.x, ll.z, dt * 10.0)
	hero_c.root.rotation.z = lerpf(hero_c.root.rotation.z, -ll.x, dt * 10.0)
	if invuln > 0.0 and roll_t <= 0.0 and not over:
		hero.visible = fmod(invuln, 0.12) > 0.05
	else:
		hero.visible = true
	lantern.position = Vector3(pos.x + sin(face) * 0.5, 2.3, pos.y + cos(face) * 0.5)
	lantern.light_energy = 4.2 + sin(t * 13.0) * 0.12 + sin(t * 7.3) * 0.14
	flash_light.light_energy = maxf(flash_light.light_energy - dt * 90.0, 0.0)


func _weapon(dt: float) -> void:
	var l := lvl("rewolwer")
	if reload_t > 0.0:
		reload_t -= dt
		if reload_t <= 0.0:
			ammo = 6
		return
	fire_t -= dt
	if fire_t > 0.0 or target == null or roll_t > 0.0:
		return
	fire_t = 0.42 * (0.83 if l >= 7 else 1.0) * _cd()
	var sixth := ammo == 1 and l >= 6
	var dir := (target.pos + target.vel * 0.12 - pos).normalized()
	var mp := muzzle.global_position
	var dmg := {"fiz": _shot_dmg() * (3.0 if sixth else 1.0)}
	if sanity < 60.0: # jasnowidzenie: im mniej rozumu, tym więcej widać
		dmg["psy"] = _shot_dmg() * 0.7 * (1.0 - sanity / 60.0)
	var tr := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.05, 0.05, 1.6) * (1.8 if sixth else 1.0)
	tr.mesh = bm
	var key := "tracer%s" % sixth
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(3.0, 2.2, 1.2) if not sixth else Color(1.6, 3.5, 2.4)
		_mats[key] = m
	tr.material_override = _mats[key]
	tr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(tr)
	tr.rotation.y = atan2(dir.x, dir.y)
	bullets.append({"p": pos + dir * 0.6, "dir": dir, "left": 24.0, "dmg": dmg, "pierce": (1 if l >= 3 else 0) + (1 if l >= 8 else 0), "hit": [], "n": tr, "kb": 9.0 if sixth else 4.0})
	ammo -= 1
	shoot_anim = 0.22
	trauma = minf(trauma + (0.34 if sixth else 0.16), 1.0)
	flash_light.position = Vector3(mp.x, 1.5, mp.z)
	flash_light.light_energy = 9.0
	fx(Vector3(mp.x, mp.y, mp.z) + Vector3(dir.x, 0, dir.y) * 0.25, Color(1.0, 0.75, 0.35, 0.95), 6, 5.0, 0.0, 0.8)
	fx(Vector3(mp.x, mp.y, mp.z), Color(0.55, 0.52, 0.48, 0.3), 5, 1.4, 1.5, 2.6)
	vel -= dir * (2.2 if sixth else 0.7) # odrzut
	if sixth:
		sfx("boom", -5.0, 1.0)
	else:
		sfx("shot", -7.0, 0.88, 0.05)
	if ammo <= 0:
		reload_len = 1.5 * (0.75 if l >= 4 else 1.0) * _cd()
		reload_t = reload_len
		sfx("reload", -6.0, 1.59 / reload_len, 0.0)
		fx(Vector3(pos.x, 1.0, pos.y), Color(0.85, 0.65, 0.25), 6, 2.5, -9.0, 0.45)


func _collide(p: Vector2, r: float) -> Vector2:
	var list = ogrid.get(Vector2i(floori(p.x / OCELL), floori(p.y / OCELL)))
	if list == null:
		return p
	for o in list:
		var c := Vector2(o.x, o.y)
		var d := p - c
		var rr: float = o.z + r
		var l2 := d.length_squared()
		if l2 < rr * rr and l2 > 0.0001:
			p = c + d / sqrt(l2) * rr
	return p


func hurt(dmg: float, from: Vector2, san := 3.0) -> void:
	if invuln > 0.0 or over:
		return
	hp -= dmg
	_lose_sanity(san)
	invuln = 0.6 + 0.3 * lvl("znak")
	hurt_fx = 1.0
	hurt_anim = 0.3
	trauma = minf(trauma + 0.55, 1.0)
	vel += (pos - from).normalized() * 7.0
	sfx("hit", 3.0, 0.45)
	fx(Vector3(pos.x, 1.2, pos.y), Color(0.5, 0.06, 0.04, 0.9), 12, 4.0)
	_stain(pos, 1.4)
	if hp <= 0.0:
		hp = 0.0
		_finish(false)


func _lose_sanity(v: float) -> void:
	sanity = clampf(sanity - v * (1.0 - 0.2 * lvl("dziennik")), 0.0, 100.0)
	sanity_min = minf(sanity_min, sanity)


func _sanity(dt: float) -> void:
	var drain := 0.0
	for f in foes:
		if f.kind == "ghul" and f.pos.distance_squared_to(pos) < 49.0:
			drain += 2.2
	if t > 80.0:
		drain += 0.3
	if pos.distance_to(world.stones) < 10.0:
		drain += 3.0
	_lose_sanity(minf(drain, 6.0) * dt)
	for l in world.lamps:
		if Vector2(l.position.x, l.position.z).distance_squared_to(pos) < 64.0: # światło lamp koi
			sanity = minf(sanity + 4.0 * dt, 100.0)
			break
	if sanity <= 0.0:
		hp -= 2.5 * dt
		if hp <= 0.0:
			_finish(false)
	madness = lerpf(madness, clampf(1.0 - sanity / 85.0, 0.0, 1.0), dt * 2.0)
	world.altar_light.light_energy = 0.6 + madness * 5.0 + sin(t * 2.0) * 0.2
	for i in world.lamps.size():
		world.lamps[i].light_energy = 2.6 + sin(t * (9.0 + i)) * 0.15 - madness * sin(t * 23.0 + i) * 0.9
	AudioServer.get_bus_effect(0, 0).cutoff_hz = lerpf(20000.0, 1400.0, madness * madness)


func _grid() -> void:
	grid.clear()
	for f in foes:
		var k := Vector2i(floori(f.pos.x / CELL), floori(f.pos.y / CELL))
		var a = grid.get(k)
		if a == null:
			grid[k] = [f]
		else:
			a.append(f)


func _spawn(kind: String, at: Vector2) -> void:
	if foes.size() >= 240:
		return
	var f := _make_foe(kind)
	f.pos = _collide(at.limit_length(118.0), 0.6)
	f.node.position = Vector3(f.pos.x, 0, f.pos.y)
	if kind == "ghul":
		f.state = SPAWN
		f.st = 1.6
		_fplay(f, "Crawl", 1.0, 0.0)
		sfx3("ghul", f.pos, -4.0, 0.8)
	foes.append(f)


func _ring(dmin := 25.0, dmax := 29.0) -> Vector2:
	var a := randf() * TAU
	return pos + Vector2(cos(a) * 1.25, sin(a)) * randf_range(dmin, dmax)


func _spawner(dt: float) -> void:
	spawn_acc += dt * lerpf(0.65, 2.3, t / RUN_TIME)
	while spawn_acc >= 1.0:
		spawn_acc -= 1.0
		_spawn("kultysta", _ring())
	dog_t -= dt
	if dog_t <= 0.0:
		dog_t = 12.0 - t / 40.0
		var c := _ring()
		for i in 3 + int(t / 55.0):
			_spawn("pies", c + Vector2(randf_range(-2, 2), randf_range(-2, 2)))
		sfx3("dog", c, 2.0, 1.0, randf() * 5.0, 1.4)
	ghoul_t -= dt
	if ghoul_t <= 0.0:
		ghoul_t = 7.5 - t / 50.0
		_spawn("ghul", _ring(11.0, 15.0))
	if sanity < 42.0:
		zwid_t -= dt
		if zwid_t <= 0.0:
			zwid_t = 3.2
			_spawn("zwid", _ring(9.0, 13.0))
			sfx("whisper", -14.0, 0.6)


func _foes_update(dt: float) -> void:
	var any_dead := false
	for f in foes:
		var to := pos - f.pos
		var dist := to.length()
		var dir := to / maxf(dist, 0.001)
		var want := Vector2.ZERO
		var look := dir
		f.st -= dt
		f.cd -= dt
		match f.state:
			CHASE:
				want = dir * f.d.speed
				if f.kind == "pies" and dist < 9.0 and dist > 4.5 and f.cd <= 0.0:
					f.state = STALK
					f.st = randf_range(0.5, 0.9)
					if randf() < 0.4:
						sfx3("dog", f.pos, 0.0, 1.1, randf() * 5.0, 1.0)
				elif dist < f.d.r + 0.95 and not over:
					f.state = WINDUP
					match f.kind:
						"ghul":
							f.st = 0.5
							_fplay(f, "Punch", 1.1, 0.08)
							sfx3("ghul", f.pos, -2.0)
						"pies":
							f.st = 0.25
							_fplay(f, "Attack", 2.2, 0.05)
						"zwid":
							f.st = 0.0
						_:
							f.st = 0.4
							_fplay(f, "Sword_Slash", 1.35, 0.08)
				else:
					match f.kind:
						"pies": _fplay(f, "Gallop", 1.15)
						"ghul": _fplay(f, "Walk", 1.25)
						_: _fplay(f, "Walk", 1.75)
			STALK:
				want = Vector2(-dir.y, dir.x) * 1.6 * f.side
				_fplay(f, "Walk", 1.3)
				if f.st <= 0.0:
					f.state = LUNGE
					f.st = 0.6
					f.aux = dir
					_fplay(f, "Gallop_Jump", 1.5, 0.05)
			LUNGE:
				want = f.aux * 13.0
				look = f.aux
				f.vel = want
				if dist < f.d.r + 0.75:
					hurt(f.d.dmg, f.pos)
					f.st = 0.0
				if f.st <= 0.0:
					f.state = RECOVER
					f.st = 0.55
					f.cd = 2.4
			WINDUP:
				if f.st <= 0.0:
					if f.kind == "zwid":
						_lose_sanity(9.0)
						trauma = minf(trauma + 0.3, 1.0)
						fx(Vector3(f.pos.x, 1.2, f.pos.y), Color(0.4, 1.0, 0.7, 0.8), 14, 3.0, 1.0)
						f.hp = 0.0
					elif dist < f.d.r + 1.5:
						hurt(f.d.dmg, f.pos, 6.0 if f.kind == "ghul" else 3.0)
					f.state = RECOVER
					f.st = 0.55
			RECOVER:
				if f.st <= 0.0:
					f.state = CHASE
			SPAWN:
				if f.st <= 0.0:
					f.state = CHASE
		if f.hp <= 0.0:
			any_dead = true
			continue
		if f.state != LUNGE:
			f.vel = f.vel.move_toward(want, 16.0 * dt)
		f.push = f.push.move_toward(Vector2.ZERO, 22.0 * dt)
		f.pos += (f.vel + f.push) * dt
		# rozpychanie się w tłumie
		var cx := floori(f.pos.x / CELL)
		var cz := floori(f.pos.y / CELL)
		for ox in range(-1, 2):
			for oz in range(-1, 2):
				var cell = grid.get(Vector2i(cx + ox, cz + oz))
				if cell == null:
					continue
				for o in cell:
					if o == f:
						continue
					var dv: Vector2 = f.pos - o.pos
					var rr: float = f.d.r + o.d.r
					var l2 := dv.length_squared()
					if l2 < rr * rr and l2 > 0.0001:
						var l := sqrt(l2)
						f.pos += dv / l * (rr - l) * 0.5 * (o.d.mass / (f.d.mass + o.d.mass)) * 2.0 * minf(dt * 12.0, 1.0)
		f.pos = _collide(f.pos, f.d.r * 0.7)
		if f.vel.length() > 0.4 and f.state == CHASE:
			look = look.lerp(f.vel.normalized(), 0.5)
		f.yaw = lerp_angle(f.yaw, atan2(look.x, look.y), 1.0 - exp(-dt * 9.0))
		f.node.position = Vector3(f.pos.x, 0, f.pos.y)
		f.node.rotation.y = f.yaw
		if f.flash > 0.0:
			f.flash -= dt
			if f.flash <= 0.0 and f.kind != "zwid":
				for m in f.meshes:
					m.material_overlay = null
	if any_dead:
		for f in foes.duplicate():
			if f.hp <= 0.0:
				_kill(f, Vector2.ZERO)
	for c in corpses:
		c.t -= dt
		if c.t < 1.0:
			c.n.position.y -= 0.9 * dt
	while not corpses.is_empty() and corpses[0].t <= 0.0:
		corpses.pop_front().n.queue_free()


func damage(f: Foe, comps: Dictionary, dir: Vector2, kb: float) -> void:
	var total := 0.0
	for k in comps: # każdy składnik osobno przez odporność, potem suma
		total += comps[k] * (1.0 - f.d.res.get(k, 0.0))
	f.hp -= total
	f.push += dir * kb / f.d.mass
	f.flash = 0.07
	if f.kind != "zwid":
		for m in f.meshes:
			m.material_overlay = _flash_mat
	var at := Vector3(f.pos.x, 1.1, f.pos.y)
	fx(at, Color(0.06, 0.04, 0.04, 0.95) if f.kind != "zwid" else Color(0.4, 1.0, 0.7, 0.8), 7, 4.5)
	_number(at + Vector3(0, 0.9, 0), str(int(round(total))), Data.PAPER if not comps.has("psy") else Data.MYTHOS, total >= 20.0)
	if hit_snd_t <= 0.0:
		hit_snd_t = 0.05
		sfx3("hit", f.pos, -3.0, 0.62)
	if f.hp > 0.0 and f.state == CHASE and f.kind != "pies":
		f.vel *= 0.3
	if f.hp <= 0.0:
		_kill(f, dir)


func _kill(f: Foe, dir: Vector2) -> void:
	if not foes.has(f):
		return
	foes.erase(f)
	kills += 1
	for m in f.meshes:
		m.material_overlay = null
	if f.kind == "zwid":
		f.node.queue_free()
		return
	f.cur = ""
	_fplay(f, "Death", 1.3, 0.05)
	corpses.append({"n": f.node, "t": 2.4})
	fx(Vector3(f.pos.x, 0.9, f.pos.y), Color(0.05, 0.035, 0.035, 0.95), 16 if f.kind == "ghul" else 10, 5.5)
	_stain(f.pos, 2.6 if f.kind == "ghul" else 1.7)
	match f.kind:
		"ghul": sfx3("ghul_die", f.pos, 0.0, 0.8)
		"pies": sfx3("dog_die", f.pos, -4.0, 1.2, 0.3, 0.7)
	if not over:
		for i in f.d.xp:
			var a := randf() * TAU
			gems.append({"p": f.pos, "v": (dir * 3.0 + Vector2(cos(a), sin(a)) * randf_range(1.0, 3.5)), "t": randf() * 6.0, "big": f.kind == "ghul"})


func _bullets_update(dt: float) -> void:
	hit_snd_t -= dt
	var i := bullets.size() - 1
	while i >= 0:
		var b: Dictionary = bullets[i]
		var step := minf(70.0 * dt, b.left)
		var a: Vector2 = b.p
		var e: Vector2 = a + b.dir * step
		var gone := false
		var mid := (a + e) * 0.5
		var cx := floori(mid.x / CELL)
		var cz := floori(mid.y / CELL)
		for ox in range(-1, 2):
			for oz in range(-1, 2):
				var cell = grid.get(Vector2i(cx + ox, cz + oz))
				if cell == null or gone:
					continue
				for f in cell:
					if f.hp <= 0.0 or b.hit.has(f) or f.state == SPAWN:
						continue
					var cp := Geometry2D.get_closest_point_to_segment(f.pos, a, e)
					if cp.distance_to(f.pos) < f.d.r + 0.2:
						b.hit.append(f)
						damage(f, b.dmg, b.dir, b.kb)
						if b.pierce <= 0:
							gone = true
							e = cp
							break
						b.pierce -= 1
		b.p = e
		b.left -= step
		b.n.position = Vector3(e.x, 1.3, e.y)
		if gone or b.left <= 0.0 or _collide(e, 0.05) != e:
			if not gone:
				fx(Vector3(e.x, 1.2, e.y), Color(0.7, 0.65, 0.5, 0.7), 4, 2.5)
			b.n.queue_free()
			bullets.remove_at(i)
		i -= 1


func _gems_update(dt: float) -> void:
	gem_snd_t -= dt
	var pr := _pickup()
	var i := gems.size() - 1
	while i >= 0:
		var g: Dictionary = gems[i]
		g.t += dt
		var to: Vector2 = pos - g.p
		var d := to.length()
		if d < pr and not over:
			g.v = g.v.move_toward(to / maxf(d, 0.01) * 17.0, 60.0 * dt)
		else:
			g.v = g.v.move_toward(Vector2.ZERO, 7.0 * dt)
		g.p += g.v * dt
		if d < 0.7 and not over:
			gems.remove_at(i)
			xp += 1
			if gem_snd_t <= 0.0:
				gem_snd_t = 0.06
				sfx("page", -22.0, 2.2, 0.2)
			if xp >= xp_need():
				xp -= xp_need()
				level += 1
				leveled.emit(_choices())
		i -= 1
	var n := mini(gems.size(), 700)
	gem_mm.visible_instance_count = n
	for j in n:
		var g: Dictionary = gems[j]
		var y := 0.55 + sin(g.t * 3.0) * 0.12
		var s := 1.5 if g.big else 1.0
		gem_mm.set_instance_transform(j, Transform3D(Basis(Vector3.UP, g.t * 2.5).scaled(Vector3.ONE * s), Vector3(g.p.x, y, g.p.y)))
		gem_mm.set_instance_color(j, Color(0.55, 0.85, 1.0, fmod(g.t, 1.0)) if not g.big else Color(0.75, 0.5, 1.0, fmod(g.t, 1.0)))


func _fx_update(dt: float) -> void:
	var i := numbers.size() - 1
	while i >= 0:
		var n: Dictionary = numbers[i]
		n.t += dt
		n.n.position.y += dt * (2.2 - n.t * 2.5)
		n.n.modulate.a = clampf(1.6 - n.t * 2.6, 0.0, 1.0)
		if n.t > 0.6:
			n.n.visible = false
			num_pool.append(n.n)
			numbers.remove_at(i)
		i -= 1
	for d in decals:
		if d.t > 0.0:
			d.t -= dt
			d.n.modulate.a = clampf(d.t / 4.0, 0.0, 0.8)
			if d.t <= 0.0:
				d.n.visible = false
	$Mist.position = Vector3(focus.x, 0.9, focus.z)
	$Leaves.position = Vector3(focus.x - 6.0, 6.5, focus.z)


# --- awans -------------------------------------------------------------------

func _choices() -> Array:
	var pool: Array = []
	var arts := 0
	for id in items:
		if Data.ITEMS[id].rodzaj == "ARTEFAKT":
			arts += 1
	for id in Data.ITEMS:
		var it: Dictionary = Data.ITEMS[id]
		if id == "laudanum" or lvl(id) >= it.max:
			continue
		if it.rodzaj == "ARTEFAKT" and lvl(id) == 0 and arts >= 4:
			continue
		pool.append(id)
	pool.shuffle()
	var out: Array = []
	for id in pool.slice(0, 3):
		out.append({"id": id, "lvl": lvl(id) + 1})
	while out.size() < 3:
		out.append({"id": "laudanum", "lvl": 1})
	return out


func take(id: String) -> void:
	if id == "laudanum":
		hp = minf(hp + 30.0, hp_max)
		sanity = minf(sanity + 15.0, 100.0)
	else:
		items[id] = lvl(id) + 1
	invuln = maxf(invuln, 0.8)
