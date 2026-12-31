class_name Fx
extends Node3D

## Fumacinhas, números de dano e marcas no chão. Tudo em lotes reaproveitados: nada é criado
## por golpe, então uma explosão no meio de 200 bichos não engasga.

const MAX_PUFFS := 420
const MAX_NUM := 48
const MAX_SEGS := 900   # pedacinhos de raio (cada faísca tem núcleo branco e brilho em volta)
const BOLT_GLOW := Color(0.28, 0.58, 1.0)   # azul elétrico
const BOLT_CORE := Color(0.92, 0.97, 1.0)
const BOLT_GOLD := Color(1.0, 0.92, 0.45)   # pitada dourada do Trovão

var _mm: MultiMesh
var _p: Array[Dictionary] = []
var _nums: Array[Label3D] = []
var _num_t: PackedFloat32Array = []
var _num_i := 0
var _rings: Array[Dictionary] = []
var _beams: Array[Dictionary] = []   # miras laser: {n, at, t}
var _glows: Array[Dictionary] = []   # chão que solta brasa: {p, r, c, t}
var _seg_mm: MultiMesh
var _bolts: Array[Dictionary] = []   # raios curtos: {pts, t, l, c, w}

func _ready() -> void:
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.mesh = Models.puff()
	_mm.instance_count = MAX_PUFFS
	_mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = _mm
	mi.material_override = MB.toon(0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-200, -5, -200), Vector3(400, 30, 400))
	add_child(mi)
	_seg_mm = MultiMesh.new()
	_seg_mm.transform_format = MultiMesh.TRANSFORM_3D
	_seg_mm.use_colors = true
	var seg := BoxMesh.new()
	seg.size = Vector3.ONE
	_seg_mm.mesh = seg
	_seg_mm.instance_count = MAX_SEGS
	_seg_mm.visible_instance_count = 0
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.vertex_color_use_as_albedo = true
	sm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	sm.cull_mode = BaseMaterial3D.CULL_DISABLED
	var si := MultiMeshInstance3D.new()
	si.multimesh = _seg_mm
	si.material_override = sm
	si.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	si.custom_aabb = AABB(Vector3(-200, -5, -200), Vector3(400, 30, 400))
	add_child(si)
	for k in MAX_NUM:
		var l := Label3D.new()
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		l.outline_size = 16
		l.font_size = 56
		l.pixel_size = 0.0085
		l.font = Ui.font()
		l.visible = false
		add_child(l)
		_nums.append(l)
		_num_t.append(0.0)

func puffs(p: Vector3, n: int, col: Color, power := 3.0, size := 0.22, glow := false) -> void:
	for k in n:
		if _p.size() >= MAX_PUFFS:
			return
		var a := randf() * TAU
		var c := col.lightened(randf() * 0.25)
		c.a = 0.0 if glow else 1.0
		_p.append({"p": p + Vector3(randf_range(-0.2, 0.2), randf_range(0, 0.3), randf_range(-0.2, 0.2)),
			"v": Vector3(cos(a), randf_range(0.4, 1.5), sin(a)) * power * randf_range(0.4, 1.0),
			"t": 0.0, "l": randf_range(0.30, 0.60), "s": size * randf_range(0.6, 1.3), "c": c})

func number(p: Vector2, v: int, crit: bool) -> void:
	var l := _nums[_num_i]
	_num_t[_num_i] = 0.55
	_num_i = (_num_i + 1) % MAX_NUM
	l.visible = true
	l.text = str(v) + ("!" if crit else "")
	l.modulate = Color("ffd23f") if crit else Color.WHITE
	l.scale = Vector3.ONE * (1.45 if crit else 0.95)
	l.position = Vector3(p.x + randf_range(-0.3, 0.3), 1.5, p.y)

func ring(p: Vector2, r: float, col: Color, style := 0, time := 0.4, size := Vector2.ZERO, yaw := 0.0) -> Dictionary:
	var q := PlaneMesh.new()
	q.size = size if style == 2 or style == 14 else Vector2.ONE * r * 2.0
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/ring.gdshader")
	m.set_shader_parameter("style", style)
	m.set_shader_parameter("col", col)
	var mi := MB.inst(q, m, false)
	mi.position = Vector3(p.x, 0.07 + _rings.size() * 0.002, p.y)
	mi.rotation.y = yaw
	add_child(mi)
	_rings.append({"n": mi, "m": m, "t": 0.0, "l": time})
	return _rings[-1]   # quem precisar apagar antes da hora põe t = l

func _process(d: float) -> void:
	_tick_more(d)
	_tick_bolts(d)
	var n := 0
	var k := 0
	while k < _p.size():
		var q := _p[k]
		q["t"] += d
		if q["t"] >= q["l"]:
			_p[k] = _p[-1]
			_p.pop_back()
			continue
		var v: Vector3 = q["v"]
		v = v * exp(-4.0 * d) + Vector3(0, -2.5 * d, 0)
		q["v"] = v
		q["p"] += v * d
		var f: float = q["t"] / q["l"]
		var s: float = q["s"] * (1.0 - f * f) * minf(1.0, 0.5 + f * 4.0)
		_mm.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3.ONE * maxf(s, 0.001)), q["p"]))
		_mm.set_instance_color(n, q["c"])
		n += 1
		k += 1
	_mm.visible_instance_count = n
	for j in MAX_NUM:
		if _num_t[j] > 0.0:
			_num_t[j] -= d
			_nums[j].position.y += d * 2.0
			_nums[j].modulate.a = clampf(_num_t[j] * 4.0, 0.0, 1.0)
			_nums[j].outline_modulate.a = _nums[j].modulate.a
			if _num_t[j] <= 0.0:
				_nums[j].visible = false
	for j in range(_rings.size() - 1, -1, -1):
		var g := _rings[j]
		g["t"] += d / float(g["l"])
		if g["t"] >= 1.0:
			g["n"].queue_free()
			_rings.remove_at(j)
		else:
			g["m"].set_shader_parameter("t", g["t"])
			if g.has("r1"):   # cerco fechando
				g["n"].scale = Vector3.ONE * lerpf(1.0, g["r1"], g["t"])
			if g.has("who") and is_instance_valid(g["who"]):
				g["n"].position.x = g["who"].position.x
				g["n"].position.z = g["who"].position.z

## O último anel passa a andar com alguém / a apontar para um lado.
func follow(who: Node3D) -> void:
	_rings[-1]["who"] = who

func aim_last(dir: Vector2) -> void:
	_rings[-1]["m"].set_shader_parameter("ang0", dir.angle())

func gust(p: Vector2, r: float, time: float, pull: bool) -> void:
	ring(p, r, Color("ff9a6a") if pull else Color("e4f2ff"), 11 if pull else 12, time)

func embers(p: Vector2, r: float, col: Color, time: float) -> void:
	_glows.append({"p": p, "r": r, "c": col, "t": time, "edge": false})

func siege(p: Vector2, r0: float, r1: float, time: float) -> void:
	ring(p, r0 / 0.93, Color("ff7a2e"), 10, time)
	_rings[-1]["r1"] = r1 / r0
	_glows.append({"p": p, "r": r0, "r1": r1, "l": time, "c": Color("ff8a2e"), "t": time, "edge": true})

## Mira que segue: at devolve [de, para] a cada quadro.
func laser(at: Callable, time: float) -> void:
	var q := PlaneMesh.new()
	q.size = Vector2.ONE
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1.0, 0.15, 0.12, 0.8)
	m.no_depth_test = true
	var mi := MB.inst(q, m, false)
	mi.visible = false
	add_child(mi)
	_beams.append({"n": mi, "at": at, "t": time})

## Parede de água com uma passagem, andando até o fim do caminho.
func wave(p: Vector2, dir: Vector2, half: float, gap: float, hole: float, speed: float, dist: float) -> void:
	var root := Node3D.new()
	var side := dir.orthogonal()
	root.position = Vector3(p.x, 0, p.y)
	root.rotation.y = -side.angle()
	add_child(root)
	for s: Array in [[-half, gap - hole], [gap + hole, half]]:
		var ln: float = s[1] - s[0]
		if ln < 0.5:
			continue
		var b := MB.new()
		b.cyl(Vector3(0, 0.35, 0), 0.85, 0.85, ln, Color(0.24, 0.62, 0.86, 0.75), Vector3(0, 0, 90), 14)
		b.cyl(Vector3(0, 1.10, 0), 0.32, 0.32, ln * 0.98, Color(0.94, 0.99, 1.0, 0.7), Vector3(0, 0, 90), 10)
		for k in int(ln / 1.1):
			b.ball(Vector3(-ln * 0.5 + 0.55 + k * 1.1, 1.05 + (k % 3) * 0.12, 0.15 * (k % 2)), Vector3(0.42, 0.34, 0.42), Color(1, 1, 1, 0.8))
		var mi := MB.inst(b.build(), MB.toon(0.0), true)
		mi.position.x = (s[0] + s[1]) * 0.5
		root.add_child(mi)
	var to := p + dir * dist
	root.scale.y = 0.1
	var tw := root.create_tween()
	tw.tween_property(root, "position", Vector3(to.x, 0, to.y), dist / speed)
	tw.parallel().tween_property(root, "scale:y", 1.0, 0.35)
	tw.tween_property(root, "scale:y", 0.05, 0.2)
	tw.tween_callback(root.queue_free)

func _tick_more(d: float) -> void:
	for k in range(_beams.size() - 1, -1, -1):
		var q := _beams[k]
		q["t"] -= d
		var ab: Array = (q["at"] as Callable).call()
		if q["t"] <= 0.0 or ab.is_empty():
			q["n"].queue_free()
			_beams.remove_at(k)
			continue
		var v: Vector2 = ab[1] - ab[0]
		var c: Vector2 = (ab[0] + ab[1]) * 0.5
		q["n"].visible = true
		q["n"].position = Vector3(c.x, 0.9, c.y)
		q["n"].rotation.y = atan2(v.x, v.y)
		q["n"].scale = Vector3(0.09 + 0.05 * sin(q["t"] * 40.0), 1.0, maxf(v.length(), 0.1))
	for k in range(_glows.size() - 1, -1, -1):
		var z := _glows[k]
		z["t"] -= d
		if z["t"] <= 0.0:
			_glows.remove_at(k)
			continue
		var n := 5 if z["edge"] else 1
		if not z["edge"] and randf() > 0.45:
			continue
		var rad: float = z["r"]
		if z["edge"]:
			rad = lerpf(z["r1"], z["r"], float(z["t"]) / float(z["l"]))
		for j in n:
			var q: Vector2 = z["p"] + Vector2.from_angle(randf() * TAU) * (rad if z["edge"] else rad * sqrt(randf()))
			puffs(Vector3(q.x, 0.2, q.y), 1, z["c"], 1.1, 0.42 if z["edge"] else 0.2, true)

func word(p: Vector2, text: String, col: Color) -> void:
	number(p, 0, true)
	var l := _nums[posmod(_num_i - 1, MAX_NUM)]
	_num_t[posmod(_num_i - 1, MAX_NUM)] = 0.8
	l.text = text
	l.modulate = col
	l.position.y = 2.1
	l.scale = Vector3.ONE * (1.4 if text.length() < 3 else 0.72)

## Choque que salta de um bicho para outro: um raio em zigue-zague, com estalo nas duas pontas.
func zap(a: Vector2, b: Vector2) -> void:
	var from := Vector3(a.x, 0.9, a.y)
	var to := Vector3(b.x, 0.9, b.y)
	bolt(from, to, 0.16, 0.35, 0.075)
	bolt(from, to, 0.12, 0.45, 0.045)   # um segundo galho, mais fino, por outro caminho
	sparks(to, 4, 0.7)
	sparks(from, 2, 0.45)

## Raio de a até b. jag: quanto ele entorta (fração do comprimento). w: grossura do brilho.
func bolt(a: Vector3, b: Vector3, life := 0.1, jag := 0.3, w := 0.06, gold := false) -> void:
	var dist := a.distance_to(b)
	if dist < 0.05:
		return
	var n := clampi(int(dist / 0.35) + 2, 3, 10)
	var dir := (b - a) / dist
	var side := dir.cross(Vector3.UP)
	if side.length() < 0.1:
		side = dir.cross(Vector3.RIGHT)
	side = side.normalized()
	var up := side.cross(dir).normalized()
	var pts: Array[Vector3] = [a]
	for k in range(1, n):
		var f := float(k) / n
		var bulge := sin(f * PI) * dist * jag   # as pontas ficam presas, o meio balança
		pts.append(a.lerp(b, f) + side * randf_range(-1.0, 1.0) * bulge + up * randf_range(-0.5, 0.5) * bulge)
	pts.append(b)
	_bolts.append({"pts": pts, "t": 0.0, "l": life, "w": w, "c": BOLT_GOLD if gold else BOLT_GLOW})

## Estalinhos curtos saindo de um ponto, para todos os lados.
func sparks(p: Vector3, n: int, reach := 0.6) -> void:
	for k in n:
		var v := Vector3(randf_range(-1, 1), randf_range(-0.3, 0.9), randf_range(-1, 1)).normalized()
		bolt(p, p + v * reach * randf_range(0.5, 1.0), randf_range(0.06, 0.11), 0.4, 0.04, randf() < 0.25)

## O que corre em volta da flecha elétrica no voo. dir: para onde ela vai.
func crackle(at: Vector3, dir: Vector3) -> void:
	var back := -dir.normalized() if dir.length() > 0.01 else Vector3.BACK
	bolt(at - back * 0.4, at + back * 1.0, 0.05, 0.22, 0.05)   # corrente pelo corpo da flecha
	if randf() < 0.55:   # e de vez em quando um galho pula para o lado
		var out := back.cross(Vector3.UP).normalized() * randf_range(-1.0, 1.0) + Vector3(0, randf_range(-0.3, 0.4), 0) + back * randf_range(0.2, 0.6)
		bolt(at, at + out.normalized() * randf_range(0.35, 0.7), 0.06, 0.45, 0.035, randf() < 0.3)

func _tick_bolts(d: float) -> void:
	var n := 0
	var k := 0
	while k < _bolts.size():
		var q := _bolts[k]
		if q["t"] >= q["l"]:   # some só depois de ter aparecido: num celular lento um quadro passa da vida toda
			_bolts[k] = _bolts[-1]
			_bolts.pop_back()
			continue
		k += 1
		var f: float = q["t"] / q["l"]
		q["t"] += d
		var flick := randf_range(0.55, 1.0) * (1.0 - f * f)   # pisca e apaga
		var pts: Array[Vector3] = q["pts"]
		var w: float = q["w"] * (1.0 - 0.5 * f)
		var glow: Color = q["c"] * flick
		var core := BOLT_CORE * flick
		for j in pts.size() - 1:
			if n + 2 > MAX_SEGS:
				break
			var a := pts[j]
			var b := pts[j + 1]
			var v := b - a
			var ln := v.length()
			if ln < 0.001:
				continue
			var z := v / ln
			var x := z.cross(Vector3.UP)
			if x.length() < 0.1:
				x = z.cross(Vector3.RIGHT)
			x = x.normalized()
			var y := z.cross(x)
			var mid := (a + b) * 0.5
			_seg_mm.set_instance_transform(n, Transform3D(Basis(x * w, y * w, z * (ln + w)), mid))
			_seg_mm.set_instance_color(n, glow)
			n += 1
			_seg_mm.set_instance_transform(n, Transform3D(Basis(x * w * 0.35, y * w * 0.35, z * ln), mid))
			_seg_mm.set_instance_color(n, core)
			n += 1
	_seg_mm.visible_instance_count = n

## Rastro do golpe no chão: acompanha quem bate e corre junto com a lâmina.
func slash(who: Node3D, r: float, dir: Vector2, col: Color, time: float, turn: float, all_round: bool) -> void:
	ring(Vector2(who.position.x, who.position.z), r, col, 8, time)
	var g := _rings[-1]
	g["who"] = who
	g["m"].set_shader_parameter("ang0", dir.angle())
	g["m"].set_shader_parameter("turn", turn)
	g["m"].set_shader_parameter("lead0", -3.0 if all_round else -2.0)   # começo e fim iguais aos da lâmina (Raccoon.SWINGS)
	g["m"].set_shader_parameter("lead1", 5.6 if all_round else 1.75)

## Rastro do Passo Mortal: um risco de luz no caminho inteiro.
func streak(p: Vector2, dir: Vector2, ln: float, col: Color, time: float) -> void:
	var m := p + dir * ln * 0.5
	ring(m, 0.0, col, 14, time, Vector2(2.6, ln), -dir.angle() + PI / 2.0)

## Rajada: n cortes que riscam o círculo, um atrás do outro.
func flurry(p: Vector2, r: float, col: Color, n: int, wait: float, gap: float) -> void:
	var time := wait + gap * n + 0.18
	var m: ShaderMaterial = ring(p, r, col, 15, time)["m"]
	m.set_shader_parameter("cuts", n)
	m.set_shader_parameter("lead0", wait / time)
	m.set_shader_parameter("lead1", gap / time)
	m.set_shader_parameter("ang0", randf() * TAU)

## Onda da Cruz Magna: nasce no Paladino e anda com ele.
func cross(who: Node3D, r: float, col: Color) -> void:
	ring(Vector2(who.position.x, who.position.z), r, col, 9, 0.55)
	_rings[-1]["who"] = who

func arc(p: Vector2, r: float, dir: Vector2, col: Color) -> void:
	ring(p, r, col, 6, 0.24)
	_rings[-1]["m"].set_shader_parameter("ang0", dir.angle())

## Meteoro: nasce no alto, atrás do alvo, e acelera até o chão. O estouro vem por outro aviso.
func meteor(p: Vector2, r: float, time: float) -> void:
	var mi := MB.inst(Models.meteor(), MB.toon(0.05), true)
	var to := Vector3(p.x, 0.4, p.y)
	var from := to + Vector3(-5.5, 8.5, -2.0)
	mi.position = from
	add_child(mi)
	mi.look_at(to, Vector3.UP, true)
	mi.scale = Vector3.ONE * r * 0.34
	var tw := mi.create_tween()
	tw.tween_method(func(k: float) -> void:
		mi.position = from.lerp(to, k)
		puffs(mi.position, 3, Color("ff8a2e"), 2.6, 0.75, true)
		puffs(mi.position, 1, Color("4a3a44"), 1.6, 0.6), 0.0, 1.0, time).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(mi.queue_free)

## Coluna de luz que afina e some.
func pillar(p: Vector2, r: float, col: Color) -> void:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = 9.0
	c.cap_top = false
	c.cap_bottom = false
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var g := Gradient.new()
	g.set_color(0, Color(col, 0.0))
	g.set_color(1, Color(col.lightened(0.3), 0.85))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill_from = Vector2.ZERO
	t.fill_to = Vector2(0, 1)
	m.albedo_texture = t
	var mi := MB.inst(c, m, false)
	mi.position = Vector3(p.x, 4.4, p.y)
	add_child(mi)
	var tw := mi.create_tween().set_parallel()
	tw.tween_property(mi, "scale", Vector3(0.05, 1.15, 0.05), 0.55).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.55)
	tw.chain().tween_callback(mi.queue_free)
