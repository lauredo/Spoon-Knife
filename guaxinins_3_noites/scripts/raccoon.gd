class_name Raccoon
extends Node3D

## O guaxinim: partes separadas, animadas por código (correr, esquivar, girar a cauda, cair).

const COLORS := [Color("ff7a3d"), Color("2fb8a8"), Color("8e6bff"), Color("ffc53d")]
const FUR := Color("9a96a6")
const FUR_D := Color("5a5566")
const CREAM := Color("f4eee4")
const MASK := Color("2e2936")
const SIZE := 1.28

var _mat: ShaderMaterial
var _hip: Node3D
var _body: MeshInstance3D
var _head: MeshInstance3D
var _legs: Array[MeshInstance3D] = []
var _arms: Array[MeshInstance3D] = []
var _tail: Array[Node3D] = []
var _light: OmniLight3D
var _tag: Label3D
var _ring: MeshInstance3D
var _t := 0.0
var _spin := 0.0
var _dash := 0.0
var _flash := 0.0
var _yaw := 0.0
var speed := 0.0
var downed := false
var dance := false
var cls := "paladino"
var casting := false
var _act := 0.0
var _bubble: MeshInstance3D
var _aura: MeshInstance3D
var _aura_mat: ShaderMaterial

func setup(cls_id: String, color_i: int, tag: String, is_me: bool) -> void:
	cls = cls_id
	var ring_c: Color = COLORS[color_i % COLORS.size()]
	var col: Color = {"paladino": Color("dfe7f3"), "bardo": Color("4cb068"), "white": Color("fffaf3"), "black": Color("40377a")}[cls]
	var trim: Color = {"paladino": Color("4f86e0"), "bardo": Color("ffcf4d"), "white": Color("e8425a"), "black": Color("ff7a3d")}[cls]
	_mat = MB.toon(0.032)
	_hip = Node3D.new()
	_hip.scale = Vector3.ONE * SIZE
	add_child(_hip)
	# Corpo: moletom com capuz
	var b := MB.new()
	b.ball(Vector3(0, 0.62, 0), Vector3(0.36, 0.40, 0.31), col)
	b.ball(Vector3(0, 0.38, 0.0), Vector3(0.35, 0.22, 0.31), col.darkened(0.18))
	b.ball(Vector3(0, 0.90, -0.17), Vector3(0.28, 0.17, 0.19), col.darkened(0.12))
	b.ball(Vector3(0, 0.55, 0.23), Vector3(0.20, 0.13, 0.11), col.darkened(0.22))
	for s: float in [-1.0, 1.0]:
		if cls == "paladino":
			b.ball(Vector3(0.37 * s, 0.83, 0), Vector3(0.17, 0.14, 0.17), Color("ffcf4d"))
		elif cls == "white" or cls == "black":
			b.cyl(Vector3(0.0, 0.30 + s * 0.0, 0), 0.30, 0.44, 0.40, col, Vector3.ZERO, 16)
	b.ring(Vector3(0, 0.46, 0), 0.31, 0.39, trim)
	if cls == "paladino":
		b.box(Vector3(0, 0.50, 0.30), Vector3(0.24, 0.52, 0.06), trim)
	if cls == "white":
		for k in 10:
			var a := TAU * k / 10.0
			b.cyl(Vector3(sin(a) * 0.425, 0.17, cos(a) * 0.425), 0.0, 0.075, 0.13, trim, Vector3.ZERO, 3)
	if cls == "paladino" or cls == "bardo":
		b.box(Vector3(0, 0.52, -0.36), Vector3(0.62, 0.86, 0.05), trim if cls == "paladino" else Color("c9477f"), Vector3(14, 0, 0))
	_body = _part(b, Vector3.ZERO)
	# Cabeça
	b = MB.new()
	b.ball(Vector3(0, 0.26, 0.02), Vector3(0.45, 0.37, 0.38), FUR)
	b.ball(Vector3(0, 0.44, 0.20), Vector3(0.27, 0.13, 0.19), CREAM)
	for s: float in [-1.0, 1.0]:
		b.ball(Vector3(0.21 * s, 0.25, 0.26), Vector3(0.18, 0.13, 0.15), MASK, Vector3(0, 0, -14 * s))
		b.ball(Vector3(0.34 * s, 0.13, 0.16), Vector3(0.15, 0.13, 0.17), CREAM)
		b.cyl(Vector3(0.29 * s, 0.61, -0.02), 0.03, 0.15, 0.24, FUR_D, Vector3(0, 0, -20 * s), 12)
		b.cyl(Vector3(0.29 * s, 0.61, 0.045), 0.02, 0.09, 0.18, Color("f2b6bd"), Vector3(0, 0, -20 * s), 10)
		b.ball(Vector3(0.17 * s, 0.28, 0.385), Vector3(0.072, 0.092, 0.04), Color.WHITE)
		b.ball(Vector3(0.16 * s, 0.28, 0.415), Vector3(0.045, 0.062, 0.025), Color("17131c"))
		b.ball(Vector3(0.145 * s, 0.305, 0.436), Vector3(0.017, 0.020, 0.010), Color.WHITE)
	b.ball(Vector3(0, 0.14, 0.38), Vector3(0.17, 0.12, 0.17), CREAM)
	b.ball(Vector3(0, 0.20, 0.545), Vector3(0.062, 0.048, 0.042), Color("17131c"))
	_head = _part(b, Vector3(0, 0.94, 0.03))
	var hat := MB.inst(Models.hat(cls), MB.toon(0.032, 0.0, 0.7))
	_head.add_child(hat)
	for s: float in [-1.0, 1.0]:
		b = MB.new()
		b.cyl(Vector3(0, -0.12, 0), 0.115, 0.10, 0.26, Color("4d5a80"), Vector3.ZERO, 10)
		b.ball(Vector3(0, -0.26, 0.06), Vector3(0.125, 0.085, 0.19), FUR_D)
		_legs.append(_part(b, Vector3(0.17 * s, 0.34, 0)))
		b = MB.new()
		b.ball(Vector3(0, -0.14, 0), Vector3(0.105, 0.21, 0.105), col)
		b.ball(Vector3(0, -0.33, 0.01), Vector3(0.095, 0.095, 0.095), MASK)
		_arms.append(_part(b, Vector3(0.35 * s, 0.82, 0.02)))
	var w := MB.inst(Models.weapon(cls), MB.toon(0.028, 0.0, 0.8))
	w.position = Vector3(0, -0.34, 0.10)
	w.rotation_degrees = {"paladino": Vector3(62, 0, 0), "bardo": Vector3(8, 0, 0), "white": Vector3(10, 0, 0), "black": Vector3(10, 0, 0)}[cls]
	_arms[1].add_child(w)
	if cls == "paladino":
		var sh := MB.inst(Models.shield(), MB.toon(0.03))
		sh.position = Vector3(-0.10, -0.22, 0.20)
		sh.rotation_degrees = Vector3(0, -28, 0)
		_arms[0].add_child(sh)
	_extras()
	# Cauda listrada, em gomos encadeados
	var parent: Node3D = _hip
	for k in 6:
		var seg := Node3D.new()
		seg.position = Vector3(0, 0.46, -0.24) if k == 0 else Vector3(0, 0, -0.19)
		parent.add_child(seg)
		var r: float = [0.13, 0.18, 0.21, 0.21, 0.18, 0.12][k]
		var mb := MB.new().ball(Vector3(0, 0, -0.10), Vector3(r, r, 0.15), FUR if k % 2 == 0 else FUR_D)
		seg.add_child(MB.inst(mb.build(), _mat))
		_tail.append(seg)
		parent = seg
	_light = OmniLight3D.new()
	_light.position = Vector3(0, 2.4, 0.4)
	_light.light_color = Color("ffd9a0")
	_light.omni_range = 9.0
	_light.light_energy = 0.0
	add_child(_light)
	# Círculo no chão: acha o seu guaxinim no meio da bagunça
	var rm := TorusMesh.new()
	rm.inner_radius = 0.72
	rm.outer_radius = 0.81
	_ring = MeshInstance3D.new()
	_ring.mesh = rm
	_ring.scale.y = 0.2
	_ring.position.y = 0.04
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.albedo_color = ring_c if is_me else Color(ring_c, 0.6)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring.material_override = sm
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)
	if tag != "":
		_tag = Label3D.new()
		_tag.text = tag
		_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_tag.no_depth_test = true
		_tag.font_size = 44
		_tag.outline_size = 14
		_tag.pixel_size = 0.0065
		_tag.modulate = ring_c.lightened(0.35)
		_tag.position.y = 3.0
		add_child(_tag)

func _part(b: MB, p: Vector3) -> MeshInstance3D:
	var mi := MB.inst(b.build(), _mat)
	mi.position = p
	_hip.add_child(mi)
	return mi

func hurt() -> void:
	_flash = 1.0

func spin() -> void:
	_spin = 1.0

func dash() -> void:
	_dash = 1.0

func set_night(k: float) -> void:
	_light.light_energy = k * 1.5

func face(dir: Vector2) -> void:
	if dir.length() > 0.05:
		_yaw = atan2(dir.x, dir.y)

func _process(d: float) -> void:
	_flash = maxf(0.0, _flash - d * 5.0)
	_spin = maxf(0.0, _spin - d * 3.4)
	_dash = maxf(0.0, _dash - d * 4.0)
	_act = maxf(0.0, _act - d * 4.5)
	_mat.set_shader_parameter("flash", _flash)
	var run := clampf(speed / 7.0, 0.0, 1.3)
	_t += d * (3.0 + run * 11.0)
	rotation.y = lerp_angle(rotation.y, _yaw, 1.0 - exp(-16.0 * d))
	_hip.rotation = Vector3.ZERO
	_hip.position = Vector3.ZERO
	if downed:
		_hip.rotation = Vector3(-PI * 0.48, 0, 0)
		_hip.position = Vector3(0, 0.30, 0.6)
		_head.rotation = Vector3(0, sin(_t * 0.7) * 0.25, 0)
		for k in 2:
			_legs[k].rotation.x = -0.35 + sin(_t + k * PI) * 0.12
			_arms[k].rotation = Vector3(0, 0, (0.9 if k == 1 else -0.9))
		return
	var sw := sin(_t)
	var bob := absf(sin(_t)) * 0.10 * run
	if dance:
		bob = absf(sin(_t * 1.6)) * 0.16
		sw = sin(_t * 1.6)
	_hip.position.y = bob
	_hip.rotation.x = 0.20 * run + (1.0 - _dash) * 0.0 + sin(_dash * PI) * 0.6
	_hip.rotation.y = _spin * TAU * 1.0
	_hip.rotation.z = sw * (0.10 if dance else 0.04 * run)
	var breathe := sin(_t * 0.8) * 0.02 * (1.0 - minf(run, 1.0))
	_body.scale = Vector3(1.0 - breathe, 1.0 + breathe, 1.0 - breathe)
	_head.rotation = Vector3(-0.14 * run + cos(_t) * 0.05, 0, -sw * 0.06)
	for k in 2:
		var s := 1.0 if k == 0 else -1.0
		_legs[k].rotation.x = sw * s * 0.95 * minf(run, 1.0)
		_legs[k].position.y = 0.34 + maxf(0.0, cos(_t) * s) * 0.10 * run
		_arms[k].rotation = Vector3(-sw * s * 0.95 * minf(run, 1.0), 0, (-0.25 if k == 0 else 0.25))
		if dance:
			_arms[k].rotation = Vector3(-2.3 + sw * s * 0.5, 0, (-0.3 if k == 0 else 0.3))
	if not dance:
		var k := sin(_act * PI)
		if casting:   # os dois braços para cima, tremendo de esforço
			_arms[0].rotation = Vector3(-2.5 + sin(_t * 9.0) * 0.06, 0, -0.35)
			_arms[1].rotation = Vector3(-2.5 + cos(_t * 9.0) * 0.06, 0, 0.35)
		elif _act > 0.0:
			if cls == "paladino":   # corte de um lado ao outro
				_arms[1].rotation = Vector3(-1.45, lerpf(-1.5, 1.3, 1.0 - _act), 0.2)
				_hip.rotation.y = lerpf(0.6, -0.6, 1.0 - _act) * k
			elif cls == "bardo":
				_arms[1].rotation = Vector3(-1.5, 0, 0.0)
				_arms[0].rotation = Vector3(-1.5, 0.5 * k, 0.3)
			else:
				_arms[1].rotation = Vector3(-1.9 * k - 0.3, 0, 0.1)
	for k in _tail.size():
		var wag := sin(_t * 0.75 - k * 0.65) * (0.16 + 0.05 * run)
		_tail[k].rotation = Vector3((0.52 if k == 0 else 0.13) - run * 0.05, wag + _spin * 0.12, 0)

# ── Classe: gesto de ataque, bolha de escudo e aura ─────────────────────────

func act(dir: Vector2) -> void:
	_act = 1.0
	face(dir)
	rotation.y = lerp_angle(rotation.y, _yaw, 0.7)

func _extras() -> void:
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.albedo_color = Color(0.55, 0.78, 1.0, 0.20)
	sm.rim_enabled = true
	var s := SphereMesh.new()
	s.radius = 1.05
	s.height = 2.1
	_bubble = MB.inst(s, sm, false)
	_bubble.position.y = 0.95
	_bubble.visible = false
	add_child(_bubble)
	var q := PlaneMesh.new()
	q.size = Vector2.ONE * 2.0
	_aura_mat = ShaderMaterial.new()
	_aura_mat.shader = load("res://shaders/ring.gdshader")
	_aura_mat.set_shader_parameter("style", 5)
	_aura_mat.set_shader_parameter("col", Color("ffe08a"))
	_aura = MB.inst(q, _aura_mat, false)
	_aura.position.y = 0.06
	_aura.visible = false
	add_child(_aura)

## r = raio da aura (0 = sem aura); hot = Consagração ativa.
func status(shield: float, r: float, hot: bool, is_casting: bool) -> void:
	_bubble.visible = shield > 0.5 and not downed
	casting = is_casting and not downed
	_aura.visible = r > 0.0 and not downed
	if _aura.visible:
		_aura.scale = _aura.scale.lerp(Vector3(r, 1, r), 0.2)
		_aura.rotation.y = -rotation.y   # o desenho não gira junto com ele
		_aura_mat.set_shader_parameter("t", 1.0 if hot else 0.35)
