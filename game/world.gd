extends RefCounted
# Buduje Dunwich: ziemia, drogi, farma, cmentarz, krąg kamieni, las. Stały seed = ta sama okolica co wyprawę.

const SIZE := 260.0
const G := "res://assets/grave/"
const N := "res://assets/nature/"
const CHUNK := 40.0

var root: Node3D
var rng := RandomNumberGenerator.new()
var obstacles: Array[Vector3] = [] # (x, z, promień)
var lamps: Array[OmniLight3D] = []
var altar_light: OmniLight3D
var zones: Image
var stones := Vector2(14, 62)
var _batches := {}
var _meshes := {}
var _sway_mats := {}
var _taken := {}
var _sway: Shader = preload("res://sway.gdshader")

const ROADS := [ # [a, b, szerokość]
	[Vector2(-10, -130), Vector2(-5, -70), 3.2], [Vector2(-5, -70), Vector2(0, -25), 3.2],
	[Vector2(0, -25), Vector2(0, 5), 3.2], [Vector2(0, 5), Vector2(-6, 45), 3.2],
	[Vector2(-6, 45), Vector2(-14, 90), 3.2], [Vector2(-14, 90), Vector2(-10, 130), 3.2],
	[Vector2(0, 5), Vector2(18, 8), 2.4], [Vector2(18, 8), Vector2(34, 11), 2.4],
	[Vector2(34, 11), Vector2(42, 5), 8.0],
	[Vector2(0, -25), Vector2(-20, -21), 2.0], [Vector2(-20, -21), Vector2(-36, -18), 2.0],
	[Vector2(-6, 45), Vector2(4, 55), 1.6], [Vector2(4, 55), Vector2(14, 62), 1.6],
	[Vector2(-6, 45), Vector2(-26, 53), 1.8], [Vector2(-26, 53), Vector2(-40, 58), 1.8],
]
const CORN := Rect2(28, 26, 24, 18)
const WHEAT := Rect2(24, -34, 30, 22)
const GRAVES := Rect2(-58, -32, 26, 26)
const CLEAR := [[Vector2(0, 0), 7.0], [Vector2(42, 12), 13.0], [Vector2(14, 62), 11.0], [Vector2(-46, 60), 9.0]]


func build(parent: Node3D) -> void:
	root = parent
	rng.seed = 1928
	_zones()
	_ground()
	_farm()
	_cemetery()
	_stones()
	_walls()
	_nature()
	_flush()


func _zones() -> void:
	zones = Image.create(256, 256, false, Image.FORMAT_RGB8)
	for py in 256:
		for px in 256:
			var p := Vector2((px + 0.5) / 256.0 - 0.5, (py + 0.5) / 256.0 - 0.5) * SIZE
			var r := 0.0
			for s in ROADS:
				var d: float = p.distance_to(Geometry2D.get_closest_point_to_segment(p, s[0], s[1]))
				r = maxf(r, 1.0 - smoothstep(s[2] * 0.45, s[2] * 0.9, d))
			var g := 1.0 if CORN.has_point(p) or WHEAT.has_point(p) else 0.0
			var b := 1.0 if GRAVES.grow(1.5).has_point(p) else 0.0
			zones.set_pixel(px, py, Color(r, g, b))


func zone(p: Vector2) -> Color:
	var px := clampi(int((p.x / SIZE + 0.5) * 256.0), 0, 255)
	var py := clampi(int((p.y / SIZE + 0.5) * 256.0), 0, 255)
	return zones.get_pixel(px, py)


func _ground() -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(520, 520)
	mi.mesh = pm
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://ground.gdshader")
	mat.set_shader_parameter("zones", ImageTexture.create_from_image(zones))
	var nt := NoiseTexture2D.new()
	nt.width = 512
	nt.height = 512
	nt.seamless = true
	nt.generate_mipmaps = true
	var fn := FastNoiseLite.new()
	fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fn.frequency = 0.012
	fn.fractal_octaves = 4
	nt.noise = fn
	mat.set_shader_parameter("noise", nt)
	mat.set_shader_parameter("world_size", SIZE)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


# --- partie instancji -------------------------------------------------------

func _tone(c: Color, tint: Color) -> Color:
	return Color.from_hsv(c.h, c.s * 0.72, c.v * 0.9) * tint


func _mesh(path: String, sway: float, tint: Color) -> Dictionary:
	var key := "%s|%s|%s" % [path, sway, tint]
	if _meshes.has(key):
		return _meshes[key]
	var inst: Node = (load(path) as PackedScene).instantiate()
	var mi: MeshInstance3D = inst.find_children("*", "MeshInstance3D", true, false)[0]
	var xf := Transform3D.IDENTITY
	var n: Node = mi
	while n != inst:
		xf = (n as Node3D).transform * xf
		n = n.get_parent()
	var mesh: Mesh = mi.mesh.duplicate()
	for i in mesh.get_surface_count():
		var src := mi.mesh.surface_get_material(i) as BaseMaterial3D
		if src == null:
			continue
		if sway > 0.0:
			var c := _tone(src.albedo_color, tint)
			var mk := "%s|%s" % [c, sway]
			if not _sway_mats.has(mk):
				var sm := ShaderMaterial.new()
				sm.shader = _sway
				sm.set_shader_parameter("albedo", c)
				sm.set_shader_parameter("strength", sway)
				sm.set_shader_parameter("ink", 0.0 if sway > 0.05 else 1.0)
				_sway_mats[mk] = sm
			mesh.surface_set_material(i, _sway_mats[mk])
		else:
			var m: BaseMaterial3D = src.duplicate()
			m.albedo_color = _tone(src.albedo_color, tint) if src.albedo_texture == null else Color(0.92, 0.84, 0.68) * tint
			m.roughness = 1.0
			m.metallic = 0.0
			mesh.surface_set_material(i, m)
	inst.free()
	_meshes[key] = {"mesh": mesh, "xf": xf, "key": key}
	return _meshes[key]


func add(path: String, pos: Vector2, yaw := 0.0, sc := 1.0, sway := 0.0, obst := 0.0, tint := Color.WHITE, y := 0.0) -> void:
	var d := _mesh(path, sway, tint)
	if not _batches.has(d.key):
		_batches[d.key] = {"mesh": d.mesh, "chunks": {}, "shadow": sway < 0.1}
	var xf: Transform3D = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * sc), Vector3(pos.x, y, pos.y)) * d.xf
	var ck := Vector2i(floori(pos.x / CHUNK), floori(pos.y / CHUNK))
	var chunks: Dictionary = _batches[d.key].chunks
	if not chunks.has(ck):
		chunks[ck] = []
	chunks[ck].append(xf)
	if obst > 0.0:
		obstacles.append(Vector3(pos.x, pos.y, obst))


func _flush() -> void:
	for key in _batches:
		var b: Dictionary = _batches[key]
		for ck in b.chunks:
			var list: Array = b.chunks[ck]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = b.mesh
			mm.instance_count = list.size()
			for i in list.size():
				mm.set_instance_transform(i, list[i])
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			if not b.shadow:
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mmi)
	_batches.clear()


func _lamp(pos: Vector2, yaw: float) -> void:
	add(G + "lightpost-single.glb", pos, yaw, 2.6, 0.0, 0.3, Color(0.42, 0.36, 0.34))
	var l := OmniLight3D.new()
	l.position = Vector3(pos.x, 2.9, pos.y) + Basis(Vector3.UP, yaw) * Vector3(0, 0, 0.55)
	l.light_color = Color(1.0, 0.7, 0.38)
	l.light_energy = 2.6
	l.omni_range = 12.0
	l.omni_attenuation = 1.4
	root.add_child(l)
	lamps.append(l)


func _rf(a: float, b: float) -> float:
	return rng.randf_range(a, b)


func _pick(a: Array) -> String:
	return a[rng.randi() % a.size()]


# --- miejsca ----------------------------------------------------------------

func _farm() -> void:
	add("res://assets/chars/open_barn.glb", Vector2(44, 13), -PI / 2.0, 1.7, 0.0, 0.0, Color(0.8, 0.72, 0.66))
	for i in 3:
		obstacles.append(Vector3(44.0 + (i - 1) * 3.2, 13.0, 4.4))
	for i in 6:
		add(G + _pick(["hay-bale.glb", "hay-bale-bundled.glb"]), Vector2(35 + _rf(-2, 3), 18 + _rf(-2.5, 2.5)), _rf(0, TAU), 1.9, 0.0, 0.8)
	for i in 9:
		add(G + _pick(["pumpkin.glb", "pumpkin-tall.glb"]), Vector2(33 + _rf(-3, 3), 3 + _rf(-2, 2)), _rf(0, TAU), _rf(1.2, 1.8))
	_lamp(Vector2(33, 8), PI / 2.0)
	_lamp(Vector2(3.2, 3.2), -PI / 2.0)
	var x := CORN.position.x + 0.6
	while x < CORN.end.x:
		var z := CORN.position.y + 0.5
		while z < CORN.end.y:
			if rng.randf() < 0.86:
				add(N + _pick(["Corn_1.glb", "Corn_2.glb"]), Vector2(x + _rf(-0.15, 0.15), z + _rf(-0.2, 0.2)), _rf(0, TAU), _rf(0.9, 1.2), 0.07, 0.0, Color(0.95, 0.85, 0.55))
			z += 0.8
		x += 1.5
	for i in 1500:
		var p := Vector2(_rf(WHEAT.position.x, WHEAT.end.x), _rf(WHEAT.position.y, WHEAT.end.y))
		add(N + "Wheat.glb", p, _rf(0, TAU), _rf(1.1, 1.5), 0.16, 0.0, Color(0.95, 0.85, 0.6))
	# szopa Whateleyów: zabita deskami, ciemna, coś w niej świeci
	add("res://assets/chars/open_barn.glb", Vector2(-46, 60), PI * 0.6, 1.35, 0.0, 0.0, Color(0.36, 0.34, 0.33))
	obstacles.append(Vector3(-46, 60, 4.6))
	var l := OmniLight3D.new()
	l.position = Vector3(-46, 2.2, 60)
	l.light_color = Color(0.35, 1.0, 0.6)
	l.light_energy = 1.6
	l.omni_range = 9.0
	root.add_child(l)


func _cemetery() -> void:
	var r := GRAVES
	var step := 1.6
	var x := r.position.x
	while x < r.end.x - 0.1:
		_fence(Vector2(x + step / 2.0, r.position.y), 0.0)
		_fence(Vector2(x + step / 2.0, r.end.y), PI)
		x += step
	var z := r.position.y
	while z < r.end.y - 0.1:
		_fence(Vector2(r.position.x, z + step / 2.0), PI / 2.0)
		if absf(z + step / 2.0 - -18.0) > 2.4: # brama od strony drogi
			_fence(Vector2(r.end.x, z + step / 2.0), -PI / 2.0)
		z += step
	_lamp(Vector2(r.end.x + 0.4, -21.2), PI / 2.0)
	_lamp(Vector2(r.end.x + 0.4, -14.8), PI / 2.0)
	var stones_list := ["gravestone-bevel.glb", "gravestone-broken.glb", "gravestone-cross.glb", "gravestone-cross-large.glb", "gravestone-decorative.glb", "gravestone-round.glb", "gravestone-wide.glb", "gravestone-roof.glb"]
	z = r.position.y + 3.0
	while z < r.end.y - 2.0:
		x = r.position.x + 3.0
		while x < r.end.x - 2.5:
			var p := Vector2(x + _rf(-0.3, 0.3), z + _rf(-0.3, 0.3))
			if p.distance_to(Vector2(-51, -12)) > 5.0 and absf(p.y + 18.0) > 1.8 and rng.randf() < 0.78:
				add(G + _pick(stones_list), p, PI / 2.0 + _rf(-0.18, 0.18), _rf(1.35, 1.7), 0.0, 0.4)
				if rng.randf() < 0.5:
					add(G + "grave.glb", p + Vector2(1.0, 0), PI / 2.0, 1.5, 0.0, 0.0, Color(0.42, 0.36, 0.3))
			x += 2.7
		z += 3.3
	add(G + "crypt.glb", Vector2(-51, -12), PI / 2.0, 4.2, 0.0, 2.6)
	for i in 5:
		var p := Vector2(_rf(r.position.x + 2, r.end.x - 2), _rf(r.position.y + 2, r.end.y - 2))
		if p.distance_to(Vector2(-51, -12)) > 5.0:
			add(N + _pick(["Willow_Dead_1.glb", "Willow_Dead_3.glb", "CommonTree_Dead_2.glb", "BirchTree_Dead_1.glb"]), p, _rf(0, TAU), _rf(2.2, 3.0), 0.012, 0.5)


func _fence(p: Vector2, yaw: float) -> void:
	add(G + ("iron-fence-damaged.glb" if rng.randf() < 0.15 else "iron-fence.glb"), p, yaw, 1.6, 0.0, 0.0, Color(0.5, 0.5, 0.52))


func _stones() -> void:
	for i in 9:
		var a := TAU * i / 9.0 + 0.2
		add(G + "rocks-tall.glb", stones + Vector2(cos(a), sin(a)) * 6.5, _rf(0, TAU), _rf(2.6, 3.6), 0.0, 1.0)
	add(G + "altar-stone.glb", stones, 0.4, 2.4, 0.0, 1.3)
	altar_light = OmniLight3D.new()
	altar_light.position = Vector3(stones.x, 2.0, stones.y)
	altar_light.light_color = Color(0.4, 1.0, 0.65)
	altar_light.light_energy = 0.6
	altar_light.omni_range = 13.0
	root.add_child(altar_light)


func _walls() -> void:
	# niskie kamienne murki Nowej Anglii wzdłuż dróg i pól; ozdobne, nie blokują ruchu
	for s in ROADS:
		if s[2] > 5.0:
			continue
		var a: Vector2 = s[0]
		var b: Vector2 = s[1]
		var dir := (b - a).normalized()
		var nrm := Vector2(-dir.y, dir.x)
		var yaw := atan2(-dir.y, dir.x) # oś X modelu wzdłuż drogi
		var t := 0.0
		var run := 0
		while t < a.distance_to(b):
			for side: float in [-1.0, 1.0]:
				var p: Vector2 = a + dir * t + nrm * side * (s[2] * 0.5 + 1.9)
				if p.length() > 118.0 or GRAVES.grow(3.0).has_point(p) or p.distance_to(Vector2(0, 2)) < 6.0 or p.distance_to(Vector2(40, 10)) < 12.0:
					continue
				var near_other := false
				for o in ROADS: # bez murków w poprzek skrzyżowań
					if o != s and p.distance_to(Geometry2D.get_closest_point_to_segment(p, o[0], o[1])) < o[2] * 0.5 + 2.6:
						near_other = true
				if not near_other and rng.randf() < 0.72:
					add(G + ("stone-wall-damaged.glb" if rng.randf() < 0.3 else "stone-wall.glb"), p, yaw + (PI if side > 0 else 0.0), 1.5, 0.0, 0.0, Color(0.85, 0.85, 0.82))
			t += 1.5
			run += 1
	for rect in [CORN, WHEAT]:
		var x: float = rect.position.x
		while x < rect.end.x:
			if rng.randf() < 0.8:
				add(G + "stone-wall.glb", Vector2(x + 0.75, rect.position.y - 0.4), 0.0, 1.5)
			if rng.randf() < 0.8:
				add(G + "stone-wall.glb", Vector2(x + 0.75, rect.end.y + 0.4), PI, 1.5)
			x += 1.5


func _free(p: Vector2, cell := 3.0) -> bool:
	var k := Vector2i(floori(p.x / cell), floori(p.y / cell))
	if _taken.has(k):
		return false
	_taken[k] = true
	return true


func _nature() -> void:
	var dead := ["CommonTree_Dead_1.glb", "CommonTree_Dead_2.glb", "CommonTree_Dead_3.glb", "CommonTree_Dead_4.glb", "CommonTree_Dead_5.glb", "BirchTree_Dead_1.glb", "BirchTree_Dead_2.glb", "BirchTree_Dead_4.glb", "Willow_Dead_2.glb", "Willow_Dead_4.glb"]
	var leafy := ["PineTree_1.glb", "PineTree_2.glb", "PineTree_3.glb", "PineTree_4.glb", "PineTree_5.glb", "PineTree_Autumn_1.glb", "PineTree_Autumn_3.glb", "CommonTree_Autumn_1.glb", "CommonTree_Autumn_2.glb", "CommonTree_Autumn_4.glb", "BirchTree_Autumn_1.glb", "BirchTree_Autumn_3.glb", "CommonTree_2.glb"]
	for i in 5200:
		var p := Vector2(_rf(-1, 1), _rf(-1, 1)) * 128.0
		var d := p.length()
		if d > 128.0 or not _open(p):
			continue
		var dens := 0.035 + smoothstep(58.0, 96.0, d) * 0.9
		if rng.randf() > dens or not _free(p):
			continue
		if d > 66.0 and rng.randf() < 0.72:
			add(N + _pick(leafy), p, _rf(0, TAU), _rf(2.3, 3.4), 0.016, 0.55, Color(0.8, 0.78, 0.7))
		else:
			add(N + _pick(dead), p, _rf(0, TAU), _rf(2.0, 3.0), 0.01, 0.5, Color(0.7, 0.68, 0.66))
	for i in 420:
		var p := Vector2(_rf(-1, 1), _rf(-1, 1)) * 115.0
		if not _open(p) or not _free(p, 2.0):
			continue
		var k := rng.randf()
		if k < 0.3:
			var s := _rf(0.8, 2.2)
			add(N + ("Rock_Moss_%d.glb" if rng.randf() < 0.5 else "Rock_%d.glb") % rng.randi_range(1, 7), p, _rf(0, TAU), s, 0.0, 0.45 * s, Color(0.75, 0.75, 0.75))
		elif k < 0.62:
			add(N + _pick(["Bush_1.glb", "Bush_2.glb", "BushBerries_1.glb", "BushBerries_2.glb"]), p, _rf(0, TAU), _rf(1.1, 1.8), 0.05, 0.0, Color(0.75, 0.7, 0.6))
		elif k < 0.75:
			add(N + _pick(["TreeStump.glb", "TreeStump_Moss.glb", "WoodLog.glb", "WoodLog_Moss.glb"]), p, _rf(0, TAU), _rf(1.2, 1.8), 0.0, 0.55, Color(0.8, 0.8, 0.8))
		else:
			add(N + (_pick(["Plant_%d.glb"]) % rng.randi_range(1, 5)), p, _rf(0, TAU), _rf(1.0, 1.6), 0.1)
	for i in 9000:
		var p := Vector2(_rf(-1, 1), _rf(-1, 1)) * 112.0
		var z := zone(p)
		if z.r > 0.25 or z.g > 0.5:
			continue
		add(N + _pick(["Grass.glb", "Grass_2.glb", "Grass_Short.glb", "Grass_Short.glb"]), p, _rf(0, TAU), _rf(0.9, 1.7), 0.14, 0.0, Color(0.95, 1.0, 0.7) if rng.randf() < 0.7 else Color(1.3, 1.1, 0.6))


func _open(p: Vector2) -> bool:
	var z := zone(p)
	if z.r > 0.05 or z.g > 0.3 or z.b > 0.3:
		return false
	for c in CLEAR:
		if p.distance_to(c[0]) < c[1]:
			return false
	return true
