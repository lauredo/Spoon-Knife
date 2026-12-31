class_name Game
extends Node3D

## A partida. O anfitrião simula horda, armas, vida e gemas; cada jogador manda só no próprio
## movimento (por isso o controle nunca atrasa). Os outros recebem "fotos" 20x por segundo e
## acontecimentos confiáveis (morte, gema, explosão) para mostrar a mesma coisa.

enum { EV_DEATH, EV_DROP, EV_TAKE, EV_BOOM, EV_POI, EV_ITEM, EV_PHASE,
	EV_CHARGE, EV_HURT, EV_DOWN, EV_UP, EV_PAUSE, EV_ROAR, EV_ALERT, EV_ZAP, EV_BLOCK, EV_ACT,
	EV_BOSS, EV_AIM, EV_WARN, EV_BLAST, EV_BONK, EV_GUN, EV_TELL, EV_SLAIN,
	EV_NOTE, EV_GUARD, EV_PUFF, EV_MARK, EV_FORCE, EV_WAVE, EV_LASER, EV_CONE, EV_SIEGE, EV_STRIP, EV_CLOSE,
	EV_SOAK, EV_SAFE, EV_FLOOD, EV_STACK }
enum { IDLE, CHASE, WIND, LUNGE, REST, HOME }   # humor dos bichos
enum { COIN, FOOD }

const SNAP_DT := 0.05
const ENT_BYTES := 10
const PER_PACKET := 120

var world: World
var fx: Fx
var hud: Hud
var cam: Camera3D
var combat: Combat
var states: Dictionary = {}    # id -> PState
var racs: Dictionary = {}      # id -> Raccoon
var me := 1
var is_host := true
var running := false
var over := false
var paused := false

var clock := 0.0
var day := 1
var night := false
var map := "parque"
var seed_n := 0
var bosses: Array = []          # um por noite
var boss: Boss
var boss_kind := 0              # em todos: quem é o chefe da noite
var early := false              # chamaram o chefe pelo gongo
var dawn_t := 0.0               # chefe caído: respiro até amanhecer
var arenas: Array[Vector2] = []
var places: Array[Dictionary] = []   # acampamentos e tocas
var _asleep: Array = []         # lugares onde ninguém chegou perto ainda, só no anfitrião
var _close: Array[Dictionary] = []   # lugares perto de você: só estes são animados a cada quadro
var _close_t := 0.0
var zone_c := Vector2.ZERO     # centro da névoa: o lugar do chefe de hoje
var zone_r := 400.0
var spot_t := 0.0              # lugar novo do chefe piscando no mapa
var boss_t := 0.0              # há quanto tempo a luta com o chefe começou
var champs: Dictionary = {}    # id do bicho -> Champ, só no anfitrião
var champ_frac: Dictionary = {}   # id -> vida (0..1) dos mini chefes acordados
var gating := false            # escolhendo por onde entrar
var warns: Array[Dictionary] = []   # avisos de perigo na tela {p, r, t}
var embers: Array = [0, 0, 0]   # bênçãos dos acampamentos, valem para a turma
var opened := 0
var boss_frac := -1.0
var raid := 0                   # quarta noite: 0 ainda não, 1 lutando com a Coisa do Bueiro, 2 venceram
var _raid_next := false         # o chefe da terceira noite caiu: depois do respiro vem a quarta
var lures: Array[Dictionary] = []   # lugares onde é bom estar (poça a encher, ilha na enchente): {p, r, t, who}

var foes: Array[Ent] = []
var shots: Array[Ent] = []
var by_id: Dictionary = {}
var drops: Dictionary = {}     # id -> {p, v, k, t}
var camps: Dictionary = {}     # lugar -> {foes, wave}, só no anfitrião
var nodes: Dictionary = {}     # lugar -> nó desenhado
var stats := {"max_foes": 0, "chests": 0, "revives": 0, "camps": 0, "items": 0, "skills": {}}

var _events: Array = []
var _hits: PackedByteArray = []
var _next_id := 1
var _next_drop := 1
var _patrol := 20.0
var _fog: Fog
var _fog_acc := 0.0
var _queue: Array = []         # cartas a oferecer: [motivo, é arma?]
var _herd_n := 0
var forces: Array[Dictionary] = []   # vento e ímã empurrando o jogador local {p, k, r, t}
var _snap_acc := 0.0
var _team_acc := 0.0
var _drop_acc := 0.0
var _send_acc := 0.0
var _seq := 0
var _last_seq := 0
var _dead_ids: Dictionary = {}
var _choose_t := 0.0
var _choosing := false
var _tick := 0
var _boss: Ent = null
var _dash_t := 0.0
var _dash_cd := 0.0
var _dash_dir := Vector2(0, 1)
var _shake := 0.0
var _cam_p := Vector3.ZERO
var _mms: Dictionary = {}      # tipo -> MultiMesh
var _coin_mm: MultiMesh
var _food_mm: MultiMesh
var _bot_pick := 0.0
var _bot_a := 0.0
var _bot_s := 0.0

func setup(seed_value: int, map_id := "parque") -> void:
	map = map_id
	seed_n = seed_value
	bosses = Data.nights(map, seed_n)
	me = Net.me()
	combat = Combat.new(self)
	boss = Boss.new(self)
	is_host = multiplayer.is_server()
	world = World.make(map)
	add_child(world)
	world.build(seed_value)
	arenas = world.arenas
	zone_c = arenas[0]
	fx = Fx.new()
	add_child(fx)
	_fog = Fog.new()
	add_child(_fog)
	var kinds: Array = Data.MAPS[map]["mobs"] + bosses + Data.MAPS[map]["champs"]
	if Data.M_RAT in kinds and not Data.RAT in kinds:
		kinds.append(Data.RAT)
	if Data.B_DOG in kinds and not Data.DOG in kinds:
		kinds.append(Data.DOG)   # a matilha dele
	if Data.B_RAT in kinds:
		kinds.append(Data.HOLE)
	if Data.B_KNIFE in kinds:
		kinds.append(Data.SHADE)
	kinds.append_array([Data.B_SEWER, Data.TENT])   # a quarta noite vem em qualquer mapa
	for k: int in kinds:
		_mms[k] = _make_mm(Foes.make(k), Data.MAX_ENEMIES if not Data.is_boss(k) and not Data.is_champ(k) else 6, Foes.mat(k))
	for q: Array in [[Data.ARROW, Models.arrow()], [Data.ORB, Models.orb(Color("fff3c4"))], [Data.FIRE, Models.orb(Color("ff8a3a"))], [Data.BULLET, Props.bullet()], [Data.HAMMER, Models.hammer()],
			[Data.BLADE, Props.blade()], [Data.TIRE, Props.tire()], [Data.FEATHER, Props.feather()], [Data.BUBBLE, Props.bubble()], [Data.SCRAP, Props.scrap()], [Data.WAVE, Models.wave()]]:
		_mms[q[0]] = _make_mm(q[1], 120, MB.toon(0.03, 0.0, 0.8))
	_coin_mm = _make_mm(Models.coin(), 420, MB.toon(0.025, 0.0, 0.35))
	_food_mm = _make_mm(Models.snack(), 60, MB.toon(0.025))
	_build_pois()
	for q in world.pois:
		if q["t"] in ["camp", "lair"]:
			places.append(q)
	var ids: Array = Net.players.keys()
	ids.sort()
	for i in ids.size():
		var id: int = ids[i]
		var info: Dictionary = Net.players[id]
		var s := PState.new()
		s.id = id
		s.name = info["name"]
		s.color = info["color"]
		s.meta = info["meta"]
		s.cls = info["cls"]
		s.skin = info["skin"]
		s.mode = int(s.cls == "paladino" and ids.size() == 1)   # sozinho, já começa no ataque
		s.pos = Vector2.from_angle(TAU * i / ids.size() + PI / 2.0) * 4.2
		s.net_pos = s.pos
		s.recompute(0, embers)
		s.hp = s.max_hp
		states[id] = s
		var r := Raccoon.new()
		add_child(r)
		r.setup(s.cls, s.color, s.name if ids.size() > 1 else "", id == me, s.skin)
		racs[id] = r
	cam = Camera3D.new()
	cam.fov = 38.0
	add_child(cam)
	_cam_p = Vector3(states[me].pos.x, 0, states[me].pos.y)
	cam.make_current()
	hud = Hud.new()
	hud.game = self
	add_child(hud)
	Net.everyone_ready.connect(_begin)
	Net.left.connect(_on_left)
	Net.loaded()

func _make_mm(mesh: Mesh, cap: int, mat: Material) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = cap
	mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.custom_aabb = AABB(Vector3(-200, -5, -200), Vector3(400, 30, 400))
	add_child(mi)
	return mm

func _begin() -> void:
	if not is_host or running:
		return
	for s: PState in states.values():
		for k in int(s.meta.get("nivel", 0)):
			var o := _roll(s, false)
			if not o.is_empty():
				_give(s, o[0])
	_asleep = world.pois.filter(func(q: Dictionary) -> bool: return q["t"] in ["camp", "arsenal", "lair"])
	_ev([EV_PHASE, 1, false])
	_flush_events()
	_populate_wild()
	_ask_gates()

func _on_left(id: int) -> void:
	if not is_host:
		return
	_remove_player.rpc(id)
	_after_pick()
	_all_in()
	_check_wipe()

@rpc("authority", "call_local", "reliable")
func _remove_player(id: int) -> void:
	if states.has(id):
		hud.toast("%s saiu da partida" % states[id].name, Color("ffb0a0"))
		states.erase(id)
		racs[id].queue_free()
		racs.erase(id)

func alive() -> Array[PState]:
	var out: Array[PState] = []
	for s: PState in states.values():
		if not s.downed:
			out.append(s)
	return out

# ── Laço ────────────────────────────────────────────────────────────────────

## A luta anda em passos de 1/60 s e a tela no ritmo dela: sem desenhar entre um passo e outro, tudo treme
## (muito em 120 ou 144 quadros, e em qualquer celular que não segure 60 cravado).
var _mid := 1.0
func _shown(e: Ent) -> Vector2:
	if not is_host or e.was == Vector2.INF or e.was.distance_squared_to(e.pos) > 4.0:
		return e.pos
	return e.was.lerp(e.pos, _mid)

func _physics_process(d: float) -> void:
	if states.has(me):
		states[me].was = states[me].pos
	if is_host:
		for list: Array[Ent] in [foes, shots]:
			for e in list:
				e.was = e.pos
				e.was_h = e.h
	if not running or over or (hud._menu != null and not Net.online):   # sozinho, a pausa para tudo
		return
	if not paused:
		_move_me(d)
	if is_host:
		_tick += 1
		if _choosing:
			_choose_t -= d
			if _choose_t <= 0.0 and states.size() > 1 and gating:
				for s: PState in states.values():
					if s.gate < 0:
						s.gate = randi() % 8
				_all_in()
			elif _choose_t <= 0.0 and states.size() > 1:
				for s: PState in states.values():
					if not s.offer.is_empty():
						_apply_pick(s, 0)
				_after_pick()
		else:
			_host_tick(d)
		_snap_acc += d
		if _snap_acc >= SNAP_DT:
			_snap_acc = 0.0
			_send_snap()
			_flush_events()
	elif not paused:
		clock += d
		boss_t = boss_t + d if boss_frac >= 0.0 else 0.0

func _host_tick(d: float) -> void:
	clock += d
	_tick_phase(d)
	if over:
		return
	_tick_zone(d)
	_tick_patrols(d)
	_tick_foes(d)
	boss.tick(d)
	for c: Champ in champs.values():
		c.tick(d)
	combat.tick(d)
	combat.tick_shots(d)
	_tick_players(d)
	_drop_acc += d
	if _drop_acc >= 0.06:
		_drop_acc = 0.0
		_tick_pois()
		_tick_drops()
	if not over and not _queue.is_empty():
		var q: Array = _queue.pop_front()
		_offer_cards(q[0], q[1])

func _tick_phase(d: float) -> void:
	if not night:
		if clock >= Data.DAY_LEN:
			_nightfall()
	elif dawn_t > 0.0:
		dawn_t -= d
		if dawn_t <= 0.0:
			if _raid_next:
				_raid_start()
			else:
				_dawn()
	elif _boss == null and clock >= Data.BOSS_AT and raid == 0:
		_call_boss()

func _nightfall() -> void:
	clock = 0.0
	night = true
	_patrol = 3.0
	_ev([EV_PHASE, day, true])

## Todo fim de dia tem um chefe. Ele vem sozinho, ou na hora em que baterem o gongo.
func _call_boss() -> void:
	var kind := tonight()
	var at := zone_c   # chega no meio do círculo, do lado mais longe da turma
	var far := -1.0
	for k in 12:
		var p := world.resolve(zone_c + Vector2.from_angle(TAU * k / 12.0) * 8.0, 1.8)
		var near := 99.0
		for s in alive():
			near = minf(near, s.pos.distance_to(p))
		if near > far:
			far = near
			at = p
	_boss = _spawn(kind, true, at)
	boss.start(_boss)
	boss_t = 0.0
	_ev([EV_BOSS, kind, early])

## O chefe caiu: a noite acaba ali. Na última, a turma venceu.
func _boss_down(at: Vector2) -> void:
	_boss = null
	boss.gone()
	stats["bosses"] = int(stats.get("bosses", 0)) + 1
	if raid == 1:
		raid = 2
		_finish(true)
		return
	_raid_next = day >= Data.DAYS
	_ev([EV_SLAIN, at, _raid_next])
	for k in 14 + 4 * day:
		_drop(at + Vector2.from_angle(randf() * TAU) * randf_range(1.0, 5.0), COIN, 4 + day)
	_drop(at, FOOD, 40)
	for s: PState in states.values():
		_give_item(s, _rare(1))
		if early:
			_give_item(s, _rare(2))
	_queue.append(["CHEFE DERRUBADO!", "trofeu"])
	_queue.append(["ARMA DO CHEFE!", "arma"])
	dawn_t = 6.0 if not _raid_next else 10.0

## A quarta noite: o mapa já é de vocês, e do bueiro do meio sai a Coisa.
func _raid_start() -> void:
	_raid_next = false
	dawn_t = 0.0
	raid = 1
	early = false
	for s: PState in states.values():
		if s.downed:
			_raise(s)
	_refill(99)
	_boss = _spawn(Data.B_SEWER, true, world.resolve(zone_c, 2.2))
	boss.start(_boss)
	boss_t = 0.0
	_ev([EV_BOSS, Data.B_SEWER, false])

## O dia seguinte é no mesmo mapa e de onde a turma parou: o que foi limpo fica limpo.
## Só o lugar do chefe muda, para longe, e a névoa se abre inteira outra vez.
func _dawn() -> void:
	clock = 0.0
	night = false
	early = false
	dawn_t = 0.0
	day += 1
	for s: PState in states.values():
		if s.downed:
			_raise(s)   # o amanhecer reergue os caídos
	_refill(99)
	_doze_off()
	for e: Ent in foes.duplicate():
		if e.camp < 0 and e.herd < 0:    # o sol espanta os caçadores da noite
			_vanish(e)
		else:   # quem sobrou de ontem também ficou mais forte
			var up: Vector2 = Vector2(1.3, 0.30) if Data.is_champ(e.kind) else Vector2(DAY_HP, DAY_DMG)
			var hk := (1.0 + up.x * (day - 1)) / (1.0 + up.x * (day - 2))
			e.max_hp *= hk
			e.hp *= hk
			e.dmg *= (1.0 + up.y * (day - 1)) / (1.0 + up.y * (day - 2))
	_ev([EV_PHASE, day, false])
	_flush_events()
	_populate_wild()

# ── A névoa ─────────────────────────────────────────────────────────────────

## Raio que cobre o mapa inteiro a partir do centro de hoje.
func _wide() -> float:
	return Vector2(absf(zone_c.x) + Data.MAP_H, absf(zone_c.y) + Data.MAP_H).length() + 4.0

## O raio que a névoa deveria ter no instante t de uma lista [começa, termina, raio].
func _fog_at(steps: Array, t: float, from: float) -> float:
	for s: Array in steps:
		if t < float(s[0]):
			return from
		if t < float(s[1]):
			return lerpf(from, s[2], (t - float(s[0])) / (float(s[1]) - float(s[0])))
		from = s[2]
	return from

func _tick_zone(d: float) -> void:
	if not night:
		zone_r = _fog_at(Data.FOG, clock, _wide())
	elif dawn_t > 0.0:   # chefe caído: ela se desfaz
		zone_r = move_toward(zone_r, _wide(), 60.0 * d)
	else:
		if _boss != null:
			boss_t += d
		var goal: float = _fog_at(boss_fog(), boss_t if _boss != null else 0.0, Data.FOG[-1][2])
		zone_r = move_toward(zone_r, goal, 9.0 * d)   # gongo cedo: fecha depressa, mas dá para correr
	_fog_acc += d
	if _fog_acc < 0.5:
		return
	_fog_acc = 0.0
	if dawn_t > 0.0:
		return
	for s in alive():
		if in_fog(s.pos):   # nem escudo nem esquiva seguram
			s.hp -= s.max_hp * 0.5 * (0.10 + 0.012 * maxf(0.0, boss_t - float(boss_fog()[-1][1])) if _boss != null else 0.035 + 0.01 * day)   # tudo fechado: nem a cura aguenta
			if s.hp <= 0.0:
				_fall(s)

func boss_fog() -> Array:
	return Data.FOG_RAID if raid > 0 else Data.FOG_BOSS

func in_fog(p: Vector2) -> bool:
	return p.distance_to(zone_c) > zone_r + 0.6

## O próximo círculo, para desenhar no mapa.
func next_zone() -> float:
	if night:
		return boss_fog()[0][2] if boss_frac >= 0.0 and boss_t < float(boss_fog()[0][1]) else (Data.FOG[-1][2] if boss_frac < 0.0 else 0.0)
	return Data.FOG[0][2] if clock < float(Data.FOG[0][1]) else Data.FOG[1][2]

## O que está acontecendo com a névoa: [texto, é urgente?]
func fog_note() -> Array:
	var steps: Array = boss_fog() if boss_frac >= 0.0 else Data.FOG
	if night and boss_frac < 0.0:
		return ["", false]
	var t := boss_t if boss_frac >= 0.0 else clock
	for s: Array in steps:
		if t < float(s[0]):
			var left := ceili(float(s[0]) - t)
			return ["A névoa fecha em %d s" % left, left <= 10]
		if t < float(s[1]):
			return ["A névoa está fechando!", true]
	return ["A névoa engoliu tudo!" if boss_frac >= 0.0 else "Noite em %d s" % maxi(0, ceili(Data.DAY_LEN - clock)), true]

## Quem é o chefe de hoje.
func tonight() -> int:
	return bosses[clampi(day, 1, Data.DAYS) - 1]

# ── Por onde entrar ─────────────────────────────────────────────────────────

func gates() -> Array:
	return world.pois.filter(func(q: Dictionary) -> bool: return q["t"] == "gate")

## Antes do primeiro dia o jogo mostra o mapa e cada um escolhe a sua entrada.
func _ask_gates() -> void:
	_choosing = true
	_choose_t = 30.0
	for s: PState in states.values():
		s.gate = -1
	_ev([EV_PAUSE, true])
	_flush_events()
	_gates.rpc()

@rpc("authority", "call_local", "reliable")
func _gates() -> void:
	gating = true
	for s: PState in states.values():
		s.gate = -1
	hud.show_gates()
	_bot_pick = 0.4

func enter(i: int) -> void:
	_enter.rpc_id(1, i)

@rpc("any_peer", "call_local", "reliable")
func _enter(i: int) -> void:
	if not is_host or not gating:
		return
	var id := multiplayer.get_remote_sender_id()
	var s: PState = states.get(id if id != 0 else 1)
	if s == null or i < 0 or i > 7:
		return
	s.gate = i
	_gate_seen.rpc(s.id, i)
	_all_in()

@rpc("authority", "call_local", "reliable")
func _gate_seen(id: int, i: int) -> void:
	if states.has(id):
		states[id].gate = i
		hud.gate_seen()

func _all_in() -> void:
	if not is_host or not gating or states.is_empty():
		return
	for s: PState in states.values():
		if s.gate < 0:
			return
	var where := {}
	var k := 0
	for s: PState in states.values():
		where[s.id] = world.resolve(gates()[s.gate]["p"] + Vector2.from_angle(k * 2.4) * (1.3 if k > 0 else 0.0), 0.5)
		k += 1
	_choosing = false
	_land.rpc(where)
	_ev([EV_PAUSE, false])
	_flush_events()

@rpc("authority", "call_local", "reliable")
func _land(where: Dictionary) -> void:
	gating = false
	for id: int in where:
		if states.has(id):
			var s: PState = states[id]
			s.pos = where[id]
			s.net_pos = s.pos
			s.vel = Vector2.ZERO
			s.face = (zone_c - s.pos).normalized()
			fx.pillar(s.pos, 1.2, Color("ffe9a0"))
			if id == me:
				_cam_p = Vector3(s.pos.x, 0, s.pos.y)
				hud.banner("DIA %d" % day, "%s espera no lugar marcado. Fiquem fortes antes de a névoa fechar." % Data.nice(tonight()), Color("ffdf85"), 3.2)
	Sfx.play("light", -4.0, 0.6)

## Some sem deixar moeda nem contar abate.
func _vanish(e: Ent) -> void:
	e.dead = true
	foes.erase(e)
	by_id.erase(e.id)
	_ev([EV_DEATH, e.id, e.kind, e.pos])

func _team_k(per: float) -> float:
	return 1.0 + per * (states.size() - 1)

func _far_spot(a: float, b: float) -> Vector2:
	var up := alive()
	var p := Vector2.ZERO
	for t in 10:
		var c: Vector2 = up.pick_random().pos if not up.is_empty() else Vector2.ZERO
		p = (c + Vector2.from_angle(randf() * TAU) * randf_range(a, b))
		p = world.resolve(world.inside(p, 2.0), 0.9)
		var ok := true
		for s in up:
			ok = ok and s.pos.distance_to(p) > a * 0.85
		if ok:
			break
	return p

## De dia, um ou outro perdido. À noite eles não param de chegar, em bandos que farejam a turma.
## Com o chefe em cena vêm menos: a briga é com ele.
func _tick_patrols(d: float) -> void:
	_patrol -= d
	if _patrol > 0.0:
		return
	var loose := 0
	for e in foes:
		if e.camp < 0 and e.herd < 0 and e != _boss:
			loose += 1
	if foes.size() > Data.MAX_FOES or dawn_t > 0.0:
		_patrol = 2.0
	elif night:
		var duel := _boss != null and clock < 150.0   # enrolou demais, a rua enche
		_patrol = (8.0 - day) / _team_k(0.25) * (1.8 if duel else 1.0)
		if loose < int((11 + 7 * day) * _team_k(0.45) * (0.6 if duel else 1.0)):
			_pack(3 + day + (states.size() - 1))
	else:
		_patrol = 9.0   # quem foi derrubado vai sendo reposto, longe da vista
		_populate_wild(1)

func _mob(role: int) -> int:
	return Data.MAPS[map]["mobs"][role]

func _pack(n: int) -> void:
	var at := _far_spot(19.0, 25.0)
	for k in n:
		var r := randf()
		var kind := _mob(0)
		if night and r < 0.36:
			kind = _mob(1)
		if day >= 2 and r > 1.0 - (0.18 if night else 0.10) * float(Data.MAPS[map]["heavy"]):
			kind = _mob(2)
		var e := _spawn(kind, false, world.resolve(at + Vector2.from_angle(TAU * k / n) * 1.6, 0.6))
		e.mode = CHASE
		e.hunt = true

# ── Bichos soltos pelo mapa ─────────────────────────────────────────────────

## Completa o mapa com bandos que passeiam entre um lugar e outro. most: no máximo quantos novos agora.
func _populate_wild(most := 99) -> void:
	var have := {}
	for e in foes:
		if e.herd >= 0:
			have[e.herd] = e.home
	var want := 36 + 4 * day + 2 * (states.size() - 1)
	for k in mini(most, want - have.size()):
		var p := _wild_spot(have.values())
		if p != Vector2.INF:
			_herd(p)
			have[_herd_n] = p

func _wild_spot(homes: Array) -> Vector2:
	for t in 60:
		var p := Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * (Data.MAP_H - 6.0)
		if p.length() < 17.0 or p.distance_to(zone_c) > zone_r - 3.0 or world.in_wall(p, 1.2) or not world._dry(p, 3.0):
			continue
		var ok := true
		for q in world.pois:
			if q["big"] and p.distance_to(q["p"]) < (14.0 if q["t"] in ["camp", "totem", "arsenal", "lair", "gate"] else 8.0):
				ok = false
				break
		for h: Vector2 in homes:
			ok = ok and h.distance_to(p) > 10.0
		for s: PState in states.values():
			ok = ok and s.pos.distance_to(p) > (24.0 if running else 15.0)
		if ok:
			return p
	return Vector2.INF

func _herd(at: Vector2) -> void:
	_herd_n += 1
	var far := world.away(at, "gate")
	var tier := 0 if far < 38.0 else (1 if far < 70.0 else 2)
	var kinds: Array = []
	var x := randf()
	if x < 0.10 and (tier > 0 or day > 1):   # um grandão sozinho
		kinds = [_mob(2)]
	elif x < 0.32 * float(Data.MAPS[map]["heavy"]) and (tier > 0 or day > 1):
		kinds = [_mob(2), _mob(0)]
	elif x < 0.60:
		for k in 2 + tier / 2 + int(day > 1):
			kinds.append(_mob(1))
	else:
		for k in 3 + tier / 2 + int(day > 1):
			kinds.append(_mob(0 if k % 3 < 2 else 1))
	for k in kinds.size():
		var e := _spawn(kinds[k], false, world.resolve(at + Vector2.from_angle(TAU * k / kinds.size()) * 1.5, 0.6), tier, kinds.size() == 1)
		e.herd = _herd_n
		e.roam = true
		e.think = randf_range(0.0, 3.0)

func _wake_herd(h: int, who: PState) -> void:
	for e in foes:
		if e.herd == h and (e.mode == IDLE or e.mode == HOME):
			e.mode = CHASE
			e.target = who
			e.way = Vector2.INF
			e.think = randf_range(0.1, 0.4)
			_ev([EV_ALERT, e.pos])

func _new_id() -> int:
	while by_id.has(_next_id):
		_next_id = _next_id % 65535 + 1
	var id := _next_id
	_next_id = _next_id % 65535 + 1
	return id

const DAY_HP := 1.1     # quanto a vida e o dano sobem por dia
const DAY_DMG := 0.45
const MAP_HP := 0.15    # e por mapa vencido
const MAP_DMG := 0.12

func _spawn(kind: int, big: bool, at: Vector2, tier := 0, elite := false) -> Ent:
	var e := Ent.new()
	e.id = _new_id()
	e.kind = kind
	var def: Dictionary = Data.ENEMIES[kind]
	var lvl := int(Data.MAPS[map]["nivel"])
	var k := (1.0 + DAY_HP * (day - 1) + 0.45 * tier) * _team_k(0.70) * (1.0 + MAP_HP * lvl)
	if elite:
		k *= 3.2
		e.elite = true
	e.r = float(def["r"]) * (1.35 if elite else 1.0)
	if big and kind == Data.B_SEWER:
		e.max_hp = Data.RAID_HP * _team_k(1.0) * (1.0 + MAP_HP * lvl)
		e.dmg = Data.RAID_DMG
		e.mode = CHASE
	elif big:
		e.max_hp = Data.BOSS_HP[day - 1] * _team_k(1.0) * (1.0 + MAP_HP * lvl) * (float(Data.BOSS_K.get(kind, 1.0)) if day < Data.DAYS else 1.0)
		e.dmg = Data.BOSS_DMG[day - 1]
		e.mode = CHASE
	elif Data.is_champ(kind):
		e.max_hp = Data.CHAMP_HP * (1.0 + 1.3 * (day - 1)) * _team_k(0.85) * (1.0 + MAP_HP * lvl)
		e.dmg = Data.CHAMP_DMG * (1.0 + 0.30 * (day - 1))
	else:
		e.max_hp = float(def["hp"]) * k
		e.dmg = float(def["dmg"]) * (1.0 + DAY_DMG * (day - 1) + 0.15 * tier) * (1.35 if elite else 1.0)
	e.dmg *= 1.0 + MAP_DMG * lvl
	e.hp = e.max_hp
	e.phase = randf() * TAU
	e.yaw = randf() * TAU
	e.pos = at
	e.home = at
	foes.append(e)
	by_id[e.id] = e
	stats["max_foes"] = maxi(stats["max_foes"], foes.size())
	return e

# ── Lugares: acampamentos, baús, lixeiras, totens e loja ────────────────────

func _fill_camp(i: int) -> void:
	var q: Dictionary = world.pois[i]
	var size: int = q["size"]
	var n := 4 + size + (day - 1) + int((states.size() - 1) * 1.2)
	var list: Array = []
	for k in n:
		var kind := _mob(0)
		if k % 3 == 2:
			kind = _mob(1)
		if size >= 1 and k % 4 == 1:
			kind = _mob(2)
		var a := TAU * k / n + 0.3
		var e := _spawn(kind, false, world.resolve(q["p"] + Vector2.from_angle(a) * randf_range(2.2, 3.4), 0.7), q["tier"], k == 1 and size == 2)
		e.camp = i
		e.yaw = -a - PI / 2.0   # todos olhando para a fogueira
		list.append(e)
	camps[i] = {"foes": list, "wave": 0}

## Três por mapa: quem vence a guarda escolhe uma arma. Quanto mais longe, mais gente.
func _fill_arsenal(i: int) -> void:
	var q: Dictionary = world.pois[i]
	var size: int = q["size"]
	var list: Array = []
	var n := 3 + size + (states.size() - 1)
	for k in n:
		var kind := _mob(2 if k == 0 else (1 if k % 3 == 2 else 0))
		var a := TAU * k / n
		var e := _spawn(kind, false, world.resolve(q["p"] + Vector2.from_angle(a) * 2.8, 0.7), q["tier"], k == 0 and size > 0)
		e.camp = i
		e.yaw = PI / 2.0 - a   # de costas para a arma, vigiando
		list.append(e)
	camps[i] = {"foes": list, "wave": 0}

## Qual mini chefe mora aqui: igual em todas as máquinas.
func lair_kind(q: Dictionary) -> int:
	var all: Array = Data.MAPS[map]["champs"]
	return all[(int(q["id"]) + seed_n) % all.size()]

func _fill_lair(i: int) -> void:
	var q: Dictionary = world.pois[i]
	var e := _spawn(lair_kind(q), false, world.resolve(q["p"] + Vector2(0, -1.0), 1.0))
	e.camp = i
	e.yaw = 0.0
	var c := Champ.new(self)
	c.enter(e)
	champs[e.id] = c
	camps[i] = {"foes": [e], "wave": 0}

func _wake_camp(i: int, who: PState) -> void:
	var c: Dictionary = camps.get(i, {})
	for e: Ent in c.get("foes", []):
		if not e.dead and (e.mode == IDLE or e.mode == HOME):
			e.mode = CHASE
			e.target = who
			e.way = Vector2.INF
			e.think = randf_range(0.1, 0.4)
			_ev([EV_ALERT, e.pos])

## O lugar só ganha gente quando alguém chega perto, com a força do dia em que isso acontece.
const NEAR := 60.0
func _tick_asleep() -> void:
	for k in range(_asleep.size() - 1, -1, -1):
		var q: Dictionary = _asleep[k]
		for s: PState in states.values():
			if s.pos.distance_squared_to(q["p"]) < NEAR * NEAR:
				_asleep.remove_at(k)
				match q["t"]:
					"camp": _fill_camp(q["id"])
					"arsenal": _fill_arsenal(q["id"])
					"lair": _fill_lair(q["id"])
				break

## Ao amanhecer, lugar intacto e longe de todos se esvazia: volta com a força do novo dia quando alguém chegar.
func _doze_off() -> void:
	for i: int in camps.keys():
		var q: Dictionary = world.pois[i]
		if q["t"] == "totem" or states.values().any(func(s: PState) -> bool: return s.pos.distance_to(q["p"]) < NEAR + 5.0):
			continue
		var all: Array = camps[i]["foes"]
		if all.any(func(e: Ent) -> bool: return e.dead or e.mode != IDLE or e.hp < e.max_hp):
			continue
		for e: Ent in all:
			champs.erase(e.id)
			_vanish(e)
		camps.erase(i)
		_asleep.append(q)

func _tick_pois() -> void:
	_tick_asleep()
	for i: int in camps.keys():
		var c: Dictionary = camps[i]
		var left := 0
		for e: Ent in c["foes"]:
			left += int(not e.dead)
		if left > 0:
			continue
		var q: Dictionary = world.pois[i]
		if q["t"] == "totem" and int(c["wave"]) < 2:
			c["wave"] += 1
			_totem_wave(i)
			continue
		camps.erase(i)
		_refill(1)
		if q["t"] == "camp":
			stats["camps"] += 1
			_queue.append(["PONTO LIMPO!" if map == "largo" else "ACAMPAMENTO LIMPO!", ""])
			if int(q["size"]) == 2:   # os grandes valem o risco
				for s: PState in states.values():
					_give_item(s, _rare(0))
			_ev([EV_POI, i, "limpo", 0, ""])
			for k in 4 + int(q["size"]) * 2:
				_drop(q["p"] + Vector2.from_angle(randf() * TAU) * randf_range(0.8, 2.6), COIN, 3 + day)
			_drop(q["p"] + Vector2(0, 1.6), FOOD, 25)
		elif q["t"] == "arsenal":
			stats["arsenais"] = int(stats.get("arsenais", 0)) + 1
			_queue.append(["ARSENAL CONQUISTADO!", "arma"])
			_ev([EV_POI, i, "arsenal", 0, ""])
			_drop(q["p"] + Vector2(0, 1.6), FOOD, 25)
		elif q["t"] == "lair":
			stats["minis"] = int(stats.get("minis", 0)) + 1
			_queue.append(["MINI CHEFE DERROTADO!", "trofeu"])
			_ev([EV_POI, i, "troféu", 0, ""])
			for s: PState in states.values():
				_give_item(s, _rare(2))
			_drop(q["p"] + Vector2(0, 1.6), FOOD, 40)
		else:
			_ev([EV_POI, i, "vencido", 0, ""])
			for k in 8 + int(q["size"]) * 5:
				_drop(q["p"] + Vector2.from_angle(randf() * TAU) * randf_range(1.0, 4.0), COIN, 4 + day)
			for s: PState in states.values():
				_give_item(s, _rare(q["size"]))
	# Lixeiras: é só esbarrar que elas viram e soltam o que tinham
	for s in alive():
		for q in world.pois:
			if q["t"] == "bin" and q["on"] and s.pos.distance_squared_to(q["p"]) < 1.1:
				q["on"] = false
				_ev([EV_POI, q["id"], "virou", s.id, ""])
				for k in randi_range(1, 3):
					_drop(q["p"] + Vector2.from_angle(randf() * TAU) * randf_range(0.5, 1.4), COIN, 2 + day)
				if randf() < 0.30:
					_drop(q["p"] + Vector2(0, 0.9), FOOD, 20)

func _totem_wave(i: int) -> void:
	var q: Dictionary = world.pois[i]
	var n := 4 + int(q["size"]) * 2 + states.size() - 1 + int(camps[i]["wave"])
	var list: Array = []
	for k in n:
		var kind: int = _mob(mini(k % 3, 1 + mini(int(q["size"]), 1)))
		var e := _spawn(kind, false, world.resolve(q["p"] + Vector2.from_angle(TAU * k / n) * 7.0, 0.7), int(q["size"]), k == 0 and q["size"] == 2)
		e.camp = i
		e.mode = CHASE
		e.hunt = true
		list.append(e)
		_ev([EV_ALERT, e.pos])
	camps[i]["foes"] = list

func _rare(bonus: int) -> String:
	var r := RandomNumberGenerator.new()
	r.randomize()
	return Data.roll_item(r, 0.45 + bonus * 0.25)

func price(q: Dictionary) -> int:
	if q["t"] == "chest":
		return 20 + 15 * (day - 1) + 4 * opened   # cada baú aberto encarece o próximo
	if q["t"] == "stall":
		return [30, 70, 150][Data.ITEMS[q["item"]]["r"]]
	return 0

## O que dá para usar com E daqui. A mesma conta vale na dica da tela e no anfitrião.
func usable(p: Vector2, reach := 2.6) -> Dictionary:
	var best: Dictionary = {}
	var bd := reach
	for q in world.pois:
		if not q["on"] or absf(q["p"].x - p.x) > 5.0 or not q["t"] in ["chest", "stall", "totem", "gong"]:
			continue
		var d2: float = p.distance_to(q["p"]) - (0.8 if q["t"] in ["totem", "gong"] else 0.0)
		if d2 < bd:
			bd = d2
			best = q
	return best

func use() -> void:
	_use.rpc_id(1)

@rpc("any_peer", "call_local", "reliable")
func _use() -> void:
	if not is_host or paused or over or not running:
		return
	var id := multiplayer.get_remote_sender_id()
	var s: PState = states.get(id if id != 0 else 1)
	if s == null or s.downed:
		return
	var q := usable(s.pos, 3.4)
	if q.is_empty():
		return
	var cost := price(q)
	if s.coins < cost:
		return
	s.coins -= cost
	q["on"] = false
	match q["t"]:
		"chest":
			stats["chests"] += 1
			var r := RandomNumberGenerator.new()
			r.randomize()
			var item := Data.roll_item(r, 0.08 * day)
			_ev([EV_POI, q["id"], "abriu", s.id, item])
			_give_item(s, item)
			if randf() < 0.35 * s.it("trevo"):
				_give_item(s, Data.roll_item(r, 0.0))
		"stall":
			_ev([EV_POI, q["id"], "comprou", s.id, q["item"]])
			_give_item(s, q["item"])
		"gong":
			early = not night   # com a noite já fechada, chamar não vale bônus
			_ev([EV_CLOSE])
			_ev([EV_POI, q["id"], "gongo", s.id, ""])
			if not night:
				_nightfall()
			_call_boss()
		"totem":
			_ev([EV_POI, q["id"], "desafio", s.id, ""])
			camps[q["id"]] = {"foes": [], "wave": 0}
			_totem_wave(q["id"])

# ── Poções ──────────────────────────────────────────────────────────────────

func drink() -> void:
	var s: PState = states[me]
	if s.can_drink():
		_drink.rpc_id(1)
	elif not s.downed and not s.on("pocao"):
		hud.deny_pot()

@rpc("any_peer", "call_local", "reliable")
func _drink() -> void:
	if not is_host or paused or over or not running:
		return
	var id := multiplayer.get_remote_sender_id()
	var s: PState = states.get(id if id != 0 else 1)
	if s == null or not s.can_drink():
		return
	s.pots -= 1
	s.buff["pocao"] = Data.POT_T
	stats["pots"] = int(stats.get("pots", 0)) + 1
	_ev([EV_ACT, s.id, "pocao", Vector2.ZERO, minf(s.max_hp * s.pot_heal(), s.max_hp - s.hp)])

## Devolve poções à turma: 1 por lugar limpo, todas ao amanhecer.
func _refill(n: int) -> void:
	for s: PState in states.values():
		var got := mini(n, s.max_pots() - s.pots)
		if got > 0:
			s.pots += got
			_ev([EV_ACT, s.id, "frasco", Vector2.ZERO, float(got)])

func _give_item(s: PState, item: String) -> void:
	s.items[item] = s.it(item) + 1
	stats["items"] += 1
	_ev([EV_ITEM, s.id, item])
	_push_ups(s)

# ── Bichos ──────────────────────────────────────────────────────────────────

func _cell(p: Vector2) -> Vector2i:
	return Vector2i((p / 1.8).floor())

func _near(p: Vector2, r: float) -> Array[Ent]:
	var out: Array[Ent] = []
	for e in foes:
		if not e.dead and not e.away and e.pos.distance_squared_to(p) < (r + e.r) * (r + e.r):
			out.append(e)
	return out

## Alvos das armas: quem já está na briga, ou quem dorme bem perto (não acorda acampamento de longe).
func _targets(p: Vector2, r: float) -> Array[Ent]:
	return _near(p, r).filter(func(e: Ent) -> bool: return e == _boss or e.mode != IDLE or e.pos.distance_to(p) < 6.0)

func _tick_foes(d: float) -> void:
	var up := alive()
	if up.is_empty():
		return
	# Vizinhos por quadradinho: com cem acordados, comparar todos com todos pesaria
	var grid := {}
	for e in foes:
		if e.mode != IDLE and e != _boss and not Data.is_champ(e.kind):
			var c := _cell(e.pos)
			if grid.has(c):
				grid[c].append(e)
			else:
				grid[c] = [e]
	var walled := not world.walls.is_empty()
	for e: Ent in foes.duplicate():
		if e.dead or e == _boss or champs.has(e.id) or e.kind == Data.HOLE or e.kind == Data.SHADE or e.kind == Data.TENT:   # toca e sombra: quem cuida é o chefe
			continue
		if e.burn_t > 0.0:
			e.burn_t -= d
			e.burn_tick -= d
			if e.burn_tick <= 0.0:
				e.burn_tick = 0.5
				_damage(e, e.burn_dps * 0.5, states.get(e.burn_by), Vector2.ZERO, false)
				if e.dead:
					continue
		e.taunt -= d
		e.slow -= d
		if e.stun > 0.0:   # congelado ou atordoado
			e.stun -= d
			e.vel = Vector2.ZERO
			if e.mode != IDLE:
				e.mode = CHASE
			e.timer = maxf(e.timer, 0.3)
			e.pos += e.knock * d
			e.knock *= exp(-7.0 * d)
			continue
		var close := up[0]
		for s in up:
			if s.pos.distance_squared_to(e.pos) < close.pos.distance_squared_to(e.pos):
				close = s
		var def: Dictionary = Data.ENEMIES[e.kind]
		var gap := close.pos.distance_to(e.pos)
		if e.mode == IDLE and gap > 32.0:
			continue   # longe de todos: nem pensa
		e.timer -= d
		if e.mode in [CHASE, WIND, LUNGE, REST] and (e.target == null or e.target.downed or not states.has(e.target.id)):
			e.target = close
			if e.mode != CHASE:
				e.mode = CHASE
		if def["fly"]:
			e.h = lerpf(e.h, 0.0 if e.mode == IDLE and not e.roam else (0.4 if e.mode == LUNGE else (3.3 if walled and world.in_wall(e.pos, 0.8) else 1.1)), 1.0 - exp(-6.0 * d))
		var goal := Vector2.ZERO
		match e.mode:
			IDLE:
				if gap < (7.5 if e.camp >= 0 else 9.0):
					e.mode = CHASE
					e.target = close
					e.way = Vector2.INF   # o ponto do passeio não serve para a caça
					_ev([EV_ALERT, e.pos])
					if e.camp >= 0:
						_wake_camp(e.camp, close)
					elif e.herd >= 0:
						_wake_herd(e.herd, close)
				elif e.roam:   # passeia sem pressa em volta de casa
					e.think -= d
					if e.think <= 0.0:
						e.think = randf_range(2.5, 6.0)
						e.way = e.home + Vector2.from_angle(randf() * TAU) * randf_range(2.0, 7.0)
						if not world.sees(e.pos, e.way, e.r):
							e.way = e.home
					if e.way != Vector2.INF and e.pos.distance_to(e.way) > 0.7:
						goal = (e.way - e.pos).normalized() * float(def["speed"]) * 0.32
			CHASE:
				e.think -= d
				if e.think <= 0.0:
					e.think = randf_range(0.5, 0.9)
					if e.taunt <= 0.0:
						e.target = close
					if walled and not def["fly"]:
						e.way = Vector2.INF if world.sees(e.pos, e.target.pos, e.r - 0.08) else world.route(e.pos, e.target.pos, e.r - 0.08)
						if e.way != Vector2.INF:
							e.think = 0.35
					else:
						e.way = Vector2.INF   # sem muro não há desvio: um ponto velho deixava o bicho rodando nele
				var v := e.target.pos - e.pos
				var dist := v.length()
				if not e.hunt and (e.pos.distance_to(e.home) > 26.0 or dist > 24.0):
					e.mode = HOME   # fugiu? eles desistem e voltam para a fogueira
				elif e.way != Vector2.INF:   # prédio no caminho: dá a volta
					var w := (e.way - e.pos).normalized()   # o balanço solta quem bate de frente num poste
					goal = (w + w.orthogonal() * sin(e.phase + clock * 1.1) * 0.5).normalized() * float(def["speed"])
				elif dist < float(def["reach"]) + 0.4 and e.timer <= 0.0:
					e.mode = WIND
					e.timer = float(def["wind"])
					e.to = v / maxf(dist, 0.01)
					if def.has("ranged"):
						_ev([EV_AIM, e.pos, e.to, float(def["reach"]) + 4.0, e.timer])
				elif def.has("ranged"):   # atirador guarda distância e anda de lado
					var keep := 0.0 if dist < 9.5 else 1.0
					if dist < 6.5:
						keep = -0.9
					var strafe := v.orthogonal().normalized() * signf(sin(e.phase + clock * 0.35)) * 0.55
					goal = (v / maxf(dist, 0.01) * keep + strafe) * float(def["speed"]) * 0.85
				else:
					# Cercam em vez de empilhar: cada um tem seu lado preferido
					var side := v.orthogonal().normalized() * sin(e.phase + clock * 0.6) * clampf(dist * 0.12, 0.0, 0.9)
					goal = (v / maxf(dist, 0.01) + side).normalized() * float(def["speed"])
					if e.timer > 0.0 and dist < float(def["reach"]) * 1.2:
						goal = -goal * 0.35   # recua um passo enquanto recupera o fôlego
			WIND:
				goal = Vector2.ZERO if def.has("ranged") else -e.to * 0.6
				if e.timer <= 0.0:
					e.mode = LUNGE
					e.timer = 0.30
					e.bit = false
					if def.has("ranged"):
						e.bit = true
						for k in (3 if e.elite else 1):
							combat.foe_shot(Data.BULLET, e.pos + e.to * 0.7, e.to.rotated((k - int(e.elite)) * 0.16) * 17.0, e.dmg, 0.95)
						_ev([EV_GUN, e.pos, e.to, Data.BULLET])
			LUNGE:
				goal = e.to * float(def["lunge"])
				if not e.bit and e.pos.distance_to(e.target.pos) < e.r + 0.62:
					e.bit = true
					_hurt(e.target, e.dmg, e)
				if e.timer <= 0.0:
					e.mode = CHASE
					e.timer = randf_range(1.5, 2.4) if def.has("ranged") else randf_range(0.9, 1.5)
			HOME:
				var v := e.home - e.pos
				if walled and not def["fly"]:
					e.think -= d
					if e.think <= 0.0:
						e.think = 0.4
						e.way = Vector2.INF if world.sees(e.pos, e.home, e.r - 0.08) else world.route(e.pos, e.home, e.r - 0.08)
					if e.way != Vector2.INF:
						v = e.way - e.pos
				goal = v.normalized() * float(def["speed"]) * 1.2
				e.hp = minf(e.max_hp, e.hp + e.max_hp * 0.15 * d)
				if e.pos.distance_to(e.home) < 0.6:
					e.mode = IDLE
					e.way = Vector2.INF
					goal = Vector2.ZERO
		if e.slow > 0.0 and e.mode != LUNGE:
			goal *= 0.45
		var grip := 30.0 if e.mode == LUNGE else 8.0
		e.vel = e.vel.lerp(goal, 1.0 - exp(-grip * d))
		if e.mode != IDLE:
			var push := Vector2.ZERO
			var c := _cell(e.pos)
			for gx in range(c.x - 1, c.x + 2):
				for gy in range(c.y - 1, c.y + 2):
					for o: Ent in grid.get(Vector2i(gx, gy), []):
						if o == e:
							continue
						var w := e.pos - o.pos
						var m := (e.r + o.r) * 1.15
						var q := w.length_squared()
						if q < m * m:
							var ln := sqrt(q)
							push += (w / ln if ln > 0.01 else Vector2.from_angle(e.phase)) * (m - ln)
			e.pos += push.limit_length(0.6) * minf(1.0, 12.0 * d)
		e.pos += (e.vel + e.knock) * d
		e.knock *= exp(-7.0 * d)
		e.pos = world.inside(e.pos, 0.5) if def["fly"] else world.resolve(e.pos, e.r)

func _damage(e: Ent, amount: float, by: PState, knock: Vector2, direct := true) -> void:
	if e.dead:
		return
	var crit := by != null and direct and randf() < by.crit
	if crit:
		amount *= 2.0
	if direct and e.stun > 0.0 and e.slow > 0.0:   # congelado quebra mais fácil
		amount *= 1.25
	var champ: Champ = champs.get(e.id)
	if by != null and (e == _boss or champ != null):
		amount *= 1.0 + 0.40 * by.lv("carrasco")
	if champ != null:
		amount *= champ.taken(by, direct)
	if e == _boss:
		amount = minf(amount * boss.taken(by, direct), boss.room())   # casco, tontura, troca de fase
		boss.took(amount)
	e.hp -= amount
	e.flash = 1.0
	if e.mode != WIND or e == _boss:
		e.knock += knock / float(Data.ENEMIES[e.kind]["mass"]) * (0.5 if e.elite else 1.0)
	if e != _boss and (e.mode == IDLE or e.mode == HOME):
		e.mode = CHASE
		e.way = Vector2.INF
		e.target = by if by != null else e.target
		if e.camp >= 0 and by != null:
			_wake_camp(e.camp, by)
		elif e.herd >= 0 and by != null:
			_wake_herd(e.herd, by)
	if _hits.size() < 80 * 9:
		var o := _hits.size()
		_hits.resize(o + 9)
		_hits.encode_u16(o, e.id)
		_hits.encode_s16(o + 2, int(e.pos.x * Data.POS_K))
		_hits.encode_s16(o + 4, int(e.pos.y * Data.POS_K))
		_hits.encode_u16(o + 6, clampi(roundi(amount), 1, 65535))
		_hits.encode_u8(o + 8, 1 if crit else 0)
	if direct and by != null and by.burn > 0.0:
		e.burn_t = 3.0
		e.burn_dps = maxf(e.burn_dps, by.burn * by.might)
		e.burn_by = by.id
	if e.hp <= 0.0:
		_kill(e, by)
	if champ != null and not e.dead:
		champ.took(amount)
	if direct and by != null:
		if not e.dead and randf() < 0.25 * by.lv("eco"):
			_damage(e, amount * 0.7, by, Vector2.ZERO, false)
	if direct and by != null and randf() < 0.10 * by.it("pilha"):
		var n := 0
		for o in _near(e.pos, 5.0):
			if o != e and n < 3 and o.mode != IDLE:
				n += 1
				_ev([EV_ZAP, e.pos, o.pos])
				_damage(o, amount * 0.6, by, Vector2.ZERO, false)

func _kill(e: Ent, by: PState) -> void:
	if e.dead:
		return
	e.dead = true
	foes.erase(e)
	by_id.erase(e.id)
	_ev([EV_DEATH, e.id, e.kind, e.pos])
	if by != null:
		by.kills += 1
	if e == _boss:
		_boss_down(e.pos)
		return
	if champs.has(e.id):
		var c: Champ = champs[e.id]
		c.b = null
		champs.erase(e.id)
		for k in ceili(c.stolen * 2 / 10.0):
			_drop(e.pos + Vector2.from_angle(randf() * TAU) * randf_range(0.5, 2.5), COIN, 10)
	boss.fell(e, by)
	if e.burn_t > 0.0:
		for o in _near(e.pos, 1.6):
			if o.burn_t <= 0.0:
				o.burn_t = 2.0
				o.burn_dps = maxf(o.burn_dps, e.burn_dps * 0.7)
				o.burn_by = e.burn_by
	if by != null and randf() < 0.30 * by.it("refri"):
		_ev([EV_BOOM, e.pos, 2.4])
		for o in _near(e.pos, 2.4):
			_damage(o, 30.0 * by.might, by, (o.pos - e.pos).normalized() * 6.0, false)
	var v := int(Data.ENEMIES[e.kind]["coins"]) * (4 if e.elite else 1) * (day if Data.is_champ(e.kind) else 1)
	while v > 0:
		var c := mini(v, 2 if v < 8 else 5)
		_drop(e.pos + Vector2.from_angle(randf() * TAU) * randf_range(0.1, 0.9), COIN, c)
		v -= c

func _drop(p: Vector2, kind: int, v: int) -> void:
	p = world.inside(world.off_walls(p, 0.6), 1.0)
	drops[_next_drop] = {"p": p, "v": v, "k": kind, "t": 0.0}
	_ev([EV_DROP, _next_drop, p, v, kind])
	_next_drop += 1

# ── Jogadores ───────────────────────────────────────────────────────────────

func _hurt(s: PState, dmg: float, by: Ent = null) -> void:
	if s.invuln > 0.0 or s.downed or over:
		return
	if randf() < 1.0 - pow(0.90, s.it("chuva")):
		s.invuln = 0.4
		_ev([EV_BLOCK, s.id])
		return
	if s.cls == "paladino" and s.mode == 0:
		combat.fill(s, dmg * 1.5)   # a pancada alimenta a Fé, mesmo a que o escudo segurou
	dmg *= (1.0 - s.guard * (0.5 if s.mode == 1 else 1.0)) * (0.6 if s.on("guarda") else 1.0) * (0.8 if s.on("marcha") else 1.0)
	var soaked := minf(s.shield, dmg)
	s.shield -= soaked
	s.hp -= dmg - soaked
	s.invuln = 0.45
	if s.cast_kind == 2 and not s.in_ley:   # pancada só corta o Meteoro
		combat.interrupt(s)
	_ev([EV_HURT, s.id])
	if by != null and s.it("cacto") > 0:
		_damage(by, 25.0 * s.it("cacto"), s, (by.pos - s.pos).normalized() * 8.0, false)
	if s.hp <= 0.0:
		_fall(s)

## Vida zerada: a segunda chance, se houver, ou o chão.
func _fall(s: PState) -> void:
	if s.lv("folego") > 0 and s.second_day != day:
		s.second_day = day
		_raise(s)
		return
	if s.it("gato") > 0:
		s.items["gato"] -= 1
		if s.items["gato"] <= 0:
			s.items.erase("gato")
		_push_ups(s)
		_raise(s)
		return
	s.hp = 0.0
	s.downed = true
	s.revive = 0.0
	_ev([EV_DOWN, s.id])
	_check_wipe()

func _check_wipe() -> void:
	if running and not over and alive().is_empty():
		_finish(raid > 0)   # caíram na quarta noite: as três primeiras continuam vencidas

func _raise(s: PState) -> void:
	s.downed = false
	s.revive = 0.0
	s.hp = s.max_hp * 0.5
	s.invuln = 2.5
	stats["revives"] += 1
	_ev([EV_UP, s.id])

func _tick_players(d: float) -> void:
	var help := 1.0
	for s: PState in states.values():
		help += 0.6 * s.lv("abraco")
	for s: PState in states.values():
		s.invuln = maxf(0.0, s.invuln - d)
		if not s.downed:
			# A fonte da praça cura devagar: é o porto seguro do mapa
			var fount := 5.0 if s.pos.length() < 5.5 and _boss == null else 0.0
			s.hp = minf(s.max_hp, s.hp + (s.regen + fount) * d)
			continue
		var n := 0
		for o in alive():
			if o.pos.distance_to(s.pos) < 2.3:
				n += 1
		s.revive = clampf(s.revive + (d * n * help / 3.0 if n > 0 else -d * 0.25), 0.0, 1.0)
		if s.revive >= 1.0:
			_raise(s)

## Moeda é da turma: quem pega, pega para todos. Comida cura só quem comeu.
func _tick_drops() -> void:
	var up := alive()
	for i: int in drops.keys():
		var g: Dictionary = drops[i]
		for s in up:
			var r := s.pickup if g["k"] == COIN else 1.3
			if s.pos.distance_squared_to(g["p"]) >= r * r:
				continue
			if g["k"] == FOOD:
				if s.hp >= s.max_hp:
					continue
				s.hp = minf(s.max_hp, s.hp + int(g["v"]))
			else:
				for o: PState in states.values():
					o.coins += roundi(int(g["v"]) * (1.0 + 0.15 * o.it("cofrinho")))
			drops.erase(i)
			_ev([EV_TAKE, i, s.id, g["p"], g["k"]])
			break

# ── Upgrades ────────────────────────────────────────────────────────────────

func _roll(s: PState, team := true) -> Array:
	var hurt := false
	for o: PState in states.values():
		hurt = hurt or o.hp < o.max_hp * 0.7
	var pool: Array = []
	var w: Array[float] = []
	for id: String in Data.UPS:
		var u: Dictionary = Data.UPS[id]
		if not s.fits(id) or (u["kind"] == "turma" and not team) or u["kind"] == "trofeu":
			continue
		if (id == "abraco" and states.size() < 2) or (id == "pizza" and not hurt):
			continue
		pool.append(id)
		w.append(1.7 if u["kind"] == "arma" else (0.7 if u["kind"] == "turma" else 1.0))
	if team and s.full("seu"):   # sem lugar para novidade: as armas entram no sorteio, uma por vez
		var arms: Array = _other_weapons(s)
		if not arms.is_empty():
			pool.append(arms.pick_random())
			w.append(1.0)
	var out: Array = []
	while out.size() < 3 and not pool.is_empty():
		var sum := 0.0
		for x in w:
			sum += x
		var r := randf() * sum
		var k := 0
		while k < w.size() - 1 and r > w[k]:
			r -= w[k]
			k += 1
		out.append(pool[k])
		pool.remove_at(k)
		w.remove_at(k)
	return out if not out.is_empty() else ["pizza"]

## As armas da classe que não estão na mão.
func _other_weapons(s: PState) -> Array:
	return range(1, Data.WEAPONS[s.cls].size() + 1).filter(func(k: int) -> bool: return s.lv("w") != k).map(func(k: int) -> String: return "w%d" % k)

## Duas armas que você não tem e sempre um atributo: trocar de arma nunca é obrigatório.
func _roll_weapon(s: PState) -> Array:
	var out := _other_weapons(s)
	out.shuffle()
	out = out.slice(0, 2)
	var mine: Array = Data.UPS.keys().filter(func(id: String) -> bool: return Data.UPS[id]["kind"] == "seu" and s.fits(id))
	if not mine.is_empty():
		out.append(mine.pick_random())
	elif s.lv("arma") < 6:
		out.append("arma")
	else:
		var any := _roll(s, false).filter(func(id: String) -> bool: return not id.begins_with("w"))
		if not any.is_empty():
			out.append(any[0])
	return out

## Três troféus de mini chefe, dos que ainda cabem. Faltou troféu, completa com cartas comuns.
func _roll_trophy(s: PState) -> Array:
	var out: Array = Data.UPS.keys().filter(func(id: String) -> bool: return Data.UPS[id]["kind"] == "trofeu" and s.fits(id))
	out.shuffle()
	out = out.slice(0, 3)
	return out if out.size() == 3 else (out + _roll(s)).slice(0, 3)

func _offer_cards(why: String, what: String) -> void:
	_choosing = true
	_choose_t = 20.0
	_ev([EV_PAUSE, true])
	_flush_events()
	for s: PState in states.values():
		s.offer = _roll_weapon(s) if what == "arma" else (_roll_trophy(s) if what == "trofeu" else _roll(s))
		_offer.rpc_id(s.id, s.offer, s.ups, why)

@rpc("authority", "call_local", "reliable")
func _offer(ids: Array, ups: Dictionary, why: String) -> void:
	hud.show_offer(ids, ups, why)
	_bot_pick = 0.4

func pick(i: int) -> void:
	_pick.rpc_id(1, i)

@rpc("any_peer", "call_local", "reliable")
func _pick(i: int) -> void:
	if not is_host:
		return
	var id := multiplayer.get_remote_sender_id()
	var s: PState = states.get(id if id != 0 else 1)
	if s == null or i < 0 or i >= s.offer.size():
		return
	_apply_pick(s, i)
	_after_pick()

func _apply_pick(s: PState, i: int) -> void:
	var up: String = s.offer[i]
	s.offer = []
	_give(s, up)

func _after_pick() -> void:
	if not _choosing or gating:
		return
	for s: PState in states.values():
		if not s.offer.is_empty():
			return
	_choosing = false
	_ev([EV_PAUSE, false])
	_flush_events()

func _give(s: PState, up: String) -> void:
	if up == "pizza":
		for o: PState in states.values():
			if not o.downed:
				o.hp = minf(o.max_hp, o.hp + o.max_hp * 0.5)
	elif up.length() == 2 and up[0] == "w":
		s.ups["w"] = int(up[1])
		_ev([EV_ACT, s.id, "arma", s.pos, 0.0])
	else:
		s.ups[up] = s.lv(up) + 1
		if up == "cantil":
			s.pots += 1
		if up == "mestre":
			for k: String in ["q", "r", "f"]:
				s.ups[k] = s.lv(k) + 1
	_push_ups(s)

## Vida máxima nova já vem cheia.
func _push_ups(s: PState) -> void:
	_set_ups.rpc(s.id, s.ups, s.items)

@rpc("authority", "call_local", "reliable")
func _set_ups(id: int, ups: Dictionary, items: Dictionary) -> void:
	if states.has(id):
		states[id].ups = ups
		states[id].items = items
		racs[id].arm(states[id].weapon())
	_recompute()

func _recompute() -> void:
	var t := 0
	for s: PState in states.values():
		t += s.lv("uivo")
	for s: PState in states.values():
		var before := s.max_hp
		s.recompute(t, embers)
		if is_host and not s.downed:
			s.hp = minf(s.max_hp, s.hp + maxf(0.0, s.max_hp - before))
	hud.refresh_ups()

# ── Fim ─────────────────────────────────────────────────────────────────────

func _finish(win: bool) -> void:
	if over:
		return
	_send_team()
	_flush_events()
	var ks := {}
	for s: PState in states.values():
		ks[s.id] = s.kills
	_end.rpc(win, day, night, ks, raid)

@rpc("authority", "call_local", "reliable")
func _end(win: bool, d: int, n: bool, ks: Dictionary, rd := 0) -> void:
	over = true
	running = false
	paused = false
	hud.hide_offer()
	var nights := 3 if win else d - 1
	var kills := int(ks.get(me, 0))
	var earned := int((kills * 0.4 + nights * 20 + (80 if win else 0) + (150 if rd == 2 else 0)) * (1.0 + 0.5 * int(Data.MAPS[map]["nivel"])))
	var opened_map := Meta.beat(map) if win else ""
	Meta.caps += earned
	Meta.wins += int(win)
	Meta.best_day = maxi(Meta.best_day, 3 if win else d)
	Meta.save()
	for id: int in ks:
		if states.has(id):
			states[id].kills = int(ks[id])
	Sfx.play("vitoria" if win else "derrota", 0.0)
	if win:
		for r: Raccoon in racs.values():
			r.downed = false
			r.dance = true
	hud.show_end(win, d, n, earned, opened_map, rd)
	if opened_map != "" and is_host:
		Net.choose_map(opened_map)

# ── Rede ────────────────────────────────────────────────────────────────────

func _ev(e: Array) -> void:
	_events.append(e)

func _flush_events() -> void:
	if _events.is_empty():
		return
	var batch := _events
	_events = []
	_ev_batch.rpc(batch)

func _send_snap() -> void:
	_team_acc += SNAP_DT
	if _team_acc >= 0.09:
		_team_acc = 0.0
		_send_team()
	if not _hits.is_empty():
		_show_hits.rpc(_hits)
		_hits = PackedByteArray()
	if states.size() < 2:
		return
	_seq += 1
	var all: Array[Ent] = []
	for e in foes:   # quem está quieto muda pouco: vai numa foto a cada três
		if e.mode != IDLE or (_seq + e.id) % 3 == 0:
			all.append(e)
	all.append_array(shots)
	var k := 0
	while k < all.size() or k == 0:
		var n := mini(PER_PACKET, all.size() - k)
		var b := PackedByteArray()
		b.resize(n * ENT_BYTES)
		for j in n:
			var e := all[k + j]
			var o := j * ENT_BYTES
			b.encode_u16(o, e.id)
			b.encode_u8(o + 2, e.kind)
			b.encode_s16(o + 3, int(e.pos.x * Data.POS_K))
			b.encode_s16(o + 5, int(e.pos.y * Data.POS_K))
			b.encode_u8(o + 7, clampi(int(e.h * 25.0), 0, 255))
			b.encode_u8(o + 8, Data.ELS.find(e.el) if e.kind >= 100 else int(fposmod(e.look, TAU) / TAU * 255.0))
			b.encode_u8(o + 9, (1 if e.elite else 0) | (2 if e.mode == WIND else 0) | (4 if e.mode == IDLE else 0) | (8 if e.stun > 0.0 else 0) | (16 if e.mode == LUNGE else 0)
				| (32 if e.gone else 0) | (64 if e.burn_t > 0.0 else 0) | (128 if e.slow > 0.0 else 0))
		_snap.rpc(_seq, b)
		k += maxi(n, 1)

@rpc("authority", "unreliable", "call_remote", 1)
func _snap(seq: int, b: PackedByteArray) -> void:
	if seq < _last_seq - 1:
		return
	_last_seq = maxi(_last_seq, seq)
	for j in b.size() / ENT_BYTES:
		var o := j * ENT_BYTES
		var id := b.decode_u16(o)
		if _dead_ids.has(id):
			continue
		var p := Vector2(b.decode_s16(o + 3), b.decode_s16(o + 5)) / Data.POS_K
		var e: Ent = by_id.get(id)
		var kind := b.decode_u8(o + 2)
		if not _mms.has(kind):
			continue
		if e != null and e.kind != kind:
			_forget(e)
			e = null
		if e == null:
			e = Ent.new()
			e.id = id
			e.kind = kind
			e.pos = p
			e.tpos = p
			e.phase = randf() * TAU
			e.seen = seq
			by_id[id] = e
			(foes if kind < 100 else shots).append(e)
		elif seq > e.seen:
			e.tvel = (p - e.to) / (SNAP_DT * (seq - e.seen))
			e.seen = seq
		e.to = p
		e.tpos = p
		e.th = b.decode_u8(o + 7) / 25.0
		if kind >= 100:
			e.el = Data.ELS[mini(b.decode_u8(o + 8), Data.ELS.size() - 1)]
		else:
			e.look = b.decode_u8(o + 8) / 255.0 * TAU
		var bits := b.decode_u8(o + 9)
		e.elite = bits & 1 != 0
		e.stun = 0.2 if bits & 8 != 0 else 0.0
		e.gone = bits & 32 != 0
		e.burn_t = 1.0 if bits & 64 != 0 else 0.0
		e.slow = 1.0 if bits & 128 != 0 else 0.0
		e.mode = WIND if bits & 2 != 0 else (IDLE if bits & 4 != 0 else (LUNGE if bits & 16 != 0 else CHASE))

func _forget(e: Ent) -> void:
	by_id.erase(e.id)
	foes.erase(e)
	shots.erase(e)

func _send_team() -> void:
	var rows: Array = []
	for s: PState in states.values():
		var b := []
		for k: String in s.buff:
			b.append(snappedf(s.buff[k], 0.1))
		rows.append([s.id, s.hp, s.downed, s.revive, s.kills, s.coins, s.gauge, s.shield, s.cast, s.in_ley, b, s.scd, s.mode, snappedf(s.ley_t, 0.1), s.pots])
	var bf := -1.0
	if _boss != null and not _boss.dead:
		bf = _boss.hp / _boss.max_hp
	var cf := {}
	for id: int in champs:
		var e: Ent = champs[id].b
		if e != null and e.mode != IDLE:
			cf[id] = snappedf(e.hp / e.max_hp, 0.005)
	_team_n += 1
	_team.rpc(_team_n, clock, day, night, bf, rows, zone_r, cf)

var _team_n := 0
@rpc("authority", "call_local", "unreliable", 2)
func _team(seq: int, c: float, dy: int, n: bool, bf: float, rows: Array, zr: float, cf: Dictionary) -> void:
	boss_frac = bf
	champ_frac = cf
	if is_host:
		return
	if seq <= _team_n:
		return
	_team_n = seq
	zone_r = zr if absf(zr - zone_r) > 20.0 else lerpf(zone_r, zr, 0.5)
	clock = c
	day = dy
	night = n
	for r: Array in rows:
		var s: PState = states.get(r[0])
		if s != null:
			s.hp = r[1]
			s.downed = r[2]
			s.revive = r[3]
			s.kills = r[4]
			s.coins = r[5]
			s.gauge = r[6]
			s.shield = r[7]
			s.cast = r[8]
			s.in_ley = r[9]
			var keys := s.buff.keys()
			for k in keys.size():
				s.buff[keys[k]] = r[10][k]
			s.scd = r[11]
			s.mode = r[12]
			s.ley_t = r[13]
			s.pots = r[14]

## Numeradas e sem garantia: uma posição perdida não vale a espera, e uma atrasada é ignorada.
var _pos_n := 0
@rpc("any_peer", "unreliable", "call_remote", 3)
func _pos(n: int, p: Vector2, v: Vector2, dashing: bool, atk: bool, aim: Vector2) -> void:
	var s: PState = states.get(multiplayer.get_remote_sender_id())
	if s == null or not p.is_finite() or not v.is_finite() or n <= s.pos_n:
		return
	s.pos_n = n
	s.atk = atk and not s.downed
	if atk:
		s.atk_t = 0.15
	if aim.is_finite():
		s.aim = aim
	s.net_pos = world.inside(p, 0.0)
	s.vel = v.limit_length(30.0)
	if dashing:
		s.invuln = maxf(s.invuln, 0.2)
		racs[s.id].dash()

@rpc("authority", "call_local", "unreliable")
func _show_hits(b: PackedByteArray) -> void:
	var mine: Vector2 = states[me].pos if states.has(me) else Vector2.ZERO
	for j in b.size() / 9:
		var o := j * 9
		var e: Ent = by_id.get(b.decode_u16(o))
		if e != null:
			e.flash = 1.0
		var p := Vector2(b.decode_s16(o + 2), b.decode_s16(o + 4)) / Data.POS_K
		if p.distance_to(mine) < 20.0:
			fx.number(p, b.decode_u16(o + 6), b.decode_u8(o + 8) == 1)
	Sfx.play("flechada" if states.has(me) and states[me].cls == "bardo" else "hit", -11.0, 1.2, 70)

@rpc("authority", "call_local", "reliable")
func _ev_batch(batch: Array) -> void:
	for e: Array in batch:
		_on_event(e)

func _on_event(e: Array) -> void:
	match int(e[0]):
		EV_DEATH:
			var x: Ent = by_id.get(e[1])
			if x != null:
				_forget(x)
			if not is_host:
				_dead_ids[e[1]] = 0.6
			var p: Vector2 = e[3]
			var big := Data.is_boss(e[2]) or Data.is_champ(e[2])
			var c: Color = Data.ENEMIES[e[2]]["col"]
			fx.puffs(Vector3(p.x, 0.5, p.y), 60 if big else 6, c, 11.0 if big else 3.2, 0.7 if big else 0.24)
			if Data.is_champ(e[2]):
				fx.ring(p, 8.0, Color("ffb347"), 0, 0.9)
				_shake = maxf(_shake, 0.7)
			elif big:
				warns.clear()
				fx.ring(p, 14.0, Color("ffd257"), 0, 1.2)
				_shake = 1.0
		EV_DROP:
			if not is_host:
				drops[e[1]] = {"p": e[2], "v": e[3], "k": e[4], "t": 0.0}
		EV_TAKE:
			drops.erase(e[1])
			_fly.append({"p": e[3], "to": e[2], "t": 0.0, "k": e[4]})
			if e[2] == me:
				Sfx.play("pickup" if e[4] == COIN else "craft", -12.0, 1.3, 45)
		EV_POI:
			_on_poi(e[1], e[2], e[3], e[4])
		EV_ITEM:
			var it: Dictionary = Data.ITEMS[e[2]]
			if e[1] == me:
				hud.loot(e[2])
			elif states.has(e[1]):
				hud.toast("%s pegou %s" % [states[e[1]].name, it["nome"]], Data.RAR_COL[it["r"]])
		EV_ALERT:
			fx.word(e[1], "!", Color("ff5a4d"))
			Sfx.play("click", -8.0, 1.6, 120)
		EV_ACT:
			_on_act(e[1], e[2], e[3], e[4])
		EV_ZAP:
			fx.zap(e[1], e[2])
		EV_BLOCK:
			if states.has(e[1]):
				fx.word(states[e[1]].pos, "BLOQUEOU", Color("a8dcff"))
				Sfx.play("clank", -6.0)
		EV_BOOM:
			fx.ring(e[1], e[2], Color("ffb347"), 0, 0.42)
			fx.puffs(Vector3(e[1].x, 0.4, e[1].y), 14, Color("ff9d3c"), 6.5, 0.36, true)
			fx.puffs(Vector3(e[1].x, 0.4, e[1].y), 8, Color("6d8a5c"), 5.0, 0.42)
			if states.has(me) and states[me].pos.distance_to(e[1]) < 12.0:
				_shake = maxf(_shake, 0.28)
				Sfx.play("boom", -5.0, 1.0, 60)
		EV_PHASE:
			_on_phase(e[1], e[2])
		EV_CHARGE:
			var dir: Vector2 = e[2]
			var ln: float = e[3]
			fx.ring(e[1] + dir * ln * 0.5, 0.0, Color("ff3b30"), 2, e[4], Vector2(e[5], ln), atan2(dir.x, dir.y))
			for k in 4:
				warns.append({"p": e[1] + dir * ln * (k + 0.5) / 4.0, "r": float(e[5]) * 0.5 + 0.5, "t": float(e[4]) + 0.35})
			Sfx.play("boss_roar", -13.0, 1.6, 400)
		EV_AIM:
			var dir: Vector2 = e[2]
			var ln: float = e[3]
			fx.ring(e[1] + dir * (ln * 0.5 + 0.6), 0.0, Color("ff3b30"), 2, e[4], Vector2(0.34, ln), atan2(dir.x, dir.y))
			for k in 5:
				warns.append({"p": e[1] + dir * ln * (k + 0.5) / 5.0, "r": 1.0, "t": float(e[4]) + 0.3})
		EV_GUN:
			var dir: Vector2 = e[2]
			var m: Vector2 = e[1] + dir * 1.1
			var mute := -26.0 if not states.has(me) or states[me].pos.distance_to(e[1]) > 26.0 else 0.0
			if e[3] == Data.BULLET:
				fx.puffs(Vector3(m.x, 1.2, m.y), 4, Color("ffd257"), 2.4, 0.22, true)
				Sfx.play("tiro", -7.0 + mute, 1.0, 45)
			elif e[3] == Data.TIRE:
				Sfx.play("clank", -8.0 + mute, 0.6, 90)
			elif e[3] == Data.BUBBLE:
				Sfx.play("ice", -10.0 + mute, 0.8, 120)
			else:
				Sfx.play("attack", -5.0 + mute, 1.3, 90)
		EV_WARN:
			fx.ring(e[1], e[2], Color("ff3b30"), 4, e[3])
			warns.append({"p": e[1], "r": float(e[2]), "t": float(e[3]) + 0.15})
		EV_BLAST:
			var p: Vector2 = e[1]
			fx.ring(p, float(e[2]) * 1.1, Color("ff8a5c"), 0, 0.45)
			fx.puffs(Vector3(p.x, 0.3, p.y), 12, Color("d9b48f"), 5.0, 0.36)
			if e[3] > 0.0:
				fx.ring(p, e[2], Color("c06bff"), 5, e[3])
				warns.append({"p": p, "r": float(e[2]), "t": float(e[3])})
			if states.has(me) and states[me].pos.distance_to(p) < 14.0:
				_shake = maxf(_shake, 0.32)
				Sfx.play("boom", -7.0, 1.0, 60)
		EV_TELL:
			fx.puffs(Vector3(e[1].x, 2.4, e[1].y), 14, Color("ff6b5c"), 3.0, 0.26, true)
			Sfx.play("charge", -6.0, 0.8, 200)
		EV_BONK:
			fx.word(e[1], "TONTO!", Color("ffe08a"))
			fx.ring(e[1], 4.0, Color("ffe08a"), 0, 0.5)
			fx.puffs(Vector3(e[1].x, 0.6, e[1].y), 24, Color("cfc6ba"), 6.0, 0.4)
			_shake = maxf(_shake, 0.8)
			Sfx.play("clank", 0.0, 0.6)
		EV_BOSS:
			boss_kind = e[1]
			_shake = 1.0
			hud.show_boss(boss_kind)
			if boss_kind == Data.B_SEWER:
				raid = 1
				hud.banner("QUARTA NOITE: A COISA DO BUEIRO", Data.BOSS_TIP[boss_kind], Color("9dff8a"), 4.5)
			else:
				hud.banner(Data.ENEMIES[boss_kind]["name"], Data.BOSS_TIP[boss_kind], Color("ff7468"), 3.6)
			Sfx.play("boss_roar", 0.0)
			boss_t = 0.0
			_set_gong(0)
		EV_SLAIN:
			fx.pillar(e[1], 2.4, Color("ffd257"))
			if e.size() > 2 and e[2]:
				hud.banner("O MAPA É DE VOCÊS!", "Mas o bueiro do meio está tremendo... Peguem o tesouro e se preparem.", Color("ffdf85"), 4.0)
			else:
				hud.banner("CHEFE DERRUBADO!", "O sol já vem. Peguem o tesouro.", Color("ffdf85"))
			Sfx.play("vitoria", -4.0)
		EV_HURT:
			if racs.has(e[1]):
				racs[e[1]].hurt()
			if e[1] == me:
				_shake = maxf(_shake, 0.45)
				hud.hurt()
				Sfx.play("hurt", -3.0)
		EV_DOWN:
			if states.has(e[1]):
				states[e[1]].downed = true
				if states.size() > 1:
					hud.toast("%s caiu! Fique perto para reerguer" % states[e[1]].name, Color("ff8a7a"))
		EV_UP:
			if states.has(e[1]):
				var s: PState = states[e[1]]
				s.downed = false
				fx.ring(s.pos, 3.0, Color("8dffa0"), 0, 0.6)
				hud.toast("%s está de pé!" % s.name, Color("a6ffb0"))
				Sfx.play("craft", -4.0, 1.2)
		EV_PAUSE:
			paused = e[1]
			if not paused:
				hud.hide_offer()
		EV_ROAR:
			_shake = maxf(_shake, 0.7)
			Sfx.play("boss_roar", 0.0)
		EV_NOTE:
			hud.boss_note(e[1], e[2])
		EV_GUARD:
			fx.word(e[1], e[2], Color("a8dcff"))
			Sfx.play("clank", -6.0, 0.8, 200)
		EV_PUFF:
			fx.puffs(Vector3(e[1].x, 0.4, e[1].y), e[3], e[2], 5.0, 0.42)
		EV_MARK:
			if racs.has(e[1]):
				fx.ring(states[e[1]].pos, e[2], Color("ff3b30"), 4, e[3])
				fx.follow(racs[e[1]])
				fx.word(states[e[1]].pos, e[4], Color("ff6a5c"))
				if e[1] == me:
					hud.toast("É com você!" if states.size() > 1 else e[4], Color("ff8a7a"))
					Sfx.play("taunt", -5.0, 1.3)
		EV_FORCE:
			if e[5] == 0:
				fx.gust(e[1], minf(e[3], 15.0), e[4], e[2] < 0.0)
				Sfx.play("charge", -4.0, 0.6 if e[2] < 0.0 else 1.2)
			if e[5] == 0 or e[5] == me:
				forces.append({"p": e[1], "k": e[2], "r": e[3], "t": e[4]})
		EV_WAVE:
			fx.wave(e[1], e[2], e[3], e[4], e[5], e[6], e[7])
			Sfx.play("explode", -12.0, 0.6, 200)
		EV_LASER:
			var who: int = e[1]
			fx.laser(func() -> Array:
				var b := _boss_ent()
				return [b.pos, states[who].pos] if b != null and states.has(who) else [], e[2])
			if who == me:
				Sfx.play("charge", -6.0, 1.5)
		EV_CONE:
			fx.ring(e[1], e[3], Color("ff3b30"), 7, e[4])
			fx.aim_last(e[2])
			for k in 3:
				warns.append({"p": e[1] + e[2] * float(e[3]) * (k + 0.5) / 3.0, "r": 1.2 + k * 1.1, "t": float(e[4]) + 0.15})
		EV_SIEGE:
			fx.siege(e[1], e[2], e[3], e[4])
			hud.toast("Cerco de fogo! Não encostem no anel.", Color("ff9d6a"))
		EV_CLOSE:
			hud.toast("A névoa está fechando depressa! Corram para o chefe.", Color("d9a8ff"))
		EV_SOAK:   # poça que precisa de alguém dentro
			fx.ring(e[1], e[2], Color("7dff8a"), 4, e[3])
			lures.append({"p": e[1], "r": float(e[2]), "t": float(e[3])})
			if e[4]:
				hud.toast("Poças verdes! Alguém dentro de cada uma." if states.size() > 1 else "Poça verde! Fique dentro dela.", Color("9dff8a"))
				Sfx.play("ice", -6.0, 0.6)
		EV_SAFE:   # ilha que fica seca na enchente
			fx.ring(e[1], e[2], Color("ffe9a8"), 4, e[3])
			lures.append({"p": e[1], "r": float(e[2]), "t": float(e[3])})
			if e[4]:
				hud.toast("A enchente vem aí! Subam nas ilhas.", Color("8fd0ff"))
				Sfx.play("boss_roar", -6.0, 0.7)
		EV_FLOOD:
			fx.ring(e[1], e[2], Color("3f86d8"), 13, e[3])
			for q: Vector3 in e[4]:   # as ilhas por cima da água
				fx.ring(Vector2(q.x, q.y), q.z, Color("ffe9a8"), 4, e[3])
			_shake = maxf(_shake, 0.5)
			Sfx.play("explode", -6.0, 0.5)
		EV_STACK:   # todos juntos dividem a onda
			if racs.has(e[1]):
				fx.ring(states[e[1]].pos, e[2], Color("7dff8a"), 4, e[3])
				fx.follow(racs[e[1]])
				fx.word(states[e[1]].pos, "JUNTEM!" if states.size() > 1 else "AGUENTA!", Color("9dff8a"))
				lures.append({"p": states[e[1]].pos, "r": float(e[2]), "t": float(e[3]), "who": e[1]})
				if states.size() > 1:
					hud.toast("Juntem-se com %s para dividir a onda!" % (states[e[1]].name if e[1] != me else "você"), Color("9dff8a"))
		EV_STRIP:
			var n := int(float(e[3]) / 1.4)
			for k in n:
				var q: Vector2 = e[1] + e[2] * float(e[3]) * (k + 0.5) / n
				fx.puffs(Vector3(q.x, 0.4, q.y), 3, Color("ffb066"), 1.5 + float(e[4]) * 1.1, 0.34, k % 2 == 0)
			if states.has(me) and states[me].pos.distance_to(e[1]) < 18.0 and e[4] > 0.5:
				_shake = maxf(_shake, 0.3)
				Sfx.play("boom", -8.0, 1.1, 60)

func _boss_ent() -> Ent:
	for e in foes:
		if Data.is_boss(e.kind):
			return e
	return null

func _on_phase(d: int, n: bool) -> void:
	running = true
	day = d
	night = n
	if not is_host:
		clock = 0.0
	if not n:
		boss_kind = 0
		zone_c = arenas[d - 1]
		zone_r = _wide()
		_set_gong(d)
		if d > 1:
			_new_spot()
	if n:
		var t: String = ["Eles não param de chegar. O chefe vem aí.", "Vêm mais, e mais fortes. Fiquem juntos!", "Última noite. O pior de todos está a caminho."][d - 1]
		hud.banner("NOITE %d" % d, t, Color("ff7468") if d == 3 else Color("a9b8ff"))

## Outro dia, outro canto do mapa: diz quem é o chefe e para que lado ir.
func _new_spot() -> void:
	var side: String = World.SIDE_NAMES[World.side_of(zone_c - states[me].pos)] if states.has(me) else ""
	hud.banner("DIA %d" % day, "%s apareceu a %s. A névoa abriu: sigam a seta!" % [Data.nice(tonight()), side], Color("ffdf85"), 5.0)
	spot_t = 10.0
	Sfx.play("light", -4.0, 0.6)

## Só o gongo do lugar de hoje funciona (0: nenhum).
func _set_gong(d: int) -> void:
	for q in world.pois:
		if q["t"] == "gong":
			q["on"] = q["day"] == d

# ── Lugares no mapa ─────────────────────────────────────────────────────────

func _build_pois() -> void:
	for q in world.pois:
		_make_poi(q)

func _beam(col: Color, w: float, h: float) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = w
	c.bottom_radius = w * 0.75
	c.height = h
	c.cap_top = false
	c.cap_bottom = false
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var g := Gradient.new()
	g.set_color(0, Color(col, 0.0))
	g.set_color(1, Color(col.lightened(0.15), 0.62))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill_from = Vector2(0, 0)
	t.fill_to = Vector2(0, 1)
	m.albedo_texture = t
	var mi := MB.inst(c, m, false)
	mi.position.y = h * 0.5
	return mi

func _tag3d(text: String, y: float, col: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = Ui.font()
	l.font_size = 40
	l.outline_size = 14
	l.pixel_size = 0.008
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.modulate = col
	l.position.y = y
	return l

## Modelo e material ficam guardados: refazer o parque ao amanhecer não pode engasgar.
var _made: Dictionary = {}

func _piece(root: Node3D, key: String, make: Callable, p := Vector3.ZERO, yaw := 0.0, glow := 0.0) -> MeshInstance3D:
	if not _made.has(key):
		_made[key] = [make.call(), MB.toon(0.03, 0.0, glow)]
	var mi := MB.inst(_made[key][0], _made[key][1])
	mi.position = p
	mi.rotation.y = yaw
	root.add_child(mi)
	return mi

func _make_poi(q: Dictionary) -> void:
	var i: int = q["id"]
	if nodes.has(i):
		nodes[i].queue_free()
	var root := Node3D.new()
	root.position = Vector3(q["p"].x, 0, q["p"].y)
	nodes[i] = root
	add_child(root)
	var turn := fmod(i * 2.399, TAU)
	var city := map == "largo"
	match q["t"]:
		"gong":
			_piece(root, "gongo", Props.gong, Vector3.ZERO, 0.0, 0.5)
			root.add_child(_tag3d("GONGO DO CHEFE", 3.9, Color("ff9d8f")))
			root.add_child(_beam(Color("ff4d3d"), 1.3, 22.0))
		"gate":
			_piece(root, "entrada", Props.gate)
		"lair":
			_piece(root, "toca", Props.lair)
			var b := _beam(Color("ff9a3d"), 1.1, 20.0)
			b.name = "Beam"
			root.add_child(b)
			var l := _tag3d(Data.ENEMIES[lair_kind(q)]["name"], 4.6, Color("ffc48a"))
			l.name = "Tag"
			root.add_child(l)
		"camp":
			var col: Color = Data.EMBERS[q["ember"]]["col"]
			if city or map == "ferro":
				_piece(root, "tambor", Props.drum)
			else:
				_piece(root, "fogueira", Models.campfire)
			var f := _piece(root, "chama%d" % q["ember"], Models.flame.bind(col), Vector3(0, 0.15 if not (city or map == "ferro") else 0.95, 0), 0.0, 0.38)
			f.name = "Flame"
			var l := OmniLight3D.new()
			l.name = "Light"
			l.position.y = 1.4
			l.light_color = col.lerp(Color("ffb060"), 0.45)
			l.omni_range = 11.0
			root.add_child(l)
			var b := _beam(col, 0.8, 16.0)
			b.name = "Beam"
			root.add_child(b)
			for k in 1 + int(q["size"]):
				var a := turn + k * 1.5
				if city:   # no Largo, motos e caixotes no lugar das barracas
					_piece(root, "moto" if k % 2 == 0 else "caixotes", Props.moto if k % 2 == 0 else Props.crates, Vector3(sin(a) * 5.0, 0, cos(a) * 5.0), a + 0.8)
					continue
				_piece(root, "tenda%d" % k, Models.tent.bind([Color("d9674b"), Color("5f8fc4"), Color("d9a441")][k]), Vector3(sin(a) * 5.6, 0, cos(a) * 5.6), a + PI)
			for k in 2:
				var a := turn + 2.7 + k * 1.7
				_piece(root, "caixotes" if city else "tora", Props.crates if city else Models.log_seat, Vector3(sin(a) * 2.5, 0, cos(a) * 2.5), a)
		"totem":
			_piece(root, "totem%d" % q["size"], Models.totem.bind(int(q["size"]) + 1), Vector3.ZERO, 0.0, 0.9)
			var b := _beam(Color("b45cff"), 0.7, 14.0)
			b.name = "Beam"
			root.add_child(b)
		"arsenal":
			_piece(root, "arsenal", Models.arsenal, Vector3.ZERO, 0.0, 0.6)
			var b := _beam(Color("c98bff"), 0.9, 18.0)
			b.name = "Beam"
			root.add_child(b)
			var l := _tag3d("ARSENAL", 3.7, Color("e2c4ff"))
			l.name = "Tag"
			root.add_child(l)
		"shop":
			_piece(root, "corvo", Models.crow, Vector3(0, 0, -0.9))
			_piece(root, "banca", Models.stall)
			root.add_child(_tag3d("LOJA DO CORVO", 3.9, Color("ffe08a")))
			var l := OmniLight3D.new()
			l.position = Vector3(0, 2.4, 1.6)
			l.light_color = Color("ffd08a")
			l.omni_range = 7.0
			l.light_energy = 1.3
			root.add_child(l)
		"stall":
			var it: Dictionary = Data.ITEMS[q["item"]]
			_piece(root, "item%d" % it["r"], func() -> ArrayMesh: return MB.new().ball(Vector3(0, 1.32, -1.0), Vector3(0.27, 0.27, 0.27), Color(Data.RAR_COL[it["r"]], 0.5)).build())
			var t := _tag3d("%d" % price(q), 1.95, Data.RAR_COL[it["r"]])
			t.position.z = -1.0
			root.add_child(t)
		"chest":
			_piece(root, "bau", Models.chest, Vector3.ZERO, sin(turn) * 0.7, 0.6)
			root.add_child(_beam(Color("ffcf5a"), 0.4, 6.0))
			var t := _tag3d("", 1.7, Color("ffe08a"))
			t.name = "Price"
			t.visible = false
			root.add_child(t)
		"bin":
			_piece(root, "lixeira", Models.bin, Vector3.ZERO, turn)

func _on_poi(i: int, what: String, who: int, item: String) -> void:
	var q: Dictionary = world.pois[i]
	q["on"] = false
	var p: Vector2 = q["p"]
	var at := Vector3(p.x, 0.8, p.y)
	var n: Node3D = nodes.get(i)
	match what:
		"virou":
			if n != null:
				n.queue_free()
				nodes.erase(i)
			fx.puffs(at, 9, Color("7fb59a"), 4.0, 0.2)
			fx.puffs(at, 6, Color("5b5566"), 3.0, 0.26)
			Sfx.play("clank", -7.0)
		"abriu":
			opened += 1
			if n != null:
				n.queue_free()
				nodes.erase(i)
			var col: Color = Data.RAR_COL[Data.ITEMS[item]["r"]]
			fx.puffs(at, 24, col, 5.5, 0.22, true)
			fx.ring(p, 3.2, col, 0, 0.55)
			Sfx.play("craft", -5.0, 1.2)
		"comprou":
			if n != null:
				n.queue_free()
				nodes.erase(i)
			fx.puffs(at, 12, Color("ffe08a"), 4.0, 0.18, true)
			Sfx.play("craft", -5.0, 1.4)
		"gongo":
			fx.ring(p, 16.0, Color("ffd257"), 0, 1.1)
			fx.word(p, "GOOOONG!", Color("ffd257"))
			_shake = 0.9
			Sfx.play("clank", 0.0, 0.42)
			if states.has(who):
				hud.toast("%s chamou o chefe!" % states[who].name, Color("ffd257"))
		"arsenal":
			_calm(n)
			fx.ring(p, 7.0, Color("d9b0ff"), 0, 0.9)
			fx.puffs(at, 34, Color("d9b0ff"), 8.0, 0.26, true)
			Sfx.play("craft", 0.0, 0.8)
		"troféu":
			_calm(n)
			fx.ring(p, 10.0, Color("ffc53d"), 0, 1.0)
			fx.puffs(at, 44, Color("ffd257"), 9.0, 0.28, true)
			Sfx.play("craft", 0.0, 0.6)
		"desafio":
			_shake = maxf(_shake, 0.5)
			hud.banner("DESAFIO!", "Derrotem as duas levas para ganhar o tesouro.", Color("d79bff"))
			Sfx.play("boss_roar", -5.0, 1.4)
		"limpo":
			var em: Dictionary = Data.EMBERS[q["ember"]]
			embers[q["ember"]] += 1
			_recompute()
			_calm(n)
			fx.ring(p, 9.0, em["col"], 0, 0.9)
			fx.puffs(at, 34, em["col"], 8.0, 0.28, true)
			hud.toast("%s: %s" % [em["nome"], em["desc"]], em["col"].lightened(0.35))
			Sfx.play("craft", 0.0, 0.9)
		"vencido":
			_calm(n)
			fx.ring(p, 9.0, Color("c98bff"), 0, 0.9)
			fx.puffs(at, 40, Color("ffd257"), 9.0, 0.24, true)
			hud.toast("Desafio vencido! Tesouro para todo mundo.", Color("e2b8ff"))
			Sfx.play("craft", 0.0, 0.7)

func _calm(n: Node3D) -> void:
	if n == null:
		return
	for c: String in ["Flame", "Beam", "Light", "Tag"]:
		var x := n.get_node_or_null(c)
		if x != null:
			x.queue_free()

func _draw_pois(d: float) -> void:
	var s: PState = states.get(me)
	if s == null:
		return
	var t := Time.get_ticks_msec() * 0.001
	_close_t -= d
	if _close_t <= 0.0:
		_close_t = 0.15
		_close.clear()
		for q in world.pois:
			var n: Node3D = nodes.get(q["id"])
			if n != null:
				n.visible = s.pos.distance_squared_to(q["p"]) < 48.0 * 48.0 and (q["t"] != "gong" or q["day"] == day)
				if n.visible and q["t"] in ["camp", "chest"]:
					_close.append(q)
	for q in _close:
		var n: Node3D = nodes.get(q["id"])
		if n == null:
			continue
		var dist := s.pos.distance_to(q["p"])
		if q["t"] == "camp":
			var f: Node3D = n.get_node_or_null("Flame")
			if f != null:
				f.scale = Vector3(1.0 + sin(t * 9.0 + q["id"]) * 0.08, 1.15 + sin(t * 13.0 + q["id"]) * 0.16, 1.0 + cos(t * 11.0) * 0.08)
				f.rotation.y += d * 1.5
				var l: OmniLight3D = n.get_node_or_null("Light")
				if l != null:
					l.light_energy = (0.8 + world.night_k * 1.9) * (1.0 + sin(t * 17.0) * 0.08)
		elif q["t"] == "chest":
			var lb: Label3D = n.get_node_or_null("Price")
			if lb != null:
				lb.visible = dist < 8.0
				lb.text = "%d" % price(q)
				lb.modulate = Color("ffe08a") if s.coins >= price(q) else Color("ff9a8f")

# ── Movimento do jogador local ──────────────────────────────────────────────

func _move_me(d: float) -> void:
	var s: PState = states.get(me)
	if s == null:
		return
	var tc: Touch = hud.touch if not Pad.on else null
	var shut := Pad.on and hud.busy()   # em rede o jogo segue com a pausa aberta: ali o controle mexe na tela
	var dir := Input.get_vector("left", "right", "up", "down")
	var want_dash := Input.is_action_just_pressed("dash")
	if tc != null:   # o teclado continua valendo junto com os dedos
		want_dash = tc.take_dash() or want_dash
		if tc.dir != Vector2.ZERO:
			dir = tc.dir
	if shut:
		dir = Vector2.ZERO
	if shut or (Pad.on and Pad.spent()):
		want_dash = false
	if Input.is_action_just_pressed("use") and not shut:
		use()
	if Input.is_action_just_pressed("stance") and not shut:
		swap_stance()
	if Input.is_action_just_pressed("potion") and not hud.busy():
		drink()
	for k in 3:
		if Input.is_action_just_pressed("skill%d" % k) and not shut:
			_press_skill(k, s)
	if Input.is_action_just_pressed("lock") and not hud.busy():
		toggle_lock()
	_tick_lock(s)
	s.aim = tc.aim(s) if tc != null else _aim(s)
	var click := Input.is_action_pressed("attack") and not hud.busy()
	if tc != null:   # no toque, quem solta a skill é o próprio botão
		click = tc.fire and aiming < 0 and not hud.busy()
		_hold_fire = false
	elif aiming >= 0:
		click = false
		if Input.is_action_just_pressed("attack"):
			skill(aiming, s.aim)
			aiming = -1
			_hold_fire = true   # o clique que confirma não vira ataque
		elif Input.is_action_just_pressed("cancel") or s.downed:
			aiming = -1
	if _hold_fire:
		_hold_fire = Input.is_action_pressed("attack")
		click = false
	_auto_e = _auto_prey(s)
	if _auto_e != null and not click:
		click = true
		s.aim = _auto_e.pos
	s.atk = click and not s.downed
	if Net.bot:
		dir = _bot_dir(s, d)
		want_dash = randf() < 0.01
	_dash_cd -= d
	_dash_t -= d
	var began := _rushed
	_rushed = false
	if _again and _dash_t <= 0.0:   # apertou no meio do Passo: emenda assim que ele acaba
		_again = false
		if s.can(0) and not shut:
			skill(0, _step_aim(s))
			began = _rushed
			_rushed = false
	if want_dash and _dash_cd <= 0.0 and not s.downed:
		_dash_cd = s.dash_cd
		_dash_t = 0.20
		_dash_v = 21.0
		_dash_dir = dir.normalized() if dir.length() > 0.1 else s.face
		s.invuln = maxf(s.invuln, 0.25)
		racs[me].dash()
		fx.puffs(Vector3(s.pos.x, 0.2, s.pos.y), 7, Color("f3e6cf"), 2.5, 0.26)
		Sfx.play("attack", -9.0, 1.5)
		began = true
	if _dash_t > 0.0:
		s.vel = _dash_dir * _dash_v
	else:
		if _dash_v > 21.0:   # o Passo termina seco, sem escorregar
			_dash_v = 21.0
			s.vel = s.vel.limit_length(s.move_k())
		s.vel = s.vel.lerp(dir * s.move_k() * (0.22 if s.downed else 1.0), 1.0 - exp(-18.0 * d))
	if dir.length() > 0.1:
		s.face = dir.normalized()
	if s.atk or aiming >= 0 or lock != null:
		s.face = combat.aim_dir(s)
	var shove := Vector2.ZERO
	for k in range(forces.size() - 1, -1, -1):
		var z := forces[k]
		z["t"] -= d
		var v: Vector2 = s.pos - z["p"]
		if z["t"] <= 0.0:
			forces.remove_at(k)
		elif not s.downed and v.length() < float(z["r"]) and v.length() > 0.8:
			shove += v.normalized() * float(z["k"])
	var go := (s.vel + shove) * d
	var steps := maxi(1, ceili(go.length() / 0.45))   # em pedaços: nem o Passo atravessa parede
	for k in steps:
		s.pos = world.resolve(s.pos + go / steps, 0.42)
	s.net_pos = s.pos
	_send_acc += d
	if states.size() > 1 and (_send_acc >= SNAP_DT or began or s.atk != _atk_sent):
		_atk_sent = s.atk
		_send_acc = 0.0
		_pos_n += 1
		_pos.rpc(_pos_n, s.pos, s.vel, began or _dash_t > 0.0, s.atk, s.aim)

var _dash_v := 21.0
var _rushed := false   # o Passo saiu neste quadro: avisa a posição já
var _again := false    # pediu outro Passo antes de este acabar

## Para onde vai o Passo sem mouse: quem estiver à frente de quem anda, ou o mais perto de quem está parado.
func _step_pick(s: PState) -> Vector2:
	if lock != null:
		return lock.pos
	var way := s.vel.normalized() if s.vel.length() > 2.0 else Vector2.ZERO
	var best: Ent = null
	for e in _near(s.pos, 7.0):
		var v := e.pos - s.pos
		if way != Vector2.ZERO and absf(way.angle_to(v)) > 0.9:
			continue
		if best == null or v.length_squared() < best.pos.distance_squared_to(s.pos):
			best = e
	return best.pos if best != null else s.pos + (way if way != Vector2.ZERO else s.face) * 7.0

func _step_aim(s: PState) -> Vector2:
	return _step_pick(s) if (Pad.on and _right_stick() == Vector2.ZERO) or (hud.touch != null and not Pad.on) else s.aim

## Move na hora quem apertou; o anfitrião confere e corta.
func _rush(s: PState, aim: Vector2) -> Vector2:
	var v := aim - s.pos
	_dash_dir = v.normalized() if v.length() > 0.3 else s.face
	_dash_t = Combat.RUSH_T
	_dash_v = Combat.RUSH_LEN / Combat.RUSH_T
	_dash_cd = maxf(_dash_cd, Combat.RUSH_T)
	_rushed = true
	s.face = _dash_dir
	racs[me].dash()
	return s.pos + _dash_dir * Combat.RUSH_LEN

func swap_stance() -> void:
	var s: PState = states[me]
	if s.cls == "paladino" and not s.downed:
		aiming = -1
		_stance.rpc_id(1)

## Robô de teste: junta moeda, abre baú, limpa acampamento, socorre amigo e dança em volta da briga.
func _bot_dir(s: PState, d: float) -> Vector2:
	_bot_a += d
	var fight: Ent = null
	for e in foes:
		if e.mode != IDLE and (fight == null or e.pos.distance_squared_to(s.pos) < fight.pos.distance_squared_to(s.pos)):
			fight = e
	if raid == 1 and boss._had > 0:   # tentáculo de pé: é nele que se bate
		for e in foes:
			if e.kind == Data.TENT and (fight == null or fight.kind != Data.TENT or e.pos.distance_squared_to(s.pos) < fight.pos.distance_squared_to(s.pos)):
				fight = e
	var fd := fight.pos.distance_to(s.pos) if fight != null else 99.0
	s.atk = fight != null and fd < (3.4 if melee(s) else 12.0)
	if fight != null:
		s.aim = fight.pos
	_bot_s -= d
	if _bot_s <= 0.0:
		_bot_s = 0.5
		if s.hp < s.max_hp * 0.45 and s.can_drink():
			drink()
		for k in [2, 1, 0]:
			var want := fd < 9.0
			if s.cls == "white" and k < 2:
				want = false
				for o: PState in states.values():
					want = want or o.downed or o.hp < o.max_hp * 0.65
			if s.cls == "bardo" and k > 0:   # uma canção por vez: Marcha para fugir, Hino no resto
				var weak := s.hp < s.max_hp * 0.65
				want = want and (k == 2) == weak and not s.on("marcha" if weak else "hino")
			if s.cls == "paladino" and s.mode == 1:
				var low := s.hp < s.max_hp * 0.6
				want = low if k == 1 else (want and not low and (k == 0 or fd < 3.5))
			if s.can_move_ley(k):   # traz o círculo quando ficou para trás
				want = want and s.pos.distance_to(s.ley_at) > 4.0
			if s.is_rush(k):
				want = fd < 6.0
			if s.cls == "black" and k == 1 and (s.cast_kind > 0 or not (s.in_ley or fd > 6.5 or fmod(clock, 1.9) < 0.3)):
				want = false
			if want and s.can(k):
				skill(k, fight.pos if fight != null else s.pos)
				break
	var lure: Dictionary = {}
	for h in lures:
		if h.get("who", -1) != me and (lure.is_empty() or s.pos.distance_to(h["p"]) < s.pos.distance_to(lure["p"])):
			lure = h
	if not lure.is_empty() and not s.downed:
		var v: Vector2 = lure["p"] - s.pos
		if v.length() > float(lure["r"]) * 0.45:
			return v.normalized()
		return Vector2.ZERO
	var flee := Vector2.ZERO
	for h in warns:
		var w: Vector2 = s.pos - h["p"]
		if w.length() < float(h["r"]) + 0.9:
			flee += (w.normalized() if w.length() > 0.2 else Vector2.RIGHT) * 2.0
	for e in shots:
		if e.kind in Data.FOE_SHOTS and e.vel.length() > 1.0 and e.pos.distance_to(s.pos) < 5.0:
			var w := s.pos - e.pos
			if e.vel.normalized().dot(w.normalized()) > 0.7:
				var side := e.vel.orthogonal().normalized()
				flee += side * (1.0 if side.dot(w) > 0.0 else -1.0)
	if flee != Vector2.ZERO:
		return flee.limit_length(1.0)
	if s.cls == "black" and fd < 12.5 and (s.in_ley or fd > 6.5 or fmod(clock, 1.9) < 1.0):   # recua um pouco, para e conjura
		return Vector2.ZERO
	var q := usable(s.pos)
	if not q.is_empty() and s.coins >= price(q) and _bot_a > 0.5 and (not q["t"] in ["totem", "gong"] or (s.hp > s.max_hp * 0.8 and (q["t"] == "totem" or Net.bot_gong))):
		_bot_a = 0.0
		use()
	var goal := zone_c
	var best := INF
	var ring := next_zone() - 4.0 if not night and clock > 25.0 else zone_r - 4.0
	for p in world.pois:
		if not p["on"] or p["p"].distance_to(zone_c) > ring:
			continue
		var w := -1.0
		if p["t"] == "lair" and s.hp > s.max_hp * 0.75 and s.lv("arma") + s.ups.size() >= 4 + 3 * day:
			w = 0.8
		if p["t"] == "chest" and s.coins >= price(p):
			w = 0.5
		elif p["t"] == "camp" and s.hp > s.max_hp * 0.55:
			w = 1.0 + int(p["tier"]) * 0.7
		elif p["t"] == "arsenal" and s.hp > s.max_hp * 0.7:
			w = 0.9 + int(p["tier"]) * 0.7
		elif p["t"] == "bin":
			w = 1.6
		if w > 0.0 and s.pos.distance_to(p["p"]) * w < best:
			best = s.pos.distance_to(p["p"]) * w
			goal = p["p"]
	for g: Dictionary in drops.values():
		if s.pos.distance_to(g["p"]) < 9.0 and (g["k"] == COIN or s.hp < s.max_hp):
			goal = g["p"]
	for o: PState in states.values():
		if o.downed and o != s:
			goal = o.pos
	if _boss != null and s.hp > s.max_hp * 0.35 and goal.distance_to(s.pos) > 6.0:
		goal = _boss.pos + (s.pos - _boss.pos).normalized() * (3.0 if melee(s) else 8.0)
	if raid == 1 and fight != null and fight.kind == Data.TENT:
		goal = fight.pos + (s.pos - fight.pos).normalized() * (2.5 if melee(s) else 7.0)
	if s.pos.distance_to(zone_c) > zone_r - 3.0:
		goal = zone_c
	if not world.sees(s.pos, goal, 0.36):
		goal = world.route(s.pos, goal)
	var v := (goal - s.pos).limit_length(1.0)
	for e in foes:
		var w := s.pos - e.pos
		var l := w.length()
		var keep := 2.6 if melee(s) else 6.0
		if e.mode != IDLE and l < keep:
			v += w / maxf(l, 0.1) * (keep - l) * (0.9 if e.mode == WIND else 0.35) + w.orthogonal().normalized() * 0.5
	return v.limit_length(1.0)

# ── Desenho ─────────────────────────────────────────────────────────────────

var _fly: Array[Dictionary] = []

func _process(d: float) -> void:
	spot_t = maxf(0.0, spot_t - d)
	_mid = clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0)
	if not is_host:
		for id: int in _dead_ids.keys():
			_dead_ids[id] -= d
			if _dead_ids[id] <= 0.0:
				_dead_ids.erase(id)
		if not paused:
			for e: Ent in by_id.values():
				if _last_seq - e.seen > (13 if e.mode == IDLE else 4):
					_forget(e)
					continue
				e.tpos += e.tvel * d
				e.pos = e.pos.lerp(e.tpos, 1.0 - exp(-16.0 * d))
				e.h = lerpf(e.h, e.th, 1.0 - exp(-16.0 * d))
				e.vel = e.tvel
	if Net.bot and gating:
		_bot_pick -= d
		if _bot_pick <= 0.0:
			_bot_pick = 99.0
			enter(randi() % 8)
	elif Net.bot and hud.offering():
		_bot_pick -= d
		if _bot_pick <= 0.0:
			_bot_pick = 99.0
			hud.choose(randi() % maxi(1, hud._ids.size()))
	for id: int in racs:
		var s: PState = states[id]
		var r: Raccoon = racs[id]
		if id != me and not paused:
			s.net_pos = world.resolve(s.net_pos + s.vel * d, 0.42)   # quem empurra uma parede não entra nela na tela dos outros
			s.pos = s.pos.lerp(s.net_pos, 1.0 - exp(-14.0 * d))
			if s.atk:
				s.face = combat.aim_dir(s)
			elif s.vel.length() > 0.5:
				s.face = s.vel.normalized()
		s.eye = s.was.lerp(s.pos, _mid) if id == me and s.was != Vector2.INF and s.was.distance_squared_to(s.pos) < 4.0 else s.pos
		r.position = Vector3(s.eye.x, 0, s.eye.y)
		r.vel = Vector2.ZERO if (paused or over) else s.vel
		r.speed = r.vel.length()
		r.downed = s.downed and not r.dance
		r.face(s.face)
		r.set_night(world.night_k)
		r.status(s.shield, combat.aura_r(s) if s.cls == "paladino" and (s.mode == 0 or s.on("consagra")) else 0.0, s.on("consagra"), s.cast > 0.0 and s.cls == "black")
		r.stance(s.mode)
		if s.on("danca") and not paused and randf() < 0.5:
			fx.puffs(Vector3(s.pos.x, 0.5, s.pos.y), 1, Color("b06cff"), 0.9, 0.20, true)
		if s.lv("w") > 0 and randf() < 0.22:
			if s.el() == "raio":   # arma do trovão: estala na ponta, sem fumaça
				fx.sparks(r.tip(), 1, 0.35)
			else:
				fx.puffs(r.tip(), 1, s.weapon()["cor"], 0.7, 0.15, true)
	for k in range(warns.size() - 1, -1, -1):
		if not paused:
			warns[k]["t"] -= d
		if warns[k]["t"] <= 0.0:
			warns.remove_at(k)
	for k in range(lures.size() - 1, -1, -1):
		if not paused:
			lures[k]["t"] -= d
		if lures[k].has("who") and states.has(lures[k]["who"]):
			lures[k]["p"] = states[lures[k]["who"]].pos
		if lures[k]["t"] <= 0.0:
			lures.remove_at(k)
	_draw_ents(d)
	_draw_drops(d)
	_draw_aim()
	_draw_pois(d)
	_fog.show_zone(zone_c, zone_r, Vector2(_cam_p.x, _cam_p.z))
	var frac := 0.5 if night else clampf(clock / Data.DAY_LEN, 0.0, 1.0)
	world.set_time(frac, night, 0.5 if day == Data.DAYS else 0.0, d)
	if running and states.has(me):
		var fight := false
		for e in foes:
			if e.mode != IDLE and e.pos.distance_squared_to(states[me].pos) < 170.0:
				fight = true
				break
		Music.mood("alfa" if boss_frac >= 0.0 else ("noite" if night else "dia"), fight, paused)
	elif over:
		Music.play("")
	_move_cam(d)

func _move_cam(d: float) -> void:
	var s: PState = states.get(me)
	if s == null:
		return
	var goal := Vector3(s.eye.x + s.vel.x * 0.10, 0, s.eye.y + s.vel.y * 0.10)
	if lock != null:   # enquadra os dois
		var v := (_shown(lock) - s.eye).limit_length(14.0) * 0.28
		goal += Vector3(v.x, 0, v.y)
	_cam_p = _cam_p.lerp(goal, 1.0 - exp(-7.0 * d))
	_shake = maxf(0.0, _shake - d * 1.8)
	var off := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * _shake * _shake * 0.9
	cam.position = _cam_p + Vector3(0, 17.5, 12.6) + off
	cam.look_at(_cam_p + Vector3(0, 0.4, -0.6) + off * 0.5)
	world.set_hero(Vector3(s.eye.x, 0.9, s.eye.y))

const EL_COL := {"fogo": Color("ff8a2e"), "gelo": Color("8fdcff"), "raio": Color("ffe98a"), "lua": Color("b9c6ff"), "rosa": Color("ff9ecb"), "sangue": Color("ff4d6a")}

## Só o desenho decide postura e passada, a partir do que a rede já manda (posição e humor).
func _draw_ents(d: float) -> void:
	var n: Dictionary = {}
	var ms := Time.get_ticks_msec()
	for e in shots:
		var i := int(n.get(e.kind, 0))
		var mm: MultiMesh = _mms[e.kind]
		if i >= mm.instance_count:
			continue
		n[e.kind] = i + 1
		if e.vel.length() > 0.5:
			e.yaw = atan2(e.vel.x, e.vel.y)
		var flat := not e.kind in [Data.ORB, Data.FIRE, Data.BUBBLE]
		var sz := 1.0 if flat else 1.0 + sin(ms * 0.028 + e.id) * 0.12
		if e.kind == Data.FIRE:
			sz *= 3.0 if e.elite else 1.15
		var ep := _shown(e)
		var at := Vector3(ep.x, e.h, ep.y)
		var turn := Basis(Vector3.UP, e.yaw)
		if e.kind == Data.HAMMER:   # roda no ar, cabo por cima da cabeça
			sz = 1.0
			turn = turn * Basis(Vector3.RIGHT, ms * 0.017)
			fx.puffs(at, 1, Color("ffe58a"), 1.0, 0.26, true)
		elif e.kind == Data.BLADE:
			turn = Basis(Vector3.UP, ms * 0.03)
		elif e.kind == Data.TIRE:
			turn = turn * Basis(Vector3.RIGHT, ms * 0.012)
			at.y = 0.75
		elif e.kind == Data.SCRAP:
			turn = Basis(Vector3.UP, e.id * 1.7)
			at.y = 0.0 if e.vel.length() < 1.0 else 0.8
		mm.set_instance_transform(i, Transform3D(turn * Basis.from_scale(Vector3.ONE * sz), at))
		mm.set_instance_custom_data(i, Color(0, 0, 0, 1.0 if e.el == "fogo" and e.kind == Data.ARROW else (-1.0 if e.el == "gelo" else 0.0)))
		if e.kind in [Data.FIRE, Data.ORB, Data.WAVE] and randf() < 0.6:
			var big := e.elite or e.kind == Data.WAVE
			fx.puffs(at, 3 if big else 1, EL_COL.get(e.el, Color("ff9a45") if e.kind == Data.FIRE else Color("fff0b8")), 1.6 if big else 0.5, 0.42 if big else 0.17, true)
		elif e.kind == Data.ARROW and e.el == "raio":   # flecha elétrica: corrente em volta, sem fumaça
			fx.crackle(at, Vector3(e.vel.x, 0.0, e.vel.y))
		elif e.kind == Data.ARROW and e.el != "":
			fx.puffs(at, 1, EL_COL[e.el], 0.6, 0.20, true)
	var eye: Vector2 = states[me].pos if states.has(me) else Vector2.ZERO
	var dd := 0.0 if paused else d
	for e in foes:
		e.flash = maxf(0.0, e.flash - d * 6.0)
		if e.gone or absf(e.pos.x - eye.x) > 34.0 or absf(e.pos.y - eye.y) > 34.0:
			continue
		var i := int(n.get(e.kind, 0))
		var mm: MultiMesh = _mms[e.kind]
		if i >= mm.instance_count:
			continue
		n[e.kind] = i + 1
		var def: Dictionary = Data.ENEMIES[e.kind]
		var size := float(def.get("size", 1.0)) * (1.4 if e.elite else 1.0)
		var body := Foes.body(e.kind)
		var man := body in [Data.KNIFE, Data.GUN, Data.BAT, Data.B_KNIFE, Data.B_GUN, Data.B_BOSS, Data.B_JUNK, Data.SHADE]
		var crab := body == Data.CRAB or e.kind == Data.B_CRAB
		var sp := e.vel.length()
		# Para onde olha: quem prepara o bote encara a presa; o resto olha para onde anda
		var look := e.vel
		var stare := e.mode == WIND or (crab and e.mode != IDLE and sp < 0.8) or (body in [Data.GUN, Data.B_GUN] and e.mode != IDLE)
		# Recuperando o fôlego, recua de frente para a presa: virar de costas e voltar a cada passo parecia tremor
		var wary: bool = e.mode == CHASE and not stare and sp < float(def["speed"]) * 0.55 and not Data.is_boss(e.kind)
		if stare or wary:
			var best := 400.0 if stare else 20.0
			for s: PState in states.values():
				if not s.downed and s.pos.distance_squared_to(e.pos) < best:
					best = s.pos.distance_squared_to(e.pos)
					look = s.pos - e.pos
					stare = true
		var yaw := e.yaw
		if look.length() > 0.3:
			yaw = atan2(look.x, look.y)
			if crab and not stare and e.mode != LUNGE:   # siri anda de lado
				yaw += PI / 2.0
		if e.kind == Data.B_CRAB:   # o casco importa: todos precisam ver para onde ele encara
			yaw = e.look
		elif e.kind == Data.SHADE and randf() < 0.35:
			fx.puffs(Vector3(e.pos.x, 0.8, e.pos.y), 1, Color("8d6bd8"), 1.2, 0.34)
		var was := e.yaw
		e.yaw = lerp_angle(e.yaw, yaw, 1.0 - exp(-(14.0 if e.mode == LUNGE else 9.0) * dd))
		var turn := angle_difference(was, e.yaw) / maxf(d, 0.001)
		e.lean = lerpf(e.lean, clampf(-turn * 0.045, -0.24, 0.24) * clampf(sp / 4.0, 0.0, 1.0), 1.0 - exp(-8.0 * dd))
		var goal := 0.0
		if def["fly"]:
			goal = clampf((e.h - 0.05) * 3.0, 0.0, 1.0)
			e.step += dd * TAU * (3.2 if Data.is_boss(e.kind) or Data.is_champ(e.kind) else 5.5)
		else:
			goal = clampf(sp / 2.6, 0.0, 1.0)
			var back := -1.0 if stare and e.vel.dot(look) < -0.2 * sp else 1.0   # recua de frente, sem deslizar
			e.step += dd * sp / (float(Foes.STRIDE[body]) * size) * TAU * back
		e.step = fposmod(e.step, TAU)
		e.move = lerpf(e.move, goal, 1.0 - exp(-10.0 * dd))
		e.pose = lerpf(e.pose, -1.0 if e.mode == WIND else (1.0 if e.mode == LUNGE else 0.0), 1.0 - exp(-(22.0 if e.mode == LUNGE else 11.0) * dd))
		var arm := 1.0 if e.mode == WIND or (e.mode == LUNGE and body in [Data.GUN, Data.B_GUN, Data.B_BOSS]) else (0.35 if e.mode == LUNGE else 0.0)
		e.arm = lerpf(e.arm, arm, 1.0 - exp(-(26.0 if e.mode == LUNGE else 12.0) * dd))
		if e.mode == WIND:
			e.flash = maxf(e.flash, 0.13 + 0.11 * sin(ms * 0.03))
		var crouch := maxf(0.0, -e.pose)
		var reach := maxf(0.0, e.pose)
		var tilt := (0.10 * e.move + reach * 0.20 - crouch * 0.10) if man else (reach * 0.12 + crouch * 0.10)
		var basis := Basis(Vector3.UP, e.yaw) * Basis.from_euler(Vector3(tilt, 0, e.lean))
		var ep := _shown(e)
		basis = basis * Basis.from_scale(Vector3(1.0 + crouch * 0.07 - reach * 0.05, 1.0 - crouch * (0.10 if man else 0.20) + reach * 0.02, 1.0 - crouch * 0.05 + reach * 0.12) * size)
		mm.set_instance_transform(i, Transform3D(basis, Vector3(ep.x, lerpf(e.was_h, e.h, _mid) if is_host and e.was != Vector2.INF else e.h, ep.y)))
		mm.set_instance_custom_data(i, Color(e.step, e.flash, clampf(e.move, 0.0, 1.0) + 2.0 * roundf(clampf(e.arm, 0.0, 1.0) * 15.0), -1.0 if e.stun > 0.0 or e.slow > 0.0 else (1.0 if e.burn_t > 0.0 else 0.0)))
	for k: int in _mms:
		_mms[k].visible_instance_count = int(n.get(k, 0))

func _draw_drops(d: float) -> void:
	var t := Time.get_ticks_msec() * 0.001
	var n := [0, 0]
	var eye: Vector2 = states[me].pos if states.has(me) else Vector2.ZERO
	for i: int in drops:
		var g: Dictionary = drops[i]
		g["t"] = minf(1.0, float(g["t"]) + d * 3.5)
		var k: int = g["k"]
		var mm := _coin_mm if k == COIN else _food_mm
		if n[k] >= mm.instance_count - 20 or eye.distance_squared_to(g["p"]) > 1600.0:
			continue
		var f: float = g["t"]
		var sc := (1.0 if int(g["v"]) < 4 else 1.35) * (0.4 + 0.6 * f) * (1.0 if k == COIN else 1.2)
		var p: Vector2 = g["p"]
		var y := 0.38 + sin(f * PI) * 1.1 + sin(t * 3.0 + i) * 0.06
		mm.set_instance_transform(n[k], Transform3D(Basis(Vector3.UP, t * 2.6 + i) * Basis.from_scale(Vector3.ONE * sc), Vector3(p.x, y, p.y)))
		mm.set_instance_custom_data(n[k], Color(0, 0, 0, 0))
		n[k] += 1
	for j in range(_fly.size() - 1, -1, -1):
		var f := _fly[j]
		f["t"] += d * 4.5
		if f["t"] >= 1.0 or not states.has(f["to"]):
			_fly.remove_at(j)
			continue
		var k: int = f["k"]
		var mm := _coin_mm if k == COIN else _food_mm
		if n[k] >= mm.instance_count:
			continue
		var a: Vector2 = f["p"]
		var q := a.lerp(states[f["to"]].pos, f["t"] * f["t"])
		mm.set_instance_transform(n[k], Transform3D(Basis.from_scale(Vector3.ONE * 0.9), Vector3(q.x, 0.5 + sin(f["t"] * PI) * 1.1, q.y)))
		mm.set_instance_custom_data(n[k], Color(0, 0, 0, 0))
		n[k] += 1
	_coin_mm.visible_instance_count = n[COIN]
	_food_mm.visible_instance_count = n[FOOD]

# ── Classes: mira, pedido de skill e o que aparece na tela ──────────────────

func _aim(s: PState) -> Vector2:
	if lock != null:
		return lock.pos
	if Pad.on:   # analógico direito mira na mão; solto, mira sozinho
		var st := _right_stick()
		return s.pos + st * 11.0 if st != Vector2.ZERO else auto_aim(s)
	var m := get_viewport().get_mouse_position()
	var o := cam.project_ray_origin(m)
	var v := cam.project_ray_normal(m)
	if v.y > -0.05:
		return s.pos + s.face * 7.0
	var p := o + v * (-o.y / v.y)
	return Vector2(p.x, p.z)

func _right_stick() -> Vector2:
	var st := Vector2(Input.get_joy_axis(Pad.dev, JOY_AXIS_RIGHT_X), Input.get_joy_axis(Pad.dev, JOY_AXIS_RIGHT_Y))
	return st if st.length() > 0.3 else Vector2.ZERO

var _prey: Ent = null

func auto_aim(s: PState) -> Vector2:
	if lock != null:
		return lock.pos
	var e := _near_foe(s, 6.0 if melee(s) else 14.0)
	return e.pos if e != null else s.pos + s.face * 7.0

## Mira sozinha, no toque e no controle: a skill vai em quem estiver mais perto, a cura em quem estiver pior.
func auto_pick(s: PState, k: int) -> Vector2:
	if s.is_rush(k):
		return _step_pick(s)
	if s.cls + str(s.slot(k)) == "paladino4":   # cura quem estiver pior, você ou um amigo
		var worst := s
		for o in alive():
			if o.pos.distance_to(s.pos) < 13.5 and o.hp / o.max_hp < worst.hp / worst.max_hp:
				worst = o
		return worst.pos
	var e := lock if lock != null else _near_foe(s, 13.0)
	return e.pos if e != null else s.pos + s.face * 7.0

# ── Trava de alvo e ataque automático ───────────────────────────────────────

const LOCK_IN := 17.0    # até onde dá para travar, e onde ela se solta
const LOCK_OUT := 21.0
var lock: Ent = null     # quem está travado: a mira, as skills e o olhar vão nele
var _flick := true
var _auto_e: Ent = null

func _lockable(s: PState, e: Ent, far: float) -> bool:
	return not (e.dead or e.gone or e.away) and e.pos.distance_to(s.pos) - e.r < far

func _set_lock(e: Ent) -> void:
	if e != null and e != lock:
		aiming = -1
		Sfx.play("click", -8.0, 1.5)
	lock = e

func toggle_lock() -> void:
	var s: PState = states.get(me)
	if s == null or not Meta.lock:
		return
	if lock != null:
		lock = null
		Sfx.play("click", -10.0, 0.9)
		return
	if s.downed:
		return
	# Com o mouse, quem está perto dele; no controle, quem está para onde ele olha; no toque, o mais perto
	var mouse := not Pad.on and hud.touch == null
	var m := _aim(s) if mouse else s.pos
	var best: Ent = null
	var bd := INF
	for e in foes:
		if not _lockable(s, e, LOCK_IN):
			continue
		var q := e.pos.distance_to(m) - e.r + (3.0 if e.mode == IDLE and not mouse else 0.0)
		if Pad.on:
			q += absf(s.face.angle_to(e.pos - s.pos)) * 2.0
		if q < bd:
			bd = q
			best = e
	if best == null:
		Sfx.play("deny", -10.0, 1.0, 150)
	_set_lock(best)

## Encostar o dedo num bicho trava nele.
func lock_tap(p: Vector2) -> void:
	var s: PState = states[me]
	var best: Ent = null
	var bd := 75.0
	for e in foes:
		if Meta.lock and not s.downed and _lockable(s, e, LOCK_IN):
			var q := cam.unproject_position(Vector3(e.pos.x, e.h + 0.7, e.pos.y)).distance_to(p)
			if q < bd:
				bd = q
				best = e
	if best != null:
		_set_lock(best)

## Passa para o vizinho, girando em volta de você: 1 ou -1.
func _lock_turn(way: int) -> void:
	var s: PState = states[me]
	var from := (lock.pos - s.pos).angle()
	var best: Ent = null
	var bd := INF
	for e in foes:
		if e != lock and _lockable(s, e, LOCK_IN):
			var a := fposmod(((e.pos - s.pos).angle() - from) * way, TAU)
			if a < bd:
				bd = a
				best = e
	if best != null:
		_set_lock(best)

## Analógico direito: passa para quem estiver naquele lado do alvo de agora.
func _lock_push(v: Vector2) -> void:
	var s: PState = states[me]
	var best: Ent = null
	var bd := INF
	for e in foes:
		if e != lock and _lockable(s, e, LOCK_IN):
			var to := e.pos - lock.pos
			var a := absf(v.angle_to(to))
			if a < 1.1 and to.length() + a * 5.0 < bd:
				bd = to.length() + a * 5.0
				best = e
	if best != null:
		_set_lock(best)

func _tick_lock(s: PState) -> void:
	if lock == null:
		return
	if not Meta.lock or s.downed or (by_id.get(lock.id) == lock and not lock.gone and not _lockable(s, lock, LOCK_OUT)):
		lock = null
		return
	if by_id.get(lock.id) != lock or lock.dead or lock.gone:   # caiu ou sumiu: segue em quem estiver brigando por perto
		var at := lock.pos
		var best: Ent = null
		for e in foes:
			if (e.mode != IDLE or Data.is_boss(e.kind)) and _lockable(s, e, 11.0) and (best == null or e.pos.distance_squared_to(at) < best.pos.distance_squared_to(at)):
				best = e
		lock = best
		return
	if Input.is_action_just_pressed("lock_next"):
		_lock_turn(1)
	elif Input.is_action_just_pressed("lock_prev"):
		_lock_turn(-1)
	if Pad.on:
		var st := _right_stick()
		if st == Vector2.ZERO:
			_flick = true
		elif _flick and st.length() > 0.6:
			_flick = false
			_lock_push(st)

## Quem o ataque automático acerta agora. Não acorda quem dorme: para isso, ataque você.
func _auto_prey(s: PState) -> Ent:
	if not Meta.auto_atk or s.downed or aiming >= 0 or hud.busy() or Net.bot:
		return null
	if s.cls == "black" and s.vel.length() > 1.2 and not s.in_ley:   # andando ele não conjura
		return null
	var far := 11.0
	if melee(s):
		far = (combat.blade_r(s, 0) if s.cls == "paladino" else combat.stab_r(s, 0)) - 0.15
	if _auto_e != null:   # folga para não ligar e desligar na beirada
		far += 0.7
	var best: Ent = null
	var bd := far
	for e in foes:
		if (e.mode == IDLE and not Data.is_boss(e.kind)) or not _lockable(s, e, far) or (lock != null and e != lock):
			continue
		var q := e.pos.distance_to(s.pos) - e.r - (1.2 if e == _auto_e else 0.0)
		if q < bd and (melee(s) or world.sees(s.pos, e.pos)):
			bd = q
			best = e
	return best

static func melee(s: PState) -> bool:
	return s.cls in ["paladino", "assassina"]

## O mais perto, com preferência por quem já está brigando. Só troca de alvo se outro estiver bem mais perto.
func _near_foe(s: PState, far: float) -> Ent:
	var best: Ent = null
	var bd := far
	for e in foes:
		if e.dead or e.gone or e.away:
			continue
		var q := e.pos.distance_to(s.pos) - e.r + (3.0 if e.mode == IDLE else 0.0) - (1.5 if e == _prey else 0.0)
		if q < bd:
			bd = q
			best = e
	_prey = best
	return best

func skill(k: int, aim: Vector2) -> void:
	var s: PState = states[me]
	if s.is_rush(k) and _dash_t > 0.0 and _dash_v > 21.0:
		_again = true
		return
	if not s.can(k) or (s.cls + str(s.slot(k)) == "paladino4" and combat.heal_target(s, aim) == null):
		hud.deny(k)
		if s.short_of_life(k):
			fx.word(s.pos, "Pouca vida!", Color("ff8f80"))
		return
	if s.can_move_ley(k) and s.pos.distance_to(s.ley_at) < Combat.LEY_STEP:
		hud.deny(k)
		fx.word(s.pos, "Já está aqui!", Color("d9c2ff"))
		return
	if s.is_rush(k):
		aim = _rush(s, aim)
		if not is_host:   # adianta a recarga; a do anfitrião chega logo
			s.scd[0] = float(s.skills()[0]["cd"]) * s.cd_k()
	_skill.rpc_id(1, k, aim)

@rpc("any_peer", "call_local", "reliable")
func _skill(k: int, aim: Vector2) -> void:
	if not is_host or paused or over or not running:
		return
	var id := multiplayer.get_remote_sender_id()
	var s: PState = states.get(id if id != 0 else 1)
	if s != null:
		combat.use(s, k, aim)

@rpc("any_peer", "call_local", "reliable")
func _stance() -> void:
	if not is_host or paused or over or not running:
		return
	var id := multiplayer.get_remote_sender_id()
	var s: PState = states.get(id if id != 0 else 1)
	if s != null:
		combat.stance(s)

func _thud(k: float) -> void:
	_shake = maxf(_shake, k)

var _ley_ring: Dictionary = {}   # de quem é -> desenho do círculo no chão
var _flying: Dictionary = {}   # quem lançou -> som da Fireball no ar, que se cala quando ela estoura

func _on_act(id: int, what: String, v: Vector2, r: float) -> void:
	if not states.has(id):
		return
	var s: PState = states[id]
	var rc: Raccoon = racs[id]
	var p := s.pos
	var loud := 0.0 if id == me else -7.0
	match what:
		"corte0", "corte1", "corte2":
			var n := int(what.right(1))
			var time := combat.swing_time(s, mini(n, 1) if s.mode == 0 else n)
			rc.swing(what, v, time)
			fx.slash(rc, r, v, Color("ffdf8a") if s.mode == 1 else Color("d4e6ff"), time, -1.0 if n == 1 else 1.0, n == 2)
			Sfx.play("sword", (-4.0 if n == 2 else -7.0) + loud, 0.78 if n == 2 else 1.0)
			if n == 2 and id == me:
				get_tree().create_timer(time * Combat.SWING_HIT).timeout.connect(_thud.bind(0.32))
		"adaga0", "adaga1", "adaga2", "adaga3":
			var n := int(what.right(1))
			var time := maxf(combat.swing_time(s, n), 0.16)
			var c: Color = EL_COL.get(s.el(), Color("ffb3cf")) if not s.on("danca") else Color("c98bff")
			rc.swing(what, v, time)
			fx.slash(rc, r, v, c, time, -1.0 if n == 1 or n == 2 else 1.0, false)
			if n == 3:
				fx.slash(rc, r, v, c, time, -1.0, false)
			Sfx.play("sword", (-6.0 if n == 3 else -10.0) + loud, 1.15 if n == 3 else 1.5)
		"passo", "passo_eco":
			var dir := Vector2.from_angle(r)
			var path := combat.rush_path(v, dir)
			var way := path[16] - v
			var ln := way.length()
			var c: Color = EL_COL.get(s.el(), Color("ff7fa6"))
			if ln > 0.5:
				fx.streak(v, way / ln, ln + 1.0, c, 0.42)
			for k in 6:
				var q := path[k * 3]
				fx.puffs(Vector3(q.x, 0.7, q.y), 2, c, 1.6, 0.17, true)
			Sfx.play("sword", -5.0 + loud, 1.75 if what == "passo" else 2.0)
			if what == "passo":
				if id != me:
					rc.dash()
				rc.swing("adaga3", dir, 0.34)
				Sfx.play("attack", -7.0 + loud, 1.25)
		"passo_volta":
			s.scd[0] = 0.0
			fx.ring(v, 1.6, Color("ffd75e"), 0, 0.35)
			fx.puffs(Vector3(v.x, 0.8, v.y), 8, Color("ffd75e"), 4.5, 0.2, true)
			if id == me:
				hud.pop(0)
				Sfx.play("clank", -9.0, 1.8)
		"rajada":
			var n := combat.flurry_n(s)
			rc.swing("adaga3", v - p, 0.4)
			fx.flurry(v, r, EL_COL.get(s.el(), Color("ffc2d8")), n, 0.12, Combat.FLURRY_GAP)
			for k in n:
				get_tree().create_timer(0.12 + Combat.FLURRY_GAP * k).timeout.connect(func() -> void:
					Sfx.play("sword", (-3.0 if k == n - 1 else -9.0) + loud, 1.0 if k == n - 1 else randf_range(1.4, 1.8)))
			get_tree().create_timer(0.12 + Combat.FLURRY_GAP * (n - 1)).timeout.connect(_thud.bind(0.30 if id == me else 0.15))
		"danca":
			rc.swing("ergue", s.face, 0.45)
			fx.ring(p, 2.8, Color("c98bff"), 0, 0.6)
			fx.pillar(p, 1.0, Color("b06cff"))
			fx.puffs(Vector3(p.x, 0.8, p.y), 20, Color("b06cff"), 4.0, 0.24, true)
			Sfx.play("shield", -5.0 + loud, 0.7)
		"postura":
			s.mode = int(v.x)
			var c := Color("ffc24d") if s.mode == 1 else Color("8fc4ff")
			rc.swing("ergue", s.face, 0.5)
			fx.ring(p, 2.6, c, 0, 0.5)
			fx.puffs(Vector3(p.x, 1.0, p.y), 14, c, 3.4, 0.2, true)
			fx.word(p, "ATAQUE!" if s.mode == 1 else "DEFESA!", c)
			Sfx.play("clank" if s.mode == 1 else "shield", -7.0 + loud, 1.5 if s.mode == 1 else 1.2)
		"martelo":
			rc.swing("arremesso", v, 0.40)
			Sfx.play("light", -3.0 + loud, 0.55)
			Sfx.play("clank", -13.0 + loud, 0.9)
		"martelo_fim":
			fx.ring(v, 1.5, Color("ffe58a"), 0, 0.35)
			fx.puffs(Vector3(v.x, 0.9, v.y), 12, Color("ffe58a"), 5.0, 0.24, true)
		"toque":
			rc.swing("ergue", s.face, 0.5)
			fx.pillar(v, 0.9, Color("ffe9a0"))
			fx.puffs(Vector3(v.x, 0.6, v.y), 14, Color("fff0b0"), 2.6, 0.18, true)
			Sfx.play("heal", -4.0 + loud, 0.9)
		"cruz_pose":
			rc.swing("ergue", s.face, 1.35)
			Sfx.play("holy", -2.0 + loud, 0.82)
		"cruz":
			var n := int(v.x)
			fx.cross(rc, r, Color("ffdf7a"))
			for o: Vector2 in [Vector2(0, -0.76), Vector2(-0.5, -0.3), Vector2(0.5, -0.3), Vector2(0, 0.76)]:   # colunas nas pontas da cruz
				fx.pillar(p + o * r, 0.32 + 0.12 * n, Color("ffe58a"))
			fx.puffs(Vector3(p.x, 0.4, p.y), 10 + 6 * n, Color("ffe58a"), 5.0 + 3.0 * n, 0.26, true)
			fx.word(p, "-%d" % roundi(s.max_hp * s.cross_life()), Color("ff8f80"))
			_shake = maxf(_shake, (0.24 + 0.12 * n) * (1.0 if id == me else 0.5))
			Sfx.play("explode", -12.0 + 2.0 * n + loud, 1.75 - 0.25 * n)
		"flecha":
			rc.act(v)
			Sfx.play("bow", -11.0 + loud, 1.0, 70)
		"leque":
			rc.act(v)
			fx.arc(p, 3.6, v, Color("ffb3dd"))
			Sfx.play("chord", -6.0 + loud)
		"luz":
			rc.act(v)
			Sfx.play("light", -11.0 + loud, 1.0, 70)
		"fogo":
			rc.act(v)
			Sfx.play("fire", -6.0 + loud)
		"arma":
			var w := s.weapon()
			if not w.is_empty():
				fx.ring(p, 3.4, w["cor"], 0, 0.8)
				fx.pillar(p, 1.0, w["cor"])
				hud.toast("%s: %s" % [s.name if id != me else "Arma nova", w["nome"]], (w["cor"] as Color).lightened(0.3))
				Sfx.play("craft", -3.0 + loud, 0.8)
		"faisca":
			fx.puffs(Vector3(v.x, 0.8, v.y), 7, Color("ff8a2e"), 3.4, 0.24, true)
			Sfx.play("fire", -13.0 + loud, 1.3, 90)
		"estouro":
			var c: Color = EL_COL.get(s.el(), Color("ffb347"))
			fx.ring(v, r, c, 0, 0.42)
			fx.puffs(Vector3(v.x, 0.4, v.y), 14, c, 6.5, 0.34, true)
			if states.has(me) and states[me].pos.distance_to(v) < 12.0:
				_shake = maxf(_shake, 0.24)
				Sfx.play("ice" if s.el() == "gelo" else "boom", -5.0, 1.0, 60)
		"onda":
			Sfx.play("fireball", -9.0 + loud, 1.4)
		"pocao":
			rc.sip()
			fx.puffs(Vector3(s.pos.x, 0.9, s.pos.y), 14, Color("8dff9c"), 2.4, 0.17, true)
			fx.word(s.pos, "+%d" % roundi(r), Color("9dff8a"))
			Sfx.play("heal", -4.0 + loud, 1.15)
		"frasco":
			if id == me:
				hud.pot_back(int(r))
		"relampago":
			fx.pillar(v, 0.45, Color("e6dcff"))
			fx.ring(v, r, Color("cbb8ff"), 0, 0.35)
			fx.puffs(Vector3(v.x, 0.5, v.y), 12, Color("d9ccff"), 6.0, 0.24, true)
			_shake = maxf(_shake, 0.3)
			Sfx.play("explode", -8.0, 1.7, 90)
		"chao_fogo", "chao_gelo", "chao_rosa":
			var c: Color = EL_COL[what.trim_prefix("chao_")]
			fx.ring(v, r, c, 5, Combat.POOL_T)
			fx.embers(v, r, c, Combat.POOL_T)
		"conjura":
			fx.ring(p, 1.5, Color("ff9a55"), 0, 0.6)
		"cortou":
			fx.word(p, "INTERROMPIDO", Color("ff9d8f"))
			if id == me:
				Sfx.play("deny", -6.0)
		"mira":
			fx.ring(v, r, EL_COL.get(s.el(), Color("ff7a3d")), 4, 1.0)
		"lanca":
			rc.act(v)
			_flying[id] = Sfx.play("fireball", -3.0 + loud)
		"invoca":
			fx.ring(v, r, EL_COL.get(s.el(), Color("ff7a3d")), 4, 1.75)
			Sfx.play("charge", -8.0 + loud)
		"meteoro":
			fx.meteor(v, r, Combat.METEOR_FALL)
			Sfx.play("meteoro", -1.0 + loud * 0.5)
		"impacto":
			var c: Color = EL_COL.get(s.el(), Color("ff8a2e"))
			fx.ring(v, r * 1.25, c.lightened(0.2), 0, 0.7)
			fx.pillar(v, r * 0.55, c)
			fx.puffs(Vector3(v.x, 0.5, v.y), 46, c, 12.0, 0.6, true)
			fx.puffs(Vector3(v.x, 0.4, v.y), 26, Color("5a4038"), 9.0, 0.5)
			_shake = maxf(_shake, 1.0)
			Sfx.play("impacto", 0.0)
		"egide":
			rc.swing("ergue", s.face, 0.5)
			fx.ring(p, r, Color("8fc4ff"), 0, 0.7)
			Sfx.play("shield", -3.0 + loud)
		"provoca":
			rc.swing("ergue", s.face, 0.5)
			fx.ring(p, r, Color("ffcf5a"), 0, 0.55)
			fx.word(p, "VEM!", Color("ffd75e"))
			_shake = maxf(_shake, 0.3)
			Sfx.play("taunt", -3.0 + loud)
		"consagra":
			rc.swing("ergue", s.face, 0.6)
			fx.ring(p, r * 1.2, Color("ffe58a"), 0, 0.8)
			fx.pillar(p, 1.6, Color("ffe58a"))
			Sfx.play("holy", -3.0 + loud)
		"hino", "marcha":
			var c := Color("ff8f6b") if what == "hino" else Color("7fe0ff")
			fx.ring(p, r, c, 0, 0.9)
			fx.puffs(Vector3(p.x, 1.4, p.y), 18, c, 5.0, 0.2, true)
			Sfx.play("hymn" if what == "hino" else "march", -2.0 + loud)
		"cura":
			fx.pillar(v, 0.9, Color("a8ffb8"))
			fx.puffs(Vector3(v.x, 0.6, v.y), 14, Color("b6ffc0"), 2.6, 0.18, true)
			Sfx.play("heal", -4.0 + loud)
		"medica":
			fx.ring(p, r, Color("a8ffb8"), 0, 0.9)
			for o: PState in states.values():
				if o.pos.distance_to(p) < r:
					fx.pillar(o.pos, 0.8, Color("a8ffb8"))
			Sfx.play("heal", -2.0 + loud, 0.8)
		"sagrado":
			fx.pillar(v, r * 0.8, Color("fff3c0"))
			fx.ring(v, r, Color("fff0b0"), 0, 0.5)
			_shake = maxf(_shake, 0.3)
			Sfx.play("holy", -2.0 + loud, 1.15)
		"fireball":
			var c: Color = EL_COL.get(s.el(), Color("ff8a2e"))
			fx.ring(v, r * 1.1, c, 0, 0.55)
			fx.puffs(Vector3(v.x, 0.5, v.y), 34, c, 9.0, 0.5, true)
			if s.el() == "gelo":
				Sfx.play("ice", 0.0, 0.8)
			fx.puffs(Vector3(v.x, 0.6, v.y), 12, Color("4a3a44"), 5.0, 0.5)
			_shake = maxf(_shake, 0.5)
			Sfx.hush(_flying.get(id))
			Sfx.play("estouro", -3.0)
		"ley":
			s.ley_at = v
			_ley_ring[id] = fx.ring(v, 3.4, Color("b48cff"), 3, r)
			fx.pillar(v, 1.4, Color("b48cff"))
			Sfx.play("ley", -3.0 + loud)
		"ley_move":   # o círculo antigo some e reaparece embaixo do mago
			s.ley_at = v
			s.ley_t = 0.0
			if _ley_ring.has(id):
				_ley_ring[id]["t"] = _ley_ring[id]["l"]
			_ley_ring[id] = fx.ring(v, 3.4, Color("b48cff"), 3, r)
			fx.pillar(v, 1.4, Color("d9c2ff"))
			Sfx.play("ley", -5.0 + loud, 1.25)

# ── Mira: a tecla mostra onde vai cair, o clique confirma ───────────────────

var aiming := -1
var _hold_fire := false
var _atk_sent := false
var _aim_mi: MeshInstance3D
var _aim_mat: ShaderMaterial

func _press_skill(k: int, s: PState) -> void:
	var sk: Dictionary = s.skills()[k]
	if not sk.has("aim"):
		aiming = -1
		skill(k, _step_aim(s) if s.is_rush(k) else s.aim)
	elif aiming == k:   # a mesma tecla de novo solta na hora, para quem prefere o teclado
		aiming = -1
		skill(k, s.aim)
	elif not s.can(k):
		hud.deny(k)
	elif Pad.on or lock != null:   # com a trava, a skill sai direto no alvo
		skill(k, s.aim if lock == null and _right_stick() != Vector2.ZERO else auto_pick(s, k))
	else:
		aiming = k
		Sfx.play("click", -10.0, 1.3)

func _draw_aim() -> void:
	if _aim_mi == null:
		var q := PlaneMesh.new()
		q.size = Vector2.ONE * 2.0
		_aim_mat = ShaderMaterial.new()
		_aim_mat.shader = load("res://shaders/ring.gdshader")
		_aim_mi = MB.inst(q, _aim_mat, false)
		add_child(_aim_mi)
	var s: PState = states.get(me)
	_aim_mi.visible = aiming >= 0 and s != null and not paused and not over
	if not _aim_mi.visible:
		return
	var sk: Dictionary = s.skills()[aiming]
	var r := float(sk["r"]) * s.area
	if s.cls == "black" and aiming == 0:
		r = combat.fireball_r(s)
	elif s.cls == "white" and aiming == 2:
		r = combat.holy_r(s)
	var at := s.pos + (s.aim - s.pos).limit_length(13.0)
	_aim_mat.set_shader_parameter("col", s.info()["gauge_cor"])
	if sk["aim"] == "leque":
		at = s.pos
		r = float(sk["r"])
		_aim_mat.set_shader_parameter("style", 7)
		_aim_mat.set_shader_parameter("ang0", combat.aim_dir(s).angle())
	else:
		_aim_mat.set_shader_parameter("style", 4)
		_aim_mat.set_shader_parameter("t", 0.55 + 0.08 * sin(Time.get_ticks_msec() * 0.008))
	_aim_mi.position = Vector3(at.x, 0.09, at.y)
	_aim_mi.scale = Vector3(r, 1, r)
