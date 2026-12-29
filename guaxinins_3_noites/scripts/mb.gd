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

static func _prim(key: String) -> Array:
	if _cache.has(key):
		return _cache[key]
	var m: PrimitiveMesh
	match key:
		"ball":
			var s := SphereMesh.new()
			s.radius = 1.0
			s.height = 2.0
			s.radial_segments = 18
			s.rings = 9
			m = s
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
	_add(_prim("ball"), _xf(p, s, rot), col)
	return self

func rock(p: Vector3, s: Vector3, col: Color, rot := Vector3.ZERO) -> MB:
	_add(_prim("rock"), _xf(p, s, rot), col)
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
	m.radial_segments = seg
	m.rings = 1
	_add(m.get_mesh_arrays(), _xf(p, Vector3.ONE, rot), col)
	return self

func ring(p: Vector3, inner: float, outer: float, col: Color, rot := Vector3.ZERO) -> MB:
	var m := TorusMesh.new()
	m.inner_radius = inner
	m.outer_radius = outer
	m.rings = 20
	m.ring_segments = 8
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
