class_name Fog
extends Node3D

## O desenho da névoa. Quem decide centro, raio e dano é game.gd.

var _m: Array[ShaderMaterial] = []

func _ready() -> void:
	var fn := FastNoiseLite.new()
	fn.frequency = 0.012
	var nt := NoiseTexture2D.new()
	nt.width = 256
	nt.height = 256
	nt.seamless = true
	nt.noise = fn
	for k in 3:
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/fog.gdshader")
		m.set_shader_parameter("noise", nt)
		m.set_shader_parameter("level", float(k))
		m.render_priority = 1 + k
		var q := PlaneMesh.new()
		q.size = Vector2.ONE * 330.0
		var mi := MB.inst(q, m, false)
		mi.position.y = [0.13, 1.3, 2.7][k]
		add_child(mi)
		_m.append(m)

func show_zone(c: Vector2, r: float) -> void:
	visible = r < 300.0
	for m in _m:
		m.set_shader_parameter("zone", Vector3(c.x, c.y, r))
