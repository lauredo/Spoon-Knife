class_name World
extends Node3D

## Base dos mapas: gerado por semente (todos os jogadores montam o mesmo) + dia e noite.
## Sozinha, esta classe é o Parque da Cidade. Os outros mapas (map_*.gd) trocam só o que é deles.

const HALF := Data.MAP_H + 37.0
const K := Data.MAP_H / 108.0      # as medidas nasceram num mapa de 216 m; o que é da borda acompanha
const DENSE := 1.7 * K * K         # e a mata também
var arenas: Array[Vector2] = []   # onde cada chefe aparece, um por noite
var chart: ImageTexture           # desenho do mapa visto de cima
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
var walls: Array[Rect2] = []     # paredes de verdade: seguram corpo e tiro
var _boxes: Dictionary = {}      # célula 4x4 -> [Rect2]
var _nav: AStarGrid2D
var _ph: Array[float] = [1.0, 0.0, 0.5, 46.0]   # curvas dos caminhos: mudam com a semente
var _spokes := 4
var soil := 0
var lamp_col := Color("ffc878")
var land := Color("4f8f4c")      # cor no minimapa
var lamp_range := 8.5
var night_k: float:
	get: return _k

static func make(id: String) -> World:
	return World.new() if id == "parque" else load("res://scripts/map_%s.gd" % id).new()

func build(seed_value: int, classic := false) -> void:
	_rng.seed = seed_value
	if not classic:   # o palco do menu usa sempre o mesmo desenho
		_ph = [_rng.randf() * TAU, _rng.randf() * TAU, _rng.randf() * TAU, _rng.randf_range(46.0, 58.0)]
		_spokes = _rng.randi_range(3, 5)
	_shape()
	_make_light()
	_place_pois()
	_make_ground()
	_populate()
	_make_chart()
	_make_nav()
	set_time(0.0, false, 0.0, 99.0)

## Ruas, quarteirões e linha do mar, antes de qualquer lugar ser marcado.
func _shape() -> void:
	pass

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
	_env.ssao_enabled = not Ui.touch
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
	if Ui.touch:
		set_look.call_deferred(Meta.look)

## Celular: três níveis de imagem. O texto e os botões ficam sempre nítidos; só o 3D muda.
func set_look(k: int) -> void:
	var v := get_viewport()
	v.scaling_3d_scale = [0.55, 0.72, 1.0][k]
	v.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][k]
	_sun.shadow_enabled = k > 0
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if k < 2 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	_sun.directional_shadow_max_distance = 38.0 if k < 2 else 48.0
	_env.glow_enabled = k == 2
	_env.ssao_enabled = false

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

func _ring_r(a: float) -> float:
	return _ph[3] + sin(a * 3.0 + _ph[0]) * 5.0 + sin(a * 7.0 + _ph[1]) * 1.6

## > 0 dentro da praça central
func _plaza_at(p: Vector2) -> float:
	return 7.5 - p.length()

## Onde dá para pôr alguma coisa (na praia, fora do mar)
func _dry(_p: Vector2, _gap := 0.0) -> bool:
	return true

func _ground_look(m: ShaderMaterial) -> void:
	m.set_shader_parameter("turn", _ph[2] - 0.5)

func _path_at(p: Vector2) -> float:
	var r := p.length()
	var a := atan2(p.y, p.x)
	var best := absf(r - _ring_r(a)) - 1.5
	var sq := pow(pow(p.x, 4.0) + pow(p.y, 4.0), 0.25)   # segunda volta, quadrada, perto da borda
	best = minf(best, absf(sq - 82.0 * K - sin(a * 5.0 + _ph[1]) * 3.0) - 1.5)
	for k in _spokes:
		var dir := Vector2.from_angle(TAU * k / _spokes + _ph[2])
		var along := p.dot(dir)
		if along > 0.0:
			var across := p.dot(dir.orthogonal()) - (sin(along * 0.09 + k) * 4.5 + sin(along * 0.21) * 1.2) * smoothstep(5.0, 20.0, along)
			best = minf(best, absf(across) - 1.6)
	return best   # < 0 = dentro do caminho

## Distância do centro num mapa quadrado
static func edge(p: Vector2) -> float:
	return maxf(absf(p.x), absf(p.y))

func _any(m: float) -> Vector2:
	return Vector2(_rng.randf_range(-m, m), _rng.randf_range(-m, m))

## Um ponto livre a até m do centro. want(p): condição extra.
func _spot(m: float, gap: float, path_gap: float, want := Callable()) -> Vector2:
	for t in 400:
		var p := _any(m)
		if p.length() < 15.0 or _path_at(p) < path_gap or not _dry(p, 6.0) or in_wall(p, 1.2) or _near_arena(p, gap):
			continue
		if want.is_valid() and not want.call(p):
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
	_find_arenas()
	for k in 3:
		_poi("gong", _gong_at(k), true, {"day": k + 1, "on": false})
	for k in 8:
		_poi("gate", _gate(k), true, {"n": k})
	for k in 8:
		_poi("lair", _spot(Data.MAP_H - 20.0, 22.0, 4.0, func(p: Vector2) -> bool: return away(p, "lair") > 40.0 and away(p, "gate") > 28.0), true, {"kind": 0})
	for k in 6:
		_poi("arsenal", _spot(Data.MAP_H - 18.0, 14.0, 3.0, func(p: Vector2) -> bool: return away(p, "arsenal") > 45.0 and away(p, "gate") > 18.0), true, {"size": k % 3, "tier": k % 3})
	# Perto das entradas os acampamentos são fracos; quanto mais para dentro, mais fortes
	var spots: Array[Vector2] = []
	for k in 32:
		var p := _spot(Data.MAP_H - 14.0, 17.0, 4.0, func(p: Vector2) -> bool: return away(p, "gate") > 14.0)
		if p != Vector2.INF:
			spots.append(p)
			_poi("camp", p, true)
	spots.sort_custom(func(a: Vector2, b: Vector2) -> bool: return away(a, "gate") < away(b, "gate"))
	var n := 0
	for q in pois:
		if q["t"] == "camp":
			var at := spots.find(q["p"])
			var size := 0 if at < 11 else (1 if at < 23 else 2)
			q.merge({"size": size, "ember": n % 3, "tier": size})
			n += 1
	for k in 6:
		_poi("totem", _spot(Data.MAP_H - 18.0, 14.0, 3.0), true, {"size": k % 3})
	for k in 5:
		var p := _spot(Data.MAP_H - 28.0, 13.0, 3.2, func(p: Vector2) -> bool: return away(p, "shop") > 50.0)
		if p == Vector2.INF:
			continue
		_poi("shop", p, true)
		_block(p, 1.0)
		for j in 3:
			_block(p + Vector2(-2.0 + j * 2.0, 0), 0.75)
			_poi("stall", p + Vector2(-1.8 + j * 1.8, 1.0), false, {"item": Data.roll_item(_rng, 0.35)})
	for k in 74:
		_poi("chest", _spot(Data.MAP_H - 8.0, 9.0, 0.8), false)
	for k in 185:
		_poi("bin", _spot(Data.MAP_H - 5.0, 6.5, 0.6), false)

## Distância até o lugar mais perto de um tipo
func away(p: Vector2, t: String) -> float:
	var best := 999.0
	for q in pois:
		if q["t"] == t:
			best = minf(best, p.distance_to(q["p"]))
	return best

func _near_arena(p: Vector2, gap: float) -> bool:
	for a in arenas:
		if p.distance_to(a) < (20.0 if gap > 12.0 else 10.0):
			return true
	return false

## Três clareiras longe uma da outra, cada uma numa região: todo dia a turma atravessa o mapa para uma área nova.
func _find_arenas() -> void:
	var apart := 125.0
	for t in 6000:
		if arenas.size() == 3:
			return
		var p := _any(Data.MAP_H - 44.0)
		apart = maxf(60.0, apart - 0.02)
		if p.length() < 45.0 or not _dry(p, 20.0):
			continue
		var ok := true
		for a in arenas:
			ok = ok and a.distance_to(p) > apart and (t > 3000 or region_of(a) != region_of(p))
		if ok:
			arenas.append(p)

func _gong_at(k: int) -> Vector2:
	return arenas[k] + Vector2(0, -6)

const SIDES := [Vector2(-1, -1), Vector2(0, -1), Vector2(1, -1), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), Vector2(-1, 1), Vector2(-1, 0)]
const SIDE_NAMES := ["noroeste", "norte", "nordeste", "leste", "sudeste", "sul", "sudoeste", "oeste"]

## Para que lado fica um ponto, visto de quem olha (índice de SIDE_NAMES).
static func side_of(v: Vector2) -> int:
	return posmod(roundi((v.angle() + PI * 0.75) / (PI / 4.0)), 8)

## As entradas do mapa: oito, em volta da borda, de preferência num caminho.
func _gate(k: int) -> Vector2:
	var p: Vector2 = SIDES[k] * (Data.MAP_H - 15.0)
	for t in 60:   # na praia, o norte é mar: anda para dentro até achar areia
		if _dry(p, 6.0):
			break
		p.y += 3.0
	var best := p
	var miss := INF
	for t in 240:
		var q := p + Vector2.from_angle(t * 2.4) * sqrt(t) * 1.3
		if edge(q) > Data.MAP_H - 7.0 or not _dry(q, 4.0) or in_wall(q, 1.6):
			continue
		var m := p.distance_to(q) + (0.0 if _path_at(q) < -0.4 else 14.0)
		if m < miss:
			miss = m
			best = q
	return best

## Imagem n x n pintada ponto a ponto, uma linha por tarefa: no celular isto era quase todo o tempo de carregar.
func _paint(n: int, col: Callable) -> Image:
	var rows: Array = []
	rows.resize(n)
	var job := WorkerThreadPool.add_group_task(func(y: int) -> void:
		var b := PackedByteArray()
		b.resize(n * 3)
		for x in n:
			var c: Color = col.call(x, y)
			b[x * 3] = c.r8
			b[x * 3 + 1] = c.g8
			b[x * 3 + 2] = c.b8
		rows[y] = b, n)
	WorkerThreadPool.wait_for_group_task_completion(job)
	var all := PackedByteArray()
	for b: PackedByteArray in rows:
		all.append_array(b)
	return Image.create_from_data(n, n, false, Image.FORMAT_RGB8, all)

func _make_ground() -> void:
	var n := int(HALF * 3.24)
	_splat = _paint(n, func(x: int, y: int) -> Color:
		var p := (Vector2(x + 0.5, y + 0.5) / n - Vector2(0.5, 0.5)) * HALF * 2.0
		return Color(clampf(0.5 - _path_at(p) * 0.6, 0.0, 1.0), clampf(0.5 + _plaza_at(p) * 0.6, 0.0, 1.0), 0.0))
	for q in pois:   # terra batida em volta das fogueiras e totens
		if not q["t"] in ["camp", "totem", "arsenal", "lair", "gong"]:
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
	m.set_shader_parameter("soil", soil)
	_ground_look(m)
	var pm := PlaneMesh.new()
	pm.size = Vector2(HALF, HALF) * 2.0
	add_child(MB.inst(pm, m, false))
	# Círculo verde no centro: aqui a vida volta
	var hm := ShaderMaterial.new()
	hm.shader = load("res://shaders/ring.gdshader")
	hm.set_shader_parameter("style", 5)
	hm.set_shader_parameter("t", 0.22)
	hm.set_shader_parameter("col", Color("7dff9a"))
	var hq := PlaneMesh.new()
	hq.size = Vector2.ONE * 11.0
	var hi := MB.inst(hq, hm, false)
	hi.position.y = 0.05
	add_child(hi)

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

## Parede retangular, alinhada aos eixos.
func _wall(w: Rect2) -> void:
	walls.append(w)
	var g := w.grow(2.2)
	for y in range(int(floor(g.position.y / 4.0)), int(floor(g.end.y / 4.0)) + 1):
		for x in range(int(floor(g.position.x / 4.0)), int(floor(g.end.x / 4.0)) + 1):
			var k := Vector2i(x, y)
			if not _boxes.has(k):
				_boxes[k] = []
			_boxes[k].append(w)

func in_wall(p: Vector2, grow := 0.0) -> bool:
	for w: Rect2 in _boxes.get(Vector2i((p / 4.0).floor()), []):
		if w.grow(grow).has_point(p):
			return true
	return false

func off_walls(p: Vector2, r: float) -> Vector2:
	for w: Rect2 in _boxes.get(Vector2i((p / 4.0).floor()), []):
		var g := w.grow(r)
		if not g.has_point(p):
			continue
		var l := p.x - g.position.x
		var rr := g.end.x - p.x
		var t := p.y - g.position.y
		var b := g.end.y - p.y
		var m := minf(minf(l, rr), minf(t, b))
		if m == l:
			p.x = g.position.x
		elif m == rr:
			p.x = g.end.x
		elif m == t:
			p.y = g.position.y
		else:
			p.y = g.end.y
	return p

## Caminho reto livre de paredes. body: meia largura de quem vai passar (0 = só o olhar).
func sees(a: Vector2, b: Vector2, body := 0.0) -> bool:
	if walls.is_empty():
		return true
	var n := ceili(a.distance_to(b) / 0.7)
	for k in range(1, n):
		var p := a.lerp(b, float(k) / n)
		# perto do alvo não conta: ele pode estar encostado na parede
		if in_wall(p, body if p.distance_to(b) > body + 0.6 else 0.0):
			return false
	return true

const NAV := int(Data.MAP_H * 0.5)
func _make_nav() -> void:
	if walls.is_empty():
		return
	_nav = AStarGrid2D.new()
	_nav.region = Rect2i(-NAV, -NAV, NAV * 2 + 1, NAV * 2 + 1)
	_nav.cell_size = Vector2(2, 2)
	_nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_nav.update()
	for w in walls:
		var g := w.grow(0.75)
		for y in range(maxi(-NAV, ceili(g.position.y / 2.0)), mini(NAV, floori(g.end.y / 2.0)) + 1):
			for x in range(maxi(-NAV, ceili(g.position.x / 2.0)), mini(NAV, floori(g.end.x / 2.0)) + 1):
				_nav.set_point_solid(Vector2i(x, y))

## Próximo passo para ir de a até b contornando os quarteirões.
func route(a: Vector2, b: Vector2, body := 0.35) -> Vector2:
	if _nav == null:
		return b
	var lo := Vector2i(-NAV, -NAV)
	var hi := Vector2i(NAV, NAV)
	var way := _nav.get_id_path(Vector2i((a / 2.0).round()).clamp(lo, hi), Vector2i((b / 2.0).round()).clamp(lo, hi), true)
	if way.size() < 2:
		return b
	var k := mini(4, way.size() - 1)
	while k > 1 and not sees(a, Vector2(way[k]) * 2.0, body):
		k -= 1
	return Vector2(way[k]) * 2.0

## Limite do mapa: a cerca (e, na praia, o mar).
func inside(p: Vector2, r: float) -> Vector2:
	var m := Data.MAP_H - r
	return p.clamp(Vector2(-m, -m), Vector2(m, m))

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
	if not walls.is_empty():
		p = off_walls(p, r)
	return inside(p, r)

## used só cresce: cada item entra uma vez num quadriculado de 4 m, e a busca olha só os vizinhos.
var _taken: Dictionary = {}
var _taken_n := 0
func _free(p: Vector2, r: float, used: Array[Vector3]) -> bool:
	while _taken_n < used.size():
		var u := used[_taken_n]
		_taken_n += 1
		for y in range(floori((u.y - u.z) / 4.0), floori((u.y + u.z) / 4.0) + 1):
			for x in range(floori((u.x - u.z) / 4.0), floori((u.x + u.z) / 4.0) + 1):
				var c := Vector2i(x, y)
				if not _taken.has(c):
					_taken[c] = []
				_taken[c].append(u)
	for y in range(floori((p.y - r) / 4.0), floori((p.y + r) / 4.0) + 1):
		for x in range(floori((p.x - r) / 4.0), floori((p.x + r) / 4.0) + 1):
			for u: Vector3 in _taken.get(Vector2i(x, y), []):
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
	if Ui.touch and not shadow:
		mi.visibility_range_end = 62.0   # capim e flor lá no fundo do menu: ninguém vê, e eram milhares
	add_child(mi)

func _xf(p: Vector2, s: float, yaw: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3.ONE * s), Vector3(p.x, 0, p.y))

var _where := Callable()   # filtro extra do espalhador
func _scatter(count: int, r: float, s0: float, s1: float, used: Array[Vector3], clear: float, block: float, max_r := Data.MAP_H + 6.0, region := -1) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	count = int(count * DENSE)
	for t in count * 30:
		if out.size() >= count:
			break
		var p := _any(max_r)
		if _plaza_at(p) > -3.5 or _path_at(p) < clear:
			continue
		if region >= 0 and (region_of(p) != region or _wood.get_noise_2dv(p) < 0.02):
			continue   # matas fechadas com campo aberto entre elas
		if not _free(p, r, used) or not _dry(p, r) or in_wall(p, r):
			continue
		if _where.is_valid() and not _where.call(p):
			continue
		if absf(edge(p) - Data.MAP_H) < r + 0.8:
			continue
		var s := _rng.randf_range(s0, s1)
		used.append(Vector3(p.x, p.y, r * s))
		if block > 0.0 and edge(p) < Data.MAP_H:
			_block(p, block * s)
		out.append(_xf(p, s, _rng.randf() * TAU))
	return out

## 0 cerejeiras, 1 outono, 2 pinheiral, 3 bosque verde
func region_of(p: Vector2) -> int:
	return posmod(int(floor((atan2(p.y, p.x) + _ph[2] - 0.5 + sin(p.length() * 0.07) * 0.25) / (TAU / 4.0))), 4)

func _keep_out() -> Array[Vector3]:
	var used: Array[Vector3] = []
	for q in pois:
		used.append(Vector3(q["p"].x, q["p"].y, {"camp": 7.0, "totem": 5.0, "arsenal": 5.5, "shop": 5.0, "gong": 3.2, "gate": 4.5, "lair": 7.5, "chest": 1.8, "bin": 1.0, "stall": 1.0}[q["t"]]))
		if q["t"] == "arsenal":
			_block(q["p"], 1.2)
		elif q["t"] == "gong":
			_block(q["p"], 1.5)
	for a in arenas:
		used.append(Vector3(a.x, a.y, 9.0))
	return used

## Um por um dos materiais que acendem à noite / somem na frente do jogador
func _lit(width := 0.03) -> ShaderMaterial:
	var m := MB.toon(width)
	_mats.append(m)
	return m

func _see_through(width: float, sway: float, size := 1.0, glows := false) -> ShaderMaterial:
	var m := MB.toon(width, sway)
	for x: ShaderMaterial in [m, m.next_pass]:
		x.set_shader_parameter("see_through", true)
		x.set_shader_parameter("fade_size", size)
		_fade_mats.append(x)
	if glows:
		_mats.append(m)
	return m

## Peças em volta da borda. skip(p) diz onde não pôr.
func _rim(mesh: Mesh, mat: Material, skip := Callable()) -> void:
	var out: Array[Transform3D] = []
	for q: Array in _around(0.4, 1.95):
		if not skip.is_valid() or not skip.call(q[0]):
			out.append(_xf(q[0], 1.0, q[1] + PI))
	_multi(mesh, out, mat)

## Pontos em volta do quadrado, a off da borda: [lugar, giro para olhar para dentro]
func _around(off: float, step: float) -> Array:
	var out: Array = []
	var m := Data.MAP_H + off
	var n := int(m * 2.0 / step)
	for side in 4:
		var dir := Vector2.from_angle(side * PI / 2.0)
		for k in n:
			out.append([dir * m + dir.orthogonal() * ((k + 0.5) / n * 2.0 - 1.0) * m, atan2(-dir.x, -dir.y)])
	return out

func _houses(mat: Material, skip := Callable()) -> void:
	var houses: Array = [[], [], [], []]
	for q: Array in _around(12.5, 10.4):
		var p: Vector2 = q[0] + _any(1.8)
		if not skip.is_valid() or not skip.call(p):
			houses[_rng.randi() % 4].append(_xf(p, _rng.randf_range(0.95, 1.2), q[1]))
	for v in 4:
		var xs: Array[Transform3D] = []
		xs.assign(houses[v])
		_multi(Models.house(v), xs, mat)

func _populate() -> void:
	var used := _keep_out()
	_wood.seed = int(_rng.seed) % 9999
	_wood.frequency = 0.035
	var lit := _lit()
	var leafy := _see_through(0.045, 1.0)
	var soft := MB.toon(0.03, 0.8)
	var plain := MB.toon(0.03)
	var bare := MB.toon(0.0, 2.2)

	_multi(Models.fountain(), [_xf(Vector2.ZERO, 1.0, 0.4)], plain)
	_block(Vector2.ZERO, 2.3)

	# Postes na praça e no anel, com luz de verdade
	var lamps: Array[Transform3D] = []
	for k in 4:
		lamps.append(_lamp(Vector2.from_angle(TAU * k / 4.0 + _ph[2] + PI / 4.0) * 8.6, used))
	for k in 20:
		var a := TAU * k / 20.0 + 0.1
		lamps.append(_lamp(Vector2.from_angle(a) * (_ring_r(a) + 2.6), used))
	for q in pois:   # e um em cada entrada
		if q["t"] == "gate":
			lamps.append(_lamp(q["p"] + Vector2(3.4, -1.0), used))
	_multi(Models.lamp(), lamps, lit)

	var benches: Array[Transform3D] = []
	for k in 14:
		var a := TAU * k / 14.0 + 0.3
		var p := Vector2.from_angle(a) * (_ring_r(a) - 3.6)
		if _path_at(p) > 0.3 and _free(p, 1.0, used):
			used.append(Vector3(p.x, p.y, 1.3))
			benches.append(_xf(p, 1.0, atan2(p.x, p.y)))
			_block(p, 0.75)
	_multi(Models.bench(), benches, plain)

	# Cada região tem a sua mata; árvores soltas quebram os campos
	for region in 4:
		var mesh: ArrayMesh = [Models.tree(3), Models.tree(2), Models.pine(), Models.tree(0)][region]
		_multi(mesh, _scatter(85, 1.25, 0.85, 1.35, used, 1.0, 0.32, Data.MAP_H - 10.0, region), leafy)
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
	_rim(Models.fence(), plain)
	_houses(lit)

func _patches(n: int, each: int) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for k in int(n * DENSE):
		var c := _any(Data.MAP_H + 3.0)
		for j in each:
			var p := c + Vector2(_rng.randfn(0, 1.4), _rng.randfn(0, 1.4))
			if _path_at(p) > 0.5 and _plaza_at(p) < -1.1 and not in_wall(p, 0.4) and (not _where.is_valid() or _where.call(p)):
				out.append(_xf(p, _rng.randf_range(0.8, 1.5), _rng.randf() * TAU))
	return out

func _lamp(p: Vector2, used: Array[Vector3]) -> Transform3D:
	used.append(Vector3(p.x, p.y, 0.9))
	_block(p, 0.24)
	var l := OmniLight3D.new()
	l.position = Vector3(p.x, 2.9, p.y)
	l.light_color = lamp_col
	l.omni_range = lamp_range
	l.omni_attenuation = 1.1
	l.light_energy = 0.0
	add_child(l)
	_lamps.append(l)
	return _xf(p, 1.0, 0.0)

# ── Mapa visto de cima ──────────────────────────────────────────────────────

## Cor do chão no mapa: caminhos, praça e o que mais cada lugar tiver.
func _chart_col(p: Vector2) -> Color:
	return land.lerp([Color("c98f9c"), Color("c9a04a"), Color("3f7f7a"), Color("4f8f4c")][region_of(p)], 0.35) if soil == 0 else land

func _make_chart() -> void:
	var n := int(Data.MAP_H * 3.0)   # 1,5 ponto por metro
	var k := n / (Data.MAP_H * 2.0)
	var sn := _splat.get_width()
	var way := land.lightened(0.45) if soil != 1 else Color("4a4858")
	var square := land.lightened(0.62)
	var dirt := land.darkened(0.30)
	var im := _paint(n, func(x: int, y: int) -> Color:
		var p := Vector2(x + 0.5, y + 0.5) / k - Vector2.ONE * Data.MAP_H
		var s := _splat.get_pixelv(Vector2i((p / (HALF * 2.0) + Vector2(0.5, 0.5)) * sn))
		return square if s.g > 0.5 else (way if s.r > 0.5 else (dirt if s.b > 0.5 else _chart_col(p))))
	var tree := land.darkened(0.28)
	for cell: Array in obstacles.values():
		for o: Vector3 in cell:
			var q := Vector2i(((Vector2(o.x, o.y) + Vector2.ONE * Data.MAP_H) * k).round())
			im.fill_rect(Rect2i(q - Vector2i.ONE, Vector2i(2, 2)), tree)
	for w in walls:
		if w.size.x * w.size.y > 7.0:
			var a := Vector2i(((w.position + Vector2.ONE * Data.MAP_H) * k).round())
			im.fill_rect(Rect2i(a, Vector2i((w.size * k).round()).max(Vector2i(2, 2))), land.darkened(0.48))
	im.generate_mipmaps()
	chart = ImageTexture.create_from_image(im)
