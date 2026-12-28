class_name World
extends Node3D

## O Parque da Cidade: gerado por semente (todos os jogadores montam o mesmo) + dia e noite.

const HALF := 125.0
var obstacles: Dictionary = {}   # célula 4x4 -> [Vector3(x, z, raio)]
var pois: Array[Dictionary] = []   # fogueiras, baús, lixeiras, totens e loja: iguais em todas as máquinas
var _rng := RandomNumberGenerator.new()
var _mats: Array[ShaderMaterial] = []      # materiais com partes que acendem à noite
var _fade_mats: Array[ShaderMaterial] = []
var _lamps: Array[OmniLight3D] = []
var _sun: DirectionalLight3D
var _env: Environment
var _k := 0.0          # 0 = dia, 1 = noite (suavizado)
var _blood := 0.0
var _splat: Image
var _wood := FastNoiseLite.new()
var night_k: float:
	get: return _k

func build(seed_value: int) -> void:
	_rng.seed = seed_value
	_make_light()
	_place_pois()
	_make_ground()
	_populate()
	set_time(0.0, false, 0.0, 99.0)

# ── Luz ─────────────────────────────────────────────────────────────────────

func _make_light() -> void:
	_sun = DirectionalLight3D.new()
	_sun.shadow_enabled = true
	_sun.shadow_blur = 1.2
	_sun.shadow_normal_bias = 1.2
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	_sun.directional_shadow_max_distance = 48.0
	add_child(_sun)
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.tonemap_white = 1.6
	_env.glow_enabled = true
	_env.glow_intensity = 0.55
	_env.glow_bloom = 0.04
	_env.glow_hdr_threshold = 1.05
	_env.ssao_enabled = true
	_env.ssao_radius = 1.1
	_env.ssao_intensity = 2.2
	_env.fog_enabled = true
	_env.fog_density = 0.0012
	_env.adjustment_enabled = true
	_env.adjustment_saturation = 1.22
	_env.adjustment_contrast = 1.08
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)

## frac = quanto da fase já passou (0..1). Entardecer e amanhecer são transições suaves.
func set_time(frac: float, night: bool, blood: float, d: float) -> void:
	var goal := 1.0 if night else smoothstep(0.86, 1.0, frac) * 0.45
	_k = lerpf(_k, goal, 1.0 - exp(-1.3 * d))
	_blood = lerpf(_blood, blood if night else 0.0, 1.0 - exp(-1.0 * d))
	var dusk := clampf(1.0 - absf(_k - 0.42) / 0.42, 0.0, 1.0)
	var day_c := Color("fff0d2")
	var night_c := Color("8ea6ff").lerp(Color("ff6b62"), _blood * 0.75)
	var c := day_c.lerp(night_c, _k).lerp(Color("ff9a55"), dusk * 0.65)
	_sun.light_color = c
	_sun.light_energy = lerpf(0.92, 0.46, _k)
	_sun.rotation_degrees = Vector3(lerpf(-56.0, -48.0, _k), lerpf(-38.0, 34.0, _k), 0)
	_env.ambient_light_color = Color("b9cdf5").lerp(Color("4a55a8").lerp(Color("8a3a5c"), _blood * 0.7), _k)
	_env.ambient_light_energy = lerpf(0.34, 0.50, _k)
	var sky := Color("a9d8e8").lerp(Color("141a3d").lerp(Color("3a1026"), _blood), _k)
	_env.background_color = sky
	_env.fog_light_color = sky
	var g := smoothstep(0.3, 0.8, _k)
	for m in _mats:
		m.set_shader_parameter("glow", g)
	for l in _lamps:
		l.light_energy = g * 3.0
		l.visible = g > 0.01

func set_hero(p: Vector3) -> void:
	for m in _fade_mats:
		m.set_shader_parameter("hero", p)

# ── Chão ────────────────────────────────────────────────────────────────────

func _path_at(p: Vector2) -> float:
	var r := p.length()
	var a := atan2(p.y, p.x)
	var best := absf(r - (46.0 + sin(a * 3.0 + 1.0) * 5.0 + sin(a * 7.0) * 1.6)) - 1.5
	for k in 4:
		var dir := Vector2.from_angle(TAU * k / 4.0 + 0.5)
		var along := p.dot(dir)
		if along > 0.0:
			var across := p.dot(dir.orthogonal()) - (sin(along * 0.09 + k) * 4.5 + sin(along * 0.21) * 1.2) * smoothstep(5.0, 20.0, along)
			best = minf(best, absf(across) - 1.6)
	return best   # < 0 = dentro do caminho

func _spot(r0: float, r1: float, gap: float, path_gap: float) -> Vector2:
	for t in 300:
		var p := Vector2.from_angle(_rng.randf() * TAU) * sqrt(_rng.randf_range(r0 * r0, r1 * r1))
		if _path_at(p) < path_gap:
			continue
		var ok := true
		for q in pois:
			if p.distance_to(q["p"]) < gap * (1.0 if q["big"] else 0.3) + (3.0 if q["big"] else 0.0):
				ok = false
				break
		if ok:
			return p
	return Vector2.INF

func _poi(t: String, p: Vector2, big: bool, extra := {}) -> void:
	if p == Vector2.INF:
		return
	var d := {"id": pois.size(), "t": t, "p": p, "big": big, "on": true}
	d.merge(extra)
	pois.append(d)

## Primeiro os lugares, depois a mata em volta: por isso toda clareira tem um motivo.
func _place_pois() -> void:
	for k in 13:
		var r0 := 20.0 if k < 4 else (38.0 if k < 9 else 62.0)
		var size := 0 if k < 4 else (1 if k < 9 else 2)
		_poi("camp", _spot(r0, r0 + 20.0, 19.0, 4.0), true, {"size": size, "ember": k % 3, "tier": size})
	for k in 3:
		_poi("totem", _spot(28.0 + k * 14.0, 46.0 + k * 14.0, 15.0, 3.0), true, {"size": k})
	for k in 2:
		var p := _spot(16.0 + k * 34.0, 28.0 + k * 34.0, 14.0, 3.2)
		if p == Vector2.INF:
			continue
		_poi("shop", p, true)
		_block(p, 1.0)
		for j in 3:
			_block(p + Vector2(-2.0 + j * 2.0, 0), 0.75)
			_poi("stall", p + Vector2(-1.8 + j * 1.8, 1.0), false, {"item": Data.roll_item(_rng, 0.35)})
	for k in 24:
		_poi("chest", _spot(12.0, 84.0, 9.0, 0.8), false)
	for k in 64:
		_poi("bin", _spot(11.0, 88.0, 6.5, 0.6), false)

func _make_ground() -> void:
	var n := 420
	_splat = Image.create(n, n, false, Image.FORMAT_RGB8)
	for y in n:
		for x in n:
			var p := (Vector2(x + 0.5, y + 0.5) / n - Vector2(0.5, 0.5)) * HALF * 2.0
			_splat.set_pixel(x, y, Color(
				clampf(0.5 - _path_at(p) * 0.6, 0.0, 1.0),
				clampf(0.5 + (7.5 - p.length()) * 0.6, 0.0, 1.0), 0.0))
	for q in pois:   # terra batida em volta das fogueiras e totens
		if q["t"] != "camp" and q["t"] != "totem":
			continue
		var px := Vector2i(((q["p"] / (HALF * 2.0) + Vector2(0.5, 0.5)) * n).round())
		var reach := 14
		for y in range(px.y - reach, px.y + reach + 1):
			for x in range(px.x - reach, px.x + reach + 1):
				var p := (Vector2(x + 0.5, y + 0.5) / n - Vector2(0.5, 0.5)) * HALF * 2.0
				var c := _splat.get_pixel(x, y)
				c.b = maxf(c.b, clampf(0.5 + (4.6 - p.distance_to(q["p"])) * 0.4, 0.0, 1.0))
				_splat.set_pixel(x, y, c)
	var fn := FastNoiseLite.new()
	fn.seed = int(_rng.seed) % 100000
	fn.frequency = 0.012
	var nt := NoiseTexture2D.new()
	nt.width = 256
	nt.height = 256
	nt.seamless = true
	nt.noise = fn
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/ground.gdshader")
	m.set_shader_parameter("splat", ImageTexture.create_from_image(_splat))
	m.set_shader_parameter("noise", nt)
	m.set_shader_parameter("half_size", HALF)
	var pm := PlaneMesh.new()
	pm.size = Vector2(HALF, HALF) * 2.0
	add_child(MB.inst(pm, m, false))

# ── Objetos ─────────────────────────────────────────────────────────────────

func _block(p: Vector2, r: float) -> void:
	var o := Vector3(p.x, p.y, r)
	var c0 := Vector2i(((p - Vector2.ONE * (r + 1.0)) / 4.0).floor())
	var c1 := Vector2i(((p + Vector2.ONE * (r + 1.0)) / 4.0).floor())
	for y in range(c0.y, c1.y + 1):
		for x in range(c0.x, c1.x + 1):
			var k := Vector2i(x, y)
			if not obstacles.has(k):
				obstacles[k] = []
			obstacles[k].append(o)

## Empurra um círculo para fora dos obstáculos e para dentro da cerca.
func resolve(p: Vector2, r: float) -> Vector2:
	var k := Vector2i((p / 4.0).floor())
	if obstacles.has(k):
		for o: Vector3 in obstacles[k]:
			var v := p - Vector2(o.x, o.y)
			var m := o.z + r
			var l := v.length()
			if l < m:
				p = Vector2(o.x, o.y) + (v / l if l > 0.001 else Vector2.RIGHT) * m
	return p.limit_length(Data.ARENA_R - r)

func _free(p: Vector2, r: float, used: Array[Vector3]) -> bool:
	for u in used:
		if Vector2(u.x, u.y).distance_to(p) < u.z + r:
			return false
	return true

## Um lote por bloco de 40 m: o que está fora da câmera nem é desenhado.
func _multi(mesh: Mesh, all: Array[Transform3D], mat: Material, shadow := true) -> void:
	var cells: Dictionary = {}
	for t in all:
		var c := Vector2i((Vector2(t.origin.x, t.origin.z) / 40.0).floor())
		if not cells.has(c):
			cells[c] = []
		cells[c].append(t)
	for c: Vector2i in cells:
		_batch(mesh, cells[c], mat, shadow)

func _batch(mesh: Mesh, xfs: Array, mat: Material, shadow: bool) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for k in xfs.size():
		mm.set_instance_transform(k, xfs[k])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _xf(p: Vector2, s: float, yaw: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3.ONE * s), Vector3(p.x, 0, p.y))

func _scatter(count: int, r: float, s0: float, s1: float, used: Array[Vector3], clear: float, block: float, max_r := 98.0, region := -1) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for t in count * 30:
		if out.size() >= count:
			break
		var p := Vector2.from_angle(_rng.randf() * TAU) * sqrt(_rng.randf()) * max_r
		if p.length() < 11.0 or _path_at(p) < clear:
			continue
		if region >= 0 and (region_of(p) != region or _wood.get_noise_2dv(p) < 0.02):
			continue   # matas fechadas com campo aberto entre elas
		if not _free(p, r, used):
			continue
		if absf(p.length() - Data.ARENA_R) < r + 0.8:
			continue
		var s := _rng.randf_range(s0, s1)
		used.append(Vector3(p.x, p.y, r * s))
		if block > 0.0 and p.length() < Data.ARENA_R:
			_block(p, block * s)
		out.append(_xf(p, s, _rng.randf() * TAU))
	return out

## 0 cerejeiras, 1 outono, 2 pinheiral, 3 bosque verde
func region_of(p: Vector2) -> int:
	return posmod(int(floor((atan2(p.y, p.x) + sin(p.length() * 0.07) * 0.25) / (TAU / 4.0))), 4)

func _populate() -> void:
	var used: Array[Vector3] = []
	for q in pois:
		used.append(Vector3(q["p"].x, q["p"].y, {"camp": 7.0, "totem": 5.0, "shop": 5.0, "chest": 1.8, "bin": 1.0, "stall": 1.0}[q["t"]]))
	_wood.seed = int(_rng.seed) % 9999
	_wood.frequency = 0.035
	var lit := MB.toon(0.03)
	_mats.append(lit)
	var leafy := MB.toon(0.045, 1.0)
	for m: ShaderMaterial in [leafy, leafy.next_pass]:
		m.set_shader_parameter("see_through", true)
		_fade_mats.append(m)
	var soft := MB.toon(0.03, 0.8)
	var plain := MB.toon(0.03)
	var bare := MB.toon(0.0, 2.2)

	_multi(Models.fountain(), [_xf(Vector2.ZERO, 1.0, 0.4)], plain)
	_block(Vector2.ZERO, 2.3)

	# Postes na praça e no anel, com luz de verdade
	var lamps: Array[Transform3D] = []
	for k in 4:
		lamps.append(_lamp(Vector2.from_angle(TAU * k / 4.0 + 0.5 + PI / 4.0) * 8.6, used))
	for k in 16:
		var a := TAU * k / 16.0 + 0.1
		lamps.append(_lamp(Vector2.from_angle(a) * (48.6 + sin(a * 3.0 + 1.0) * 5.0 + sin(a * 7.0) * 1.6), used))
	_multi(Models.lamp(), lamps, lit)

	var benches: Array[Transform3D] = []
	for k in 14:
		var a := TAU * k / 14.0 + 0.3
		var p := Vector2.from_angle(a) * (42.4 + sin(a * 3.0 + 1.0) * 5.0 + sin(a * 7.0) * 1.6)
		if _path_at(p) > 0.3 and _free(p, 1.0, used):
			used.append(Vector3(p.x, p.y, 1.3))
			benches.append(_xf(p, 1.0, atan2(p.x, p.y)))
			_block(p, 0.75)
	_multi(Models.bench(), benches, plain)

	# Cada região tem a sua mata; árvores soltas quebram os campos
	for region in 4:
		var mesh: ArrayMesh = [Models.tree(3), Models.tree(2), Models.pine(), Models.tree(0)][region]
		_multi(mesh, _scatter(85, 1.25, 0.85, 1.35, used, 1.0, 0.32, 98.0, region), leafy)
	for v in 2:
		_multi(Models.tree(v), _scatter(26, 1.35, 0.9, 1.3, used, 1.2, 0.32), leafy)
	_multi(Models.pine(), _scatter(20, 1.1, 0.9, 1.3, used, 1.0, 0.30), leafy)
	for v in 2:
		_multi(Models.bush(v), _scatter(95, 0.7, 0.8, 1.3, used, 0.4, 0.0), soft)
	_multi(Models.rock_mesh(), _scatter(75, 0.7, 0.7, 1.7, used, 0.3, 0.55), plain)

	for c: Color in [Color("ffffff"), Color("ff8fb0"), Color("ffd257"), Color("9d8bff")]:
		_multi(Models.flower(c), _patches(17, 14), bare, false)
	_multi(Models.tuft(), _patches(330, 9), bare, false)

	# Cerca e a cidade em volta
	var posts: Array[Transform3D] = []
	var nposts := int(TAU * (Data.ARENA_R + 0.4) / 1.95)
	for k in nposts:
		var a := TAU * k / nposts
		posts.append(_xf(Vector2.from_angle(a) * (Data.ARENA_R + 0.4), 1.0, -a + PI / 2.0))
	_multi(Models.fence(), posts, plain)
	var houses: Array = [[], [], [], []]
	for k in 62:
		var a := TAU * k / 62.0 + _rng.randf_range(-0.03, 0.03)
		var p := Vector2.from_angle(a) * _rng.randf_range(103.0, 107.0)
		houses[_rng.randi() % 4].append(_xf(p, _rng.randf_range(0.95, 1.2), atan2(-p.x, -p.y)))
	for v in 4:
		var xs: Array[Transform3D] = []
		xs.assign(houses[v])
		_multi(Models.house(v), xs, lit)

func _patches(n: int, each: int) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for k in n:
		var c := Vector2.from_angle(_rng.randf() * TAU) * sqrt(_rng.randf()) * 95.0
		for j in each:
			var p := c + Vector2(_rng.randfn(0, 1.4), _rng.randfn(0, 1.4))
			if _path_at(p) > 0.5 and p.length() > 8.6:
				out.append(_xf(p, _rng.randf_range(0.8, 1.5), _rng.randf() * TAU))
	return out

func _lamp(p: Vector2, used: Array[Vector3]) -> Transform3D:
	used.append(Vector3(p.x, p.y, 0.9))
	_block(p, 0.24)
	var l := OmniLight3D.new()
	l.position = Vector3(p.x, 2.9, p.y)
	l.light_color = Color("ffc878")
	l.omni_range = 8.5
	l.omni_attenuation = 1.1
	l.light_energy = 0.0
	add_child(l)
	_lamps.append(l)
	return _xf(p, 1.0, 0.0)
