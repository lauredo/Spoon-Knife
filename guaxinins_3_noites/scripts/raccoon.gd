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
var vel := Vector2.ZERO
var _run := 0.0
var _way := Vector2(0, 1)
var _sway := 0.0
var _drag := 0.0
var _last_yaw := 0.0
var downed := false
var dance := false
var cls := "paladino"
var casting := false
var _act := 0.0
var mode := 0
var _weapon: Node3D
var _shield: Node3D
# Golpe em andamento: _sw de 0 a 1; a pose vai de "a" até "b" (ver SWINGS)
var _sw := 1.0
var _sw_len := 0.4
var _sw_name := "corte0"
var _pose := PackedFloat32Array([0, 0, 0, 0, 0])
var _pose_from := PackedFloat32Array([0, 0, 0, 0, 0])
var _pose_w := 0.0
var _w_from := 0.0
var _trail_mi: MeshInstance3D
var _trail: Array[Dictionary] = []   # {a, b, t}: base e ponta da lâmina

## Golpes da espada: lado e altura do braço, giro do quadril, inclinação do corpo e passo à frente.
## O corpo puxa, o braço segue, e um golpe começa onde o anterior acabou.
const SWINGS := {
	"corte0": [[1.60, 0.55, 0.65, -0.10, -0.10], [-1.05, -0.10, -0.65, 0.20, 0.30]],
	"corte1": [[-1.20, 0.25, -0.75, -0.08, -0.08], [1.35, 0.05, 0.60, 0.18, 0.30]],
	"corte2": [[1.90, 0.35, 1.10, -0.12, -0.12], [0.95, -0.02, -TAU - 0.25, 0.10, 0.24]],
	"arremesso": [[0.30, 2.30, 0.35, -0.24, -0.16], [-0.15, -0.30, -0.30, 0.34, 0.32]],
	"adaga0": [[1.50, 0.45, 0.50, -0.06, -0.06], [-1.00, -0.10, -0.50, 0.18, 0.28]],
	"adaga1": [[-1.50, 0.45, -0.50, -0.06, -0.06], [1.00, -0.10, 0.50, 0.18, 0.28]],   # mão esquerda
	"adaga2": [[-1.10, 0.20, -0.60, -0.04, 0.0], [1.35, 0.10, 0.45, 0.14, 0.30]],
	"adaga3": [[1.75, 0.75, 0.0, -0.22, -0.18], [-0.60, -0.20, 0.0, 0.32, 0.46]],   # as duas, em cruz
	"ergue": [[0.25, 0.40, 0.10, 0.08, 0.0], [0.08, 1.45, 0.0, -0.12, 0.0]],
}
var _bubble: MeshInstance3D
var _aura: MeshInstance3D
var _aura_mat: ShaderMaterial

var _weapon2: MeshInstance3D          # a outra adaga
var _trail2: Array[Dictionary] = []
var _scarf: Node3D

func setup(cls_id: String, color_i: int, tag: String, is_me: bool, look: Array = []) -> void:
	cls = cls_id
	var sk := Data.skin(look)
	var info: Dictionary = Data.CLASSES[cls]
	var fem: bool = sk[0] == 1 or (sk[0] == 0 and int(info.get("corpo", 2)) == 1)
	var fur: Color = Data.SKIN[1]["op"][sk[1]][1]
	var fur_d := FUR_D if sk[1] == 0 else fur.darkened(0.42)
	var cut: int = sk[2] if sk[2] > 0 else int(info.get("corte", 1))
	var ring_c: Color = COLORS[color_i % COLORS.size()]
	var col: Color = {"paladino": Color("dfe7f3"), "bardo": Color("4cb068"), "white": Color("fffaf3"), "black": Color("40377a"), "assassina": Color("c22f55")}[cls]
	if sk[4] > 0:
		col = Data.SKIN[4]["op"][sk[4]][1]
	var trim: Color = {"paladino": Color("4f86e0"), "bardo": Color("ffcf4d"), "white": Color("e8425a"), "black": Color("ff7a3d"), "assassina": Color("ffcf4d")}[cls]
	var rogue := cls == "assassina"   # casaco curto com abas, no lugar do moletom
	var dark := Color("342c47")       # corpete, luvas, meias e botas dela
	_mat = MB.toon(0.032)
	MB.close_up = true
	_hip = Node3D.new()
	_hip.scale = Vector3.ONE * SIZE
	add_child(_hip)
	# Corpo: moletom com capuz
	var b := MB.new()
	if rogue:
		_coat(b, col, dark, trim, fem)
	elif fem:   # cintura mais fina e saia
		b.ball(Vector3(0, 0.66, 0), Vector3(0.325, 0.36, 0.28), col)
		b.ball(Vector3(0, 0.38, 0.0), Vector3(0.36, 0.20, 0.32), col.darkened(0.18))
		if not cls in ["white", "black"]:
			b.cyl(Vector3(0, 0.36, 0), 0.30, 0.485, 0.26, col.darkened(0.10), Vector3.ZERO, 16)
			b.cyl(Vector3(0, 0.225, 0), 0.475, 0.50, 0.055, trim, Vector3.ZERO, 16)
	else:
		b.ball(Vector3(0, 0.62, 0), Vector3(0.36, 0.40, 0.31), col)
		b.ball(Vector3(0, 0.38, 0.0), Vector3(0.35, 0.22, 0.31), col.darkened(0.18))
	if not rogue:   # capuz e bolso
		b.ball(Vector3(0, 0.90, -0.17), Vector3(0.28, 0.17, 0.19), col.darkened(0.12))
		b.ball(Vector3(0, 0.55, 0.23), Vector3(0.20, 0.13, 0.11), col.darkened(0.22))
	for s: float in [-1.0, 1.0]:
		if cls == "paladino":
			b.ball(Vector3(0.37 * s, 0.83, 0), Vector3(0.17, 0.14, 0.17), Color("ffcf4d"))
		elif cls == "white" or cls == "black":
			b.cyl(Vector3(0.0, 0.30 + s * 0.0, 0), 0.30, 0.44, 0.40, col, Vector3.ZERO, 16)
	if not rogue:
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
	b.ball(Vector3(0, 0.26, 0.02), Vector3(0.45, 0.37, 0.38), fur)
	b.ball(Vector3(0, 0.44, 0.20), Vector3(0.27, 0.13, 0.19), CREAM)
	for s: float in [-1.0, 1.0]:
		b.ball(Vector3(0.21 * s, 0.25, 0.26), Vector3(0.18, 0.13, 0.15), MASK, Vector3(0, 0, -14 * s))
		b.ball(Vector3(0.34 * s, 0.13, 0.16), Vector3(0.15, 0.13, 0.17), CREAM)
		var up := 0.07 if cut > 1 else 0.0   # com cabelo, a orelha sobe para aparecer
		b.cyl(Vector3(0.29 * s, 0.61 + up, -0.02), 0.03, 0.15, 0.24 + up, fur_d, Vector3(0, 0, -20 * s), 12)
		b.cyl(Vector3(0.29 * s, 0.61 + up, 0.045), 0.02, 0.09, 0.18 + up, Color("f2b6bd"), Vector3(0, 0, -20 * s), 10)
		b.ball(Vector3(0.17 * s, 0.28, 0.385), Vector3(0.072, 0.092, 0.04), Color.WHITE)
		b.ball(Vector3(0.16 * s, 0.28, 0.415), Vector3(0.045, 0.062, 0.025), Color("17131c"))
		b.ball(Vector3(0.145 * s, 0.305, 0.436), Vector3(0.017, 0.020, 0.010), Color.WHITE)
		if fem:   # cílios e bochechas
			for q: Array in [[0.232, 0.345, -52.0], [0.252, 0.305, -78.0]]:
				b.box(Vector3(float(q[0]) * s, q[1], 0.405), Vector3(0.022, 0.075, 0.03), Color("17131c"), Vector3(0, 0, float(q[2]) * s))
			b.ball(Vector3(0.325 * s, 0.135, 0.305), Vector3(0.068, 0.045, 0.035), Color("ff9db3"), Vector3(0, 34 * s, 0))
	b.ball(Vector3(0, 0.14, 0.38), Vector3(0.17, 0.12, 0.17), CREAM)
	b.ball(Vector3(0, 0.20, 0.545), Vector3(0.062, 0.048, 0.042), Color("17131c"))
	_head = _part(b, Vector3(0, 0.94, 0.03))
	var hat := MB.inst(Models.hat(cls), MB.toon(0.032, 0.0, 0.7))
	_head.add_child(hat)
	if cut > 1:
		_head.add_child(MB.inst(Models.hair(cut, Data.SKIN[3]["op"][sk[3]][1]), MB.toon(0.028, 0.0, 0.30)))
	for s: float in [-1.0, 1.0]:
		b = MB.new()
		b.cyl(Vector3(0, -0.12, 0), 0.115, 0.10, 0.26, dark if rogue else Color("4d5a80"), Vector3.ZERO, 10)
		b.ball(Vector3(0, -0.26, 0.06), Vector3(0.125, 0.085, 0.19), col.darkened(0.25) if rogue else fur_d)
		if rogue:   # botas de cano dobrado
			b.cyl(Vector3(0, -0.17, 0), 0.150, 0.118, 0.09, col.darkened(0.25), Vector3.ZERO, 12)
			b.cyl(Vector3(0, -0.12, 0), 0.153, 0.153, 0.025, trim, Vector3.ZERO, 12)
		_legs.append(_part(b, Vector3(0.17 * s, 0.34, 0)))
		b = MB.new()
		if rogue:   # manga curta e luva comprida
			b.ball(Vector3(0, -0.17, 0), Vector3(0.088, 0.18, 0.088), dark)
			b.ball(Vector3(0, -0.05, 0), Vector3(0.130, 0.120, 0.130), col)
			b.cyl(Vector3(0, -0.145, 0), 0.105, 0.112, 0.025, trim, Vector3.ZERO, 12)
			b.cyl(Vector3(0, -0.255, 0), 0.086, 0.094, 0.05, trim, Vector3.ZERO, 12)
		else:
			b.ball(Vector3(0, -0.14, 0), Vector3(0.105, 0.21, 0.105), col)
		b.ball(Vector3(0, -0.33, 0.01), Vector3(0.095, 0.095, 0.095), MASK)
		_arms.append(_part(b, Vector3(0.35 * s, 0.82, 0.02)))
	var w := MB.inst(Models.weapon(cls), MB.toon(0.028, 0.0, 0.8))
	w.position = Vector3(0, -0.34, 0.10)
	w.rotation_degrees = {"paladino": Vector3(62, 0, 0), "bardo": Vector3(8, 0, 0), "white": Vector3(10, 0, 0), "black": Vector3(10, 0, 0), "assassina": Vector3(62, 0, 0)}[cls]
	_arms[1].add_child(w)
	_weapon = w
	if cls == "paladino":
		var sh := MB.inst(Models.shield(), MB.toon(0.03))
		sh.position = Vector3(-0.10, -0.22, 0.20)
		sh.rotation_degrees = Vector3(0, -28, 0)
		_arms[0].add_child(sh)
		_shield = sh
		_trail_setup()
	if cls == "assassina":
		_weapon2 = MB.inst(Models.weapon(cls), MB.toon(0.028, 0.0, 0.8))
		_weapon2.position = w.position
		_weapon2.rotation = w.rotation
		_arms[0].add_child(_weapon2)
		_trail_setup()
		_scarf = Node3D.new()
		_scarf.position = Vector3(0, 0.50, -0.30)   # as pontas da faixa, soltas nas costas
		_hip.add_child(_scarf)
		var sb := MB.new()
		for s: float in [-1.0, 1.0]:
			sb.ball(Vector3(0.10 * s, 0.03, -0.03), Vector3(0.115, 0.062, 0.05), dark.lightened(0.10), Vector3(0, 0, 22 * s))
			sb.box(Vector3(0.075 * s, -0.20, -0.05), Vector3(0.085, 0.40, 0.03), dark.lightened(0.10), Vector3(8, 0, 10 * s))
			sb.box(Vector3(0.112 * s, -0.385, -0.076), Vector3(0.088, 0.035, 0.034), trim, Vector3(8, 0, 10 * s))
		sb.ball(Vector3(0, 0.03, -0.05), Vector3(0.05, 0.05, 0.05), trim)
		_scarf.add_child(MB.inst(sb.build(), _mat))
	_extras()
	# Cauda listrada, em gomos encadeados
	var parent: Node3D = _hip
	for k in 6:
		var seg := Node3D.new()
		seg.position = Vector3(0, 0.46, -0.24) if k == 0 else Vector3(0, 0, -0.19)
		parent.add_child(seg)
		var r: float = [0.13, 0.18, 0.21, 0.21, 0.18, 0.12][k]
		var mb := MB.new().ball(Vector3(0, 0, -0.10), Vector3(r, r, 0.15), fur if k % 2 == 0 else fur_d)
		seg.add_child(MB.inst(mb.build(), _mat))
		_tail.append(seg)
		parent = seg
	MB.close_up = false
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

var _charm: MeshInstance3D
var _charm2: MeshInstance3D
var _armed := ""

## Arma de arsenal: a mesma arma da classe, tingida e com o enfeite do elemento.
func arm(w: Dictionary) -> void:
	var key: String = w.get("nome", "")
	if key == _armed:
		return
	_armed = key
	if _charm != null:
		_charm.queue_free()
		_charm = null
	if _charm2 != null:
		_charm2.queue_free()
		_charm2 = null
	if w.is_empty():
		return
	(_weapon as MeshInstance3D).material_override.set_shader_parameter("tint", Color.WHITE.lerp(w["cor"], 0.45))
	_charm = MB.inst(Models.charm(cls, w["el"], w["cor"]), MB.toon(0.02, 0.0, 0.9))
	_weapon.add_child(_charm)
	if _weapon2 != null:
		_weapon2.material_override.set_shader_parameter("tint", Color.WHITE.lerp(w["cor"], 0.45))
		_charm2 = MB.inst(Models.charm(cls, w["el"], w["cor"]), MB.toon(0.02, 0.0, 0.9))
		_weapon2.add_child(_charm2)

## Ponta da arma no mundo, de onde saem as faíscas.
func tip() -> Vector3:
	if _weapon2 != null:
		return (_weapon if randf() < 0.5 else _weapon2).global_transform * Vector3(0, 0.7, 0)
	return _weapon.global_transform * Vector3(0, 0.95 if cls != "bardo" else randf_range(-0.6, 0.6), 0)

## Assassina: corpete escuro, casaco aberto na frente, faixa na cintura e abas que caem atrás.
func _coat(b: MB, col: Color, dark: Color, gold: Color, fem: bool) -> void:
	var w := 0.31 if fem else 0.345
	b.ball(Vector3(0, 0.66, 0.015), Vector3(w, 0.36, 0.275), dark)
	b.ball(Vector3(0, 0.38, 0), Vector3(w + 0.025, 0.19, 0.30), dark)
	b.ball(Vector3(0, 0.71, -0.035), Vector3(w + 0.035, 0.31, 0.275), col)
	b.cyl(Vector3(0, 0.90, -0.05), 0.27, 0.20, 0.13, col.darkened(0.16), Vector3(-10, 0, 0), 16)   # gola
	for s: float in [-1.0, 1.0]:   # lapelas
		b.box(Vector3(0.135 * s, 0.735, 0.232), Vector3(0.075, 0.33, 0.035), col.lightened(0.08), Vector3(-7, 22 * s, -20 * s))
		b.box(Vector3(0.095 * s, 0.735, 0.250), Vector3(0.018, 0.33, 0.035), gold, Vector3(-7, 22 * s, -20 * s))
	b.cyl(Vector3(0, 0.50, 0), w + 0.005, w + 0.035, 0.13, dark.lightened(0.10), Vector3.ZERO, 18)   # faixa
	b.cyl(Vector3(0, 0.50, 0), w + 0.028, w + 0.030, 0.028, gold, Vector3.ZERO, 18)
	b.ball(Vector3(0, 0.50, w + 0.02), Vector3(0.042, 0.042, 0.025), gold)
	for q: Array in [[44.0, 0.30], [82.0, 0.33], [122.0, 0.38], [162.0, 0.45]]:   # abas: curtas do lado, compridas atrás
		for s: float in [-1.0, 1.0]:
			var yaw := deg_to_rad(q[0] * s)
			var h: float = q[1]
			var out := Vector3(sin(yaw), 0, cos(yaw))
			var rot := Vector3(-27, float(q[0]) * s, 0)
			b.flap(out * (w - 0.005) + Vector3(0, 0.485, 0), 0.31, h + 0.035, 0.026, gold, rot)
			b.flap(out * (w + 0.006) + Vector3(0, 0.485, 0), 0.265, h, 0.040, col if q[0] in [44.0, 122.0] else col.darkened(0.12), rot)

var _flask: Node3D

## Bebe a poção: o frasco aparece na boca e tomba.
func sip() -> void:
	if _flask != null and is_instance_valid(_flask):
		_flask.queue_free()
	_flask = MB.inst(Models.flask(), MB.toon(0.02, 0.0, 0.6))
	_flask.position = Vector3(0, 0.20, 0.62)
	_flask.scale = Vector3.ONE * 0.2
	_head.add_child(_flask)
	var tw := _flask.create_tween()
	tw.tween_property(_flask, "scale", Vector3.ONE * 1.5, 0.12)
	tw.parallel().tween_property(_flask, "rotation:x", -2.1, 0.30)
	tw.tween_interval(0.62)
	tw.tween_property(_flask, "scale", Vector3.ONE * 0.05, 0.14)
	tw.tween_callback(_flask.queue_free)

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
	if dir.length() > 0.05 and _sw > 0.62:   # no meio do golpe ele não muda de lado
		_yaw = atan2(dir.x, dir.y)

func _process(d: float) -> void:
	_flash = maxf(0.0, _flash - d * 5.0)
	_spin = maxf(0.0, _spin - d * 3.4)
	_dash = maxf(0.0, _dash - d * 4.0)
	_act = maxf(0.0, _act - d * 4.5)
	_mat.set_shader_parameter("flash", _flash)
	_run = lerpf(_run, clampf(speed / 7.0, 0.0, 1.35), 1.0 - exp(-12.0 * d))
	var run := _run
	# As pernas andam para onde ele vai, mesmo olhando para o mouse: de costas, o passo inverte
	var way := Vector2(0, 1)
	if speed > 0.4:
		var c := cos(rotation.y)
		var n := sin(rotation.y)
		way = Vector2(vel.x * c - vel.y * n, vel.x * n + vel.y * c) / speed
	_way = _way.lerp(way, 1.0 - exp(-12.0 * d))
	var ahead := -1.0 if _way.y < -0.25 else 1.0
	_t += d * (2.6 + speed * 1.75) * ahead   # um passo cobre sempre o mesmo chão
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
	var bob := (0.5 - 0.5 * cos(_t * 2.0)) * 0.045 * run   # sobe um dedo a cada passo, sem pular
	if dance:
		bob = absf(sin(_t * 1.6)) * 0.16
		sw = sin(_t * 1.6)
	_hip.position.y = bob
	_hip.rotation.x = 0.17 * run * _way.y + sin(_dash * PI) * 0.6
	_hip.rotation.y = _spin * TAU * 1.0
	_hip.rotation.z = sw * 0.10 if dance else -0.15 * run * _way.x + sw * 0.03 * run
	if not dance:
		_hip.rotation.y += sw * 0.10 * run   # o quadril gira com a passada
	var breathe := sin(_t * 0.8) * 0.02 * (1.0 - minf(run, 1.0))
	_body.scale = Vector3(1.0 - breathe, 1.0 + breathe, 1.0 - breathe)
	_head.rotation = Vector3(-0.13 * run * _way.y + cos(_t * 2.0) * 0.025, -sw * 0.09 * run, 0.10 * run * _way.x)
	for k in 2:
		var s := 1.0 if k == 0 else -1.0
		var stride := sw * s * 0.92 * minf(run, 1.0)
		_legs[k].rotation = Vector3(-stride * absf(_way.y), 0, stride * _way.x * 0.6 * ahead)
		_legs[k].position.y = 0.34 + maxf(0.0, cos(_t) * s * ahead) * 0.085 * minf(run, 1.0)   # o pé só descola ao avançar
		_arms[k].rotation = Vector3(stride * 0.75, 0, (-0.25 if k == 0 else 0.25))
		if dance:
			_arms[k].rotation = Vector3(-2.3 + sw * s * 0.5, 0, (-0.3 if k == 0 else 0.3))
	if not dance:
		var k := sin(_act * PI)
		if casting:   # os dois braços para cima, tremendo de esforço
			_arms[0].rotation = Vector3(-2.5 + sin(_t * 9.0) * 0.06, 0, -0.35)
			_arms[1].rotation = Vector3(-2.5 + cos(_t * 9.0) * 0.06, 0, 0.35)
		elif _act > 0.0:
			if cls == "bardo":
				_arms[1].rotation = Vector3(-1.5, 0, 0.0)
				_arms[0].rotation = Vector3(-1.5, 0.5 * k, 0.3)
			else:
				_arms[1].rotation = Vector3(-1.9 * k - 0.3, 0, 0.1)
		if cls == "paladino":
			_sword(d, run)
		elif cls == "assassina":
			_daggers(d, run)
	if _scarf != null:   # o cachecol sobe com a corrida
		_scarf.rotation = Vector3(0.25 + 0.95 * run + sin(_dash * PI) * 0.5 + sin(_sway * 1.3) * 0.10, -_drag * 0.8, sin(_sway) * 0.08)
	# A cauda arrasta atrás da curva: cada gomo segue o da frente com atraso
	_sway += d * 3.0
	var turn := clampf(angle_difference(_last_yaw, rotation.y) / maxf(d, 0.001) * 0.10, -0.55, 0.55)
	_last_yaw = rotation.y
	_drag = lerpf(_drag, turn, 1.0 - exp(-7.0 * d))
	for k in _tail.size():
		var wag := sin(_sway - k * 0.6) * 0.11 + sin(_t - k * 0.7) * 0.07 * run
		_tail[k].rotation = Vector3((0.52 if k == 0 else 0.13) - run * 0.07, wag - _drag * (0.3 + k * 0.12), 0)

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

# ── Paladino: postura e espada ──────────────────────────────────────────────

## Defesa: escudo no braço. Ataque: escudo nas costas, espada maior e dourada.
func stance(m: int) -> void:
	if m == mode or _shield == null:
		return
	mode = m
	_shield.reparent(_body if m == 1 else _arms[0], false)
	_shield.position = Vector3(0, 0.62, -0.47) if m == 1 else Vector3(-0.10, -0.22, 0.20)
	_shield.rotation_degrees = Vector3(-14, 180, 0) if m == 1 else Vector3(0, -28, 0)
	_weapon.scale = Vector3.ONE * (1.32 if m == 1 else 1.0)
	if _armed == "":
		(_weapon as MeshInstance3D).material_override.set_shader_parameter("tint", Color(1.0, 0.90, 0.62) if m == 1 else Color.WHITE)

func swing(kind: String, dir: Vector2, time: float) -> void:
	if downed or not cls in ["paladino", "assassina"]:
		return
	_pose_from = _pose.duplicate()
	_pose_from[2] = wrapf(_pose_from[2], -PI, PI)
	_w_from = _pose_w
	_sw = 1.0
	face(dir)
	rotation.y = lerp_angle(rotation.y, _yaw, 0.6)
	_sw = 0.0
	_sw_len = maxf(time, 0.12)
	_sw_name = kind

## Pose do golpe no instante t (0..1): prepara, corta rápido, segura um instante e volta.
func _pose_at(t: float) -> void:
	var a: Array = SWINGS[_sw_name][0]
	var b: Array = SWINGS[_sw_name][1]
	var rest := roundf(float(b[2]) / TAU) * TAU
	var ready := smoothstep(0.0, 0.22, t)
	var cut := smoothstep(0.22, 0.52, t)
	var back := smoothstep(0.66, 1.0, t)
	for k in 5:
		var v := lerpf(lerpf(_pose_from[k] if _w_from > 0.05 else float(a[k]) * 0.4, a[k], ready), b[k], cut)
		if k == 2:
			v = lerpf(v, rest, back)
		elif k > 2:
			v *= 1.0 - back
		_pose[k] = v
	_pose_w = maxf(_w_from * (1.0 - ready), ready) * (1.0 - back)

func _sword(d: float, run: float) -> void:
	# Em guarda: no ataque a lâmina fica apontada para a frente, pronta
	var idle := _arms[1].quaternion
	var tilt := deg_to_rad(62.0)
	if mode == 1:
		idle = Quaternion.from_euler(Vector3(-0.55 + _arms[1].rotation.x * 0.35, 0.25, 0.25))
		_arms[1].quaternion = idle
		tilt = deg_to_rad(96.0)
	_weapon.rotation.x = tilt
	if _sw < 1.0:
		var was := _sw
		_sw = minf(1.0, _sw + d / _sw_len)
		var hip := _hip.rotation
		var cuts := _sw_name.begins_with("corte")
		var steps := 5 if cuts and _sw > 0.22 and was < 0.60 else 1
		for k in steps:   # vários passos por quadro: o rastro sai curvo, não quebrado
			var t := lerpf(was, _sw, float(k + 1) / steps)
			_pose_at(t)
			var w := _pose_w
			_hip.rotation = Vector3(hip.x + _pose[3], hip.y * (1.0 - w) + _pose[2], hip.z)
			_hip.position.z = _pose[4]
			var arm := Quaternion.from_euler(Vector3(-PI / 2.0 - _pose[1], _pose[0], 0))
			_arms[1].quaternion = idle.slerp(arm, w)
			_weapon.rotation.x = lerpf(tilt, deg_to_rad(172.0), w)
			if cuts and t > 0.24 and t < 0.60:
				var x := _weapon.global_transform
				_trail.append({"a": x * Vector3(0, 0.55, 0), "b": x * Vector3(0, 1.32, 0), "t": 0.0})
		if _sw >= 1.0:
			_pose_w = 0.0
		var push := _pose_w * (1.0 - minf(run, 1.0))
		_legs[0].rotation.x -= 0.50 * push   # parado, abre a base; andando, as pernas seguem o passo
		_legs[1].rotation.x += 0.45 * push
		_hip.position.y -= 0.05 * push
		_head.rotation.y -= clampf(wrapf(_hip.rotation.y, -PI, PI), -0.7, 0.7) * (0.8 if _sw_name != "corte2" else 0.0)
		_arms[0].rotation = _arms[0].rotation.lerp(Vector3(-0.9, 0.0, -0.9), _pose_w)
	_draw_trail(d)

## Duas adagas: o golpe diz a mão. No duplo, os braços fazem o mesmo caminho espelhados.
func _daggers(d: float, run: float) -> void:
	var tilt := deg_to_rad(100.0)
	var idle: Array[Quaternion] = []
	for k in 2:
		var s := -1.0 if k == 0 else 1.0
		idle.append(Quaternion.from_euler(Vector3(-0.60 + _arms[k].rotation.x * 0.35, 0.30 * s, 0.30 * s)))
		_arms[k].quaternion = idle[k]
	_weapon.rotation.x = tilt
	_weapon2.rotation.x = tilt
	if _sw < 1.0:
		var was := _sw
		_sw = minf(1.0, _sw + d / _sw_len)
		var hip := _hip.rotation
		var cuts := _sw_name.begins_with("adaga")
		var both := _sw_name in ["adaga3", "ergue"]
		var steps := 4 if cuts and _sw > 0.22 and was < 0.60 else 1
		for q in steps:
			var t := lerpf(was, _sw, float(q + 1) / steps)
			_pose_at(t)
			var w := _pose_w
			_hip.rotation = Vector3(hip.x + _pose[3], hip.y * (1.0 - w) + _pose[2], hip.z)
			_hip.position.z = _pose[4]
			for k in 2:
				if not both and k != (0 if _sw_name == "adaga1" else 1):
					continue
				var yaw := -_pose[0] if both and k == 0 else _pose[0]
				_arms[k].quaternion = idle[k].slerp(Quaternion.from_euler(Vector3(-PI / 2.0 - _pose[1], yaw, 0)), w)
				var blade := _weapon2 if k == 0 else _weapon
				blade.rotation.x = lerpf(tilt, deg_to_rad(172.0), w)
				if cuts and t > 0.24 and t < 0.60:
					var x := blade.global_transform
					(_trail2 if k == 0 else _trail).append({"a": x * Vector3(0, 0.20, 0), "b": x * Vector3(0, 0.95, 0), "t": 0.0})
		if _sw >= 1.0:
			_pose_w = 0.0
		var push := _pose_w * (1.0 - minf(run, 1.0))
		_legs[0].rotation.x -= 0.45 * push
		_legs[1].rotation.x += 0.45 * push
		_hip.position.y -= 0.06 * push
	_draw_trail(d)

func _trail_setup() -> void:
	_trail_mi = MeshInstance3D.new()
	_trail_mi.mesh = ImmediateMesh.new()
	_trail_mi.top_level = true
	_trail_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	_trail_mi.material_override = m
	add_child(_trail_mi)

func _draw_trail(d: float) -> void:
	var im: ImmediateMesh = _trail_mi.mesh
	im.clear_surfaces()
	_trail_mi.global_transform = Transform3D.IDENTITY
	var c := Color("ffd05a") if mode == 1 else (Color("ffa8c4") if cls == "assassina" else Color("bcd8ff"))
	for tr: Array[Dictionary] in [_trail, _trail2]:
		while not tr.is_empty() and float(tr[0]["t"]) > 0.15:
			tr.pop_front()
		for q in tr:
			q["t"] += d
		if tr.size() < 2:
			continue
		im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for k in tr.size():
			var f := clampf(1.0 - float(tr[k]["t"]) / 0.17, 0.0, 1.0) * minf(1.0, k * 0.25)
			var tip_p: Vector3 = tr[k]["b"]
			var low: Vector3 = tr[k]["a"]
			im.surface_set_color(Color(c, 0.0))
			im.surface_add_vertex(low.lerp(tip_p, 0.55 * (1.0 - f)))
			im.surface_set_color(Color(c, 0.80 * f * f))
			im.surface_add_vertex(tip_p)
		im.surface_end()
