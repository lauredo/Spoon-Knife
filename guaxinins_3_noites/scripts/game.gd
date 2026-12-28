class_name Game
extends Node3D

## A partida. O anfitrião simula horda, armas, vida e gemas; cada jogador manda só no próprio
## movimento (por isso o controle nunca atrasa). Os outros recebem "fotos" 20x por segundo e
## acontecimentos confiáveis (morte, gema, explosão) para mostrar a mesma coisa.

enum { EV_DEATH, EV_DROP, EV_TAKE, EV_BOOM, EV_POI, EV_RESTOCK, EV_ITEM, EV_PHASE,
	EV_CHARGE, EV_HURT, EV_DOWN, EV_UP, EV_PAUSE, EV_ROAR, EV_ALERT, EV_ZAP, EV_BLOCK, EV_ACT }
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
var embers: Array = [0, 0, 0]   # bênçãos dos acampamentos, valem para a turma
var opened := 0
var boss_frac := -1.0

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
var _pending_cards := 0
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

func setup(seed_value: int) -> void:
	me = Net.me()
	combat = Combat.new(self)
	is_host = multiplayer.is_server()
	world = World.new()
	add_child(world)
	world.build(seed_value)
	fx = Fx.new()
	add_child(fx)
	for k: int in [Data.RAT, Data.PIGEON, Data.DOG, Data.BOSS, Data.ARROW, Data.ORB, Data.FIRE]:
		var mesh: ArrayMesh
		match k:
			Data.RAT: mesh = Models.rat()
			Data.PIGEON: mesh = Models.pigeon()
			Data.DOG: mesh = Models.dog()
			Data.BOSS: mesh = Models.dog(true)
			Data.ARROW: mesh = Models.arrow()
			Data.ORB: mesh = Models.orb(Color("fff3c4"))
			Data.FIRE: mesh = Models.orb(Color("ff8a3a"))
		_mms[k] = _make_mm(mesh, Data.MAX_ENEMIES if k < Data.BOSS else 120, MB.toon(0.03, 0.0, 0.8))
	_coin_mm = _make_mm(Models.coin(), 420, MB.toon(0.025, 0.0, 0.35))
	_food_mm = _make_mm(Models.snack(), 60, MB.toon(0.025))
	_build_pois()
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
		s.pos = Vector2.from_angle(TAU * i / ids.size() + PI / 2.0) * 4.2
		s.net_pos = s.pos
		s.recompute(0, embers)
		s.hp = s.max_hp
		states[id] = s
		var r := Raccoon.new()
		add_child(r)
		r.setup(s.cls, s.color, s.name if ids.size() > 1 else "", id == me)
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
	mi.custom_aabb = AABB(Vector3(-130, -5, -130), Vector3(260, 30, 260))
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
	for q in world.pois:
		if q["t"] == "camp":
			_fill_camp(q["id"])
	_ev([EV_PHASE, 1, false])
	_flush_events()

func _on_left(id: int) -> void:
	if not is_host:
		return
	_remove_player.rpc(id)
	_after_pick()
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

func _physics_process(d: float) -> void:
	if not running or over:
		return
	if not paused:
		_move_me(d)
	if is_host:
		_tick += 1
		if _choosing:
			_choose_t -= d
			if _choose_t <= 0.0 and states.size() > 1:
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

func _host_tick(d: float) -> void:
	clock += d
	_tick_phase()
	_tick_patrols(d)
	_tick_foes(d)
	_tick_boss(d)
	combat.tick(d)
	combat.tick_shots(d)
	_tick_players(d)
	_tick_pois()
	_drop_acc += d
	if _drop_acc >= 0.06:
		_drop_acc = 0.0
		_tick_drops()
	if not over and _pending_cards > 0:
		_pending_cards -= 1
		_offer_cards()

func _tick_phase() -> void:
	if not night and clock >= Data.DAY_LEN:
		clock = 0.0
		night = true
		_patrol = 4.0
		_restock(false)   # ao escurecer, algumas fogueiras reacendem
		_ev([EV_PHASE, day, true])
		if day == Data.DAYS:
			_boss = _spawn(Data.BOSS, true, _far_spot(20.0, 26.0))
			_boss.timer = 4.0
			_ev([EV_ROAR])
	elif night and clock >= Data.NIGHT_LEN and day < Data.DAYS:
		clock = 0.0
		night = false
		day += 1
		for s: PState in states.values():
			if s.downed:
				_raise(s)   # o amanhecer reergue os caídos
		for e: Ent in foes.duplicate():
			if e.camp < 0:    # o sol espanta as patrulhas
				_ev([EV_DEATH, e.id, e.kind, e.pos])
				e.dead = true
				foes.erase(e)
				by_id.erase(e.id)
		_restock()
		_ev([EV_PHASE, day, false])

func _team_k(per: float) -> float:
	return 1.0 + per * (states.size() - 1)

func _far_spot(a: float, b: float) -> Vector2:
	var up := alive()
	var p := Vector2.ZERO
	for t in 10:
		var c: Vector2 = up.pick_random().pos if not up.is_empty() else Vector2.ZERO
		p = (c + Vector2.from_angle(randf() * TAU) * randf_range(a, b)).limit_length(Data.ARENA_R - 2.0)
		var ok := true
		for s in up:
			ok = ok and s.pos.distance_to(p) > a * 0.85
		if ok:
			break
	return p

## Fora dos acampamentos quase não há bicho: de dia um ou outro perdido, à noite patrulhas que
## farejam a turma. Poucos de cada vez, sempre em grupo, com respiro entre um e outro.
func _tick_patrols(d: float) -> void:
	_patrol -= d
	if _patrol > 0.0:
		return
	var loose := 0
	for e in foes:
		if e.camp < 0 and e != _boss:
			loose += 1
	if night:
		var late := day == Data.DAYS and clock > Data.NIGHT_LEN
		_patrol = (15.0 - 2.0 * day) / _team_k(0.25) * (0.5 if late else 1.0)
		if loose < int((5 + 4 * day) * _team_k(0.45)):
			_pack(2 + day + (states.size() - 1), true)
	else:
		_patrol = 26.0
		if loose < 3 + day:
			_pack(1 + day / 2, false)

func _pack(n: int, hunting: bool) -> void:
	var at := _far_spot(19.0, 25.0)
	for k in n:
		var r := randf()
		var kind := Data.RAT
		if night and r < 0.40:
			kind = Data.PIGEON
		if day >= 2 and r > (0.80 if night else 0.90):
			kind = Data.DOG
		var e := _spawn(kind, false, world.resolve(at + Vector2.from_angle(TAU * k / n) * 1.6, 0.6))
		e.mode = CHASE if hunting else IDLE
		e.hunt = hunting
		e.home = e.pos

func _new_id() -> int:
	while by_id.has(_next_id):
		_next_id = _next_id % 65535 + 1
	var id := _next_id
	_next_id = _next_id % 65535 + 1
	return id

func _spawn(kind: int, boss: bool, at: Vector2, tier := 0, elite := false) -> Ent:
	var e := Ent.new()
	e.id = _new_id()
	e.kind = kind
	var def: Dictionary = Data.ENEMIES[kind]
	var k := (1.0 + 1.1 * (day - 1) + 0.45 * tier) * _team_k(0.70)
	if boss:
		k = _team_k(1.1)
	if elite:
		k *= 3.2
		e.elite = true
	e.r = float(def["r"]) * (1.35 if elite else 1.0)
	e.max_hp = float(def["hp"]) * k
	e.hp = e.max_hp
	e.dmg = float(def["dmg"]) * (1.0 + 0.45 * (day - 1) + 0.15 * tier) * (1.35 if elite else 1.0)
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
		var kind := Data.RAT
		if k % 3 == 2:
			kind = Data.PIGEON
		if size >= 1 and k % 4 == 1:
			kind = Data.DOG
		var a := TAU * k / n + 0.3
		var e := _spawn(kind, false, world.resolve(q["p"] + Vector2.from_angle(a) * randf_range(2.2, 3.4), 0.7), q["tier"], k == 1 and size == 2)
		e.camp = i
		e.yaw = -a - PI / 2.0   # todos olhando para a fogueira
		list.append(e)
	camps[i] = {"foes": list, "wave": 0}

func _wake_camp(i: int, who: PState) -> void:
	var c: Dictionary = camps.get(i, {})
	for e: Ent in c.get("foes", []):
		if not e.dead and (e.mode == IDLE or e.mode == HOME):
			e.mode = CHASE
			e.target = who
			e.think = randf_range(0.1, 0.4)
			_ev([EV_ALERT, e.pos])

func _tick_pois() -> void:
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
		if q["t"] == "camp":
			stats["camps"] += 1
			_pending_cards += 1
			_ev([EV_POI, i, "limpo", 0, ""])
			for k in 4 + int(q["size"]) * 2:
				_drop(q["p"] + Vector2.from_angle(randf() * TAU) * randf_range(0.8, 2.6), COIN, 3 + day)
			_drop(q["p"] + Vector2(0, 1.6), FOOD, 25)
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
		var kind: int = [Data.RAT, Data.PIGEON, Data.DOG][mini(k % 3, 1 + mini(int(q["size"]), 1))]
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
		if not q["on"] or not q["t"] in ["chest", "stall", "totem"]:
			continue
		var d2: float = p.distance_to(q["p"]) - (0.8 if q["t"] == "totem" else 0.0)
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
		"totem":
			_ev([EV_POI, q["id"], "desafio", s.id, ""])
			camps[q["id"]] = {"foes": [], "wave": 0}
			_totem_wave(q["id"])

func _give_item(s: PState, item: String) -> void:
	s.items[item] = s.it(item) + 1
	stats["items"] += 1
	_ev([EV_ITEM, s.id, item])
	_push_ups(s)

## Amanhecer: acampamentos vencidos são reocupados por gente pior, e o loot volta em parte.
func _restock(dawn := true) -> void:
	var ids: Array = []
	for q in world.pois:
		if q["on"]:
			continue
		if q["t"] == "camp" and randf() < (0.5 + 0.1 * (states.size() - 1) if dawn else 0.3):
			ids.append(q["id"])
			q["tier"] = int(q["tier"]) + 1
			q["on"] = true
			_fill_camp(q["id"])
		elif not dawn:
			continue
		elif (q["t"] == "chest" and randf() < 0.4) or (q["t"] == "bin" and randf() < 0.5):
			ids.append(q["id"])
	_ev([EV_RESTOCK, ids])

# ── Bichos ──────────────────────────────────────────────────────────────────

func _cell(p: Vector2) -> Vector2i:
	return Vector2i((p / 1.8).floor())

func _near(p: Vector2, r: float) -> Array[Ent]:
	var out: Array[Ent] = []
	for e in foes:
		if not e.dead and e.pos.distance_squared_to(p) < (r + e.r) * (r + e.r):
			out.append(e)
	return out

## Alvos das armas: quem já está na briga, ou quem dorme bem perto (não acorda acampamento de longe).
func _targets(p: Vector2, r: float) -> Array[Ent]:
	return _near(p, r).filter(func(e: Ent) -> bool: return e == _boss or e.mode != IDLE or e.pos.distance_to(p) < 6.0)

func _tick_foes(d: float) -> void:
	var up := alive()
	if up.is_empty():
		return
	for e: Ent in foes.duplicate():
		if e.dead or e == _boss:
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
			e.h = lerpf(e.h, 0.0 if e.mode == IDLE else (0.4 if e.mode == LUNGE else 1.0 + sin(clock * 5.0 + e.phase) * 0.15), 1.0 - exp(-6.0 * d))
		var goal := Vector2.ZERO
		match e.mode:
			IDLE:
				if gap < (7.5 if e.camp >= 0 else 9.0):
					e.mode = CHASE
					e.target = close
					_ev([EV_ALERT, e.pos])
					if e.camp >= 0:
						_wake_camp(e.camp, close)
			CHASE:
				e.think -= d
				if e.think <= 0.0:
					e.think = randf_range(0.5, 0.9)
					if e.taunt <= 0.0:
						e.target = close
				var v := e.target.pos - e.pos
				var dist := v.length()
				if not e.hunt and (e.pos.distance_to(e.home) > 26.0 or dist > 24.0):
					e.mode = HOME   # fugiu? eles desistem e voltam para a fogueira
				elif dist < float(def["reach"]) + 0.4 and e.timer <= 0.0:
					e.mode = WIND
					e.timer = float(def["wind"])
					e.to = v / maxf(dist, 0.01)
				else:
					# Cercam em vez de empilhar: cada um tem seu lado preferido
					var side := v.orthogonal().normalized() * sin(e.phase + clock * 0.6) * clampf(dist * 0.12, 0.0, 0.9)
					goal = (v / maxf(dist, 0.01) + side).normalized() * float(def["speed"])
					if e.timer > 0.0 and dist < float(def["reach"]) * 1.2:
						goal = -goal * 0.35   # recua um passo enquanto recupera o fôlego
			WIND:
				goal = -e.to * 0.6
				if e.timer <= 0.0:
					e.mode = LUNGE
					e.timer = 0.30
					e.bit = false
			LUNGE:
				goal = e.to * float(def["lunge"])
				if not e.bit and e.pos.distance_to(e.target.pos) < e.r + 0.62:
					e.bit = true
					_hurt(e.target, e.dmg, e)
				if e.timer <= 0.0:
					e.mode = CHASE
					e.timer = randf_range(0.9, 1.5)
			HOME:
				var v := e.home - e.pos
				goal = v.normalized() * float(def["speed"]) * 1.2
				e.hp = minf(e.max_hp, e.hp + e.max_hp * 0.15 * d)
				if v.length() < 0.6:
					e.mode = IDLE
					goal = Vector2.ZERO
		var grip := 30.0 if e.mode == LUNGE else 8.0
		e.vel = e.vel.lerp(goal, 1.0 - exp(-grip * d))
		if e.mode != IDLE:
			var push := Vector2.ZERO
			for o in foes:
				if o == e or o == _boss:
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
		e.pos = e.pos.limit_length(Data.ARENA_R - 0.5) if def["fly"] else world.resolve(e.pos, e.r)

func _tick_boss(d: float) -> void:
	if _boss == null or _boss.dead:
		return
	var b := _boss
	var up := alive()
	if up.is_empty():
		return
	if b.burn_t > 0.0:
		b.burn_t -= d
		b.burn_tick -= d
		if b.burn_tick <= 0.0:
			b.burn_tick = 0.5
			_damage(b, b.burn_dps * 0.5, states.get(b.burn_by), Vector2.ZERO, false)
			if b.dead:
				return
	if b.target == null or b.target.downed or not states.has(b.target.id):
		b.target = up.pick_random()
	b.taunt -= d
	b.timer -= d * (0.4 if b.stun > 0.0 else 1.0)   # o Alfa só fica lento, nunca parado
	b.stun -= d
	var v := b.target.pos - b.pos
	match b.mode:
		0:   # persegue
			b.vel = b.vel.lerp(v.normalized() * (9.0 if v.length() > 18.0 else 4.0), 1.0 - exp(-4.0 * d))
			if b.timer <= 0.0:
				b.count += 1
				if b.count % 3 == 0:
					b.mode = 3
					b.timer = 0.9
					_ev([EV_ROAR])
				else:
					b.mode = 1
					b.timer = 1.05
					b.to = v.normalized() if v.length() > 0.1 else Vector2.DOWN
					_ev([EV_CHARGE, b.pos, b.to, 15.0, 1.05])
		1:   # prepara a investida (a faixa vermelha enche no chão)
			b.vel = b.to * 0.05
			if b.timer <= 0.0:
				b.mode = 2
				b.timer = 0.78
		2:   # investe
			b.vel = b.to * 19.0
			if b.timer <= 0.0:
				b.mode = 0
				b.timer = randf_range(2.4, 3.6)
				if b.taunt <= 0.0:
					b.target = up.pick_random()
		3:   # uiva e chama a matilha
			b.vel = Vector2.ZERO
			if b.timer <= 0.0:
				b.mode = 0
				b.timer = 4.0
				var n := 2 + states.size()
				if foes.size() < 14 + 4 * states.size():
					for k in n:
						var e := _spawn(Data.DOG, false, world.resolve(b.pos + Vector2.from_angle(TAU * k / n) * 3.4, 0.75))
						e.mode = CHASE
						e.hunt = true
	b.pos = (b.pos + b.vel * d).limit_length(Data.ARENA_R - 2.0)
	for s in up:
		if s.pos.distance_to(b.pos) < 2.3:
			_hurt(s, 36.0 if b.mode == 2 else 24.0)

func _damage(e: Ent, amount: float, by: PState, knock: Vector2, direct := true) -> void:
	if e.dead:
		return
	var crit := by != null and direct and randf() < by.crit
	if crit:
		amount *= 2.0
	e.hp -= amount
	e.flash = 1.0
	if e.mode != WIND or e == _boss:
		e.knock += knock / float(Data.ENEMIES[e.kind]["mass"]) * (0.5 if e.elite else 1.0)
	if e != _boss and (e.mode == IDLE or e.mode == HOME):
		e.mode = CHASE
		e.target = by if by != null else e.target
		if e.camp >= 0 and by != null:
			_wake_camp(e.camp, by)
	if _hits.size() < 80 * 9:
		var o := _hits.size()
		_hits.resize(o + 9)
		_hits.encode_u16(o, e.id)
		_hits.encode_s16(o + 2, int(e.pos.x * 300.0))
		_hits.encode_s16(o + 4, int(e.pos.y * 300.0))
		_hits.encode_u16(o + 6, clampi(roundi(amount), 1, 65535))
		_hits.encode_u8(o + 8, 1 if crit else 0)
	if direct and by != null and by.burn > 0.0:
		e.burn_t = 3.0
		e.burn_dps = maxf(e.burn_dps, by.burn * by.might)
		e.burn_by = by.id
	if e.hp <= 0.0:
		_kill(e, by)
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
		if not by.downed:
			by.hp = minf(by.max_hp, by.hp + 2.0 * by.it("dentadura"))
	if e == _boss:
		_finish(true)
		return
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
	var v := int(Data.ENEMIES[e.kind]["coins"]) * (4 if e.elite else 1)
	while v > 0:
		var c := mini(v, 2 if v < 8 else 5)
		_drop(e.pos + Vector2.from_angle(randf() * TAU) * randf_range(0.1, 0.9), COIN, c)
		v -= c

func _drop(p: Vector2, kind: int, v: int) -> void:
	p = p.limit_length(Data.ARENA_R - 1.0)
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
	if s.cls == "paladino":
		combat.fill(s, dmg * 1.5)   # a pancada alimenta a Fé, mesmo a que o escudo segurou
	dmg *= (1.0 - s.guard) * (0.6 if s.on("guarda") else 1.0) * (0.8 if s.on("marcha") else 1.0)
	var soaked := minf(s.shield, dmg)
	s.shield -= soaked
	s.hp -= dmg - soaked
	s.invuln = 0.45
	if s.cls == "black" and not s.in_ley:
		combat.interrupt(s)
	_ev([EV_HURT, s.id])
	if by != null and s.it("cacto") > 0:
		_damage(by, 25.0 * s.it("cacto"), s, (by.pos - s.pos).normalized() * 8.0, false)
	if s.hp > 0.0:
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
		_finish(false)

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
			var fount := 5.0 if s.pos.length() < 5.5 else 0.0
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
		if s.lv(id) >= int(u["max"]) or (u["kind"] == "turma" and not team):
			continue
		if (id == "abraco" and states.size() < 2) or (id == "pizza" and not hurt):
			continue
		pool.append(id)
		w.append(1.7 if u["kind"] == "arma" else (0.7 if u["kind"] == "turma" else 1.0))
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
	return out

func _offer_cards() -> void:
	_choosing = true
	_choose_t = 20.0
	_ev([EV_PAUSE, true])
	_flush_events()
	for s: PState in states.values():
		s.offer = _roll(s)
		_offer.rpc_id(s.id, s.offer, s.ups)

@rpc("authority", "call_local", "reliable")
func _offer(ids: Array, ups: Dictionary) -> void:
	hud.show_offer(ids, ups)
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
	if not _choosing:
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
	else:
		s.ups[up] = s.lv(up) + 1
	_push_ups(s)

## Vida máxima nova já vem cheia.
func _push_ups(s: PState) -> void:
	_set_ups.rpc(s.id, s.ups, s.items)

@rpc("authority", "call_local", "reliable")
func _set_ups(id: int, ups: Dictionary, items: Dictionary) -> void:
	if states.has(id):
		states[id].ups = ups
		states[id].items = items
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
	_end.rpc(win, day, night, ks)

@rpc("authority", "call_local", "reliable")
func _end(win: bool, d: int, n: bool, ks: Dictionary) -> void:
	over = true
	running = false
	paused = false
	hud.hide_offer()
	var nights := 3 if win else d - 1
	var kills := int(ks.get(me, 0))
	var earned := int(kills * 0.4) + nights * 20 + (80 if win else 0)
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
	hud.show_end(win, d, n, earned)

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
	all.append_array(foes)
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
			b.encode_s16(o + 3, int(e.pos.x * 300.0))
			b.encode_s16(o + 5, int(e.pos.y * 300.0))
			b.encode_u8(o + 7, clampi(int(e.h * 50.0), 0, 255))
			b.encode_u8(o + 8, 1 if e.burn_t > 0.0 else 0)
			b.encode_u8(o + 9, (1 if e.elite else 0) | (2 if e.mode == WIND and e != _boss else 0) | (4 if e.mode == IDLE and e != _boss else 0) | (8 if e.stun > 0.0 else 0))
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
		var p := Vector2(b.decode_s16(o + 3), b.decode_s16(o + 5)) / 300.0
		var e: Ent = by_id.get(id)
		var kind := b.decode_u8(o + 2)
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
		e.th = b.decode_u8(o + 7) / 50.0
		e.burn_t = 1.0 if b.decode_u8(o + 8) == 1 else 0.0
		var bits := b.decode_u8(o + 9)
		e.elite = bits & 1 != 0
		e.stun = 0.2 if bits & 8 != 0 else 0.0
		e.mode = WIND if bits & 2 != 0 else (IDLE if bits & 4 != 0 else CHASE)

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
		rows.append([s.id, s.hp, s.downed, s.revive, s.kills, s.coins, s.gauge, s.shield, s.cast, s.in_ley, b, s.scd])
	var bf := -1.0
	if _boss != null and not _boss.dead:
		bf = _boss.hp / _boss.max_hp
	_team_n += 1
	_team.rpc(_team_n, clock, day, night, bf, rows)

var _team_n := 0
@rpc("authority", "call_local", "unreliable", 2)
func _team(seq: int, c: float, dy: int, n: bool, bf: float, rows: Array) -> void:
	boss_frac = bf
	if is_host:
		return
	if seq <= _team_n:
		return
	_team_n = seq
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

## Numeradas e sem garantia: uma posição perdida não vale a espera, e uma atrasada é ignorada.
var _pos_n := 0
@rpc("any_peer", "unreliable", "call_remote", 3)
func _pos(n: int, p: Vector2, v: Vector2, dashing: bool) -> void:
	var s: PState = states.get(multiplayer.get_remote_sender_id())
	if s == null or not p.is_finite() or not v.is_finite() or n <= s.pos_n:
		return
	s.pos_n = n
	s.net_pos = p.limit_length(Data.ARENA_R)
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
		var p := Vector2(b.decode_s16(o + 2), b.decode_s16(o + 4)) / 300.0
		if p.distance_to(mine) < 20.0:
			fx.number(p, b.decode_u16(o + 6), b.decode_u8(o + 8) == 1)
	Sfx.play("hit", -11.0, 1.2, 70)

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
			var boss: bool = e[2] == Data.BOSS
			var c: Color = [Color("b9adbf"), Color("9fb4cf"), Color("d9ab78"), Color("ff7a4a")][e[2]]
			fx.puffs(Vector3(p.x, 0.5, p.y), 60 if boss else 6, c, 11.0 if boss else 3.2, 0.7 if boss else 0.24)
			if boss:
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
		EV_RESTOCK:
			for i: int in e[1]:
				world.pois[i]["on"] = true
				_make_poi(world.pois[i])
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
			fx.ring(e[1] + dir * ln * 0.5, 0.0, Color("ff3b30"), 2, e[4], Vector2(4.2, ln), atan2(dir.x, dir.y))
			Sfx.play("boss_roar", -9.0, 1.5)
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

func _on_phase(d: int, n: bool) -> void:
	running = true
	day = d
	night = n
	if not is_host:
		clock = 0.0
	if n:
		var t: String = ["Patrulhas farejam a turma. Fiquem juntos!", "Os cães bravos entraram na caçada.", "O ALFA chegou. Derrubem ele!"][d - 1]
		hud.banner("NOITE %d" % d, t, Color("ff7468") if d == 3 else Color("a9b8ff"))
	else:
		hud.banner("DIA %d" % d, "Limpem os acampamentos e juntem loot antes da noite." if d == 1 else "O parque se encheu de novo. E eles voltaram piores.", Color("ffdf85"))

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
	match q["t"]:
		"camp":
			var col: Color = Data.EMBERS[q["ember"]]["col"]
			_piece(root, "fogueira", Models.campfire)
			var f := _piece(root, "chama%d" % q["ember"], Models.flame.bind(col), Vector3(0, 0.15, 0), 0.0, 0.38)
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
				_piece(root, "tenda%d" % k, Models.tent.bind([Color("d9674b"), Color("5f8fc4"), Color("d9a441")][k]), Vector3(sin(a) * 5.6, 0, cos(a) * 5.6), a + PI)
			for k in 2:
				var a := turn + 2.7 + k * 1.7
				_piece(root, "tora", Models.log_seat, Vector3(sin(a) * 2.5, 0, cos(a) * 2.5), a)
		"totem":
			_piece(root, "totem%d" % q["size"], Models.totem.bind(int(q["size"]) + 1), Vector3.ZERO, 0.0, 0.9)
			var b := _beam(Color("b45cff"), 0.7, 14.0)
			b.name = "Beam"
			root.add_child(b)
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
	for c: String in ["Flame", "Beam", "Light"]:
		var x := n.get_node_or_null(c)
		if x != null:
			x.queue_free()

func _draw_pois(d: float) -> void:
	var s: PState = states.get(me)
	if s == null:
		return
	var t := Time.get_ticks_msec() * 0.001
	for q in world.pois:
		var n: Node3D = nodes.get(q["id"])
		if n == null:
			continue
		var dist := s.pos.distance_to(q["p"])
		n.visible = dist < 48.0
		if not n.visible:
			continue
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
	var dir := Input.get_vector("left", "right", "up", "down")
	var want_dash := Input.is_action_just_pressed("dash")
	if Input.is_action_just_pressed("use"):
		use()
	for k in 3:
		if Input.is_action_just_pressed("skill%d" % k):
			skill(k, _aim(s))
	if Net.bot:
		dir = _bot_dir(s, d)
		want_dash = randf() < 0.01
	_dash_cd -= d
	_dash_t -= d
	var began := false
	if want_dash and _dash_cd <= 0.0 and not s.downed:
		_dash_cd = s.dash_cd
		_dash_t = 0.20
		_dash_dir = dir.normalized() if dir.length() > 0.1 else s.face
		s.invuln = maxf(s.invuln, 0.25)
		racs[me].dash()
		fx.puffs(Vector3(s.pos.x, 0.2, s.pos.y), 7, Color("f3e6cf"), 2.5, 0.26)
		Sfx.play("attack", -9.0, 1.5)
		began = true
	if _dash_t > 0.0:
		s.vel = _dash_dir * 21.0
	else:
		s.vel = s.vel.lerp(dir * s.move_k() * (0.22 if s.downed else 1.0), 1.0 - exp(-18.0 * d))
	if dir.length() > 0.1:
		s.face = dir.normalized()
	s.pos = world.resolve(s.pos + s.vel * d, 0.42)
	s.net_pos = s.pos
	_send_acc += d
	if states.size() > 1 and (_send_acc >= SNAP_DT or began):
		_send_acc = 0.0
		_pos_n += 1
		_pos.rpc(_pos_n, s.pos, s.vel, began or _dash_t > 0.0)

## Robô de teste: junta moeda, abre baú, limpa acampamento, socorre amigo e dança em volta da briga.
func _bot_dir(s: PState, d: float) -> Vector2:
	_bot_a += d
	var fight: Ent = null
	for e in foes:
		if e.mode != IDLE and (fight == null or e.pos.distance_squared_to(s.pos) < fight.pos.distance_squared_to(s.pos)):
			fight = e
	var fd := fight.pos.distance_to(s.pos) if fight != null else 99.0
	_bot_s -= d
	if _bot_s <= 0.0:
		_bot_s = 0.5
		for k in [2, 1, 0]:
			var want := fd < 9.0
			if s.cls == "white" and k < 2:
				want = false
				for o: PState in states.values():
					want = want or o.downed or o.hp < o.max_hp * 0.65
			if s.cls == "black" and k == 0:
				want = fd < 3.5
			if want and s.scd[k] <= 0.0 and s.gauge >= float(s.info()["skills"][k]["cost"]):
				skill(k, fight.pos if fight != null else s.pos)
				break
	if s.cls == "black" and fd < 12.5 and (fd > 4.0 or s.in_ley):
		return Vector2.ZERO
	var q := usable(s.pos)
	if not q.is_empty() and s.coins >= price(q) and _bot_a > 0.5 and (q["t"] != "totem" or s.hp > s.max_hp * 0.8):
		_bot_a = 0.0
		use()
	var goal := Vector2.ZERO
	var best := INF
	for p in world.pois:
		if not p["on"]:
			continue
		var w := -1.0
		if p["t"] == "chest" and s.coins >= price(p):
			w = 0.5
		elif p["t"] == "camp" and s.hp > s.max_hp * 0.55:
			w = 1.0 + int(p["tier"]) * 0.7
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
	var v := (goal - s.pos).limit_length(1.0)
	for e in foes:
		var w := s.pos - e.pos
		var l := w.length()
		var keep := 2.6 if s.cls == "paladino" else 6.0
		if e.mode != IDLE and l < keep:
			v += w / maxf(l, 0.1) * (keep - l) * (0.9 if e.mode == WIND else 0.35) + w.orthogonal().normalized() * 0.5
	return v.limit_length(1.0)

# ── Desenho ─────────────────────────────────────────────────────────────────

var _fly: Array[Dictionary] = []

func _process(d: float) -> void:
	if not is_host:
		for id: int in _dead_ids.keys():
			_dead_ids[id] -= d
			if _dead_ids[id] <= 0.0:
				_dead_ids.erase(id)
		if not paused:
			for e: Ent in by_id.values():
				if _last_seq - e.seen > 4:
					_forget(e)
					continue
				e.tpos += e.tvel * d
				e.pos = e.pos.lerp(e.tpos, 1.0 - exp(-16.0 * d))
				e.h = lerpf(e.h, e.th, 1.0 - exp(-16.0 * d))
				e.vel = e.tvel
	if Net.bot and hud.offering():
		_bot_pick -= d
		if _bot_pick <= 0.0:
			_bot_pick = 99.0
			hud.choose(randi() % 3)
	for id: int in racs:
		var s: PState = states[id]
		var r: Raccoon = racs[id]
		if id != me and not paused:
			s.net_pos = (s.net_pos + s.vel * d).limit_length(Data.ARENA_R)
			s.pos = s.pos.lerp(s.net_pos, 1.0 - exp(-14.0 * d))
			if s.vel.length() > 0.5:
				s.face = s.vel.normalized()
		r.position = Vector3(s.pos.x, 0, s.pos.y)
		r.speed = 0.0 if (paused or over) else s.vel.length()
		r.downed = s.downed and not r.dance
		r.face(s.face)
		r.set_night(world.night_k)
		r.status(s.shield, combat.aura_r(s) if s.cls == "paladino" else 0.0, s.on("consagra"), s.cast > 0.0 and s.cls == "black")
	_draw_ents(d)
	_draw_drops(d)
	_draw_pois(d)
	var frac := clampf(clock / (Data.NIGHT_LEN if night else Data.DAY_LEN), 0.0, 1.0)
	world.set_time(frac, night, 1.0 if day == Data.DAYS else 0.0, d)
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
	var goal := Vector3(s.pos.x + s.vel.x * 0.10, 0, s.pos.y + s.vel.y * 0.10)
	_cam_p = _cam_p.lerp(goal, 1.0 - exp(-7.0 * d))
	_shake = maxf(0.0, _shake - d * 1.8)
	var off := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * _shake * _shake * 0.9
	cam.position = _cam_p + Vector3(0, 17.5, 12.6) + off
	cam.look_at(_cam_p + Vector3(0, 0.4, -0.6) + off * 0.5)
	world.set_hero(Vector3(s.pos.x, 0.9, s.pos.y))

func _draw_ents(d: float) -> void:
	var n: Dictionary = {}
	var spin := Time.get_ticks_msec() * 0.02
	for list: Array[Ent] in [foes, shots]:
		for e in list:
			var i := int(n.get(e.kind, 0))
			var mm: MultiMesh = _mms[e.kind]
			if i >= mm.instance_count:
				continue
			n[e.kind] = i + 1
			e.flash = maxf(0.0, e.flash - d * 6.0)
			var basis: Basis
			var hop := 1.0
			if e.kind >= 100:
				if e.vel.length() > 0.5:
					e.yaw = atan2(e.vel.x, e.vel.y)
				var pulse := 1.0 + sin(spin * 1.4 + e.id) * (0.0 if e.kind == Data.ARROW else 0.12)
				basis = Basis(Vector3.UP, e.yaw) * Basis.from_scale(Vector3.ONE * pulse * (1.35 if e.kind == Data.FIRE else 1.0))
				hop = 0.0
				if e.kind != Data.ARROW and randf() < 0.6:
					fx.puffs(Vector3(e.pos.x, e.h, e.pos.y), 1, Color("ff9a45") if e.kind == Data.FIRE else Color("fff0b8"), 0.5, 0.17, true)
			else:
				var sp := e.vel.length()
				if not paused:
					e.phase += d * (3.0 + sp * 1.7)
				if sp > 0.3:
					e.yaw = lerp_angle(e.yaw, atan2(e.vel.x, e.vel.y), 1.0 - exp(-10.0 * d))
				basis = Basis(Vector3.UP, e.yaw)
				if e.kind == Data.BOSS:
					basis = basis * Basis.from_scale(Vector3.ONE * 2.5)
					hop = 0.6
				elif e.kind == Data.PIGEON:
					hop = 0.5
				basis = basis * Basis.from_scale(Vector3.ONE * (1.5 if e.elite else 1.0) * (1.08 if e.kind < Data.DOG else 1.0))
			mm.set_instance_transform(i, Transform3D(basis, Vector3(e.pos.x, e.h, e.pos.y)))
			if e.mode == IDLE and e.kind < Data.BOSS:
				hop = 0.25
			elif e.mode == WIND and e.kind < Data.BOSS:   # agachou e piscou: vai dar o bote
				basis = basis * Basis.from_scale(Vector3(1.25, 0.72, 1.12))
				hop = 0.0
				e.flash = maxf(e.flash, 0.45 + 0.35 * sin(Time.get_ticks_msec() * 0.04))
			mm.set_instance_transform(i, Transform3D(basis, Vector3(e.pos.x, e.h, e.pos.y)))
			mm.set_instance_custom_data(i, Color(e.phase, e.flash, hop, -1.0 if e.stun > 0.0 else (1.0 if e.burn_t > 0.0 else 0.0)))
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
	if not Input.get_connected_joypads().is_empty() and Input.get_last_mouse_velocity().length() < 1.0 and Input.get_vector("left", "right", "up", "down").length() > 0.1 and _pad:
		return s.pos + s.face * 7.0
	var m := get_viewport().get_mouse_position()
	var o := cam.project_ray_origin(m)
	var v := cam.project_ray_normal(m)
	if v.y > -0.05:
		return s.pos + s.face * 7.0
	var p := o + v * (-o.y / v.y)
	return Vector2(p.x, p.z)

var _pad := false
func _input(e: InputEvent) -> void:
	if e is InputEventJoypadButton or e is InputEventJoypadMotion:
		_pad = true
	elif e is InputEventMouse or e is InputEventKey:
		_pad = false

func skill(k: int, aim: Vector2) -> void:
	var s: PState = states[me]
	var sk: Dictionary = s.info()["skills"][k]
	if s.gauge < float(sk["cost"]) or s.scd[k] > 0.0:
		hud.deny(k)
		return
	_skill.rpc_id(1, k, aim)

@rpc("any_peer", "call_local", "reliable")
func _skill(k: int, aim: Vector2) -> void:
	if not is_host or paused or over or not running:
		return
	var id := multiplayer.get_remote_sender_id()
	var s: PState = states.get(id if id != 0 else 1)
	if s != null:
		combat.use(s, k, aim)

func _on_act(id: int, what: String, v: Vector2, r: float) -> void:
	if not states.has(id):
		return
	var s: PState = states[id]
	var rc: Raccoon = racs[id]
	var p := s.pos
	var loud := 0.0 if id == me else -7.0
	match what:
		"corte":
			rc.act(v)
			fx.arc(p, r, v, Color("ffe9a8"))
			Sfx.play("sword", -7.0 + loud)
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
		"conjura":
			fx.ring(p, 1.5, Color("ff9a55"), 0, 0.6)
		"cortou":
			fx.word(p, "INTERROMPIDO", Color("ff9d8f"))
			if id == me:
				Sfx.play("deny", -6.0)
		"mira":
			fx.ring(v, r, Color("ff7a3d"), 4, 1.7)
			Sfx.play("charge", -4.0 + loud)
		"explosao":
			fx.ring(v, r * 1.25, Color("ffb347"), 0, 0.7)
			fx.pillar(v, r * 0.55, Color("ff7a2a"))
			fx.puffs(Vector3(v.x, 0.5, v.y), 46, Color("ff8a2e"), 12.0, 0.6, true)
			_shake = maxf(_shake, 0.75)
			Sfx.play("explode", 0.0)
		"egide":
			fx.ring(p, r, Color("8fc4ff"), 0, 0.7)
			Sfx.play("shield", -3.0 + loud)
		"provoca":
			fx.ring(p, r, Color("ffcf5a"), 0, 0.55)
			fx.word(p, "VEM!", Color("ffd75e"))
			_shake = maxf(_shake, 0.3)
			Sfx.play("taunt", -3.0 + loud)
		"consagra":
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
		"gelo":
			fx.ring(p, r, Color("9fe6ff"), 0, 0.5)
			fx.puffs(Vector3(p.x, 0.5, p.y), 26, Color("c8f2ff"), 9.0, 0.3, true)
			Sfx.play("ice", -3.0 + loud)
		"ley":
			fx.ring(v, 3.4, Color("b48cff"), 3, r)
			fx.pillar(v, 1.4, Color("b48cff"))
			Sfx.play("ley", -3.0 + loud)
