class_name Boss
extends RefCounted

## O chefe da noite. Só o anfitrião roda isto. Cada chefe tem um truque só dele (SIGN), golpes
## próprios (MOVES) e uma brecha: algo que a turma faz para deixá-lo tonto (_daze), levando 50% a mais.
## Todo golpe avisa antes. Um golpe é uma fila de passos (_do), então criar outro é escrever outra lista.

const MOVES := {
	Data.B_RAT: [["mergulho", "rabada"], ["tocas", "queijo"], ["mergulho", "tocas"]],
	Data.B_BIRD: [["penas", "bicadas"], ["ventania", "rasante"], ["rasante", "penas"]],
	Data.B_DOG: [["cacada", "patadas"], ["uivo", "salto"], ["cacada", "uivo"]],
	Data.B_CRAB: [["pinca", "bolhas"], ["giro", "mare"], ["mare", "giro"]],
	Data.B_KNIFE: [["cortes", "bumerangue"], ["sombras", "fumaca"], ["sombras", "bumerangue"]],
	Data.B_GUN: [["rajada", "dinamite"], ["mira", "ricochete"], ["mira", "dinamite"]],
	Data.B_BOSS: [["escopeta", "cobranca"], ["cerco", "capangas"], ["cobranca", "escopeta"]],
	Data.B_JUNK: [["sucata", "ima"], ["pneus", "prensa"], ["ima", "pneus"]],
	Data.B_SEWER: [["bote", "lodo", "tapa"], ["marca", "onda", "bote"], ["enchente", "pocas", "onda"]],
}
## O truque do chefe: abre a luta e volta a cada fase.
const SIGN := {Data.B_RAT: "tocas", Data.B_BIRD: "rasante", Data.B_DOG: "cacada", Data.B_CRAB: "pinca",
	Data.B_KNIFE: "sombras", Data.B_GUN: "rajada", Data.B_BOSS: "cobranca", Data.B_JUNK: "ima", Data.B_SEWER: "bracos"}
## A Coisa do Bueiro abre cada fase com uma regra diferente.
const RAID_SIGN := ["bracos", "pocas", "enchente"]
## Passam por cima (ou por baixo) de parede: não precisam enxergar o alvo.
const BLIND := ["tocas", "mergulho", "queijo", "rasante", "ventania", "uivo", "salto", "mare", "bolhas", "sombras",
	"fumaca", "dinamite", "cobranca", "cerco", "capangas", "sucata", "pneus", "ima",
	"bracos", "lodo", "marca", "onda", "pocas", "enchente"]
const DRUM := 12       # balas do Dois Canos
const SKY := 9.0       # altura do Pombo-Imperador em voo

var g: Game
var b: Ent = null
var phase := 0
var daze := 0.0
var hazards: Array[Dictionary] = []   # {p, r, t, stay, tick} ou, em faixa, {p, dir, len, w, t}
var waves: Array[Dictionary] = []     # ondas da maré
var marks: Array[Dictionary] = []     # cobranças seguindo alguém
var siege := {}                       # cerco de fogo
var kids: Array[Ent] = []             # tocas, matilha, sombras ou tentáculos em cena
var soaks: Array[Dictionary] = []     # poças que pedem alguém dentro: {pools: [{p, r}], t}
var stacks: Array[Dictionary] = []    # onda dividida: {s, t}
var floods: Array[Dictionary] = []    # enchente: {isles: [{p, r}], t, stay, tick}

var _plan: Array = []          # [[espera, o que fazer]]
var _wait := 0.0
var _last := ""
var _next := ""                # golpe obrigatório a seguir
var _run := Vector2.ZERO       # correndo: direção * velocidade
var _run_from := Vector2.ZERO
var _spin := false             # girando no casco: quica em vez de bater
var _jump := {}                # {a, b, t, l, h0, h1, top, dip}
var _hit := 20.0
var _ammo := DRUM
var _why := ""
var _said := ""
var _had := 0                  # quantos filhotes havia: quando zera, ele sente
var _trick := false            # sombras em cena esperando o palpite
var _found := false
var _clank := 0.0
var _roar := 0.0               # rugindo (entrada e troca de fase): quase nada entra
var _heat := 0.0               # quanto da vida ele perdeu há pouco, fora da brecha

func _init(game: Game) -> void:
	g = game

func start(e: Ent) -> void:
	b = e
	phase = 0
	daze = 0.0
	_last = ""
	_said = ""
	_hit = e.dmg
	_ammo = DRUM
	_had = 0
	_next = "sucata" if e.kind == Data.B_JUNK else _sign()   # sem sucata no chão, o ímã não teria o que puxar
	_stop()
	_wait = 1.5
	_roar = 1.5
	_heat = 0.0

func gone() -> void:
	_clear_kids()
	b = null
	daze = 0.0
	hazards.clear()
	waves.clear()
	marks.clear()
	siege = {}
	soaks.clear()
	stacks.clear()
	floods.clear()
	_stop()

func _stop() -> void:
	_plan.clear()
	_run = Vector2.ZERO
	_jump = {}
	_spin = false
	_trick = false
	_found = false
	_wait = 0.4
	if b != null:
		b.gone = false
		b.away = false
		b.h = minf(b.h, 0.6)

func _sign() -> String:
	return RAID_SIGN[phase] if b.kind == Data.B_SEWER else SIGN[b.kind]

## Sozinho, as regras feitas para turma ficam do tamanho de uma pessoa.
func _solo() -> bool:
	return g.states.size() == 1

func _k() -> float:
	return [1.0, 1.18, 1.36][phase]

func _do(wait: float, what: Callable) -> void:
	_plan.append([wait, what])

func _daze(t: float, word: String, why: String) -> void:
	_stop()
	daze = t
	_why = why
	b.think = 0.0
	g._ev([Game.EV_BONK, b.pos, word])

func _clear_kids() -> void:
	for e in kids:
		if not e.dead and e.kind in [Data.HOLE, Data.SHADE, Data.TENT]:
			g._vanish(e)
	kids.clear()
	_had = 0

func _spot(p: Vector2, r := 1.8) -> Vector2:
	return _in_ring(g.world.off_walls(p, r), r + 0.3)

## O chefe da noite nunca sai do círculo da névoa.
func _in_ring(p: Vector2, r: float) -> Vector2:
	p = g.world.inside(p, r)
	return g.zone_c + (p - g.zone_c).limit_length(maxf(g.zone_r, 13.0) - r) if g.night else p

## Quanto do dano entra. É aqui que cada truque protege o chefe.
func taken(by: PState, direct: bool) -> float:
	if b == null:
		return 1.0
	if daze > 0.0:
		return 1.5
	var k := _shell(by, direct)
	if _roar > 0.0:
		return k * 0.2
	if _heat > 0.12:   # turma forte demais não pula a luta: o caminho é abrir a brecha
		_guard("RESISTIU")
		return k * 0.3
	return k

## Até onde este golpe pode levar a vida: ninguém pula uma fase (tonto, passa uma, nunca duas).
func room() -> float:
	var n := phase + (1 if daze > 0.0 else 0)
	return maxf(0.0, b.hp - b.max_hp * [0.66, 0.33][n]) if n < 2 else INF

func took(amount: float) -> void:
	if daze <= 0.0:
		_heat += amount / b.max_hp

func _shell(by: PState, direct: bool) -> float:
	match b.kind:
		Data.B_RAT:
			if _had > 0:
				_guard("PROTEGIDO")
				return 0.35
		Data.B_DOG:
			if _had > 0:
				return 0.65
		Data.B_CRAB:
			if _spin:
				_guard("CASCO!")
				return 0.25
			if by != null and (by.pos - b.pos).normalized().dot(Vector2(sin(b.look), cos(b.look))) > 0.15:
				_guard("CASCO!")
				return 0.35
			return 1.2
		Data.B_KNIFE:
			if _trick and direct:
				_found = true
		Data.B_SEWER:
			if _had > 0:
				_guard("PROTEGIDO")
				return 0.2
	return 1.0

func _guard(t: String) -> void:
	if _clank <= 0.0:
		_clank = 0.8
		g._ev([Game.EV_GUARD, b.pos, t])

## Caiu um bicho do chefe.
func fell(e: Ent, by: PState) -> void:
	if e.kind == Data.SHADE and by != null and b != null:   # sombra estourada devolve uma faca
		g.combat.foe_shot(Data.BLADE, e.pos, (by.pos - e.pos).normalized() * 12.0, _hit * 0.6, 1.4)

func tick(d: float) -> void:
	_tick_hazards(d)
	_tick_waves(d)
	_tick_marks(d)
	_tick_siege(d)
	_tick_soaks(d)
	_tick_stacks(d)
	_tick_floods(d)
	if b == null or b.dead:
		return
	var up := g.alive()
	if up.is_empty():
		return
	_clank -= d
	_roar -= d
	_heat = maxf(0.0, _heat - 0.055 * d)
	if not _afflict(d):
		return
	if b.target == null or b.target.downed or not g.states.has(b.target.id):
		b.target = up.pick_random()
	_tick_kids(d)
	if b == null:
		return
	_say()
	if daze > 0.0:   # hora de descer a lenha
		daze -= d
		b.mode = Game.REST
		b.vel = Vector2.ZERO
		b.h = move_toward(b.h, 0.0, 8.0 * d)
		return
	if _found:
		_clear_kids()
		_daze(3.2, "ACHOU!", "Descoberta! Batam agora")
		return
	var f := b.hp / b.max_hp
	var now := 0 if f > 0.661 else (1 if f > 0.331 else 2)   # folga: room() para exatamente em 0.66 e 0.33
	if now > phase and _jump.is_empty() and not b.away and not _trick:
		phase = now
		_stop()
		b.mode = Game.WIND
		_next = _sign()
		g._ev([Game.EV_ROAR])
		_wait = 1.2
		_roar = 1.2
	_act(d, up)

## Fogo, gelo e provocação. Devolve false se o fogo o derrubou.
func _afflict(d: float) -> bool:
	if b.burn_t > 0.0:
		b.burn_t -= d
		b.burn_tick -= d
		if b.burn_tick <= 0.0 and not b.away:
			b.burn_tick = 0.5
			g._damage(b, b.burn_dps * 0.5, g.states.get(b.burn_by), Vector2.ZERO, false)
			if b == null or b.dead:
				return false
	b.taunt -= d
	b.stun -= d
	b.slow -= d
	b.knock = Vector2.ZERO
	return true

## Anda, toca o próximo passo do golpe e machuca quem encostar.
func _act(d: float, up: Array[PState]) -> void:
	_move(d)
	_wait -= d
	if _wait <= 0.0:
		if _plan.is_empty():
			_choose()
		else:
			var q: Array = _plan.pop_front()
			(q[1] as Callable).call()
			if b == null or daze > 0.0:
				return
			_wait = float(_plan[0][0]) if not _plan.is_empty() else randf_range(1.2, 1.9) / _k()
			if _plan.is_empty():
				b.mode = Game.CHASE
				b.away = false
				b.gone = false
	if b.gone:
		return
	var hot := _run != Vector2.ZERO or _jump.has("dip") or _jump.has("hot")
	for s in up:
		if b == null:   # o cacto de alguém pode ter acabado com ele
			return
		if b.h < 1.35 and s.pos.distance_to(b.pos) < b.r + (0.75 if hot else 0.55):
			g._hurt(s, _hit * (1.15 if hot else 0.7))

## Uma linha embaixo da vida diz o que está acontecendo.
func _say() -> void:
	var t: String = Data.BOSS_TIP[b.kind]
	if daze > 0.0:
		t = _why
	elif b.kind == Data.B_RAT and _had > 0:
		t = "Protegido por %d toca%s" % [_had, "s" if _had > 1 else ""]
	elif b.kind == Data.B_DOG and _had > 0:
		t = "Furioso com a matilha: falta%s %d" % ["m" if _had > 1 else "", _had]
	elif b.kind == Data.B_KNIFE and _trick:
		t = "Qual delas é a Navalha? A de verdade não solta fumaça"
	elif b.kind == Data.B_GUN:
		t = "Balas  " + "|".repeat(maxi(0, _ammo)) + ".".repeat(DRUM - maxi(0, _ammo))
	elif b.kind == Data.B_SEWER:
		t = Data.RAID_TIP[phase]
		if _had > 0:
			t = "Protegido por %d tentáculo%s" % [_had, "s" if _had > 1 else ""]
		elif not floods.is_empty():
			t = "Enchente! Fiquem nas ilhas"
		elif not soaks.is_empty():
			t = "Alguém dentro de cada poça verde!" if not _solo() else "Fique dentro da poça verde!"
		elif not stacks.is_empty():
			t = "Juntem-se para dividir a onda!" if not _solo() else "A onda vem: aguente firme"
	if t != _said:
		_said = t
		g._ev([Game.EV_NOTE, t, daze > 0.0])

func _tick_kids(d: float) -> void:
	kids = kids.filter(func(e: Ent) -> bool: return not e.dead)
	for e in kids:
		if e.kind == Data.HOLE:
			e.timer -= d
			if e.timer <= 0.0:
				e.timer = 5.0 - phase
				if g.foes.size() < Data.MAX_FOES:
					var m := g._spawn(g._mob(0), false, g.world.resolve(e.pos + Vector2.from_angle(randf() * TAU) * 1.4, 0.5))
					m.mode = Game.CHASE
					m.hunt = true
					g._ev([Game.EV_PUFF, e.pos, Color("8a6a4c"), 8])
		elif e.kind == Data.TENT:   # bate no chão em linha, na direção de quem está perto
			e.timer -= d
			if e.timer <= 0.0:
				e.timer = (3.6 if _solo() else 3.0) - 0.3 * phase
				var near: PState = null
				for s in g.alive():
					if s.pos.distance_to(e.pos) < 15.0 and (near == null or s.pos.distance_to(e.pos) < near.pos.distance_to(e.pos)):
						near = s
				if near != null:
					var dir := (near.pos - e.pos).normalized() if near.pos.distance_to(e.pos) > 0.3 else Vector2.DOWN
					e.yaw = atan2(dir.x, dir.y)
					_strip(e.pos, dir, 8.0, 1.5, 1.25 if _solo() else 1.0, 0.8)
		elif e.kind == Data.SHADE and e.vel != Vector2.ZERO:
			e.pos = _spot(e.pos + e.vel * d, 0.9)
			e.timer -= d
			for s in g.alive():
				if s.pos.distance_to(e.pos) < e.r + 0.6:
					g._hurt(s, _hit * 0.8)
			if e.timer <= 0.0:
				g._vanish(e)
	var n := kids.filter(func(e: Ent) -> bool: return not e.dead).size()
	if n == 0 and _had > 0:
		_had = 0
		if b.kind == Data.B_RAT:
			_daze(3.6, "SEM CORTE!", "O rei ficou sozinho! Batam agora")
		elif b.kind == Data.B_DOG:
			_daze(3.0, "SOZINHO!", "A matilha caiu! Batam agora")
		elif b.kind == Data.B_SEWER:
			_daze(4.0, "SEM BRAÇOS!", "Os tentáculos caíram! Batam agora")
	_had = n if b.kind in [Data.B_RAT, Data.B_DOG, Data.B_SEWER] else 0

func _move(d: float) -> void:
	if not _jump.is_empty():
		_jump["t"] += d / float(_jump["l"])
		var t := minf(1.0, _jump["t"])
		b.pos = (_jump["a"] as Vector2).lerp(_jump["b"], t)
		b.h = lerpf(_jump.get("h0", 0.0), _jump.get("h1", 0.0), t) + sin(t * PI) * float(_jump.get("top", 0.0))
		b.vel = (_jump["b"] - _jump["a"]) / float(_jump["l"])
		if _jump.has("dip"):   # rasante: desce, varre o chão e sobe, soltando ovos
			b.h = lerpf(SKY, 1.1, smoothstep(0.0, 0.22, t) * smoothstep(1.0, 0.78, t))
			if t > float(_jump["dip"]) and t < 0.86:
				_jump["dip"] = float(_jump["dip"]) + 0.13
				_warn(b.pos, 1.9, 0.95, 0.0, 0.9)
		if t >= 1.0:
			b.h = _jump.get("h1", 0.0)
			b.vel = Vector2.ZERO
			_jump = {}
		return
	var goal := Vector2.ZERO
	if b.kind == Data.B_BIRD and not b.away:
		b.h = move_toward(b.h, 0.55 if b.mode == Game.CHASE else 0.25, 3.0 * d)
	if b.kind == Data.B_CRAB and b.mode == Game.CHASE:
		var v := b.target.pos - b.pos
		b.look = rotate_toward(b.look, atan2(v.x, v.y), (1.35 + 0.3 * phase) * d)
	if _run != Vector2.ZERO:
		b.vel = _run
	else:
		if b.mode == Game.CHASE and not (b.kind == Data.B_SEWER and _had > 0):   # com os tentáculos de pé, ele fica no bueiro
			var to := b.target.pos
			if b.think <= 0.0:
				b.think = 0.35
				b.way = Vector2.INF if g.world.sees(b.pos, to, 0.9) else g.world.route(b.pos, to)
			b.think -= d
			if b.way != Vector2.INF:
				to = b.way
			var v := to - b.pos
			var far := b.target.pos.distance_to(b.pos)
			var near := 7.0 if b.kind in [Data.B_GUN, Data.B_BOSS] else b.r + 1.4
			if far > near or b.way != Vector2.INF:
				goal = v.normalized() * float(Data.ENEMIES[b.kind]["speed"]) * (2.0 if far > 18.0 else _k()) \
					* (0.55 if b.stun > 0.0 or b.slow > 0.0 else 1.0) * (1.25 if b.kind == Data.B_DOG and _had > 0 else 1.0)
			elif far < b.r + 0.9:   # abre espaço em vez de sentar em cima de alguém
				goal = -v.normalized() * 4.0 if far > 0.1 else Vector2(4, 0)
		b.vel = b.vel.lerp(goal, 1.0 - exp(-6.0 * d))
	var p := b.pos + b.vel * d
	var q := g.world.inside(g.world.off_walls(p, minf(b.r, 1.3)), 1.6)
	b.pos = _in_ring(q, 1.6)
	if _run == Vector2.ZERO:
		return
	if b.pos.distance_to(q) > 0.01:   # na beira da névoa ele freia; só árvore e parede deixam tonto
		_run = _run.bounce((g.zone_c - q).normalized()) if _spin else Vector2.ZERO
		return
	var ran := _run_from.distance_to(q) > 2.5
	var bump := q.distance_to(p) > absf(_run.length() * d) * 0.6
	if _spin:
		if bump:   # o casco quica
			_run = _run.bounce((q - p).normalized())
		return
	if b.kind == Data.B_DOG and ran and g.world.resolve(q, 0.75).distance_to(q) > 0.12:
		bump = true   # árvore, pedra ou poste também servem
	if bump and ran and b.kind == Data.B_DOG:
		_daze(2.8, "TONTO!", "Bateu de cara! Batam agora")
	elif bump and ran:
		_run = Vector2.ZERO

func _choose() -> void:
	if b.taunt <= 0.0 and randf() < 0.6:
		b.target = g.alive().pick_random()
	if b.kind == Data.B_GUN and _ammo <= 0:
		_ammo = DRUM
		_daze(3.4 - 0.4 * phase, "CLIC!", "Recarregando! Batam agora")
		return
	var m := _next if _next != "" and _fits(_next) else ""
	_next = ""
	if m == "":
		var pool: Array = []
		for k in phase + 1:
			pool.append_array(MOVES[b.kind][k])
		pool = pool.filter(_fits)
		var fresh: Array = pool.filter(func(x: String) -> bool: return x != _last)
		if pool.is_empty():
			_wait = 0.4
			return
		m = (fresh if not fresh.is_empty() else pool).pick_random()
	_last = m
	call("_m_" + m)
	if not _plan.is_empty():
		_wait = float(_plan[0][0])

func _fits(m: String) -> bool:
	var far := b.target.pos.distance_to(b.pos)
	match m:
		"rabada", "patadas":
			if far > b.r + 5.0:
				return false
		"pinca":   # ele só alcança o que está na frente do casco
			var v := (b.target.pos - b.pos).normalized()
			if far > b.r + 8.0 or v.dot(Vector2(sin(b.look), cos(b.look))) < 0.5:
				return false
		"escopeta":
			if far > 10.0:
				return false
		"tocas", "uivo":
			if _had > 0:
				return false
		"cerco":
			if not siege.is_empty():
				return false
		"capangas":
			if g.foes.size() > Data.MAX_FOES - 20:
				return false
		"bote", "tapa", "marca", "onda", "pocas", "enchente":   # protegido pelos tentáculos, ele só cospe lodo
			if b.kind == Data.B_SEWER and _had > 0:
				return false
	return m in BLIND or g.world.sees(b.pos, b.target.pos)

func _aim() -> Vector2:
	var v := b.target.pos + b.target.vel * 0.15 - b.pos
	return v.normalized() if v.length() > 0.2 else Vector2.DOWN

func _face(dir: Vector2) -> void:
	b.mode = Game.WIND
	b.to = dir
	_run = Vector2.ZERO

func _tell() -> void:
	_face(_aim())
	g._ev([Game.EV_TELL, b.pos])

# ── Perigos no chão ─────────────────────────────────────────────────────────

func _warn(p: Vector2, r: float, t: float, stay := 0.0, k := 1.0) -> Dictionary:
	var h := {"p": p, "r": r, "t": t, "stay": stay, "tick": 0.0, "k": k}
	hazards.append(h)
	g._ev([Game.EV_WARN, p, r, t])
	return h

## Faixa que sai de p na direção dir.
func _strip(p: Vector2, dir: Vector2, ln: float, w: float, t: float, k := 1.0) -> void:
	hazards.append({"p": p, "dir": dir, "len": ln, "w": w, "t": t, "stay": 0.0, "tick": 0.0, "k": k})
	g._ev([Game.EV_CHARGE, p, dir, ln, t, w])

func _in(h: Dictionary, p: Vector2) -> bool:
	if h.has("cone"):
		var v: Vector2 = p - h["p"]
		return v.length() < float(h["r"]) and absf(v.angle_to(h["cone"])) < 0.56 and g.world.sees(h["p"], p)
	if h.has("dir"):
		var v: Vector2 = p - h["p"]
		var a := v.dot(h["dir"])
		return a > -0.3 and a < float(h["len"]) + 0.3 and absf(v.cross(h["dir"])) < float(h["w"]) * 0.5 + 0.2
	return p.distance_to(h["p"]) < float(h["r"]) + 0.2

func _tick_hazards(d: float) -> void:
	for k in range(hazards.size() - 1, -1, -1):
		if k >= hazards.size():
			continue
		var h := hazards[k]
		h["t"] -= d
		if h["t"] > 0.0:
			continue
		var fresh: bool = not h.has("lit")
		if fresh:
			h["lit"] = true
			if h.has("cone"):
				g._ev([Game.EV_STRIP, h["p"], h["cone"], h["r"], 6.0])
				g._ev([Game.EV_GUN, h["p"], h["cone"], Data.BULLET])
			elif h.has("dir"):
				g._ev([Game.EV_STRIP, h["p"], h["dir"], h["len"], h["w"]])
			else:
				g._ev([Game.EV_BLAST, h["p"], h["r"], h["stay"]])
		if fresh and h.has("scrap") and g.shots.filter(func(e: Ent) -> bool: return e.kind == Data.SCRAP).size() < 14:
			g.combat.foe_shot(Data.SCRAP, h["p"], Vector2.ZERO, 0.0, 30.0)
		h["tick"] -= d
		if h["tick"] <= 0.0:
			h["tick"] = 0.5
			for s in g.alive():
				if _in(h, s.pos):
					var shoved: bool = fresh and h.has("cone") and s.invuln <= 0.0
					if h.has("bite") and s.invuln <= 0.0:
						(h["bite"] as Callable).call(s)
					g._hurt(s, _hit * float(h["k"]) * (1.0 if fresh else 0.45))
					if shoved:
						g._ev([Game.EV_FORCE, h["p"], 20.0, 99.0, 0.28, s.id])
		h["stay"] -= d
		if h["stay"] <= 0.0:
			hazards.remove_at(k)
		if fresh and h.has("bill") and b != null and not b.dead and b.pos.distance_to(h["p"]) < float(h["r"]) + b.r:
			_daze(3.4, "DEVOLVIDA!", "Provou da própria cobrança! Batam agora")

func _tick_waves(d: float) -> void:
	for k in range(waves.size() - 1, -1, -1):
		var w := waves[k]
		w["s"] += float(w["v"]) * d
		for s in g.alive():
			var v: Vector2 = s.pos - w["p"]
			var side: float = v.dot((w["dir"] as Vector2).orthogonal())
			if absf(v.dot(w["dir"]) - float(w["s"])) < 0.75 and absf(side) < float(w["half"]) and absf(side - float(w["gap"])) > float(w["hole"]):
				g._hurt(s, _hit * 0.9)
		if w["s"] > float(w["dist"]):
			waves.remove_at(k)

## A cobrança anda com a pessoa; quando o tempo acaba, para onde ela está e estoura logo depois.
func _tick_marks(d: float) -> void:
	for k in range(marks.size() - 1, -1, -1):
		var m := marks[k]
		var s: PState = m["s"]
		m["t"] -= d
		if s.downed or not g.states.has(s.id):
			marks.remove_at(k)
		elif m["t"] <= 0.0:
			marks.remove_at(k)
			if m.has("sewer"):   # estoura em quem está perto e deixa uma poça de lodo
				_warn(s.pos, 3.2, 0.5, 7.0, 1.0)
			else:
				_warn(s.pos, 3.0, 0.65, 0.0, 1.3)["bill"] = true

func siege_r() -> float:
	return lerpf(siege["r0"], siege["r1"], clampf(float(siege["t"]) / float(siege["l"]), 0.0, 1.0))

func _tick_siege(d: float) -> void:
	if siege.is_empty():
		return
	siege["t"] += d
	if siege["t"] >= siege["l"]:
		siege = {}
		return
	if siege["t"] < 1.2:   # o fogo ainda está pegando
		return
	for s in g.alive():
		if absf(s.pos.distance_to(siege["p"]) - siege_r()) < 0.85:
			g._hurt(s, _hit * 0.8)

# ── Tiros ───────────────────────────────────────────────────────────────────

func _fan(kind: int, n: int, spread: float, speed: float, life: float, k := 0.75) -> Array[Ent]:
	var out: Array[Ent] = []
	var dir := _aim()
	b.mode = Game.LUNGE
	b.to = dir
	for j in n:
		var a := (float(j) / maxi(1, n - 1) - 0.5) * spread
		var e := g.combat.foe_shot(kind, b.pos + dir * b.r, dir.rotated(a) * speed, _hit * k, life)
		if e != null:
			out.append(e)
	g._ev([Game.EV_GUN, b.pos, dir, kind])
	return out

func _dash(speed: float) -> void:
	b.mode = Game.LUNGE
	_run = b.to * speed
	_run_from = b.pos

## Uma investida avisada na direção do alvo.
func _charge(rest: float, wind: float, ln: float, speed: float, wide := 0.6) -> void:
	_do(rest, func() -> void:
		var dir := _aim()
		_face(dir)
		g._ev([Game.EV_CHARGE, b.pos, dir, ln, wind, 2.0 * b.r + wide]))
	_do(wind, func() -> void: _dash(speed))
	_do(ln / speed, func() -> void: _face(b.to))

## Leque à frente que machuca e empurra.
func _cone(r: float, t: float, k: float) -> void:
	var dir := _aim()
	_face(dir)
	hazards.append({"p": b.pos, "r": r, "cone": dir, "t": t, "stay": 0.0, "tick": 0.0, "k": k})
	g._ev([Game.EV_CONE, b.pos, dir, r, t])

func _hop(reach: float, extra: float, time: float) -> void:
	var to := _spot(b.pos + (b.target.pos + b.target.vel * 0.3 - b.pos).limit_length(reach))
	_warn(to, b.r + extra, time, 0.0, 1.15)
	b.mode = Game.LUNGE
	_jump = {"a": b.pos, "b": to, "t": 0.0, "l": time, "top": 5.0}

# ── Rei dos Ratos: a corte sai das tocas e o protege ────────────────────────

func _m_tocas() -> void:
	_do(0.0, func() -> void:
		_face(_aim())
		g._ev([Game.EV_ROAR]))
	_do(0.8, func() -> void:
		var n := 2 + phase + (g.states.size() - 1) / 2
		var a0 := randf() * TAU
		for k in n:
			var e := g._spawn(Data.HOLE, false, _spot(b.pos + Vector2.from_angle(a0 + TAU * k / n) * 7.0, 1.2))
			e.hunt = true
			e.timer = 1.2 + k * 0.6
			kids.append(e)
			g._ev([Game.EV_PUFF, e.pos, Color("8a6a4c"), 16])
		_had = n)
	_do(0.4, func() -> void: b.mode = Game.REST)

## Some no chão e brota embaixo de alguém.
func _m_mergulho() -> void:
	_do(0.0, _tell)
	for k in 1 + phase:
		var w := 0.95 / _k()
		_do(0.55, func() -> void:
			b.gone = true
			b.away = true
			b.vel = Vector2.ZERO
			g._ev([Game.EV_PUFF, b.pos, Color("8a6a4c"), 26]))
		_do(0.65, func() -> void:
			b.target = g.alive().pick_random() if b.taunt <= 0.0 else b.target
			b.pos = _spot(b.target.pos + b.target.vel * 0.35)
			_warn(b.pos, b.r + 2.0, w, 0.0, 1.2))
		_do(w, func() -> void:
			b.gone = false
			b.away = false
			b.mode = Game.LUNGE
			g._ev([Game.EV_PUFF, b.pos, Color("8a6a4c"), 30]))
	_do(0.6, func() -> void: b.mode = Game.REST)

func _m_rabada() -> void:
	var w := 0.8 / _k()
	_do(0.0, func() -> void:
		_face(_aim())
		_warn(b.pos, b.r + 3.0, w, 0.0, 1.1))
	_do(w, func() -> void: b.mode = Game.LUNGE)
	_do(0.25, func() -> void: b.mode = Game.REST)

func _m_queijo() -> void:
	_do(0.0, func() -> void:
		_tell()
		for k in 3 + phase:
			var s: PState = g.alive().pick_random()
			var p := s.pos if k == 0 else s.pos + Vector2.from_angle(randf() * TAU) * randf_range(3.0, 6.0)
			_warn(_in_ring(p, 1.0), 2.5, 1.0 + k * 0.15, 6.0, 0.8))
	_do(0.8, func() -> void: b.mode = Game.CHASE)

# ── Pombo-Imperador: decola, bombardeia em rasante e pousa cansado ──────────

func _m_rasante() -> void:
	_do(0.0, _tell)
	_do(0.6, func() -> void:
		b.away = true
		g._ev([Game.EV_PUFF, b.pos, Color("c9d4ea"), 24])
		_jump = {"a": b.pos, "b": b.pos, "t": 0.0, "l": 0.7, "h0": b.h, "h1": SKY})
	var path := {}
	for k in 2 + phase:
		_do(0.75 if k == 0 else 1.0, func() -> void:
			b.target = g.alive().pick_random()
			var dir := Vector2.from_angle(randf() * TAU)
			var c := b.target.pos + b.target.vel * 0.3
			path["a"] = _in_ring(c - dir * 13.0, 2.0)
			path["b"] = _in_ring(c + dir * 13.0, 2.0)
			dir = (path["b"] - path["a"]).normalized() if path["b"].distance_to(path["a"]) > 0.5 else dir
			b.mode = Game.WIND
			_jump = {"a": b.pos, "b": path["a"], "t": 0.0, "l": 0.95, "h0": SKY, "h1": SKY}
			g._ev([Game.EV_CHARGE, path["a"], dir, (path["b"] as Vector2).distance_to(path["a"]), 1.05, 2.0 * b.r + 0.6]))
		_do(1.05, func() -> void:
			b.mode = Game.LUNGE
			_jump = {"a": path["a"], "b": path["b"], "t": 0.0, "l": 0.95 / _k(), "dip": 0.24, "h1": SKY})
	_do(1.0, func() -> void:
		b.mode = Game.REST
		_jump = {"a": b.pos, "b": _spot(b.pos.lerp(b.target.pos, 0.55)), "t": 0.0, "l": 0.8, "h0": SKY, "h1": 0.0})
	_do(0.85, func() -> void: _daze(3.2, "CANSOU!", "Pousou sem fôlego! Batam agora"))

## Bate as asas: o vento empurra todos para longe enquanto as penas vêm.
func _m_ventania() -> void:
	_do(0.0, _tell)
	_do(0.7, func() -> void:
		b.mode = Game.LUNGE
		g._ev([Game.EV_FORCE, b.pos, 5.6, 20.0, 2.6, 0]))
	for k in 3 + phase:
		_do(0.55, func() -> void: _fan(Data.FEATHER, 5 + phase, 1.0, 11.0, 2.0, 0.7))

## Espiral de penas: anda junto com a brecha.
func _m_penas() -> void:
	_do(0.0, _tell)
	var turn := 0.23 * (1.0 if randf() < 0.5 else -1.0)
	var a0 := randf() * TAU
	for k in 24 + 8 * phase:
		_do(0.6 if k == 0 else 0.075, func() -> void:
			b.mode = Game.LUNGE
			for j in 2 + int(phase > 0):
				var dir := Vector2.from_angle(a0 + k * turn + TAU * j / (2 + int(phase > 0)))
				g.combat.foe_shot(Data.FEATHER, b.pos + dir * b.r, dir * 9.0, _hit * 0.65, 2.3)
			if k % 4 == 0:
				g._ev([Game.EV_GUN, b.pos, Vector2.DOWN, Data.FEATHER]))

func _m_bicadas() -> void:
	for k in 3 + phase:
		var t := 0.62 / _k()
		_do(0.22, func() -> void: _hop(9.0, 1.3, t))
		_do(t + 0.03, func() -> void: _face(b.to))

# ── Alfa: escolhe uma presa e corre atrás; árvore e parede são suas armas ───

func _m_cacada() -> void:
	_do(0.0, func() -> void:
		b.target = g.alive().pick_random() if b.taunt <= 0.0 else b.target
		_face(_aim())
		g._ev([Game.EV_MARK, b.target.id, 1.5, 2.6 + phase * 0.9, "PRESA!"])
		g._ev([Game.EV_ROAR]))
	for k in 2 + phase:
		_charge(0.45 if k == 0 else 0.12, (0.85 if k == 0 else 0.55) / _k(), 16.0, 20.0, 0.8)
	_do(0.2, func() -> void: b.mode = Game.REST)

func _m_patadas() -> void:
	_do(0.0, func() -> void: _face(_aim()))
	for k in 2 + int(phase > 0):
		_do(0.1 if k == 0 else 0.45 / _k(), func() -> void: _warn(b.pos, b.r + 2.2 + 2.0 * k, 0.75 / _k(), 0.0, 1.0))
	_do(0.75 / _k(), func() -> void: b.mode = Game.LUNGE)
	_do(0.3, func() -> void: b.mode = Game.REST)

func _m_uivo() -> void:
	_do(0.0, func() -> void:
		_face(_aim())
		g._ev([Game.EV_ROAR]))
	_do(1.0, func() -> void:
		var n := 2 + int(phase == 2) + (g.states.size() - 1)
		for k in n:
			var e := g._spawn(Data.DOG, false, g.world.resolve(b.pos + Vector2.from_angle(TAU * k / n + 0.5) * 4.5, 0.8))
			e.mode = Game.CHASE
			e.hunt = true
			kids.append(e)
			g._ev([Game.EV_ALERT, e.pos])
		_had = n)

func _m_salto() -> void:
	for k in 1 + phase:
		var t := 0.95 / _k()
		_do(0.25, func() -> void: _hop(17.0, 2.7, t))
		_do(t + 0.05, func() -> void: _face(b.to))

# ── Siri-Rei: casco na frente, costas moles; a maré varre a areia ───────────

func _m_pinca() -> void:
	_do(0.0, func() -> void:
		var dir := Vector2(sin(b.look), cos(b.look))
		_face(dir)
		for k in 3:
			_warn(b.pos + dir * (b.r + 1.0 + 2.5 * k), 2.1, (0.75 + 0.16 * k) / _k(), 0.0, 1.15))
	_do(0.8 / _k(), func() -> void: b.mode = Game.LUNGE)
	_do(0.5, func() -> void: b.mode = Game.REST)   # a pinça enterra: hora de dar a volta
	_do(1.1, func() -> void: b.mode = Game.REST)

func _m_bolhas() -> void:
	_do(0.0, _tell)
	for k in 3 + 2 * phase:
		_do(0.6 if k == 0 else 0.28, func() -> void:
			b.mode = Game.LUNGE
			var dir := _aim().rotated(randf_range(-1.2, 1.2))
			var e := g.combat.foe_shot(Data.BUBBLE, b.pos + dir * b.r, dir * 6.0, _hit * 0.8, 6.0)
			if e != null:
				e.target = g.alive().pick_random()
			g._ev([Game.EV_GUN, b.pos, dir, Data.BUBBLE]))

func _m_giro() -> void:
	_do(0.0, _tell)
	for k in 3 + phase:
		var w := (0.7 if k == 0 else 0.35) / _k()
		_do(0.05, func() -> void:
			var dir := _aim()
			_face(dir)
			_spin = true
			g._ev([Game.EV_CHARGE, b.pos, dir, 12.0, w, 2.0 * b.r + 0.4]))
		_do(w, func() -> void: _dash(17.0))
		_do(0.8, func() -> void: _face(b.to))
	_do(0.1, func() -> void: _daze(3.0, "ZONZO!", "Girou demais! Batam agora"))

## Paredes de água com uma passagem. A brecha muda de lugar a cada onda.
func _m_mare() -> void:
	_do(0.0, func() -> void:
		_face(_aim())
		g._ev([Game.EV_ROAR]))
	var dir := Vector2.from_angle(randf() * TAU)
	for k in 2 + phase:
		_do(0.7 if k == 0 else 1.45, func() -> void:
			var c := b.target.pos
			var w := {"p": c - dir * 13.0, "dir": dir, "half": 15.0, "gap": randf_range(-5.5, 5.5), "hole": 2.3, "v": 7.5 + phase, "dist": 28.0, "s": 0.0}
			waves.append(w)
			g._ev([Game.EV_WAVE, w["p"], dir, w["half"], w["gap"], w["hole"], w["v"], w["dist"]]))
	_do(0.4, func() -> void: b.mode = Game.CHASE)

# ── Navalha: some, volta cercada de sombras e só uma sangra ─────────────────

func _m_sombras() -> void:
	_do(0.0, _tell)
	_do(0.4, func() -> void:
		b.gone = true
		b.away = true
		b.burn_t = 0.0   # fogo e gelo entregariam quem é quem
		b.stun = 0.0
		b.slow = 0.0
		b.vel = Vector2.ZERO
		g._ev([Game.EV_PUFF, b.pos, Color("8d6bd8"), 30]))
	_do(0.7, func() -> void:
		var c := b.target.pos
		var n := 4 + phase + (g.states.size() - 1)
		var me := randi() % n
		var a0 := randf() * TAU
		_trick = true
		b.gone = false
		b.away = false
		for k in n:
			var p := _spot(c + Vector2.from_angle(a0 + TAU * k / n) * 7.5, 1.0)
			g._ev([Game.EV_PUFF, p, Color("8d6bd8"), 10])
			if k == me:
				b.pos = p
				b.to = (c - p).normalized()
				b.mode = Game.WIND
				continue
			var e := g._spawn(Data.SHADE, false, p)
			e.mode = Game.WIND
			e.hunt = true
			e.to = (c - p).normalized()
			kids.append(e))
	_do(1.35 / _k(), func() -> void:
		g._ev([Game.EV_CHARGE, b.pos, b.to, 14.0, 0.6, 2.6])
		for e in kids:
			if not e.dead:
				g._ev([Game.EV_CHARGE, e.pos, e.to, 14.0, 0.6, 2.6]))
	_do(0.6, func() -> void:
		_dash(22.0)
		for e in kids:
			e.mode = Game.LUNGE
			e.vel = e.to * 22.0
			e.timer = 0.62)
	_do(0.64, func() -> void:
		_trick = false
		_face(b.to))
	_do(0.3, func() -> void: b.mode = Game.REST)

func _m_bumerangue() -> void:
	for k in 1 + int(phase > 0):
		_do(0.0 if k == 0 else 0.6, _tell)
		_do(0.55 / _k(), func() -> void:
			for e in _fan(Data.BLADE, 5 + 2 * phase, 1.5, 17.0, 1.9, 0.75):   # vão, param e voltam
				e.acc = -e.vel * 1.15)
	_do(1.3, func() -> void: b.mode = Game.CHASE)

func _m_cortes() -> void:
	for k in 3 + phase:
		_charge(0.10, 0.46 / _k(), 8.0, 28.0, 0.4)

func _m_fumaca() -> void:
	for k in 1 + phase:
		_do(0.15, func() -> void:
			b.gone = true
			b.away = true
			b.vel = Vector2.ZERO
			g._ev([Game.EV_PUFF, b.pos, Color("8d6bd8"), 22]))
		_do(0.5, func() -> void:
			b.target = g.alive().pick_random() if b.taunt <= 0.0 else b.target
			b.pos = _spot(b.target.pos - b.target.face * 2.6, 1.0)
			b.gone = false
			b.away = false
			_face(_aim())
			g._ev([Game.EV_PUFF, b.pos, Color("8d6bd8"), 16])
			_warn(b.pos, b.r + 2.6, 0.62 / _k(), 0.0, 1.1))
		_do(0.62 / _k(), func() -> void: b.mode = Game.LUNGE)
	_do(0.5, func() -> void: b.mode = Game.REST)

# ── Dois Canos: doze balas no tambor; vazio, ele para para recarregar ───────

func _m_rajada() -> void:
	var w := 0.7 / _k()
	_do(0.0, func() -> void:
		var dir := _aim()
		_face(dir)
		g._ev([Game.EV_AIM, b.pos, dir, 17.0, w]))
	for k in mini(_ammo, 5 + phase):
		_do(w if k == 0 else 0.12, func() -> void:
			_ammo -= 1
			b.mode = Game.LUNGE
			b.to = b.to.slerp(_aim(), 0.16)
			g.combat.foe_shot(Data.BULLET, b.pos + b.to * b.r, b.to * 17.0, _hit * 0.6, 1.4)
			g._ev([Game.EV_GUN, b.pos, b.to, Data.BULLET]))

## A luz vermelha segue alguém, trava e atira. Parede segura a bala.
func _m_mira() -> void:
	for k in mini(1 + phase, maxi(1, _ammo / 2)):
		_do(0.15, func() -> void:
			b.target = g.alive().pick_random() if b.taunt <= 0.0 else b.target
			_face(_aim())
			g._ev([Game.EV_LASER, b.target.id, 1.1 / _k()]))
		_do(1.1 / _k(), func() -> void:
			_face((b.target.pos - b.pos).normalized())
			g._ev([Game.EV_AIM, b.pos, b.to, 30.0, 0.38]))
		_do(0.38, func() -> void:
			_ammo -= 2
			b.mode = Game.LUNGE
			g.combat.foe_shot(Data.BULLET, b.pos + b.to * b.r, b.to * 40.0, _hit * 1.4, 0.85)
			g._ev([Game.EV_GUN, b.pos, b.to, Data.BULLET])
			g._ev([Game.EV_STRIP, b.pos, b.to, 20.0, 0.3]))

func _m_ricochete() -> void:
	_do(0.0, _tell)
	_do(0.6 / _k(), func() -> void:
		var n := mini(4 + phase, maxi(1, _ammo))
		_ammo -= n
		for e in _fan(Data.BULLET, n, 1.3, 12.0, 3.4, 0.7):
			e.left = 3)

## Bananas de dinamite: estouram em cruz.
func _m_dinamite() -> void:
	_do(0.0, func() -> void:
		_tell()
		var up := g.alive()
		for k in 2 + phase + up.size() - 1:
			var s: PState = up[k % up.size()]
			var p := s.pos + s.vel * 0.4 if k < up.size() else s.pos + Vector2.from_angle(randf() * TAU) * randf_range(3.0, 6.0)
			var a := (PI / 4.0) * (k % 2)
			for q in 2:
				var dir := Vector2.from_angle(a + q * PI / 2.0)
				_strip(p - dir * 5.5, dir, 11.0, 1.7, 1.15 + k * 0.22))
	_do(1.0, func() -> void: b.mode = Game.CHASE)

# ── Dono do Largo: cobra dívida, fecha o cerco e atira de escopeta ──────────

func _m_cobranca() -> void:
	_do(0.0, func() -> void:
		_tell()
		var up := g.alive()
		up.shuffle()
		for s in up.slice(0, 1 + (up.size() * (1 + phase)) / 3):
			marks.append({"s": s, "t": 3.2})
			g._ev([Game.EV_MARK, s.id, 3.0, 3.2, "COBRANÇA!"]))
	_do(0.7, func() -> void: b.mode = Game.CHASE)

func _m_escopeta() -> void:
	for k in 1 + int(phase > 0):
		var w := (0.85 if k == 0 else 0.5) / _k()
		_do(0.05, func() -> void: _cone(9.5, w, 1.25))
		_do(w, func() -> void: b.mode = Game.LUNGE)
	_do(0.55, func() -> void: b.mode = Game.REST)

func _m_cerco() -> void:
	_do(0.0, func() -> void:
		_tell()
		siege = {"p": b.pos.lerp(b.target.pos, 0.5), "r0": 15.0, "r1": 9.5 - phase, "t": 0.0, "l": 13.0}
		g._ev([Game.EV_SIEGE, siege["p"], siege["r0"], siege["r1"], siege["l"]]))
	_do(0.9, func() -> void: b.mode = Game.CHASE)

func _m_capangas() -> void:
	_do(0.0, func() -> void:
		_face(_aim())
		g._ev([Game.EV_ROAR]))
	_do(0.9, func() -> void:
		var n := 2 + phase + g.states.size()
		for k in n:
			var e := g._spawn(g._mob(2 if k == 0 else k % 2), false, g.world.resolve(b.pos + Vector2.from_angle(TAU * k / n) * 3.6, 0.7))
			e.mode = Game.CHASE
			e.hunt = true)

# ── Montanha de Sucata: o ímã puxa a turma e tudo o que ela espalhou ────────

func _m_ima() -> void:
	_do(0.0, _tell)
	_do(0.7, func() -> void:
		b.mode = Game.WIND
		_warn(b.pos, b.r + 3.6, 2.9, 0.0, 1.4)
		g._ev([Game.EV_FORCE, b.pos, -4.7, 22.0, 2.6, 0])
		for e in g.shots:
			if e.kind == Data.SCRAP and e.pos.distance_to(b.pos) < 26.0:
				var v := b.pos - e.pos
				g._ev([Game.EV_CHARGE, e.pos, v.normalized(), v.length(), 1.0, 1.3]))
	_do(1.0, func() -> void:
		for e in g.shots:
			if e.kind == Data.SCRAP and e.pos.distance_to(b.pos) < 26.0:
				var v := b.pos - e.pos
				e.vel = v.normalized() * 14.0
				e.life = v.length() / 14.0
				e.dmg = _hit * 0.8)
	_do(1.9, func() -> void: b.mode = Game.LUNGE)
	_do(0.3, func() -> void: _daze(3.2, "SUPERAQUECEU!", "Superaqueceu! Batam agora"))

func _m_pneus() -> void:
	_do(0.0, _tell)
	for k in 2 + phase:
		_do(0.6 if k == 0 else 0.35, func() -> void:
			for e in _fan(Data.TIRE, 1 + int(phase == 2), 0.5, 10.5, 5.5, 0.9):
				e.left = 4)

## O que cai fica no chão, esperando o ímã.
func _m_sucata() -> void:
	_do(0.0, func() -> void:
		_tell()
		var up := g.alive()
		for k in 5 + 2 * phase + 2 * (up.size() - 1):
			var s: PState = up[k % up.size()]
			var p := s.pos + s.vel * 0.5 if k < up.size() else s.pos + Vector2.from_angle(randf() * TAU) * randf_range(3.0, 8.0)
			_warn(_spot(p, 0.8), 2.0, 1.0 + k * 0.13)["scrap"] = true)
	_do(1.0, func() -> void: b.mode = Game.CHASE)

## Faixas alternadas: pisa no vão, depois troca.
func _m_prensa() -> void:
	var o := {}
	for half in 2 + int(phase == 2):
		_do(0.0 if half == 0 else 0.75 / _k(), func() -> void:
			if half == 0:
				o["d"] = _aim()
				o["c"] = b.target.pos
				_face(o["d"])
			var side: Vector2 = (o["d"] as Vector2).orthogonal()
			for k in range(-2, 3):
				var c: Vector2 = o["c"] + side * (k * 5.2 + 2.6 * (half % 2))
				_strip(c - o["d"] * 10.0, o["d"], 20.0, 2.5, 1.0 / _k(), 1.1))
	_do(0.9, func() -> void: b.mode = Game.REST)

# ── A Coisa do Bueiro: a quarta noite ───────────────────────────────────────

## Afunda no bueiro do meio e põe os tentáculos para fora. Enquanto houver um de pé, quase nada entra.
func _m_bracos() -> void:
	_do(0.0, func() -> void:
		_tell()
		g._ev([Game.EV_ROAR])
		var to := _spot(g.zone_c, 2.2)
		b.mode = Game.LUNGE
		_jump = {"a": b.pos, "b": to, "t": 0.0, "l": 0.9, "top": 4.0})
	_do(1.1, func() -> void:
		var n := clampi(1 + g.states.size(), 2, 5)
		var a0 := randf() * TAU
		for k in n:
			var e := g._spawn(Data.TENT, false, _spot(b.pos + Vector2.from_angle(a0 + TAU * k / n) * 7.5, 1.0))
			e.max_hp = b.max_hp * (0.03 if _solo() else 0.022)
			e.hp = e.max_hp
			e.dmg = 0.0
			e.hunt = true
			e.mode = Game.CHASE
			e.timer = 1.6 + k * 0.5
			kids.append(e)
			g._ev([Game.EV_PUFF, e.pos, Color("6f9a52"), 18])
		_had = n)
	_do(0.5, func() -> void: b.mode = Game.REST)

## Bolhas de lodo que seguem devagar.
func _m_lodo() -> void:
	_do(0.0, _tell)
	for k in 2 + int(phase > 0):
		_do(0.6, func() -> void: _fan(Data.BUBBLE, 3 + phase, 0.9, 5.5, 4.5, 0.6))
	_do(0.5, func() -> void: b.mode = Game.REST)

## Tapa de tentáculo à frente.
func _m_tapa() -> void:
	var w := 0.9 / _k()
	_do(0.0, func() -> void: _cone(b.r + 4.5, w, 1.2))
	_do(w, func() -> void: b.mode = Game.LUNGE)
	_do(0.5, func() -> void: b.mode = Game.REST)

## Bote em linha reta, avisado.
func _m_bote() -> void:
	_charge(0.0, 0.85 / _k(), 11.0, 15.0, 0.6)
	_do(0.5, func() -> void: b.mode = Game.REST)

## Marca alguém: quando estoura, pega quem estiver perto e deixa lodo no chão. Em turma, espalhem-se.
func _m_marca() -> void:
	_do(0.0, func() -> void:
		_tell()
		var up := g.alive()
		up.shuffle()
		for s in up.slice(0, 1 if up.size() < 3 else 2):
			marks.append({"s": s, "t": 4.0, "sewer": true})
			g._ev([Game.EV_MARK, s.id, 3.2, 4.0, "ESPALHEM!" if not _solo() else "LEVE PARA LONGE!"]))
	_do(0.8, func() -> void: b.mode = Game.CHASE)

## A onda cai em cima de alguém e se divide entre quem estiver junto. Sozinho, ela é do tamanho de um.
func _m_onda() -> void:
	_do(0.0, func() -> void:
		_tell()
		var s: PState = g.alive().pick_random()
		stacks.append({"s": s, "t": 4.5})
		g._ev([Game.EV_STACK, s.id, 3.2, 4.5]))
	_do(1.0, func() -> void: b.mode = Game.CHASE)

## Poças que enchem: cada uma precisa de alguém dentro quando o tempo acaba. Todas tampadas: ele fica tonto.
func _m_pocas() -> void:
	var t := 7.0 if _solo() else 6.0
	_do(0.0, func() -> void:
		_tell()
		var n := clampi(g.alive().size(), 1, 3)
		var r := 2.6 if _solo() else 2.1
		var pools: Array[Dictionary] = []
		var a0 := randf() * TAU
		for k in n:
			var p := _spot(g.zone_c + Vector2.from_angle(a0 + TAU * k / n) * randf_range(6.0, maxf(6.5, minf(11.0, g.zone_r - r - 1.5))), r)
			pools.append({"p": p, "r": r})
			g._ev([Game.EV_SOAK, p, r, t, k == 0])
		soaks.append({"pools": pools, "t": t}))
	_do(t if _solo() else 1.2, func() -> void: b.mode = Game.REST)   # sozinho, ele espera você chegar lá

## Enchente: o círculo inteiro alaga, menos as ilhas.
func _m_enchente() -> void:
	var t := 5.5
	var stay := 3.0
	_do(0.0, func() -> void:
		_tell()
		g._ev([Game.EV_ROAR])
		var n := 2 if _solo() else clampi(g.alive().size(), 2, 3)
		var r := 3.2 if _solo() else 2.3 + 0.25 * g.alive().size()
		var isles: Array[Dictionary] = []
		var a0 := randf() * TAU
		for k in n:
			var p := _spot(g.zone_c + Vector2.from_angle(a0 + TAU * k / n) * randf_range(6.5, maxf(7.0, minf(12.0, g.zone_r - r - 1.5))), r)
			isles.append({"p": p, "r": r})
			g._ev([Game.EV_SAFE, p, r, t + stay, k == 0])
		floods.append({"isles": isles, "t": t, "stay": stay, "tick": 0.0})
		b.mode = Game.REST)
	if not _solo():   # em turma ele ainda cospe lodo enquanto a água sobe
		_do(1.6, func() -> void: _fan(Data.BUBBLE, 4, 1.0, 5.0, 4.0, 0.6))
	_do(t + stay - (0.0 if _solo() else 1.6), func() -> void: b.mode = Game.CHASE)

func _tick_soaks(d: float) -> void:
	for k in range(soaks.size() - 1, -1, -1):
		var q := soaks[k]
		q["t"] -= d
		if q["t"] > 0.0:
			continue
		soaks.remove_at(k)
		var open := 0
		for pool: Dictionary in q["pools"]:
			var full := false
			for s in g.alive():
				full = full or s.pos.distance_to(pool["p"]) < float(pool["r"]) + 0.3
			if full:
				g._ev([Game.EV_PUFF, pool["p"], Color("7dff8a"), 14])
			else:
				open += 1
				g._ev([Game.EV_BLAST, pool["p"], pool["r"], 0.0])
		if open > 0:   # poça aberta transborda em todo mundo
			for s in g.alive():
				g._hurt(s, _hit * 0.75 * open)
		elif b != null and not b.dead:
			_daze(3.6, "ENTUPIU!", "As poças entupiram! Batam agora")

func _tick_stacks(d: float) -> void:
	for k in range(stacks.size() - 1, -1, -1):
		var q := stacks[k]
		var s: PState = q["s"]
		q["t"] -= d
		if q["t"] > 0.0:
			continue
		stacks.remove_at(k)
		if s.downed or not g.states.has(s.id):
			continue
		var up := g.alive()
		var inside := up.filter(func(o: PState) -> bool: return o.pos.distance_to(s.pos) < 3.4)
		var need := mini(up.size(), 3)
		var each := _hit * 1.05 * need / maxf(1.0, inside.size())
		g._ev([Game.EV_BLAST, s.pos, 3.2, 0.0])
		for o: PState in inside:
			g._hurt(o, each)

func _tick_floods(d: float) -> void:
	for k in range(floods.size() - 1, -1, -1):
		var q := floods[k]
		q["t"] -= d
		if q["t"] > 0.0:
			continue
		var fresh: bool = not q.has("lit")
		if fresh:
			q["lit"] = true
			var isl: Array[Vector3] = []
			for i: Dictionary in q["isles"]:
				isl.append(Vector3(i["p"].x, i["p"].y, i["r"]))
			g._ev([Game.EV_FLOOD, g.zone_c, minf(g.zone_r + 1.0, 40.0), q["stay"], isl])
		q["tick"] -= d
		if q["tick"] <= 0.0:
			q["tick"] = 0.5
			for s in g.alive():
				var dry := false
				for i: Dictionary in q["isles"]:
					dry = dry or s.pos.distance_to(i["p"]) < float(i["r"]) + 0.3
				if not dry:
					g._hurt(s, _hit * (1.3 if fresh else 0.35))
		q["stay"] -= d
		if q["stay"] <= 0.0:
			floods.remove_at(k)
