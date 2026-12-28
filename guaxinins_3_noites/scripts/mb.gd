class_name MB
extends RefCounted

## Construtor de malhas: junta formas simples numa malha só, com cor por vértice.
## O alfa da cor abaixo de 1 marca partes que brilham (ver toon.gdshader).

var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()
var _i := PackedInt32Array()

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
	for k in ids:
		_i.append(base + k)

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
