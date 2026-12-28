class_name Fx
extends Node3D

## Fumacinhas, números de dano e marcas no chão. Tudo em lotes reaproveitados: nada é criado
## por golpe, então uma explosão no meio de 200 bichos não engasga.

const MAX_PUFFS := 420
const MAX_NUM := 48

var _mm: MultiMesh
var _p: Array[Dictionary] = []
var _nums: Array[Label3D] = []
var _num_t: PackedFloat32Array = []
var _num_i := 0
var _rings: Array[Dictionary] = []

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
	mi.custom_aabb = AABB(Vector3(-130, -5, -130), Vector3(260, 30, 260))
	add_child(mi)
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

func ring(p: Vector2, r: float, col: Color, style := 0, time := 0.4, size := Vector2.ZERO, yaw := 0.0) -> void:
	var q := PlaneMesh.new()
	q.size = size if style == 2 else Vector2.ONE * r * 2.0
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/ring.gdshader")
	m.set_shader_parameter("style", style)
	m.set_shader_parameter("col", col)
	var mi := MB.inst(q, m, false)
	mi.position = Vector3(p.x, 0.07 + _rings.size() * 0.002, p.y)
	mi.rotation.y = yaw
	add_child(mi)
	_rings.append({"n": mi, "m": m, "t": 0.0, "l": time})

func _process(d: float) -> void:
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

func word(p: Vector2, text: String, col: Color) -> void:
	number(p, 0, true)
	var l := _nums[posmod(_num_i - 1, MAX_NUM)]
	_num_t[posmod(_num_i - 1, MAX_NUM)] = 0.8
	l.text = text
	l.modulate = col
	l.position.y = 2.1
	l.scale = Vector3.ONE * (1.4 if text.length() < 3 else 0.72)

func zap(a: Vector2, b: Vector2) -> void:
	var n := 7
	for k in n + 1:
		var q := a.lerp(b, float(k) / n)
		puffs(Vector3(q.x + randf_range(-0.2, 0.2), 0.9, q.y + randf_range(-0.2, 0.2)), 1, Color("8fe3ff"), 0.4, 0.16, true)

func arc(p: Vector2, r: float, dir: Vector2, col: Color) -> void:
	ring(p, r, col, 6, 0.24)
	_rings[-1]["m"].set_shader_parameter("ang0", dir.angle())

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
