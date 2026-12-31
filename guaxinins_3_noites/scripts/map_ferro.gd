extends World

## Ferro-velho: contêineres e carros empilhados formam corredores que mudam a cada semente.

func _shape() -> void:
	soil = 3
	land = Color("8a6c50")
	lamp_col = Color("ffe2b0")

func _populate() -> void:
	var used := _keep_out()
	var lit := _lit()
	var tall := _see_through(0.04, 0.0, 1.6)
	var plain := MB.toon(0.03)
	var soft := MB.toon(0.03, 0.8)
	var bare := MB.toon(0.0, 2.2)
	_multi(Props.crane(), [_xf(Vector2.ZERO, 1.0, 0.0)], _see_through(0.04, 0.0, 1.2))
	_block(Vector2.ZERO, 2.3)
	var lamps: Array[Transform3D] = []
	for k in 4:
		lamps.append(_lamp(Vector2.from_angle(TAU * k / 4.0 + _ph[2] + PI / 4.0) * 8.8, used))
	for k in 20:
		var a := TAU * k / 20.0 + 0.1
		var p := Vector2.from_angle(a) * (_ring_r(a) + 2.8)
		if _free(p, 0.6, used):
			lamps.append(_lamp(p, used))
	for q in pois:
		if q["t"] == "gate":
			lamps.append(_lamp(q["p"] + Vector2(3.4, -1.0), used))
	_multi(Models.lamp(), lamps, lit)

	# Corredores: cada parede é uma fila de contêineres ou de carcaças
	var boxes: Array = [[], [], [], []]
	var piles: Array = [[], [], []]
	for t in 5200:
		if walls.size() >= 270:
			break
		var flat := _rng.randf() < 0.5
		var steel := _rng.randf() < 0.45
		var ln := 6.4 if steel else 4.4
		var wd := 2.6 if steel else 2.1
		var n := _rng.randi_range(1, 3)
		var p := _any(Data.MAP_H - 7.0)
		var dir := Vector2(1, 0) if flat else Vector2(0, 1)
		for k in n:
			var c := p + dir * k * (ln + 0.25)
			var sz := Vector2(ln, wd) if flat else Vector2(wd, ln)
			if edge(c) > Data.MAP_H - 6.0 or c.length() < 13.0 or _near_arena(c, 0.0) or _path_at(c) < ln * 0.5 + 0.8 or not _free(c, ln * 0.5 + 0.4, used):
				break
			if k == 0 and in_wall(c, 1.9):
				break
			var close := false
			for w in walls:   # ou encosta na fila, ou deixa passagem larga
				var g := w.grow(3.6).intersects(Rect2(c - sz * 0.5, sz))
				if g and (k == 0 or w != walls[-1]):
					close = true
					break
			if close:
				break
			_wall(Rect2(c - sz * 0.5, sz))
			var x := _xf(c, 1.0, (0.0 if flat else PI / 2.0) + (PI if _rng.randf() < 0.5 else 0.0))
			if steel:
				boxes[_rng.randi() % 4].append(x)
			else:
				piles[_rng.randi() % 3].append(x)
	for v in 4:
		var xs: Array[Transform3D] = []
		xs.assign(boxes[v])
		_multi(Props.container(v), xs, tall)
	for v in 3:
		var xs: Array[Transform3D] = []
		xs.assign(piles[v])
		_multi(Props.wreck(v + 1), xs, tall)
	_multi(Props.tires(), _scatter(48, 1.2, 0.85, 1.2, used, 0.6, 0.85), plain)
	_multi(Props.drum(), _scatter(34, 0.7, 0.8, 1.0, used, 0.4, 0.5), plain)
	_multi(Models.rock_mesh(), _scatter(30, 0.7, 0.6, 1.2, used, 0.3, 0.5), plain)
	_multi(Models.bush(1), _scatter(46, 0.7, 0.7, 1.1, used, 0.4, 0.0), soft)
	_multi(Models.tuft(), _patches(150, 9), bare, false)
	_rim(Props.sheet(), plain)
	_houses(lit)
