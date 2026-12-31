class_name Combat
extends RefCounted

## Ataques e skills das classes. Só o anfitrião roda isto; o resto vê pelos acontecimentos.

const HIT_GAUGE := {"bardo": 5.0, "white": 8.0, "black": 10.0}

var g: Game
const SWING := [[0.72, 0.72], [0.46, 0.46, 0.68]]   # tempo de cada golpe da espada, por postura
const SWING_HIT := 0.38   # em que ponto do golpe a lâmina passa na frente

var zones: Array[Dictionary] = []   # Ley Lines ativas: {p, r, t, by}
var crosses: Array[Dictionary] = []   # Cruz Magna em andamento: {by, n, t, dmg}
var meteors: Array[Dictionary] = []   # caindo: {by, p, r, t, dmg}
const CROSS_R := [2.6, 4.3, 6.2]   # raio de cada onda
const CROSS_WAIT := 0.42
var pools: Array[Dictionary] = []     # chão em chamas, gelado ou florido: {by, p, r, t, tick, kind, dps}
var storms: Array[Dictionary] = []    # relâmpagos do Meteoro da Tempestade: {by, p, r, n, t, dmg}
var _zaps := 0                        # saltos de raio que ainda cabem neste instante
const POOL_T := 5.0
const LEY_STEP := 1.5              # mais perto que isto do centro, reposicionar não faz nada (nem gasta a vez)
const STAB := [0.28, 0.28, 0.28, 0.46]   # tempo de cada corte das adagas; o quarto é duplo
const RUSH_LEN := 6.6              # Passo Mortal: distância e duração
const RUSH_T := 0.22
const RUSH_W := 1.25               # quem estiver a essa distância do caminho leva
const FLURRY_GAP := 0.11
var rushes: Array[Dictionary] = []    # Passos em andamento: {by, path, dir, t, dmg, hit, won, eco}
var flurries: Array[Dictionary] = []  # Rajadas: {by, p, r, n, t, dmg}
const METEOR_FALL := 0.8           # do fim da conjuração até bater no chão

func _init(game: Game) -> void:
	g = game

func fill(s: PState, v: float) -> void:
	s.gauge = clampf(s.gauge + v, 0.0, 100.0)

func tick(d: float) -> void:
	for k in range(zones.size() - 1, -1, -1):
		zones[k]["t"] -= d
		if zones[k]["t"] <= 0.0 or not g.states.has(zones[k]["by"]):
			zones.remove_at(k)
	_zaps = 6
	_tick_crosses(d)
	_tick_meteors(d)
	_tick_pools(d)
	_tick_storms(d)
	_tick_rushes(d)
	_tick_flurries(d)
	for s: PState in g.states.values():
		if s.downed:
			s.buff["pocao"] = 0.0
		elif s.on("pocao"):
			s.hp = minf(s.max_hp, s.hp + s.max_hp * s.pot_heal() * minf(d, s.buff["pocao"]) / Data.POT_T)
		for b: String in s.buff:
			s.buff[b] = maxf(0.0, float(s.buff[b]) - d)
		s.mode_cd -= d
		s.ley_t = maxf(0.0, s.ley_t - d)
		for k in s.scd.size():
			s.scd[k] = maxf(0.0, float(s.scd[k]) - d)
		s.shield_t -= d
		if s.shield_t <= 0.0:
			s.shield = 0.0
		if s.on("regen") and not s.downed:
			s.hp = minf(s.max_hp, s.hp + (5.0 + 2.0 * s.lv("r")) * d)
		if s.downed:
			s.cast = 0.0
			s.cast_kind = 0
			s.hit_t = 0.0
			continue
		s.atk_t = 0.15 if s.atk else s.atk_t - d
		s.cds["arma"] = float(s.cds.get("arma", 0.5)) - d * s.haste_k()
		match s.cls:
			"paladino": _paladin(s, d)
			"bardo": _bard(s)
			"white": _white(s)
			"black": _black(s, d)
			"assassina": _assassin(s, d)

func aim_dir(s: PState) -> Vector2:
	var v := s.aim - s.pos
	return v.normalized() if v.length() > 0.2 else s.face

## Ajuda leve: se houver alguém quase na linha do tiro, corrige os últimos graus. Quem erra feio, erra.
func _assist(s: PState, r: float, slack: float) -> Vector2:
	var dir := aim_dir(s)
	var best := slack
	var out := dir
	for e in g._near(s.pos, r):
		var v := e.pos + e.vel * 0.12 - s.pos
		var a := absf(dir.angle_to(v))
		if a < best:
			best = a
			out = v.normalized()
	return out

func _wants(s: PState) -> bool:
	return s.atk_t > 0.0 and s.cds["arma"] <= 0.0

# ── Armas de arsenal: o que cada elemento faz ao encostar ───────────────────

func touch(s: PState, e: Ent, dmg: float, cold := 1) -> void:
	match s.el():
		"fogo": ignite(s, e, 6.0)
		"gelo": chill(e, cold)
		"raio": bolt(s, e.pos, e, dmg * 0.4, 2)

func ignite(s: PState, e: Ent, dps: float) -> void:
	if e.dead:
		return
	e.burn_t = maxf(e.burn_t, 3.0)
	e.burn_dps = maxf(e.burn_dps, dps * s.dmg_k())
	e.burn_by = s.id

## Lento; com quatro camadas, congela. No chefe o gelo só atrasa.
func chill(e: Ent, n: int) -> void:
	if e.dead:
		return
	e.slow = 2.4
	e.chill += n
	if e.chill >= 4:
		e.chill = 0
		e.stun = maxf(e.stun, 1.5)

func bolt(s: PState, p: Vector2, but: Ent, dmg: float, n: int) -> void:
	for o in g._near(p, 5.5):
		if n <= 0 or _zaps <= 0:
			return
		if o == but or (o.mode == Game.IDLE and o.pos.distance_to(p) > 3.0):
			continue
		n -= 1
		_zaps -= 1
		g._ev([Game.EV_ZAP, p, o.pos])
		g._damage(o, dmg, s, Vector2.ZERO, false)

func _splash(s: PState, p: Vector2, but: Ent, r: float, dmg: float) -> void:
	g._ev([Game.EV_ACT, s.id, "faisca", p, r])
	for o in g._near(p, r):
		if o != but:
			g._damage(o, dmg, s, (o.pos - p).normalized() * 3.0, false)
			ignite(s, o, 4.0)

func pool(s: PState, p: Vector2, r: float, kind: String, dps := 0.0) -> void:
	pools.append({"by": s.id, "p": p, "r": r, "t": POOL_T, "tick": 0.3, "kind": kind, "dps": dps * s.dmg_k()})
	g._ev([Game.EV_ACT, s.id, "chao_" + kind, p, r])

func _tick_pools(d: float) -> void:
	for k in range(pools.size() - 1, -1, -1):
		var z := pools[k]
		var s: PState = g.states.get(z["by"])
		z["t"] -= d
		z["tick"] -= d
		if z["t"] <= 0.0 or s == null:
			pools.remove_at(k)
			continue
		if z["tick"] > 0.0:
			continue
		z["tick"] = 0.5
		if z["kind"] == "rosa":
			for o in g.alive():
				if o.pos.distance_to(z["p"]) < z["r"]:
					o.hp = minf(o.max_hp, o.hp + 4.5 + 1.5 * s.lv("f"))
			continue
		for e in g._near(z["p"], z["r"]):
			if e.mode == Game.IDLE and e != g._boss:
				continue
			if z["kind"] == "gelo":
				e.slow = maxf(e.slow, 1.0)
			if z["dps"] > 0.0:
				g._damage(e, float(z["dps"]) * 0.5, s, Vector2.ZERO, false)

func _tick_storms(d: float) -> void:
	for k in range(storms.size() - 1, -1, -1):
		var z := storms[k]
		var s: PState = g.states.get(z["by"])
		z["t"] -= d
		if z["t"] > 0.0 and s != null:
			continue
		z["n"] -= 1
		z["t"] = 0.28
		if s == null or z["n"] < 0:
			storms.remove_at(k)
			continue
		var near := g._near(z["p"], float(z["r"]) * 1.5)
		var p: Vector2 = near.pick_random().pos if not near.is_empty() else z["p"] + Vector2.from_angle(randf() * TAU) * randf() * float(z["r"])
		g._ev([Game.EV_ACT, s.id, "relampago", p, 2.2])
		for e in g._near(p, 2.2):
			g._damage(e, z["dmg"], s, Vector2.ZERO, false)

# ── Paladino ────────────────────────────────────────────────────────────────

func aura_r(s: PState) -> float:
	return (3.1 + 0.12 * s.lv("arma")) * s.area * (1.65 if s.on("consagra") else 1.0)

## Quanto dura o golpe n na tela. Rápido o bastante para caber antes do próximo.
func swing_time(s: PState, n: int) -> float:
	if s.cls == "assassina":
		return float(STAB[n]) / s.haste_k() * (0.87 if s.el() == "lua" else 1.0)
	return minf(0.55, float(SWING[s.mode][n]) / s.haste_k() * (1.15 if s.el() == "raio" else 1.0))

func _paladin(s: PState, d: float) -> void:
	var l := s.lv("arma")
	s.aura_acc += d
	if s.aura_acc >= 0.5:
		s.aura_acc = 0.0
		if s.mode == 0 or s.on("consagra"):
			for e in g._near(s.pos, aura_r(s)):
				if e.mode != Game.IDLE or e == g._boss:
					g._damage(e, (4.0 + 1.6 * l) * (3.0 if s.on("consagra") else 1.0) * s.dmg_k(), s, Vector2.ZERO, false)
					if s.el() == "fogo":
						ignite(s, e, 6.0)
	s.combo_t -= d
	if s.hit_t > 0.0:
		s.hit_t -= d
		if s.hit_t <= 0.0:
			_blade(s)
	if not _wants(s):
		return
	var n := s.combo if s.combo_t > 0.0 else 0
	var wait: float = SWING[s.mode][n] * (1.15 if s.el() == "raio" else 1.0)   # a Lâmina do Trovão pesa
	s.cds["arma"] = wait
	s.combo = (n + 1) % (SWING[s.mode] as Array).size()
	s.combo_t = wait / s.haste_k() + 0.45
	s.hit_n = n
	s.hit_dir = aim_dir(s)
	s.hit_t = swing_time(s, n) * SWING_HIT
	g._ev([Game.EV_ACT, s.id, "corte%d" % n, s.hit_dir, blade_r(s, n)])

func blade_r(s: PState, n: int) -> float:
	return (3.6 if n == 2 else 3.2) * s.area

## A lâmina passou: machuca quem está na frente (o giro pega em volta).
func _blade(s: PState) -> void:
	var spin := s.hit_n == 2
	var dmg := (21.0 + 8.0 * (s.lv("arma") - 1)) * s.dmg_k() * (1.0 if s.mode == 0 else (1.6 if spin else 1.0)) * (1.35 if s.el() == "raio" else 1.0)
	var n := 0
	for e in g._near(s.pos, blade_r(s, s.hit_n)):
		var v := (e.pos - s.pos).normalized()
		if spin or v.dot(s.hit_dir) > 0.25 or e.pos.distance_to(s.pos) < 0.9:
			n += 1
			g._damage(e, dmg, s, v * (14.0 if spin else 9.0))
			touch(s, e, dmg)
	if s.el() == "fogo" and s.hit_n == (2 if s.mode == 1 else 1):   # o último golpe da sequência solta a onda
		_shot(Data.WAVE, s, s.hit_dir * 16.0, dmg * 0.7, 0.62, 99)
		g._ev([Game.EV_ACT, s.id, "onda", s.hit_dir, 0.0])
	if s.mode == 1:
		fill(s, 6.0 * mini(n, 3))   # no ataque, a Fé vem da espada

func stance(s: PState) -> void:
	if s.cls != "paladino" or s.downed or s.mode_cd > 0.0:
		return
	s.mode = 1 - s.mode
	s.mode_cd = 1.0
	s.combo = 0
	s.hit_t = 0.0
	g._ev([Game.EV_ACT, s.id, "postura", Vector2(s.mode, 0), 0.0])

## O amigo debaixo do mouse, se precisar; senão, você mesmo.
func heal_target(s: PState, aim: Vector2) -> PState:
	var t: PState = null
	var best := 2.2
	for o in g.alive():
		var q := o.pos.distance_to(aim)
		if o != s and q < best and o.hp < o.max_hp - 1.0 and o.pos.distance_to(s.pos) < 14.0:
			best = q
			t = o
	return t if t != null else (s if s.hp < s.max_hp - 1.0 else null)

## Cada onda sai de onde ele estiver na hora, cobra a vida dele e pega todos no círculo.
func _tick_crosses(d: float) -> void:
	for k in range(crosses.size() - 1, -1, -1):
		var z := crosses[k]
		var s: PState = g.states.get(z["by"])
		if s == null or s.downed:
			crosses.remove_at(k)
			continue
		z["t"] -= d
		if z["t"] > 0.0:
			continue
		var n: int = z["n"]
		var r: float = CROSS_R[n] * s.area
		s.hp = maxf(minf(s.hp, 1.0), s.hp - s.max_hp * s.cross_life())   # o escudo não paga, e ela nunca derruba
		g._ev([Game.EV_ACT, s.id, "cruz", Vector2(n, 0), r])
		var got := g._near(s.pos, r)
		for e in got:
			e.stun = maxf(e.stun, 0.35)
			g._damage(e, z["dmg"], s, (e.pos - s.pos).normalized() * 3.0)
			touch(s, e, z["dmg"])
		z["n"] = n + 1
		z["t"] = CROSS_WAIT
		if n + 1 >= CROSS_R.size():
			crosses.remove_at(k)

# ── Assassina ───────────────────────────────────────────────────────────────

func _assassin(s: PState, d: float) -> void:
	s.combo_t -= d
	if s.hit_t > 0.0:
		s.hit_t -= d
		if s.hit_t <= 0.0:
			_stab(s)
	if not _wants(s):
		return
	var n := s.combo if s.combo_t > 0.0 else 0
	s.cds["arma"] = float(STAB[n]) * (0.87 if s.el() == "lua" else 1.0)
	s.combo = (n + 1) % STAB.size()
	s.combo_t = swing_time(s, n) + 0.45
	s.hit_n = n
	s.hit_dir = aim_dir(s)
	s.hit_t = swing_time(s, n) * SWING_HIT
	g._ev([Game.EV_ACT, s.id, "adaga%d" % n, s.hit_dir, stab_r(s, n)])

func stab_r(s: PState, n: int) -> float:
	return (3.3 if n == 3 else 3.0) * s.area

func _stab(s: PState) -> void:
	var two := s.hit_n == 3
	var dmg := (14.0 + 7.0 * (s.lv("arma") - 1)) * s.dmg_k() * (2.0 if two else 1.0)
	var n := 0
	for e in g._near(s.pos, stab_r(s, s.hit_n)):
		var v := (e.pos - s.pos).normalized()
		if v.dot(s.hit_dir) > 0.2 or e.pos.distance_to(s.pos) < 0.9:
			n += 1
			g._damage(e, dmg, s, v * (7.0 if two else 2.5))
			touch(s, e, dmg, 2 if two else 0)
	fill(s, (4.0 if two else 2.0) * mini(n, 2))

## Por onde o Passo vai, ponto a ponto: contorna poste e para na parede, igual a quem anda.
func rush_path(from: Vector2, dir: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array([from])
	for k in 16:
		out.append(g.world.resolve(out[-1] + dir * RUSH_LEN / 16.0, 0.42))
	return out

## O dano corre junto com ela. Uma morte no caminho devolve a skill na hora.
func _tick_rushes(d: float) -> void:
	for k in range(rushes.size() - 1, -1, -1):
		var z := rushes[k]
		var s: PState = g.states.get(z["by"])
		if s == null or s.downed:
			rushes.remove_at(k)
			continue
		z["t"] += d
		if z["t"] <= 0.0:   # o segundo corte da Lua ainda não saiu
			continue
		if z["eco"] and not z["seen"]:
			z["seen"] = true
			g._ev([Game.EV_ACT, s.id, "passo_eco", z["path"][0], (z["dir"] as Vector2).angle()])
		var path: PackedVector2Array = z["path"]
		var dir: Vector2 = z["dir"]
		var front := mini(ceili(z["t"] / RUSH_T * 16.0) + 1, 16)
		for e in g._near(path[8], RUSH_LEN * 0.5 + RUSH_W + 0.5):
			if z["hit"].has(e.id):
				continue
			var near := INF
			for j in front + 1:
				near = minf(near, path[j].distance_to(e.pos))
			if near > RUSH_W + e.r:
				continue
			z["hit"][e.id] = true
			var dmg: float = z["dmg"]
			if s.on("danca") and e != g._boss and not g.champs.has(e.id) and e.hp - dmg < e.max_hp * 0.30:
				dmg = maxf(dmg, e.hp + 1.0)
			g._damage(e, dmg, s, dir * 3.0)
			touch(s, e, dmg)
			if e.dead and not z["won"]:
				z["won"] = true
				s.scd[0] = 0.0
				g._ev([Game.EV_ACT, s.id, "passo_volta", e.pos, 0.0])
		if z["t"] >= RUSH_T:
			rushes.remove_at(k)
			if s.el() == "lua" and not z["eco"]:
				rushes.append({"by": s.id, "path": path, "dir": dir, "t": -0.3, "dmg": float(z["dmg"]) * 0.6, "hit": {}, "won": false, "eco": true, "seen": false})

func flurry_n(s: PState) -> int:
	return 9 if s.el() == "lua" else 6

func flurry_r(s: PState) -> float:
	return 3.2 * s.area

func _tick_flurries(d: float) -> void:
	for k in range(flurries.size() - 1, -1, -1):
		var z := flurries[k]
		var s: PState = g.states.get(z["by"])
		if s == null:
			flurries.remove_at(k)
			continue
		z["t"] -= d
		if z["t"] > 0.0:
			continue
		z["n"] -= 1
		z["t"] += FLURRY_GAP
		var last: bool = z["n"] <= 0
		var dmg: float = float(z["dmg"]) * (2.0 if last else 1.0)
		for e in g._near(z["p"], z["r"]):
			e.slow = maxf(e.slow, 0.5)
			g._damage(e, dmg, s, (e.pos - z["p"]).normalized() * 8.0 if last else Vector2.ZERO)
			touch(s, e, dmg, 4 if last else 0)
		if last:
			flurries.remove_at(k)

# ── À distância ─────────────────────────────────────────────────────────────

func _shot(kind: int, s: PState, vel: Vector2, dmg: float, life: float, pierce := 1) -> Ent:
	var e := Ent.new()
	e.id = g._new_id()
	e.kind = kind
	e.owner_id = s.id
	e.pos = s.pos + vel.normalized() * 0.6
	e.h = 1.0
	e.vel = vel
	e.dmg = dmg
	e.life = life
	e.left = pierce
	e.el = s.el()
	g.shots.append(e)
	g.by_id[e.id] = e
	return e

func _bard(s: PState) -> void:
	if not _wants(s):
		return
	var l := s.lv("arma")
	s.cds["arma"] = 0.46 * (0.87 if s.el() == "raio" else 1.0)
	var dir := _assist(s, 13.0, 0.13)
	g._ev([Game.EV_ACT, s.id, "flecha", dir, 0.0])
	var n := 1 + int(l >= 3) + int(l >= 5)
	var volley := {}
	for k in n:   # a flecha do meio (ou a primeira, com duas) vale inteira; as extras, 60%
		_shot(Data.ARROW, s, dir.rotated((k - (n - 1) * 0.5) * 0.12) * 25.0, (17.0 + 3.5 * (l - 1)) * (1.0 if k == (n - 1) / 2 else 0.6) * s.dmg_k(), 0.55, 2 if l >= 4 else 1).volley = volley

func _white(s: PState) -> void:
	if not _wants(s):
		return
	# O orbe persegue quem estiver mais perto do mouse
	var t: Ent = null
	for e in g._near(s.pos + (s.aim - s.pos).limit_length(12.0), 3.5):
		if t == null or e.pos.distance_squared_to(s.aim) < t.pos.distance_squared_to(s.aim):
			t = e
	var l := s.lv("arma")
	s.cds["arma"] = 0.72
	var dir := (t.pos - s.pos).normalized() if t != null else _assist(s, 11.0, 0.2)
	g._ev([Game.EV_ACT, s.id, "luz", dir, 0.0])
	for k in 1 + int(l >= 4):
		var e := _shot(Data.ORB, s, dir.rotated(0.5 * (k * 2 - 1) if l >= 4 else 0.0) * 13.0, (24.0 + 8.0 * (l - 1)) * s.dmg_k(), 1.9 if s.el() == "lua" else 1.5, 4 if s.el() == "lua" else 1)
		e.from = Vector2(t.id if t != null else -1, 0)

func holy_r(s: PState) -> float:
	return 2.8 * s.area * (1.4 if s.el() == "fogo" else 1.0)

func fireball_r(s: PState) -> float:
	return (3.2 + 0.25 * s.lv("q")) * s.area

func _cast_skill(s: PState, kind: int, aim: Vector2) -> void:
	if s.cast_kind == kind:
		return   # já está conjurando: apertar de novo não recomeça
	s.cast = 0.0
	s.cast_kind = kind
	s.cast_wait = 0.7
	s.cast_at = aim

func _black(s: PState, d: float) -> void:
	s.in_ley = false
	for z in zones:
		if s.pos.distance_to(z["p"]) < z["r"]:
			s.in_ley = true
	if s.vel.length() > 1.2 and not s.in_ley:
		s.cast_wait -= d
		if s.cast > 0.0 or s.cast_kind == 0 or s.cast_wait <= 0.0:
			interrupt(s)
		return
	if s.cast == 0.0:
		if s.cast_kind == 0 and s.atk_t <= 0.0:
			return
		g._ev([Game.EV_ACT, s.id, "conjura", Vector2.ZERO, 0.0])
		if s.cast_kind == 2:
			g._ev([Game.EV_ACT, s.id, "invoca", s.cast_at, 4.6 * s.area])
	s.cast += d * s.haste_k() * (1.35 if s.in_ley else 1.0) / (0.95 if s.cast_kind == 2 else 0.58)
	s.face = (s.cast_at - s.pos).normalized() if s.cast_kind > 0 else aim_dir(s)
	if s.cast < 1.0:
		return
	var kind := s.cast_kind
	s.cast = 0.0
	s.cast_kind = 0
	var l := s.lv("arma")
	match kind:
		0:
			fill(s, HIT_GAUGE["black"])
			var dir := _assist(s, 14.0, 0.12)
			g._ev([Game.EV_ACT, s.id, "fogo", dir, 0.0])
			_shot(Data.FIRE, s, dir * 21.0, (42.0 + 16.0 * (l - 1)) * s.dmg_k(), 0.72)
		2:
			_spent(s, 1)
			var r := 4.6 * s.area
			g._ev([Game.EV_ACT, s.id, "meteoro", s.cast_at, r])
			var dmg := (170.0 + 80.0 * s.lv("r")) * s.dmg_k()
			meteors.append({"by": s.id, "p": s.cast_at, "r": r, "t": METEOR_FALL, "dmg": dmg, "main": true})
			if s.el() == "fogo":   # o Vulcão traz mais dois
				for k in 2:
					var p := g.world.inside(s.cast_at + Vector2.from_angle(randf() * TAU) * r * 0.9, 1.0)
					meteors.append({"by": s.id, "p": p, "r": r * 0.6, "t": METEOR_FALL, "dmg": dmg * 0.45, "wait": 0.35 + 0.3 * k})

## Depois de lançado, nada segura o meteoro: cai mesmo que o mago apanhe ou caia.
func _tick_meteors(d: float) -> void:
	for k in range(meteors.size() - 1, -1, -1):
		var z := meteors[k]
		if float(z.get("wait", 0.0)) > 0.0:
			z["wait"] -= d
			if z["wait"] <= 0.0:
				g._ev([Game.EV_ACT, z["by"], "meteoro", z["p"], z["r"]])
			continue
		z["t"] -= d
		if z["t"] > 0.0:
			continue
		meteors.remove_at(k)
		var s: PState = g.states.get(z["by"])
		if s == null:
			continue
		var p: Vector2 = z["p"]
		g._ev([Game.EV_ACT, s.id, "impacto", p, z["r"]])
		for e in g._near(p, z["r"]):
			g._damage(e, z["dmg"], s, (e.pos - p).normalized() * 14.0)
			if s.el() == "gelo":
				chill(e, 4)
			elif s.el() == "fogo":
				ignite(s, e, 14.0)
		if s.el() == "gelo":
			pool(s, p, z["r"], "gelo", 10.0)
		elif s.el() == "raio":
			storms.append({"by": s.id, "p": p, "r": z["r"], "n": 4, "t": 0.3, "dmg": float(z["dmg"]) * 0.35})

## Sai na hora, até andando: é o que o mago tem para abrir espaço.
func _fireball(s: PState, aim: Vector2) -> void:
	var v := aim - s.pos
	var dir := v.normalized() if v.length() > 0.3 else s.face
	g._ev([Game.EV_ACT, s.id, "mira", aim, fireball_r(s)])
	g._ev([Game.EV_ACT, s.id, "lanca", dir, 0.0])
	var e := _shot(Data.FIRE, s, dir * 18.0, (72.0 + 28.0 * s.lv("q") + 9.0 * (s.lv("arma") - 1)) * s.dmg_k(), 1.2)
	e.elite = true
	e.from = s.pos
	e.to = aim

## Cobra a skill na hora em que ela sai de verdade.
func _spent(s: PState, k: int) -> void:
	var sk: Dictionary = s.skills()[k]
	s.gauge = maxf(0.0, s.gauge - float(sk["cost"]))
	s.scd[s.slot(k)] = float(sk["cd"]) * s.cd_k()
	g.stats["skills"][sk["nome"]] = int(g.stats["skills"].get(sk["nome"], 0)) + 1

## Andar corta a conjuração, e a pancada corta o Meteoro. Dentro das Ley Lines, nada corta.
func interrupt(s: PState) -> void:
	if s.cast > 0.55:
		g._ev([Game.EV_ACT, s.id, "cortou", Vector2.ZERO, 0.0])
	s.cast = 0.0
	s.cast_kind = 0

func tick_shots(d: float) -> void:
	for e: Ent in g.shots.duplicate():
		if e.kind in Data.FOE_SHOTS:
			_foe_tick(e, d)
			continue
		var s: PState = g.states.get(e.owner_id)
		e.life -= d
		if s == null:
			_end(e)
			continue
		if e.kind == Data.ORB:
			var t: Ent = g.by_id.get(int(e.from.x))
			if t == null or t.dead or t.kind >= 100:
				t = null
				for o in g._targets(e.pos, 7.0 if e.el == "lua" else 5.0):
					if e.hit.has(o.id):
						continue
					if t == null or t.kind >= 100 or o.pos.distance_squared_to(e.pos) < t.pos.distance_squared_to(e.pos):
						t = o
				e.from.x = t.id if t != null else -1
			if t != null and t.kind < 100 and not e.hit.has(t.id):
				e.vel = e.vel.lerp((t.pos - e.pos).normalized() * 15.0, 1.0 - exp(-9.0 * d))
		e.pos += e.vel * d
		var over := e.life <= 0.0 or World.edge(e.pos) > Data.MAP_H + 2.0 or g.world.in_wall(e.pos)
		if e.kind == Data.FIRE and e.elite and e.from.distance_to(e.pos) >= e.from.distance_to(e.to):
			over = true   # a Fireball estoura onde você mirou
		for o in g._near(e.pos, 1.05 if e.kind == Data.HAMMER else (1.35 if e.kind == Data.WAVE else 0.42 if e.kind != Data.FIRE else 0.6)):
			if e.hit.has(o.id):
				continue
			e.hit[o.id] = true
			if e.kind == Data.HAMMER:   # atravessa: cada corpo tira 20% do dano, até sobrar 20%
				g._damage(o, e.dmg * maxf(0.2, 1.0 - 0.2 * e.count), s, e.vel.normalized() * 8.0)
				touch(s, o, e.dmg)
				e.count += 1
				continue
			if e.kind == Data.WAVE:
				g._damage(o, e.dmg, s, e.vel.normalized() * 6.0)
				touch(s, o, e.dmg)
				continue
			if e.kind == Data.FIRE:
				over = true
				break
			if e.kind != Data.ARROW or e.volley.is_empty():
				fill(s, float(HIT_GAUGE.get(s.cls, 0.0)) * (2.0 if e.el == "rosa" else 1.0))
			if e.kind == Data.ARROW:   # o Ritmo é por disparo, não por flecha nem por corpo atravessado
				e.volley["acertou"] = true
			g._damage(o, e.dmg, s, e.vel.normalized() * 4.0)
			touch(s, o, e.dmg, 4 if e.elite else 1)   # flecha do Acorde Cortante congela na hora
			if e.el == "fogo":
				_splash(s, o.pos, o, (2.0 if e.kind == Data.ORB else 1.4) * s.area, e.dmg * (0.45 if e.kind == Data.ORB else 0.30))
			elif e.el == "lua":   # salta para o próximo
				e.from.x = -1
				e.life = maxf(e.life, 0.9)
			e.left -= 1
			if e.left <= 0:
				over = true
				break
		if over:
			if e.kind == Data.FIRE:
				_boom(e, s)
			elif e.kind == Data.ARROW and e.count == 1:
				pool(s, e.pos, 1.5 * s.area, "fogo", 16.0)
			elif e.kind == Data.HAMMER:
				g._ev([Game.EV_ACT, s.id, "martelo_fim", e.pos, 0.0])
			_end(e)

func _worst(s: PState, r: float, but: PState = null) -> PState:
	var out: PState = null
	for o in _allies(s, r):
		if o != but and o.hp < o.max_hp * 0.98 and (out == null or o.hp / o.max_hp < out.hp / out.max_hp):
			out = o
	return out

## Tiro de inimigo. Bala morre na parede; com left > 0, quica. Faca (acc) vai e volta. Bolha persegue.
func foe_shot(kind: int, p: Vector2, vel: Vector2, dmg: float, life: float) -> Ent:
	if g.shots.size() > 118:
		return null
	var e := Ent.new()
	e.id = g._new_id()
	e.kind = kind
	e.pos = p
	e.h = 1.0
	e.vel = vel
	e.dmg = dmg
	e.life = life
	g.shots.append(e)
	g.by_id[e.id] = e
	return e

const FOE_R := {Data.BULLET: 0.55, Data.BLADE: 0.75, Data.TIRE: 1.05, Data.FEATHER: 0.55, Data.BUBBLE: 0.85, Data.SCRAP: 0.95}

func _foe_tick(e: Ent, d: float) -> void:
	e.life -= d
	if e.target != null and not e.target.downed:
		e.vel = e.vel.lerp((e.target.pos - e.pos).normalized() * 4.4, 1.0 - exp(-1.6 * d))
	e.vel += e.acc * d
	var was := e.pos
	e.pos += e.vel * d
	var hit := World.edge(e.pos) > Data.MAP_H + 1.0 or g.world.in_wall(e.pos)
	if hit and e.left > 0:
		e.left -= 1
		if World.edge(e.pos) > Data.MAP_H + 1.0:
			e.vel *= Vector2(-1, 1) if absf(e.pos.x) > absf(e.pos.y) else Vector2(1, -1)
		elif g.world.in_wall(Vector2(e.pos.x, was.y)):
			e.vel.x = -e.vel.x
		else:
			e.vel.y = -e.vel.y
		e.pos = was
		hit = false
	if e.life <= 0.0 or (hit and e.kind != Data.SCRAP and e.kind != Data.BLADE):
		_end(e)
		return
	if e.dmg <= 0.0:
		return
	for s in g.alive():
		if s.pos.distance_to(e.pos) < float(FOE_R[e.kind]):
			if s.invuln <= 0.0:   # esquivando, o tiro passa
				g._hurt(s, e.dmg)
				if e.kind in [Data.BULLET, Data.FEATHER, Data.BUBBLE]:
					_end(e)
					return

func _boom(e: Ent, s: PState) -> void:
	var big := e.elite
	var r := fireball_r(s) if big else (1.5 + 0.12 * s.lv("arma")) * s.area
	if e.count == 1:   # brasa do Vulcão
		r *= 0.75
	g._ev([Game.EV_ACT, s.id, "fireball" if big else "estouro", e.pos, r])
	var el := s.el()
	for o in g._near(e.pos, r):
		if o.mode == Game.IDLE and not e.hit.has(o.id) and o != g._boss and o.pos.distance_to(e.pos) > r * 0.7:
			continue
		g._damage(o, e.dmg, s, (o.pos - e.pos).normalized() * (17.0 if big else 7.0))
		if not o.dead:
			if el == "gelo":
				chill(o, 4 if big else 2)
				if big:
					o.stun = maxf(o.stun, 2.0)
				continue
			if big:
				o.stun = maxf(o.stun, 1.2)
			o.burn_t = 4.0 if big else 2.5
			o.burn_dps = maxf(o.burn_dps, (14.0 if big else 5.0) * s.dmg_k())
			o.burn_by = s.id
	if el == "raio":
		bolt(s, e.pos, null, e.dmg * (0.5 if big else 0.45), 3)
	elif el == "fogo" and big:
		pool(s, e.pos, r * 0.75, "fogo", 22.0)
	elif el == "fogo" and e.count == 0:
		var a0 := randf() * TAU
		for k in 3:
			var c := _shot(Data.FIRE, s, Vector2.from_angle(a0 + TAU * k / 3.0) * 11.0, e.dmg * 0.35, 0.24)
			c.pos = e.pos
			c.count = 1
			for o in e.hit:   # não estoura de novo em quem acabou de levar
				c.hit[o] = true

func _end(e: Ent) -> void:
	g.shots.erase(e)
	g.by_id.erase(e.id)

# ── Skills ──────────────────────────────────────────────────────────────────

func use(s: PState, k: int, aim: Vector2) -> void:
	if s.downed or k < 0 or k > 2 or not aim.is_finite():
		return
	if not s.can(k):
		return
	if s.can_move_ley(k):
		_move_ley(s)
		return
	var sk: Dictionary = s.skills()[k]
	var cost: float = sk["cost"]
	aim = s.pos + (aim - s.pos).limit_length(13.0)
	var lv := s.lv(["q", "r", "f"][k])
	var ok := true
	match s.cls + str(s.slot(k)):
		"paladino0":
			for o in _allies(s, 9.0):
				o.shield = maxf(o.shield, 40.0 + 20.0 * lv)
				o.shield_t = 7.0
			g._ev([Game.EV_ACT, s.id, "egide", s.pos, 9.0])
		"paladino1":
			s.buff["guarda"] = 5.0 + 1.5 * lv
			for e in g._near(s.pos, 11.0):
				e.target = s
				e.taunt = 5.0 + 1.5 * lv
				if e != g._boss and (e.mode == Game.IDLE or e.mode == Game.HOME):
					e.mode = Game.CHASE
			g._ev([Game.EV_ACT, s.id, "provoca", s.pos, 11.0])
		"paladino2":
			s.buff["consagra"] = 7.0 + 2.0 * lv
			g._ev([Game.EV_ACT, s.id, "consagra", s.pos, aura_r(s)])
		"paladino3":
			var to := (aim - s.pos).normalized() if aim.distance_to(s.pos) > 0.3 else s.face
			_shot(Data.HAMMER, s, to * 19.0, (52.0 + 22.0 * lv + 8.0 * (s.lv("arma") - 1)) * s.dmg_k(), 0.75)
			g._ev([Game.EV_ACT, s.id, "martelo", to, 0.0])
		"paladino4":
			var o := heal_target(s, aim)
			ok = o != null
			if ok:
				o.hp = minf(o.max_hp, o.hp + 30.0 + 10.0 * lv + o.max_hp * 0.08)
				g._ev([Game.EV_ACT, s.id, "toque", o.pos, 0.0])
		"paladino5":
			crosses.append({"by": s.id, "n": 0, "t": 0.16, "dmg": (45.0 + 18.0 * lv + 4.0 * (s.lv("arma") - 1)) * s.dmg_k()})
			g._ev([Game.EV_ACT, s.id, "cruz_pose", Vector2.ZERO, 0.0])
		"bardo0":
			var dir := (aim - s.pos).normalized() if aim.distance_to(s.pos) > 0.3 else s.face
			var n := 7 + 3 * lv
			var volley := {}
			for j in n:
				_shot(Data.ARROW, s, dir.rotated((j - (n - 1) * 0.5) * 1.1 / n) * 26.0, (13.0 + 4.0 * s.lv("arma")) * s.dmg_k(), 0.5, 2).elite = true
				g.shots[-1].volley = volley
				if s.el() == "fogo" and j % 3 == 1:   # uma em cada três deixa o chão em chamas
					g.shots[-1].count = 1
			g._ev([Game.EV_ACT, s.id, "leque", dir, 0.0])
		"bardo1", "bardo2":
			var b := "hino" if k == 1 else "marcha"
			var other := "marcha" if k == 1 else "hino"
			for o: PState in g.states.values():   # uma canção por vez: a nova cala a outra. Outro bardo pode cantar junto
				if o.song_by.get(other, 0) == s.id:
					o.buff[other] = 0.0
			for o in _allies(s, 15.0):
				o.buff[b] = 9.0 + 3.0 * lv
				o.song_by[b] = s.id
			g._ev([Game.EV_ACT, s.id, b, s.pos, 15.0])
		"white0":
			ok = _cure(s, lv)
			if ok:
				cost = 0.0   # _cure já cobrou (25 ou 60)
		"white1":
			for o in _allies(s, 9.0):
				o.hp = minf(o.max_hp, o.hp + 28.0 + 12.0 * lv)
				o.buff["regen"] = 6.0
			if s.el() == "rosa":   # espinhos
				for e in g._near(s.pos, 6.0):
					g._damage(e, (34.0 + 14.0 * lv) * s.dmg_k(), s, (e.pos - s.pos).normalized() * 8.0)
			g._ev([Game.EV_ACT, s.id, "medica", s.pos, 9.0])
		"white2":
			var r := holy_r(s)
			g._ev([Game.EV_ACT, s.id, "sagrado", aim, r])
			for e in g._near(aim, r):
				e.stun = 1.5
				fill(s, HIT_GAUGE["white"])
				g._damage(e, (48.0 + 25.0 * lv) * s.dmg_k(), s, Vector2.ZERO)
			if s.el() == "fogo":
				pool(s, aim, r, "fogo", 18.0)
			elif s.el() == "rosa":
				pool(s, aim, r * 1.25, "rosa")
		"black0":
			_fireball(s, aim)
		"black2":
			var t := 12.0 + 3.0 * lv
			zones.append({"p": s.pos, "r": 3.4, "t": t, "by": s.id})
			s.ley_t = t
			s.ley_at = s.pos
			g._ev([Game.EV_ACT, s.id, "ley", s.pos, t])
		"black1":
			_cast_skill(s, 2, aim)
			return
		"assassina0":
			var dir := (aim - s.net_pos).normalized() if aim.distance_to(s.net_pos) > 0.3 else s.face
			rushes.append({"by": s.id, "path": rush_path(s.net_pos, dir), "dir": dir, "t": 0.0,
				"dmg": (45.0 + 20.0 * lv + 10.0 * (s.lv("arma") - 1)) * s.dmg_k(), "hit": {}, "won": false, "eco": false, "seen": true})
			s.invuln = maxf(s.invuln, RUSH_T + 0.12)
			g._ev([Game.EV_ACT, s.id, "passo", s.net_pos, dir.angle()])
		"assassina1":
			flurries.append({"by": s.id, "p": aim, "r": flurry_r(s), "n": flurry_n(s), "t": 0.12, "dmg": (20.0 + 7.0 * lv + 4.0 * (s.lv("arma") - 1)) * s.dmg_k()})
			g._ev([Game.EV_ACT, s.id, "rajada", aim, flurry_r(s)])
		"assassina2":
			s.buff["danca"] = 6.0 + 1.5 * lv
			g._ev([Game.EV_ACT, s.id, "danca", s.pos, 0.0])
	if ok:
		s.gauge -= cost
		var key: String = sk["nome"]
		g.stats["skills"][key] = int(g.stats["skills"].get(key, 0)) + 1
		s.scd[s.slot(k)] = float(sk["cd"]) * s.cd_k()

## Uma vez por uso: o círculo vem até você, com o tempo que ainda tinha.
func _move_ley(s: PState) -> void:
	if s.pos.distance_to(s.ley_at) < LEY_STEP:
		return
	for k in range(zones.size() - 1, -1, -1):   # a última que ele abriu
		var z := zones[k]
		if z["by"] == s.id:
			z["p"] = s.pos
			s.ley_t = 0.0
			s.ley_at = s.pos
			g._ev([Game.EV_ACT, s.id, "ley_move", s.pos, z["t"]])
			return

func _allies(s: PState, r: float) -> Array[PState]:
	return g.alive().filter(func(o: PState) -> bool: return o == s or o.pos.distance_to(s.pos) < r)

func _cure(s: PState, lv: int) -> bool:
	if s.gauge >= 60.0:
		for o: PState in g.states.values():
			if o.downed and o.pos.distance_to(s.pos) < 18.0:
				s.gauge -= 60.0
				g._raise(o)
				g._ev([Game.EV_ACT, s.id, "cura", o.pos, 0.0])
				return true
	var worst := _worst(s, 18.0)
	if worst == null:
		return false
	s.gauge -= 25.0
	worst.hp = minf(worst.max_hp, worst.hp + 42.0 + 18.0 * lv + worst.max_hp * 0.10)
	g._ev([Game.EV_ACT, s.id, "cura", worst.pos, 0.0])
	if s.el() == "lua":
		var two := _worst(s, 18.0, worst)
		if two != null:
			two.hp = minf(two.max_hp, two.hp + 28.0 + 12.0 * lv)
			g._ev([Game.EV_ACT, s.id, "cura", two.pos, 0.0])
	return true
