class_name Champ
extends Boss

## Mini chefe: mora numa toca marcada no mapa, dorme até alguém chegar e desiste se todos fugirem.
## Usa as mesmas peças do chefe da noite (avisos, investidas, faixas), com golpes só dele em SET.

const SET := {
	Data.M_RAT: ["ninhada", "sentada", "sentada"],
	Data.M_BIRD: ["ovos", "chuveiro"],
	Data.M_DOG: ["zigue", "latido"],
	Data.M_GULL: ["rasga", "grito"],
	Data.M_CRAB: ["pincadas", "espuma"],
	Data.M_KNIFE: ["xis", "encosta"],
	Data.M_GUN: ["tiro", "recuo"],
	Data.M_BAT: ["terremoto", "roda"],
	Data.M_SCRAP: ["helice", "gelo"],
}
const LEASH := 30.0

var stolen := 0
var _shut := 0.0        # segundos dentro do casco
var _bruise := 0.0      # quanto apanhou desde a última vez que fechou

func enter(e: Ent) -> void:
	b = e
	_hit = e.dmg

func _in_ring(p: Vector2, r: float) -> Vector2:
	return g.world.inside(p, r)   # a névoa não segura mini chefe

func taken(_by: PState, _direct: bool) -> float:
	if _shut > 0.0:
		_guard("CASCO!")
		return 0.15
	return 1.0

func took(amount: float) -> void:
	_bruise += amount / b.max_hp
	if b.kind == Data.M_CRAB and _shut <= 0.0 and _bruise > 0.16 and b.mode != Game.IDLE:
		_bruise = 0.0
		_stop()
		_shut = 2.0
		b.mode = Game.REST
		b.vel = Vector2.ZERO
		_do(0.0, func() -> void: _warn(b.pos, b.r + 4.4, 1.9, 0.0, 1.3))
		_do(2.0, func() -> void: b.mode = Game.LUNGE)
		_wait = 0.0

func tick(d: float) -> void:
	_tick_hazards(d)
	if b == null or b.dead:
		return
	var up := g.alive()
	if up.is_empty():
		return
	_clank -= d
	_shut -= d
	if not _afflict(d):
		return
	var close := up[0]
	for s in up:
		if s.pos.distance_squared_to(b.pos) < close.pos.distance_squared_to(b.pos):
			close = s
	var gap := close.pos.distance_to(b.pos)
	if b.mode == Game.IDLE:
		if gap < 10.0:
			_wake(close)
		return
	if b.mode == Game.HOME:
		var v := b.home - b.pos
		b.vel = v.normalized() * 9.0
		b.pos = _in_ring(g.world.off_walls(b.pos + b.vel * d, 1.0), 1.0)
		b.hp = minf(b.max_hp, b.hp + b.max_hp * 0.2 * d)
		if v.length() < 0.8 or b.think > 12.0:
			b.pos = b.home
			b.vel = Vector2.ZERO
			b.mode = Game.IDLE
		b.think += d
		return
	if b.target == null or b.target.downed or not g.states.has(b.target.id) or b.target.pos.distance_to(b.pos) > 22.0:
		b.target = close
	if _jump.is_empty() and (b.pos.distance_to(b.home) > LEASH or gap > 27.0):
		_stop()
		hazards.clear()
		b.think = 0.0
		b.mode = Game.HOME
		return
	if phase == 0 and b.hp < b.max_hp * 0.5 and _jump.is_empty() and _shut <= 0.0:   # na metade da vida, aperta o passo
		phase = 1
		g._ev([Game.EV_TELL, b.pos])
	_act(d, up)

func _wake(who: PState) -> void:
	b.mode = Game.CHASE
	b.target = who
	b.think = 0.0
	_wait = 0.9
	g._ev([Game.EV_ALERT, b.pos])

func _choose() -> void:
	b.target = g.alive().pick_random() if b.taunt <= 0.0 and randf() < 0.3 else b.target
	var all: Array = SET[b.kind]
	var pool: Array = all.filter(func(x: String) -> bool: return x != _last)
	_last = pool.pick_random()
	if b.target.pos.distance_to(b.pos) > 16.0 and b.kind != Data.M_GUN:   # longe demais: chega perto primeiro
		_wait = 0.4
		return
	call("_c_" + _last)
	_wait = float(_plan[0][0])

func _rest(t: float) -> void:
	_do(t, func() -> void: b.mode = Game.REST)

# ── Ratazana-Mãe: solta ninhadas e senta em cima de quem estiver perto ──────

func _c_ninhada() -> void:
	_do(0.0, _tell)
	_do(0.8, func() -> void:
		for k in 3 + phase:
			if g.foes.size() < Data.MAX_FOES:
				var e := g._spawn(Data.RAT, false, g.world.resolve(b.pos + Vector2.from_angle(TAU * k / 4.0 + 0.4) * 2.8, 0.5))
				e.mode = Game.CHASE
				e.hunt = true
				g._ev([Game.EV_PUFF, e.pos, Color("d9a8c0"), 6]))
	_rest(0.3)

func _c_sentada() -> void:
	for k in 2 + phase:
		_do(0.15, func() -> void: _hop(9.0, 1.7, 0.8 / _k()))
		_do(0.8 / _k() + 0.05, func() -> void: _face(b.to))
	_rest(0.5)

# ── Pombo-Bomba: fileira de ovos na sua direção, ou dois círculos em volta ──

func _c_ovos() -> void:
	var line := {}
	_do(0.0, _tell)
	for k in 6 + 2 * phase:
		_do(0.45 if k == 0 else 0.11, func() -> void:
			if k == 0:
				line["d"] = _aim()
				line["p"] = b.pos
				b.mode = Game.LUNGE
			_warn(line["p"] + line["d"] * (2.4 + 2.3 * k), 1.8, 0.8))
	_rest(0.5)

func _c_chuveiro() -> void:
	_do(0.0, _tell)
	_do(0.4, func() -> void:
		b.mode = Game.LUNGE
		for k in 7:
			_warn(b.pos + Vector2.from_angle(TAU * k / 7.0) * 3.2, 1.7, 0.85)
		for k in 11:
			_warn(b.pos + Vector2.from_angle(TAU * k / 11.0 + 0.3) * 6.9, 1.7, 1.55))
	_rest(1.0)

# ── Caramelo Raivoso: corre em zigue-zague e late forte ─────────────────────

func _c_zigue() -> void:
	var way: Array[Vector2] = []
	_do(0.0, func() -> void:
		var dir := _aim()
		_face(dir)
		way.append(b.pos)
		var side := 0.62 if randf() < 0.5 else -0.62
		for k in 3 + phase:
			var a := way[-1]
			var z := _spot(a + dir.rotated(side) * 7.5, 1.0)
			side = -side
			way.append(z)
			if a.distance_to(z) > 0.5:
				g._ev([Game.EV_CHARGE, a, (z - a).normalized(), a.distance_to(z), 0.8 + k * 0.3, 2.0 * b.r + 0.3]))
	for k in 3 + phase:
		_do(0.8 if k == 0 else 0.3, func() -> void:
			b.mode = Game.LUNGE
			_jump = {"a": b.pos, "b": way[k + 1], "t": 0.0, "l": 0.28, "hot": true})
	_rest(0.9)

func _c_latido() -> void:
	for k in 1 + phase:
		_do(0.05, func() -> void: _cone(8.5, 0.8 / _k(), 0.9))
		_do(0.8 / _k(), func() -> void: b.mode = Game.LUNGE)
	_rest(0.5)

# ── Gaivota Ladra: cada rasante que acerta leva moedas ──────────────────────

func _c_rasga() -> void:
	for k in 2 + phase:
		_do(0.15, func() -> void:
			var dir := _aim()
			_face(dir)
			_strip(b.pos, dir, 13.0, 2.0 * b.r + 0.5, 0.65 / _k(), 0.9)
			hazards[-1]["bite"] = _steal)
		_do(0.65 / _k(), func() -> void:
			b.mode = Game.LUNGE
			_jump = {"a": b.pos, "b": _spot(b.pos + b.to * 13.0, 1.0), "t": 0.0, "l": 0.32, "h0": 0.9, "h1": 0.9})
		_do(0.35, func() -> void: _face(b.to))
	_rest(0.8)

func _steal(s: PState) -> void:
	var n := mini(s.coins, 12 + 8 * g.day)
	if n > 0:
		s.coins -= n
		stolen += n
		g._ev([Game.EV_GUARD, s.pos, "-%d MOEDAS" % n])

func _c_grito() -> void:
	_do(0.0, _tell)
	for k in 2 + phase:
		_do(0.5, func() -> void: _fan(Data.FEATHER, 5, 1.0, 11.0, 1.8, 0.7))

# ── Guaiamum Blindado: fecha o casco quando apanha muito e estoura ──────────

func _c_pincadas() -> void:
	_do(0.0, func() -> void:
		var dir := _aim()
		_face(dir)
		for k in 4:
			_warn(b.pos + dir * (b.r + 0.9 + 2.2 * k), 1.6 + 0.2 * k, (0.7 + 0.14 * k) / _k()))
	_do(0.75 / _k(), func() -> void: b.mode = Game.LUNGE)
	_rest(0.9)

func _c_espuma() -> void:
	_do(0.0, _tell)
	for k in 3 + phase:
		_do(0.3, func() -> void:
			b.mode = Game.LUNGE
			var dir := _aim().rotated((k - 1) * 0.7)
			var e := g.combat.foe_shot(Data.BUBBLE, b.pos + dir * b.r, dir * 6.0, _hit * 0.7, 5.0)
			if e != null:
				e.target = b.target
			g._ev([Game.EV_GUN, b.pos, dir, Data.BUBBLE]))
	_rest(0.4)

# ── Açougueiro: cortes em X onde você está ──────────────────────────────────

func _c_xis() -> void:
	for k in 2 + phase:
		_do(0.0 if k == 0 else 0.55 / _k(), func() -> void:
			var dir := _aim()
			_face(dir)
			var c := b.target.pos + b.target.vel * 0.2
			for a: float in [PI / 4.0, -PI / 4.0]:
				var v := dir.rotated(a + k * PI / 4.0)
				_strip(c - v * 5.0, v, 10.0, 1.7, 0.85 / _k(), 1.0))
	_do(0.85 / _k(), func() -> void: b.mode = Game.LUNGE)
	_rest(0.6)

func _c_encosta() -> void:
	_charge(0.0, 0.6 / _k(), 9.0, 24.0, 0.4)
	_do(0.1, func() -> void: _warn(b.pos, b.r + 2.9, 0.6 / _k(), 0.0, 1.1))
	_do(0.6 / _k(), func() -> void: b.mode = Game.LUNGE)
	_rest(0.6)

# ── Olho de Vidro: tiro de longe, um de cada vez, e recua deixando bomba ────

func _c_tiro() -> void:
	for k in 2 + phase:
		_do(0.2, func() -> void:
			_face(_aim())
			g._ev([Game.EV_AIM, b.pos, b.to, 28.0, 0.75 / _k()]))
		_do(0.75 / _k(), func() -> void:
			b.mode = Game.LUNGE
			g.combat.foe_shot(Data.BULLET, b.pos + b.to * b.r, b.to * 36.0, _hit * 1.25, 0.9)
			g._ev([Game.EV_GUN, b.pos, b.to, Data.BULLET])
			g._ev([Game.EV_STRIP, b.pos, b.to, 12.0, 0.3]))
	_rest(0.5)

func _c_recuo() -> void:
	_do(0.0, func() -> void:
		var away := -_aim().rotated(randf_range(-0.7, 0.7))
		_warn(b.pos, 3.4, 0.9, 0.0, 1.2)
		b.mode = Game.LUNGE
		_jump = {"a": b.pos, "b": _spot(b.pos + away * 9.0, 1.0), "t": 0.0, "l": 0.5, "top": 1.6})
	_do(0.55, func() -> void: _fan(Data.BULLET, 3 + phase, 0.7, 14.0, 1.4, 0.7))
	_rest(0.3)

# ── Leão de Chácara: o chão racha em linha, ou em volta dele ────────────────

func _c_terremoto() -> void:
	for side in 1 + phase:
		_do(0.0 if side == 0 else 0.4, func() -> void:
			var dir := _aim()
			_face(dir)
			for k in 5:
				_warn(b.pos + dir * (b.r + 1.0 + 2.7 * k), 1.5 + 0.28 * k, (0.75 + 0.13 * k) / _k(), 0.0, 1.1))
		_do(0.75 / _k(), func() -> void: b.mode = Game.LUNGE)
	_rest(0.8)

func _c_roda() -> void:
	_do(0.0, func() -> void:
		_face(_aim())
		_warn(b.pos, b.r + 1.9, 0.7 / _k()))
	_do(0.75 / _k(), func() -> void:
		b.mode = Game.LUNGE
		for k in 10:   # o segundo golpe pega quem fugiu pouco
			_warn(b.pos + Vector2.from_angle(TAU * k / 10.0) * (b.r + 4.1), 1.6, 0.75 / _k()))
	_rest(0.9)

# ── Geladeira Assombrada: hélice de raios de frio e poças geladas ───────────

func _c_helice() -> void:
	var a0 := randf() * TAU
	for k in 3 + phase:
		_do(0.0 if k == 0 else 0.6 / _k(), func() -> void:
			_face(_aim())
			for j in 4:
				_strip(b.pos, Vector2.from_angle(a0 + k * 0.42 + j * PI / 2.0), 10.0, 1.8, 0.85 / _k()))
	_do(0.85 / _k(), func() -> void: b.mode = Game.LUNGE)
	_rest(0.6)

func _c_gelo() -> void:
	_do(0.0, func() -> void:
		_tell()
		for k in 3 + phase:
			var s: PState = g.alive().pick_random()
			_warn(g.world.inside(s.pos + s.vel * 0.3 + Vector2.from_angle(randf() * TAU) * (3.6 if k > 0 else 0.0), 1.0), 2.5, 0.9 + k * 0.12, 5.0, 0.8))
	_rest(0.7)
