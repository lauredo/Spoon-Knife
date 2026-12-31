extends World

## Praia de Muriqui: mar ao norte, areia, calçadão em ondas e o gramado das casas ao sul.

var _shore := Vector3(-75.0, 6.0, 0.0)
var _cross: Array[float] = []

func _shape() -> void:
	soil = 2
	land = Color("d9bd84")
	_shore = Vector3(_rng.randf_range(-80.0, -68.0), _rng.randf_range(4.0, 8.0), _rng.randf() * TAU)
	for k in 7:   # ruas que sobem do calçadão até as casas
		_cross.append((k - 3) * 41.0 + _rng.randf_range(-8.0, 8.0))

## A mesma conta do ground.gdshader
func coast(x: float) -> float:
	return _shore.x + sin(x * 0.045 + _shore.z) * _shore.y + sin(x * 0.11 + _shore.z * 2.0) * 1.5

func _ground_look(m: ShaderMaterial) -> void:
	m.set_shader_parameter("shore", _shore)

func _dry(p: Vector2, gap := 0.0) -> bool:
	return p.y > coast(p.x) + 2.5 + gap

## Dá para molhar as patas, não para nadar.
func inside(p: Vector2, r: float) -> Vector2:
	p = super.inside(p, r)
	p.y = maxf(p.y, coast(p.x) - 2.6 + r)
	return p

func _walk(x: float) -> float:
	return 17.0 + sin(x * 0.035 + _ph[0]) * 5.0

func _path_at(p: Vector2) -> float:
	var best := absf(p.y - _walk(p.x)) - 2.7
	if p.y > _walk(p.x):
		for k in _cross.size():
			best = minf(best, absf(p.x - _cross[k] - sin(p.y * 0.06 + k * 2.0) * 5.0) - 1.4)
		for z: float in [72.0, 118.0]:   # as ruas das casas
			best = minf(best, absf(p.y - z - sin(p.x * 0.05 + _ph[1]) * 5.0) - 1.4)
	return best

func _chart_col(p: Vector2) -> Color:
	if p.y < coast(p.x):
		return Color("3f9fc4")
	return land if p.y < 28.0 else Color("6fae55")

func _populate() -> void:
	var used := _keep_out()
	_wood.seed = int(_rng.seed) % 9999
	_wood.frequency = 0.035
	var lit := _lit()
	var leafy := _see_through(0.045, 0.7)
	var soft := MB.toon(0.03, 0.8)
	var plain := MB.toon(0.03)
	var bare := MB.toon(0.0, 2.2)
	_multi(Props.shower(), [_xf(Vector2.ZERO, 1.0, 0.0)], plain)
	_block(Vector2.ZERO, 2.3)

	var lamps: Array[Transform3D] = []
	for k in 4:
		lamps.append(_lamp(Vector2.from_angle(TAU * k / 4.0 + PI / 4.0) * 8.8, used))
	for k in 25:
		var x := -144.0 + k * 12.0
		var p := Vector2(x, _walk(x) + (3.6 if k % 2 == 0 else -3.6))
		if _free(p, 0.6, used):
			lamps.append(_lamp(p, used))
	for q in pois:
		if q["t"] == "gate" and _path_at(q["p"]) > -1.0:
			lamps.append(_lamp(q["p"] + Vector2(3.4, -1.0), used))
	_multi(Models.lamp(), lamps, lit)

	var huts: Array[Transform3D] = []
	for t in 130:
		if huts.size() >= 14:
			break
		var x := _rng.randf_range(-Data.MAP_H + 10.0, Data.MAP_H - 10.0)
		var p := Vector2(x, _walk(x) - 6.5)
		if not _free(p, 4.5, used):
			continue
		used.append(Vector3(p.x, p.y, 4.5))
		huts.append(_xf(p, 1.0, 0.0))
		_wall(Rect2(p - Vector2(2.4, 1.7), Vector2(4.8, 3.4)))
	_multi(Props.kiosk(), huts, lit)
	var benches: Array[Transform3D] = []
	for k in 27:
		var x := -138.0 + k * 10.6
		var p := Vector2(x, _walk(x) + 3.9)
		if _free(p, 1.0, used) and _path_at(p) > 0.4:
			used.append(Vector3(p.x, p.y, 1.2))
			benches.append(_xf(p, 1.0, PI))
			_block(p, 0.75)
	_multi(Models.bench(), benches, plain)

	_where = func(p: Vector2) -> bool: return p.y < coast(p.x) + 11.0
	for v in 2:
		_multi(Props.boat(v), _scatter(6, 1.7, 0.95, 1.15, used, 1.0, 1.25), plain)
	_multi(Models.rock_mesh(), _scatter(30, 0.7, 0.9, 2.0, used, 0.3, 0.55), plain)
	_where = func(p: Vector2) -> bool: return p.y < _walk(p.x) - 5.0
	for v in 3:
		_multi(Props.umbrella(v), _scatter(15, 1.5, 0.95, 1.1, used, 0.6, 0.0), _see_through(0.03, 0.0))
	_where = func(p: Vector2) -> bool: return p.y > coast(p.x) + 9.0
	_multi(Props.palm(), _scatter(75, 1.1, 0.9, 1.25, used, 0.8, 0.28), leafy)
	_where = func(p: Vector2) -> bool: return p.y > 32.0
	for v in 2:
		_multi(Models.tree(v), _scatter(24, 1.35, 0.9, 1.3, used, 1.2, 0.32), leafy)
		_multi(Models.bush(v), _scatter(50, 0.7, 0.8, 1.3, used, 0.4, 0.0), soft)
	for c: Color in [Color("ffffff"), Color("ff8fb0"), Color("ffd257")]:
		_multi(Models.flower(c), _patches(20, 12), bare, false)
	_where = func(p: Vector2) -> bool: return p.y > 24.0
	_multi(Models.tuft(), _patches(260, 9), bare, false)
	_where = Callable()
	_rim(Models.fence(), plain, func(p: Vector2) -> bool: return p.y < coast(p.x) + 1.0)
	_houses(lit, func(p: Vector2) -> bool: return p.y < coast(p.x) + 14.0)
