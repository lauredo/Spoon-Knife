class_name Combat
extends RefCounted

## Ataques e skills das classes. Só o anfitrião roda isto; o resto vê pelos acontecimentos.

const HIT_GAUGE := {"bardo": 5.0, "white": 8.0, "black": 10.0}

var g: Game
var zones: Array[Dictionary] = []   # Ley Lines ativas: {p, r, t, by}

func _init(game: Game) -> void:
	g = game

func fill(s: PState, v: float) -> void:
	s.gauge = clampf(s.gauge + v, 0.0, 100.0)

func tick(d: float) -> void:
	for k in range(zones.size() - 1, -1, -1):
		zones[k]["t"] -= d
		if zones[k]["t"] <= 0.0 or not g.states.has(zones[k]["by"]):
			zones.remove_at(k)
	for s: PState in g.states.values():
		for b: String in s.buff:
			s.buff[b] = maxf(0.0, float(s.buff[b]) - d)
		for k in 3:
			s.scd[k] = maxf(0.0, float(s.scd[k]) - d)
		s.shield_t -= d
		if s.shield_t <= 0.0:
			s.shield = 0.0
		if s.on("regen") and not s.downed:
			s.hp = minf(s.max_hp, s.hp + (5.0 + 2.0 * s.lv("r")) * d)
		if s.downed:
			s.cast = 0.0
			s.cast_big = false
			continue
		s.cds["arma"] = float(s.cds.get("arma", 0.5)) - d * s.haste_k()
		match s.cls:
			"paladino": _paladin(s, d)
			"bardo": _bard(s)
			"white": _white(s)
			"black": _black(s, d)

func _closest(s: PState, r: float) -> Ent:
	var best: Ent = null
	for e in g._targets(s.pos, r):
		if best == null or e.pos.distance_squared_to(s.pos) < best.pos.distance_squared_to(s.pos):
			best = e
	return best

# ── Paladino ────────────────────────────────────────────────────────────────

func aura_r(s: PState) -> float:
	return (3.1 + 0.12 * s.lv("arma")) * s.area * (1.65 if s.on("consagra") else 1.0)

func _paladin(s: PState, d: float) -> void:
	var l := s.lv("arma")
	s.aura_acc += d
	if s.aura_acc >= 0.5:
		s.aura_acc = 0.0
		for e in g._near(s.pos, aura_r(s)):
			if e.mode != Game.IDLE or e == g._boss:
				g._damage(e, (4.0 + 1.6 * l) * (3.0 if s.on("consagra") else 1.0) * s.dmg_k(), s, Vector2.ZERO, false)
	if s.cds["arma"] > 0.0:
		return
	var t := _closest(s, 2.6 * s.area)
	if t == null:
		return
	s.cds["arma"] = 0.92
	var dir := (t.pos - s.pos).normalized()
	g._ev([Game.EV_ACT, s.id, "corte", dir, 3.2 * s.area])
	for e in g._targets(s.pos, 3.2 * s.area):
		var v := (e.pos - s.pos).normalized()
		if v.dot(dir) > 0.25:
			g._damage(e, (21.0 + 8.0 * (l - 1)) * s.dmg_k(), s, v * 9.0)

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
	g.shots.append(e)
	g.by_id[e.id] = e
	return e

func _bard(s: PState) -> void:
	if s.cds["arma"] > 0.0:
		return
	var t := _closest(s, 12.0)
	if t == null:
		return
	var l := s.lv("arma")
	s.cds["arma"] = 0.58
	var dir := (t.pos + t.vel * 0.15 - s.pos).normalized()
	g._ev([Game.EV_ACT, s.id, "flecha", dir, 0.0])
	var n := 1 + int(l >= 3) + int(l >= 5)
	for k in n:
		_shot(Data.ARROW, s, dir.rotated((k - (n - 1) * 0.5) * 0.12) * 25.0, (11.0 + 4.0 * (l - 1)) * s.dmg_k(), 0.55, 2 if l >= 4 else 1)

func _white(s: PState) -> void:
	if s.cds["arma"] > 0.0:
		return
	var t := _closest(s, 11.5)
	if t == null:
		return
	var l := s.lv("arma")
	s.cds["arma"] = 0.92
	var dir := (t.pos - s.pos).normalized()
	g._ev([Game.EV_ACT, s.id, "luz", dir, 0.0])
	for k in 1 + int(l >= 4):
		var e := _shot(Data.ORB, s, dir.rotated(0.5 * (k * 2 - 1) if l >= 4 else 0.0) * 13.0, (18.0 + 6.0 * (l - 1)) * s.dmg_k(), 1.5)
		e.from = Vector2(t.id, 0)

func _black(s: PState, d: float) -> void:
	s.in_ley = false
	for z in zones:
		if s.pos.distance_to(z["p"]) < z["r"]:
			s.in_ley = true
	if s.vel.length() > 1.2 and not s.in_ley:
		interrupt(s)
		return
	var t := _closest(s, 13.0)
	if not s.cast_big and t == null:
		s.cast = 0.0
		return
	if s.cast == 0.0:
		g._ev([Game.EV_ACT, s.id, "conjura", Vector2.ZERO, 0.0])
	s.cast += d * s.haste_k() * (1.35 if s.in_ley else 1.0) / (1.6 if s.cast_big else 1.1)
	if t != null and not s.cast_big:
		s.face = (t.pos - s.pos).normalized()
	if s.cast < 1.0:
		return
	s.cast = 0.0
	var l := s.lv("arma")
	if s.cast_big:
		s.cast_big = false
		s.gauge = 0.0
		var r := 4.6 * s.area
		g._ev([Game.EV_ACT, s.id, "explosao", s.cast_at, r])
		for e in g._near(s.cast_at, r):
			g._damage(e, (170.0 + 80.0 * s.lv("f")) * s.dmg_k(), s, (e.pos - s.cast_at).normalized() * 14.0)
		return
	fill(s, HIT_GAUGE["black"])
	var dir := (t.pos + t.vel * 0.25 - s.pos).normalized()
	g._ev([Game.EV_ACT, s.id, "fogo", dir, 0.0])
	_shot(Data.FIRE, s, dir * 17.0, (46.0 + 17.0 * (l - 1)) * s.dmg_k(), 0.95)

## Andar ou apanhar corta a magia. Dentro das Ley Lines, não.
func interrupt(s: PState) -> void:
	if s.cast > 0.55:
		g._ev([Game.EV_ACT, s.id, "cortou", Vector2.ZERO, 0.0])
	s.cast = 0.0
	s.cast_big = false

func tick_shots(d: float) -> void:
	for e: Ent in g.shots.duplicate():
		var s: PState = g.states.get(e.owner_id)
		e.life -= d
		if s == null:
			_end(e)
			continue
		if e.kind == Data.ORB:
			var t: Ent = g.by_id.get(int(e.from.x))
			if t == null or t.dead or t.kind >= 100:
				for o in g._targets(e.pos, 8.0):
					if t == null or t.kind >= 100 or o.pos.distance_squared_to(e.pos) < t.pos.distance_squared_to(e.pos):
						t = o
				e.from.x = t.id if t != null else -1
			if t != null and t.kind < 100:
				e.vel = e.vel.lerp((t.pos - e.pos).normalized() * 15.0, 1.0 - exp(-9.0 * d))
		e.pos += e.vel * d
		var over := e.life <= 0.0 or e.pos.length() > Data.ARENA_R + 2.0
		for o in g._near(e.pos, 0.42 if e.kind != Data.FIRE else 0.6):
			if e.hit.has(o.id):
				continue
			e.hit[o.id] = true
			if e.kind == Data.FIRE:
				over = true
				break
			fill(s, HIT_GAUGE.get(s.cls, 0.0))
			g._damage(o, e.dmg, s, e.vel.normalized() * 4.0)
			e.left -= 1
			if e.left <= 0:
				over = true
				break
		if over:
			if e.kind == Data.FIRE:
				_boom(e, s)
			_end(e)

func _boom(e: Ent, s: PState) -> void:
	var r := (2.0 + 0.12 * s.lv("arma")) * s.area
	g._ev([Game.EV_BOOM, e.pos, r])
	for o in g._near(e.pos, r):
		if o.mode == Game.IDLE and not e.hit.has(o.id) and o != g._boss and o.pos.distance_to(e.pos) > r * 0.7:
			continue
		g._damage(o, e.dmg, s, (o.pos - e.pos).normalized() * 7.0)
		if not o.dead:
			o.burn_t = 3.0
			o.burn_dps = maxf(o.burn_dps, 6.0 * s.dmg_k())
			o.burn_by = s.id

func _end(e: Ent) -> void:
	g.shots.erase(e)
	g.by_id.erase(e.id)

# ── Skills ──────────────────────────────────────────────────────────────────

func use(s: PState, k: int, aim: Vector2) -> void:
	if s.downed or k < 0 or k > 2 or not aim.is_finite():
		return
	var sk: Dictionary = s.info()["skills"][k]
	var cost: float = sk["cost"]
	if s.scd[k] > 0.0 or s.gauge < cost:
		return
	aim = s.pos + (aim - s.pos).limit_length(13.0)
	var lv := s.lv(["q", "r", "f"][k])
	var ok := true
	match s.cls + str(k):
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
		"bardo0":
			var dir := (aim - s.pos).normalized() if aim.distance_to(s.pos) > 0.3 else s.face
			var n := 7 + 3 * lv
			for j in n:
				_shot(Data.ARROW, s, dir.rotated((j - (n - 1) * 0.5) * 1.1 / n) * 26.0, (13.0 + 4.0 * s.lv("arma")) * s.dmg_k(), 0.5, 2)
			g._ev([Game.EV_ACT, s.id, "leque", dir, 0.0])
		"bardo1", "bardo2":
			var b := "hino" if k == 1 else "marcha"
			for o in _allies(s, 15.0):
				o.buff[b] = 9.0 + 3.0 * lv
			g._ev([Game.EV_ACT, s.id, b, s.pos, 15.0])
		"white0":
			ok = _cure(s, lv)
			if ok:
				cost = 0.0   # _cure já cobrou (25 ou 60)
		"white1":
			for o in _allies(s, 9.0):
				o.hp = minf(o.max_hp, o.hp + 28.0 + 12.0 * lv)
				o.buff["regen"] = 6.0
			g._ev([Game.EV_ACT, s.id, "medica", s.pos, 9.0])
		"white2":
			var r := 2.8 * s.area
			g._ev([Game.EV_ACT, s.id, "sagrado", aim, r])
			for e in g._near(aim, r):
				e.stun = 1.5
				fill(s, HIT_GAUGE["white"])
				g._damage(e, (48.0 + 25.0 * lv) * s.dmg_k(), s, Vector2.ZERO)
		"black0":
			var r := 4.8 * s.area
			g._ev([Game.EV_ACT, s.id, "gelo", s.pos, r])
			for e in g._near(s.pos, r):
				e.stun = 1.6 + 0.4 * lv
				g._damage(e, (24.0 + 14.0 * lv) * s.dmg_k(), s, (e.pos - s.pos).normalized() * 5.0)
		"black1":
			var t := 12.0 + 3.0 * lv
			zones.append({"p": s.pos, "r": 3.4, "t": t, "by": s.id})
			g._ev([Game.EV_ACT, s.id, "ley", s.pos, t])
		"black2":
			s.cast = 0.0
			s.cast_big = true   # o Astral só é gasto quando a magia sai
			s.cast_at = aim
			cost = 0.0
			g._ev([Game.EV_ACT, s.id, "mira", aim, 4.6 * s.area])
	if ok:
		s.gauge -= cost
		var key: String = sk["nome"]
		g.stats["skills"][key] = int(g.stats["skills"].get(key, 0)) + 1
		s.scd[k] = float(sk["cd"])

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
	var worst: PState = null
	for o in _allies(s, 18.0):
		if o.hp < o.max_hp * 0.98 and (worst == null or o.hp / o.max_hp < worst.hp / worst.max_hp):
			worst = o
	if worst == null:
		return false
	s.gauge -= 25.0
	worst.hp = minf(worst.max_hp, worst.hp + 42.0 + 18.0 * lv + worst.max_hp * 0.10)
	g._ev([Game.EV_ACT, s.id, "cura", worst.pos, 0.0])
	return true
