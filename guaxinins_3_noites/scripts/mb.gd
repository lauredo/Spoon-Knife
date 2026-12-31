class_name MB
extends RefCounted

## Construtor de malhas: junta formas simples numa malha só, com cor por vértice.
## O alfa da cor abaixo de 1 marca partes que brilham (ver toon.gdshader).

var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()
var _i := PackedInt32Array()
var _u := PackedVector2Array()
var _w := PackedVector2Array()
var _part := Vector2.ZERO      # tipo da parte e atraso (ver anim.gdshaderinc)
var _joint := Vector2.ZERO
var _moves := false

static var _cache: Dictionary = {}

## Voltas e anéis da bola. No celular a peça pequena gasta menos: a câmera fica a 21 m e ninguém vê a diferença.
static var close_up := false   # peças vistas de perto (os guaxinins, no menu) guardam mais detalhe
static func _fine(s: Vector3) -> Vector2i:
	if not Ui.touch:
		return Vector2i(18, 9)
	var r := maxf(s.x, maxf(s.y, s.z))
	if close_up:
		return Vector2i(10, 5) if r < 0.10 else Vector2i(16, 8)
	if r < 0.10:
		return Vector2i(6, 2)
	if r < 0.22:
		return Vector2i(8, 3)
	return Vector2i(10, 5) if r < 0.6 else Vector2i(12, 6)

static func _ball(q: Vector2i) -> Array:
	if not _cache.has(q):
		var s := SphereMesh.new()
		s.radius = 1.0
		s.height = 2.0
		s.radial_segments = q.x
		s.rings = q.y
		_cache[q] = s.get_mesh_arrays()
	return _cache[q]

static func _prim(key: String) -> Array:
	if _cache.has(key):
		return _cache[key]
	var m: PrimitiveMesh
	match key:
		"rock":
			var s := SphereMesh.new()
			s.radius = 1.0
			s.height = 2.0
			s.radial_segments = 6
			s.rings = 3
			m = s
		"box":
			var b := BoxMesh.new()
			b.size = Vector3.ONE
			m = b
	_cache[key] = m.get_mesh_arrays()
	return _cache[key]

func _add(arr: Array, t: Transform3D, col: Color) -> void:
	var base := _v.size()
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var ids: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var nb := t.basis.inverse().transposed()
	for k in vs.size():
		_v.append(t * vs[k])
		_n.append((nb * ns[k]).normalized())
		_c.append(col)
		_u.append(_part)
		_w.append(_joint)
	for k in ids:
		_i.append(base + k)

## Recomeça de uma malha pronta, puxando as cores para tint. O que brilha continua brilhando.
static func from(mesh: ArrayMesh, tint: Color, k: float) -> MB:
	var a := mesh.surface_get_arrays(0)
	var b := MB.new()
	b._v = a[Mesh.ARRAY_VERTEX]
	b._n = a[Mesh.ARRAY_NORMAL]
	b._i = a[Mesh.ARRAY_INDEX]
	for c: Color in a[Mesh.ARRAY_COLOR]:
		b._c.append(Color(c.lerp(tint, k), c.a) if c.a > 0.9 else c)
	b._u = a[Mesh.ARRAY_TEX_UV]
	b._w = a[Mesh.ARRAY_TEX_UV2]
	b._moves = true
	return b

## O que vier depois gira nesta junta. kind e joint: ver anim.gdshaderinc. part(0) volta ao tronco.
func part(kind: int, amp := 0.0, delay := 0.0, joint := Vector2.ZERO) -> MB:
	_part = Vector2(kind + clampf(amp * 0.5, 0.0, 0.98), delay)
	_joint = joint
	_moves = _moves or kind > 0
	return self

static func _xf(p: Vector3, s: Vector3, rot: Vector3) -> Transform3D:
	return Transform3D(Basis.from_euler(rot * PI / 180.0) * Basis.from_scale(s), p)

## Elipsoide: s = raios. rot em graus.
func ball(p: Vector3, s: Vector3, col: Color, rot := Vector3.ZERO) -> MB:
	_add(_ball(_fine(s)), _xf(p, s, rot), col)
	return self

func rock(p: Vector3, s: Vector3, col: Color, rot := Vector3.ZERO) -> MB:
	_add(_prim("rock"), _xf(p, s, rot), col)
	return self

## Aba de pano: chapa com ponta embaixo. p é o meio da borda de cima; ela desce h.
func flap(p: Vector3, w: float, h: float, thick: float, col: Color, rot := Vector3.ZERO) -> MB:
	var out: Array[Vector2] = [Vector2(-w * 0.36, 0), Vector2(w * 0.36, 0), Vector2(w * 0.5, -h * 0.70), Vector2(0, -h), Vector2(-w * 0.5, -h * 0.70)]
	var faces: Array = []
	for z: float in [0.5, -0.5]:
		faces.append([out.map(func(q: Vector2) -> Vector3: return Vector3(q.x, q.y, z * thick)), Vector3(0, 0, signf(z))])
	for k in 5:
		var a := out[k]
		var c := out[(k + 1) % 5]
		var n := Vector3(-(c - a).y, (c - a).x, 0).normalized()
		faces.append([[Vector3(a.x, a.y, 0.5 * thick), Vector3(c.x, c.y, 0.5 * thick), Vector3(c.x, c.y, -0.5 * thick), Vector3(a.x, a.y, -0.5 * thick)], n])
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var ids := PackedInt32Array()
	for f: Array in faces:
		var o := vs.size()
		for q: Vector3 in f[0]:
			vs.append(q)
			ns.append(f[1])
		var front: bool = (vs[o + 1] - vs[o]).cross(vs[o + 2] - vs[o]).dot(f[1]) < 0.0   # a frente é no sentido do relógio
		for k in range(1, (f[0] as Array).size() - 1):
			ids.append_array([o, o + k, o + k + 1] if front else [o, o + k + 1, o + k])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vs
	arr[Mesh.ARRAY_NORMAL] = ns
	arr[Mesh.ARRAY_INDEX] = ids
	_add(arr, Transform3D(Basis.from_euler(rot * (PI / 180.0)), p), col)
	return self

func box(p: Vector3, size: Vector3, col: Color, rot := Vector3.ZERO) -> MB:
	_add(_prim("box"), _xf(p, size, rot), col)
	return self

## Cilindro ou cone (r_top = 0), centrado em p.
func cyl(p: Vector3, r_top: float, r_bot: float, h: float, col: Color, rot := Vector3.ZERO, seg := 14) -> MB:
	var m := CylinderMesh.new()
	m.top_radius = r_top
	m.bottom_radius = r_bot
	m.height = h
	m.radial_segments = seg if not Ui.touch else mini(seg, 7 if maxf(r_top, r_bot) < 0.15 else (10 if maxf(r_top, r_bot) < 0.8 else 14))
	m.rings = 1
	_add(m.get_mesh_arrays(), _xf(p, Vector3.ONE, rot), col)
	return self

func ring(p: Vector3, inner: float, outer: float, col: Color, rot := Vector3.ZERO) -> MB:
	var m := TorusMesh.new()
	m.inner_radius = inner
	m.outer_radius = outer
	m.rings = 20 if not Ui.touch or outer > 1.2 else 12
	m.ring_segments = 8 if not Ui.touch else 5
	_add(m.get_mesh_arrays(), _xf(p, Vector3.ONE, rot), col)
	return self

func build() -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _v
	a[Mesh.ARRAY_NORMAL] = _n
	a[Mesh.ARRAY_COLOR] = _c
	a[Mesh.ARRAY_INDEX] = _i
	if _moves:
		a[Mesh.ARRAY_TEX_UV] = _u
		a[Mesh.ARRAY_TEX_UV2] = _w
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return mesh

# ── Materiais ───────────────────────────────────────────────────────────────

static func toon(outline := 0.035, wind := 0.0, glow_always := 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/toon.gdshader")
	m.set_shader_parameter("wind", wind)
	m.set_shader_parameter("glow_always", glow_always)
	if outline > 0.0:
		var o := ShaderMaterial.new()
		o.shader = load("res://shaders/outline.gdshader")
		o.set_shader_parameter("width", outline)
		o.set_shader_parameter("wind", wind)
		m.next_pass = o
	return m

static func inst(mesh: Mesh, mat: Material, shadow := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
