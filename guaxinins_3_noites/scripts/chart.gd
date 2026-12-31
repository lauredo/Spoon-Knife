class_name Chart
extends Control

## O mapa. full = false: minimapa redondo em volta de você. full = true: o mapa inteiro, quadrado,
## usado no M e na escolha de onde entrar.

const RANGE := 52.0
var game: Game
var full := false
var _bg: ColorRect
var _mat: ShaderMaterial

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/chart.gdshader")
	_mat.set_shader_parameter("tex", game.world.chart)
	_mat.set_shader_parameter("half_map", Data.MAP_H)
	_mat.set_shader_parameter("disc", not full)
	_mat.set_shader_parameter("span", span())
	_bg = ColorRect.new()
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg.material = _mat
	_bg.show_behind_parent = true
	add_child(_bg)

func span() -> float:
	return Data.MAP_H + 3.0 if full else RANGE

func eye() -> Vector2:
	return Vector2.ZERO if full or not game.states.has(game.me) else game.states[game.me].pos

## Do mundo para dentro do desenho
func at(p: Vector2) -> Vector2:
	return size * 0.5 + (p - eye()) * (size.x * 0.5 / span())

var _wait := 0.0
func _process(d: float) -> void:
	if not is_visible_in_tree():
		return
	_wait -= d
	if _wait > 0.0:
		return
	_wait = 0.033
	var n := game.next_zone()
	_mat.set_shader_parameter("eye", eye())
	_mat.set_shader_parameter("zone", Vector3(game.zone_c.x, game.zone_c.y, game.zone_r))
	_mat.set_shader_parameter("next", Vector3(game.zone_c.x, game.zone_c.y, n))
	_mat.set_shader_parameter("night", game.world.night_k)
	queue_redraw()

func _diamond(p: Vector2, z: float, c: Color) -> void:
	draw_colored_polygon(PackedVector2Array([p + Vector2(0, -z), p + Vector2(z, 0), p + Vector2(0, z), p + Vector2(-z, 0)]), c)

## Cabeça com chifres: mini chefe. Com coroa: o chefe da noite.
func _horns(p: Vector2, z: float, c: Color) -> void:
	for k: Array in [[z + 2.5, Ui.INK], [z, c]]:
		var r: float = k[0]
		draw_circle(p, r, k[1])
		for s: float in [-1.0, 1.0]:
			draw_colored_polygon(PackedVector2Array([p + Vector2(s * r * 0.95, -r * 0.1), p + Vector2(s * r * 1.05, -r * 1.35), p + Vector2(s * r * 0.25, -r * 0.9)]), k[1])
	for s: float in [-1.0, 1.0]:
		draw_circle(p + Vector2(s * z * 0.38, z * 0.05), z * 0.2, Ui.INK)

func _crown(p: Vector2, z: float, c: Color) -> void:
	for k: Array in [[2.5, Ui.INK], [0.0, c]]:
		var g: float = k[0]
		draw_circle(p, z + g, k[1])
		draw_colored_polygon(PackedVector2Array([p + Vector2(-z - g, -z * 0.5), p + Vector2(-z * 1.05 - g, -z * 1.75 - g), p + Vector2(-z * 0.45, -z * 1.15), p + Vector2(0, -z * 2.0 - g * 1.4),
			p + Vector2(z * 0.45, -z * 1.15), p + Vector2(z * 1.05 + g, -z * 1.75 - g), p + Vector2(z + g, -z * 0.5)]), k[1])
	for s: float in [-1.0, 1.0]:
		draw_circle(p + Vector2(s * z * 0.38, 0), z * 0.2, Ui.INK)

func _name(p: Vector2, t: String, c: Color, sz := 14) -> void:
	var f := Ui.font()
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	var o := Vector2(clampf(p.x - w * 0.5, 4.0, size.x - w - 4.0), p.y)
	draw_string_outline(f, o, t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 6, Ui.INK)
	draw_string(f, o, t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, c)

func _draw() -> void:
	if game == null or not game.states.has(game.me):
		return
	var c := size * 0.5
	var r := size.x * 0.5
	if full:
		draw_rect(Rect2(Vector2.ZERO, size), Ui.INK, false, 5.0)
	else:
		draw_arc(c, r + 1.5, 0, TAU, 64, Ui.INK, 5.0, true)
	var big := 1.35 if full else 1.0
	for q in game.world.pois:
		if not q["on"]:
			continue
		var v := at(q["p"]) - c
		var far := not full and v.length() > r - 9.0
		var p := c + (v if full else v.limit_length(r - 8.0))
		match q["t"]:
			"camp":
				if far:
					continue
				var sz := (4.6 + int(q["size"]) * 1.3) * big
				draw_circle(p, sz + 2.0, Ui.INK)
				draw_circle(p, sz, (Data.EMBERS[q["ember"]]["col"] as Color).lightened(0.15))
			"lair":   # mini chefe: os de longe ficam na beirada, apontando o caminho
				if far and v.length() > r * 2.0:
					continue
				_horns(p, (5.5 if far else 7.5) * big, Color("ff9a3d"))
				if full:
					_name(p + Vector2(0, 26), Data.nice(game.lair_kind(q)), Color("ffd09a"), 13)
			"arsenal":
				if far and v.length() > r * 1.6:
					continue
				_diamond(p, (8.5 if not far else 7.0) * big, Ui.INK)
				_diamond(p, (6.2 if not far else 4.8) * big, Color("d9a8ff"))
			"totem":
				if not far:
					draw_rect(Rect2(p - Vector2(5, 5) * big, Vector2(10, 10) * big), Ui.INK)
					draw_rect(Rect2(p - Vector2(3.5, 3.5) * big, Vector2(7, 7) * big), Color("b06bff"))
			"shop":
				if not far:
					draw_rect(Rect2(p - Vector2(6, 5) * big, Vector2(12, 10) * big), Ui.INK)
					draw_rect(Rect2(p - Vector2(4.5, 3.5) * big, Vector2(9, 7) * big), Color("ff7a6b"))
			"chest":
				if not far:
					draw_circle(p, 3.2 if not full else 2.6, Color("ffd257"))
	# O chefe: enquanto ele não chega, o lugar onde vai aparecer
	var spot := game.zone_c
	if game.boss_frac >= 0.0:
		for e in game.foes:
			if Data.is_boss(e.kind):
				spot = e.pos
	var bp := at(spot) - c
	bp = c + (bp if full else bp.limit_length(r - 12.0))
	if game.spot_t > 0.0:   # lugar novo: ondas chamam o olho para ele
		for k in 2:
			var w := fmod(game.spot_t * 0.9 + k * 0.5, 1.0)
			draw_arc(bp, lerpf(34.0, 9.0, w) * big, 0, TAU, 32, Color(1.0, 0.42, 0.32, w), 3.5, true)
	_crown(bp, (8.0 + 0.8 * sin(Time.get_ticks_msec() * 0.005)) * big, Color("ff4d3d"))
	if full:
		_name(bp + Vector2(0, 32), Data.ENEMIES[game.tonight()]["name"], Color("ffb3a6"), 17)
	for s: PState in game.states.values():
		if game.gating:
			continue
		var v := at(s.pos) - c
		var p := c + (v if full else v.limit_length(r - 6.0))
		draw_circle(p, 6.0 * big, Color.WHITE)
		draw_circle(p, 4.4 * big, Raccoon.COLORS[s.color] if not s.downed else Color("ff3b30"))
