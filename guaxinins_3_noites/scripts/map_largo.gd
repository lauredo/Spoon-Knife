extends World

## Largo de São Francisco de Paula, no Centro do Rio. A praça, a igreja e o IFCS ficam sempre no
## lugar; as ruas em volta, o que é terreno e o que é casario mudam com a semente. Fora de escala, de propósito.

const ROAD := 4.0          # meia largura da rua
const SQ := Vector2(22, 17)

var _xs: Array[float] = []
var _zs: Array[float] = []
var _blocks: Array[Rect2] = []   # casario fechado
var _slabs: Array = []           # [x0, x1, frente, fundo, lado]
var _lots: Array[Rect2] = []     # terrenos abertos
var _free_lots: Array[Vector2] = []

func _shape() -> void:
	soil = 1
	land = Color("7a7685")
	lamp_col = Color("ffab52")   # vapor de sódio
	lamp_range = 11.0
	_xs = [-_rng.randf_range(117.0, 121.0), -_rng.randf_range(85.0, 90.0), -_rng.randf_range(54.0, 59.0), -26.0, 26.0, _rng.randf_range(54.0, 59.0), _rng.randf_range(85.0, 90.0), _rng.randf_range(117.0, 121.0)]
	_zs = [-_rng.randf_range(115.0, 119.0), -_rng.randf_range(82.0, 87.0), -_rng.randf_range(51.0, 55.0), -21.0, 21.0, _rng.randf_range(48.0, 53.0), _rng.randf_range(80.0, 85.0), _rng.randf_range(113.0, 118.0)]
	var rim := Data.MAP_H + 10.0
	var xe: Array[float] = [-rim]
	xe.append_array(_xs)
	xe.append(rim)
	var ze: Array[float] = [-rim]
	ze.append_array(_zs)
	ze.append(rim)
	var all: Array[Rect2] = []
	for i in xe.size() - 1:
		for j in ze.size() - 1:
			var a := Vector2(xe[i] + ROAD, ze[j] + ROAD)
			var b := Vector2(xe[i + 1] - ROAD, ze[j + 1] - ROAD)
			var rc := Rect2(a, b - a)
			if i == 4 and (j == 4 or j == 3):
				continue   # a praça, e o quarteirão da igreja com o IFCS
			all.append(rc)
	for k in range(all.size() - 1, 0, -1):
		var j := _rng.randi() % (k + 1)
		var t := all[k]
		all[k] = all[j]
		all[j] = t
	for pass_n in 2:   # os chefes das noites 1 e 2 ganham um terreno inteiro; o da última, a praça
		for rc in all:
			var c := rc.get_center()
			if arenas.size() > pass_n or edge(c) > Data.MAP_H - 35.0 or c.length() < 62.0 or minf(rc.size.x, rc.size.y) < 17.0 or (pass_n == 1 and c.distance_to(arenas[0]) < 110.0):
				continue
			arenas.append(c)
			_lots.append(rc)
			all.erase(rc)
			break
	arenas.append(Vector2(0, 4))
	for rc in all:
		var play := rc.intersection(Rect2(-Data.MAP_H + 1.0, -Data.MAP_H + 1.0, Data.MAP_H * 2.0 - 2.0, Data.MAP_H * 2.0 - 2.0))
		if play.size.x > 14.5 and play.size.y > 14.5 and _lots.size() < 68:
			_open_lot(play)
		else:
			_blocks.append(rc.grow(-1.5))
	for b in _blocks:
		_wall(b)
	_wall(Rect2(-19.4, -47.0, 15.8, 20.6))     # igreja
	_wall(Rect2(-1.4, -47.2, 23.2, 21.4))      # IFCS

## Terreno aberto com casario no fundo: a frente dos prédios olha para quem chega.
func _open_lot(rc: Rect2) -> void:
	var clear := rc
	if rc.size.y > 20.5:
		var s := Rect2(rc.position + Vector2(1.5, 1.5), Vector2(rc.size.x - 3.0, 5.0))
		_wall(s)
		_slabs.append([s, 0])
		clear = Rect2(rc.position + Vector2(0, 6.5), rc.size - Vector2(0, 6.5))
	if rc.size.x > 23.0 and _rng.randf() < 0.75:
		var east := _rng.randf() < 0.5
		var x := clear.end.x - 6.5 if east else clear.position.x + 1.5
		var s := Rect2(x, clear.position.y + 0.5, 5.0, clear.size.y - 2.0)
		_wall(s)
		_slabs.append([s, 3 if east else 1])
		clear = Rect2(clear.position + Vector2(0.0 if east else 6.5, 0), clear.size - Vector2(6.5, 0))
	_lots.append(clear)
	_free_lots.append(clear.get_center())

func _in_square(p: Vector2) -> float:
	return minf(SQ.x - absf(p.x), minf(SQ.y - p.y, p.y + 25.0))

func _plaza_at(p: Vector2) -> float:
	return _in_square(p)

func _path_at(p: Vector2) -> float:
	if _in_square(p) > 0.0:
		return 9.0
	var best := INF
	for x in _xs:
		best = minf(best, absf(p.x - x))
	for z in _zs:
		best = minf(best, absf(p.y - z))
	return best - ROAD

func _find_arenas() -> void:
	pass   # já escolhidos junto com os quarteirões

func _gong_at(k: int) -> Vector2:
	return Vector2(14.5 if _rng.randf() < 0.5 else -14.5, 8.0) if k == 2 else super._gong_at(k)

func _spot(m: float, gap: float, _path_gap: float, want := Callable()) -> Vector2:
	if gap > 12.0:   # lugar grande: um terreno só para ele
		var best := -1
		var miss := INF
		for k in _free_lots.size():
			var score := _rng.randf() + (0.0 if not want.is_valid() or want.call(_free_lots[k]) else 9.0)
			if score < miss:
				miss = score
				best = k
		if best < 0:
			return Vector2.INF
		var c := _free_lots[best]
		_free_lots.remove_at(best)
		return c
	for t in 300:
		var p := _any(m)
		if p.length() < 12.0 or _path_at(p) < 0.5 or in_wall(p, 0.9):
			continue
		var ok := true
		for q in pois:
			if p.distance_to(q["p"]) < gap * (0.75 if q["big"] else 0.3):
				ok = false
				break
		if ok:
			return p
	return Vector2.INF

func _populate() -> void:
	var used := _keep_out()
	var lit := _lit()
	var brick := _see_through(0.045, 0.0, 2.7, true)
	var leafy := _see_through(0.045, 0.6)
	var plain := MB.toon(0.03)
	_multi(Props.statue(), [_xf(Vector2.ZERO, 1.0, 0.0)], plain)
	_block(Vector2.ZERO, 2.4)
	_multi(Props.church(), [_xf(Vector2(-11.5, -26.8), 1.0, 0.0)], brick)
	_multi(Props.ifcs(), [_xf(Vector2(10.2, -28.0), 1.0, 0.0)], brick)

	# Casario
	var rows: Array = [[], [], [], [], [], []]
	for s: Array in _slabs:
		_row(rows, s[0], s[1])
	for b in _blocks:
		var d := minf(5.0, b.size.y * 0.5)
		_row(rows, Rect2(b.position.x, b.end.y - d, b.size.x, d), 0)
		_row(rows, Rect2(b.position.x, b.position.y, b.size.x, d), 2)
		var mid := b.size.y - d * 2.0
		if mid > 0.5:
			var wide := minf(5.0, b.size.x * 0.5)
			_row(rows, Rect2(b.end.x - wide, b.position.y + d, wide, mid), 1)
			_row(rows, Rect2(b.position.x, b.position.y + d, wide, mid), 3)
			if b.size.x > 10.5:
				var c := b.get_center()
				var mi := MB.inst(Props.roof(Vector3(b.size.x - 10.0, 6.2, mid)), brick)
				mi.position = Vector3(c.x, 0, c.y)
				add_child(mi)
	for v in 6:
		var xs: Array[Transform3D] = []
		xs.assign(rows[v])
		_multi(Props.sobrado(v), xs, brick)

	# Postes: na praça e em cada esquina
	var lamps: Array[Transform3D] = []
	for p: Vector2 in [Vector2(-19.5, -15), Vector2(19.5, -15), Vector2(-19.5, 14), Vector2(19.5, 14), Vector2(0, 14.5), Vector2(0, -16)]:
		lamps.append(_lamp(p, used))
	for x in _xs:
		for z in _zs:
			var p := Vector2(x, z) + Vector2(4.6 if x < 0.0 else -4.6, 4.6 if z < 0.0 else -4.6)
			if _free(p, 0.6, used) and not in_wall(p, 0.2):
				lamps.append(_lamp(p, used))
	_multi(Models.lamp(), lamps, lit)

	# A praça: oitis, bancos, banca de jornal e orelhões
	var trees: Array[Transform3D] = []
	for p: Vector2 in [Vector2(-15, -8), Vector2(15, -8), Vector2(-9, 13), Vector2(9, 13), Vector2(-17, 3), Vector2(17, 1)]:
		if _free(p, 1.2, used):
			trees.append(_xf(p, _rng.randf_range(0.9, 1.15), _rng.randf() * TAU))
			used.append(Vector3(p.x, p.y, 1.4))
			_block(p, 0.7)
	for l in _lots:
		for p: Vector2 in [l.position + Vector2(2.2, 2.4), l.end - Vector2(2.2, 2.4), Vector2(l.end.x - 2.2, l.position.y + 2.4)]:
			if _rng.randf() < 0.6 and edge(p) < Data.MAP_H - 4.0 and _free(p, 1.0, used) and not in_wall(p, 0.9):
				trees.append(_xf(p, _rng.randf_range(0.8, 1.1), _rng.randf() * TAU))
				used.append(Vector3(p.x, p.y, 1.4))
				_block(p, 0.7)
	_multi(Props.oiti(), trees, leafy)
	var benches: Array[Transform3D] = []
	for k in 8:
		var p := Vector2(-10.5 + (k % 4) * 7.0, 9.6 if k < 4 else -11.5)
		if _free(p, 1.0, used):
			used.append(Vector3(p.x, p.y, 1.2))
			benches.append(_xf(p, 1.0, PI if k < 4 else 0.0))
			_block(p, 0.75)
	_multi(Models.bench(), benches, plain)
	var stands: Array[Transform3D] = []
	for p: Vector2 in [Vector2(-18.8, -11.5), Vector2(19.0, 7.0 if pois[2]["p"].x < 0.0 else -4.0)]:
		if _free(p, 1.6, used):
			used.append(Vector3(p.x, p.y, 2.6))
			stands.append(_xf(p, 1.0, 0.0))
			_wall(Rect2(p - Vector2(2.1, 1.2), Vector2(4.2, 2.6)))
	_multi(Props.newsstand(), stands, lit)
	var phones: Array[Transform3D] = []
	for b in _blocks + _lots:
		var p := Vector2(b.position.x + 0.2, b.end.y + 0.6) if _rng.randf() < 0.5 else Vector2(b.end.x - 0.2, b.end.y + 0.6)
		if edge(p) < Data.MAP_H - 4.0 and _free(p, 0.6, used) and not in_wall(p, 0.4):
			used.append(Vector3(p.x, p.y, 0.8))
			phones.append(_xf(p, 1.0, _rng.randf_range(-0.6, 0.6)))
			_block(p, 0.35)
	_multi(Props.orelhao(), phones, lit)

	# Carros parados no meio-fio
	var cars: Array = [[], [], [], []]
	for t in 540:
		var down := _rng.randf() < 0.45
		var side := 1.0 if _rng.randf() < 0.5 else -1.0
		var p := Vector2.ZERO
		if down:
			p = Vector2(_xs[_rng.randi() % _xs.size()] + side * 2.9, _rng.randf_range(-Data.MAP_H + 6.0, Data.MAP_H - 6.0))
		else:
			p = Vector2(_rng.randf_range(-Data.MAP_H + 6.0, Data.MAP_H - 6.0), _zs[_rng.randi() % _zs.size()] + side * 2.9)
		if _in_square(p) > -1.0 or not _free(p, 3.4, used):
			continue
		var cross := false
		for v: float in (_zs if down else _xs):
			cross = cross or absf((p.y if down else p.x) - v) < 7.5
		if cross:
			continue
		used.append(Vector3(p.x, p.y, 3.0))
		cars[_rng.randi() % 4].append(_xf(p, 1.0, (0.0 if down else PI / 2.0) + (PI if side > 0.0 else 0.0)))
		var sz := Vector2(1.9, 4.4) if down else Vector2(4.4, 1.9)
		_wall(Rect2(p - sz * 0.5, sz))
	for v in 4:
		var xs: Array[Transform3D] = []
		xs.assign(cars[v])
		_multi(Props.car(v), xs, lit)

	# Placas com os nomes de verdade
	for q: Array in [["R. DO OUVIDOR", Vector2(22.6, -16.0)], ["R. DO TEATRO", Vector2(-22.6, 16.4)], ["R. DOS ANDRADAS", Vector2(-22.6, -24.0)], ["R. RAMALHO ORTIGÃO", Vector2(22.6, 16.4)]]:
		_sign(q[0], q[1])
	var t := Label3D.new()
	t.text = "IFCS · UFRJ"
	t.font = Ui.font()
	t.font_size = 72
	t.pixel_size = 0.011
	t.modulate = Color("4a3a34")
	t.outline_size = 0
	t.position = Vector3(10.2, 9.93, -25.55)
	add_child(t)

	_rim(Props.barrier(), plain, func(p: Vector2) -> bool: return in_wall(p, 0.3))
	var ring: Array = [[], [], [], [], [], []]
	for q: Array in _around(6.0, 5.5):
		if not in_wall(q[0], 3.0):
			ring[_rng.randi() % 6].append(_xf(q[0], 1.0, q[1]))
	for v in 6:
		var xs: Array[Transform3D] = []
		xs.assign(ring[v])
		_multi(Props.sobrado(v), xs, brick)

func _sign(text: String, p: Vector2) -> void:
	var b := MB.new().cyl(Vector3(0, 1.4, 0), 0.05, 0.05, 2.8, Color("6d7488"), Vector3.ZERO, 6)
	b.box(Vector3(0, 2.75, 0.05), Vector3(2.5, 0.52, 0.07), Color("2456a6"))
	var mi := MB.inst(b.build(), MB.toon(0.03))
	mi.position = Vector3(p.x, 0, p.y)
	add_child(mi)
	var l := Label3D.new()
	l.text = text
	l.font = Ui.font()
	l.font_size = 44
	l.pixel_size = 0.0055
	l.outline_size = 0
	l.position = Vector3(p.x, 2.75, p.y + 0.10)
	add_child(l)

## Uma fileira de sobrados que ocupa o retângulo. lado: 0 frente para +Z, 1 +X, 2 -Z, 3 -X
func _row(rows: Array, rc: Rect2, side: int) -> void:
	var along := rc.size.x if side % 2 == 0 else rc.size.y
	var deep := rc.size.y if side % 2 == 0 else rc.size.x
	var n := maxi(1, roundi(along / 5.5))
	var step := along / n
	var last := -1
	for k in n:
		var at := step * (k + 0.5)
		var p := Vector2.ZERO
		match side:
			0: p = Vector2(rc.position.x + at, rc.end.y)
			1: p = Vector2(rc.end.x, rc.position.y + at)
			2: p = Vector2(rc.position.x + at, rc.position.y)
			3: p = Vector2(rc.position.x, rc.position.y + at)
		if edge(p) > Data.MAP_H + 16.0:
			continue
		var v := _rng.randi() % 6
		if v == last:
			v = (v + 1) % 6
		last = v
		var b := Basis(Vector3.UP, [0.0, PI / 2.0, PI, -PI / 2.0][side]) * Basis.from_scale(Vector3(step / 5.5, _rng.randf_range(0.90, 1.06), deep / 5.0))
		rows[v].append(Transform3D(b, Vector3(p.x, 0, p.y)))
